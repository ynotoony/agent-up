#!/bin/sh
# Input: ticket-audit.sh 同进程 source 载入（不单独执行）；上下文变量与共享辅助由引擎
#        在分派前准备（REPO/TARGET、EVIDENCE/EVIDENCE_REL、EVIDENCE_TRACKED/
#        EVIDENCE_COMMIT/EVIDENCE_BLOB/WORKTREE_BLOB、TICKET_ID、R_* 字段、POLICY_*、
#        ALLOW_AFTER 与 p_pass/p_fail/p_unknown/field_line/_is_sha/jget/jlen/load_ids/_id_in 等）。
# Output: 单一谓词判定——经 p_pass/p_fail/p_unknown 输出 PASS/FAIL/UNKNOWN 行并计数；
#         只判定，不打印证据位置/操作面/汇总/判定行，不设置退出码。
# Pos: 证据审计引擎谓词分片 P04（审阅边界干净）；注册表行＝audit-predicates.rules，interface
#      函数名＝check_p04。新增一条谓词＝加一件分片＋注册表一行，引擎零改动。
# shellcheck disable=SC2034,SC2154  # 依赖引擎上下文变量（同进程单 shell），单文件视野误报

# 票 362：head 之后的改动若归属到「另一张票」，属合法的后置合入，不算本票边界污染。
# 串行多票场景下（本票审查后主干又合入别的票）否则必然拒收——票 356 即因此无法收口。
# 判定逐路径、逐提交，不看提交标题（现行提交规范不要求标题含票号）。每个改动该路径的
# 提交须满足其一，否则该路径判污染：
#   ① 落在某张票审查收据的 base_sha..head_sha 区间内，且该收据通过「收据资格」核验
#      ——verdict 受控三值中 PASS / PASS_WITH_NOTES（与引擎 P10 同口径）；字段齐全且
#      schema_version＝1、receipt_kind＝review；ticket_id 在 TARGET 树的票索引中真实存在；
#      reviewer_identity 在可信审查者名单内且不在实现者身份集内；收据提交作者同属可信
#      审查者名单。票 362 审查 B1：只读 verdict 与两个 sha 时，一份三行伪 JSON 即可放行
#      任意未审查改动——资格核验即为此而设。
#   ② 该提交只改动记录层（票表目录与变更账本），一行产品代码都没动——收口面派生写由
#      记录载体承载，本就不该有审查收据，也无法被自己的收据覆盖。
# 他票收据一律取自 TARGET 树（git ls-tree/git show），不读工作盘：工作盘里现写一份未提交
# 的"收据"若能放行，边界门就等于没有。
# 任何一次 git 调用失败都不得当作「没有改动」：diff 失败整条判 UNKNOWN，log 失败该路径判
# 污染（票 362 审查 B2/B3——旧实现把子进程失败静默吞成通过）。
_p04_judge() {
  P04_REPO=$REPO P04_TARGET=$TARGET P04_HEAD=$R_HEAD \
    P04_EVIDENCE_REL=$EVIDENCE_REL P04_ALLOW_AFTER=$ALLOW_AFTER \
    P04_TRUSTED=$POLICY_TRUSTED P04_IMPL=$POLICY_IMPL \
    python3 - <<'P04PY'
import os
import subprocess
import sys
import json

repo = os.environ['P04_REPO']
target = os.environ['P04_TARGET']
r_head = os.environ['P04_HEAD']
evidence_rel = os.environ['P04_EVIDENCE_REL']
allow_after = [x for x in os.environ.get('P04_ALLOW_AFTER', '').split('\n') if x]
trusted = set(x for x in os.environ.get('P04_TRUSTED', '').split() if x)
implementers = set(x for x in os.environ.get('P04_IMPL', '').split() if x)
self_evidence = os.path.basename(evidence_rel)

RECORD_PREFIX = 'facts/requirements/tickets/'
RECORD_LEDGER = 'facts/project/changes.jsonl'
TICKET_INDEX = 'facts/requirements/tickets/index.json'
PASS_VERDICTS = {'PASS', 'PASS_WITH_NOTES'}
SHA_CHARS = set('0123456789abcdef')


def git(*args):
    return subprocess.run(('git', '-C', repo) + args, capture_output=True, text=True)


def is_sha(value):
    return isinstance(value, str) and len(value) == 40 and set(value) <= SHA_CHARS


def ticket_ids():
    """TARGET 树内票索引登记的票 id 集；索引缺失或不可解析即 None（改用票面文件核验）。"""
    shown = git('show', '%s:%s' % (target, TICKET_INDEX))
    if shown.returncode != 0:
        return None
    try:
        body = json.loads(shown.stdout)
    except ValueError:
        return None
    issues = body.get('issues')
    if not isinstance(issues, list):
        return None
    known = set()
    for item in issues:
        if isinstance(item, dict) and isinstance(item.get('id'), str):
            known.add(item['id'])
    return known


def ticket_exists(ticket_id):
    """票本体在 TARGET 树内真实存在（索引缺失时的兜底核验）。"""
    return git('cat-file', '-e', '%s:%s%s.json' % (target, RECORD_PREFIX, ticket_id)).returncode == 0


def qualifying(shown_path, shown_body, known_ids):
    """收据资格核验：字段齐全、票号真实存在、审查者与提交作者均属可信审查者。

    刻意不核 diff_sha：该指纹随 git 版本重算口径漂移（实测本仓 76 张历史收据全部
    对不上当前 git 的重算值），纳入即等于让全部历史票失效。任务在建票时已过 P05。
    """
    if shown_body.get('schema_version') != 1:
        return False
    if shown_body.get('receipt_kind') != 'review':
        return False
    if shown_body.get('verdict') not in PASS_VERDICTS:
        return False
    ticket_id = shown_body.get('ticket_id')
    if not isinstance(ticket_id, str) or not ticket_id:
        return False
    if known_ids is not None:
        if ticket_id not in known_ids:
            return False
    elif not ticket_exists(ticket_id):
        return False
    base_sha, head_sha = shown_body.get('base_sha'), shown_body.get('head_sha')
    if not (is_sha(base_sha) and is_sha(head_sha)) or base_sha == head_sha:
        return False
    reviewer = shown_body.get('reviewer_identity')
    if not isinstance(reviewer, str) or not reviewer or reviewer not in trusted:
        return False
    if reviewer in implementers:
        return False
    author = git('log', '-1', '--format=%ae', target, '--', shown_path)
    if author.returncode != 0:
        return False
    author = author.stdout.strip()
    if not author or author not in trusted or author in implementers:
        return False
    return True


def receipt_ranges(known_ids):
    """TARGET 树内全部他票收据里通过资格核验的 (base, head)。"""
    listed = git('ls-tree', '-r', '--name-only', target, '--', RECORD_PREFIX.rstrip('/'))
    if listed.returncode != 0:
        return None
    ranges = []
    for path in listed.stdout.splitlines():
        if not path.endswith('.review-evidence.json'):
            continue
        if os.path.basename(path) == self_evidence:
            continue
        shown = git('show', '%s:%s' % (target, path))
        if shown.returncode != 0:
            continue
        try:
            body = json.loads(shown.stdout)
        except ValueError:
            continue
        if not isinstance(body, dict) or not qualifying(path, body, known_ids):
            continue
        ranges.append((body['base_sha'], body['head_sha']))
    return ranges


def in_range(commit, base_sha, head_sha):
    return (git('merge-base', '--is-ancestor', base_sha, commit).returncode == 0
            and git('merge-base', '--is-ancestor', commit, head_sha).returncode == 0)


def record_only(commit):
    """该提交是否只碰记录层：一个产品路径都不许有；取不到改动清单即「不是」。"""
    shown = git('show', '--name-only', '--format=', commit)
    if shown.returncode != 0:
        return False
    paths = [p for p in shown.stdout.splitlines() if p]
    if not paths:
        return False
    return all(p.startswith(RECORD_PREFIX) or p == RECORD_LEDGER for p in paths)


def main():
    known_ids = ticket_ids()
    ranges = receipt_ranges(known_ids)
    if ranges is None:
        print('UNKNOWN')
        return 0
    verdict_cache = {}
    diff = git('diff', '--name-only', r_head, target)
    if diff.returncode != 0:
        print('UNKNOWN')
        return 0
    for path in diff.stdout.splitlines():
        if not path or path == evidence_rel or path in allow_after:
            continue
        commits = git('log', '--full-history', '--format=%H', '%s..%s' % (r_head, target), '--', path)
        if commits.returncode != 0:
            print('FAIL\t%s\t%s' % (path, ''))
            return 0
        for commit in [s for s in commits.stdout.splitlines() if s]:
            ok = verdict_cache.get(commit)
            if ok is None:
                ok = record_only(commit) or any(in_range(commit, b, h) for b, h in ranges)
                verdict_cache[commit] = ok
            if not ok:
                print('FAIL\t%s\t%s' % (path, commit))
                return 0
    print('PASS')
    return 0


sys.exit(main())
P04PY
}

check_p04() {
# ---- P04 审阅边界干净 ----

if ! _is_sha "$R_HEAD" || ! git -C "$REPO" cat-file -e "$R_HEAD^{commit}" 2>/dev/null; then
  p_fail P04 review-boundary-clean "$EVIDENCE_REL:$(field_line "$EVIDENCE" head_sha) — head_sha 不可解析: ${R_HEAD:-缺失}"
elif ! git -C "$REPO" merge-base --is-ancestor "$R_HEAD" "$TARGET" 2>/dev/null; then
  p_fail P04 review-boundary-clean "$EVIDENCE_REL:$(field_line "$EVIDENCE" head_sha) — head_sha 非 target 祖先（证据所绑产品提交不在此历史）"
else
  _p04_out=$(_p04_judge) || _p04_out=''
  case $_p04_out in
    PASS)
      p_pass P04 review-boundary-clean "$EVIDENCE_REL:$(field_line "$EVIDENCE" head_sha) — head 之后仅证据文件、显式允许集文件、归属他票已核验审查通过提交或仅改记录层的改动（边界干净）"
      ;;
    FAIL*)
      _p04_path=$(printf '%s' "$_p04_out" | cut -f2)
      _p04_commit=$(printf '%s' "$_p04_out" | cut -f3)
      if [ -n "$_p04_commit" ]; then
        p_fail P04 review-boundary-clean "$_p04_path:1 — head 之后出现证据文件与显式允许集以外的改动（审阅边界被污染）；不可归属的改动提交: ${_p04_commit}（既不在任何通过资格核验的审查收据 base..head 区间内，也不是仅改记录层的提交）"
      else
        p_fail P04 review-boundary-clean "$_p04_path:1 — head 之后该路径的提交历史不可取（git log 失败），边界无从判读，按污染拒收"
      fi
      ;;
    *)
      p_unknown P04 review-boundary-clean "$EVIDENCE_REL:$(field_line "$EVIDENCE" head_sha) — 边界判定未产出可判读结果（python3 或 git 不可用、改动清单或票索引取不到）"
      ;;
  esac
fi
}

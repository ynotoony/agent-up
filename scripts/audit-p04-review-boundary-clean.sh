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
#   ① 落在某张票审查收据的 base_sha..head_sha 区间内，且该收据 verdict 为审查通过
#      ——受控三值中 PASS / PASS_WITH_NOTES，与引擎 P10 同口径，仅 FAIL 不构成放行证据；
#   ② 该提交只改动记录层（票表目录与变更账本），一行产品代码都没动——收口面派生写由
#      记录载体承载，本就不该有审查收据，也无法被自己的收据覆盖。
# 他票收据一律取自 TARGET 树（git ls-tree/git show），不读工作盘：工作盘里现写一份未提交
# 的"收据"若能放行，边界门就等于没有。
_p04_judge() {
  P04_REPO=$REPO P04_TARGET=$TARGET P04_HEAD=$R_HEAD \
    P04_EVIDENCE_REL=$EVIDENCE_REL P04_ALLOW_AFTER=$ALLOW_AFTER \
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
self_evidence = os.path.basename(evidence_rel)

RECORD_PREFIX = 'facts/requirements/tickets/'
RECORD_LEDGER = 'facts/project/changes.jsonl'
PASS_VERDICTS = {'PASS', 'PASS_WITH_NOTES'}
SHA_CHARS = set('0123456789abcdef')


def git(*args):
    return subprocess.run(('git', '-C', repo) + args, capture_output=True, text=True)


def is_sha(value):
    return isinstance(value, str) and len(value) == 40 and set(value) <= SHA_CHARS


def receipt_ranges():
    """TARGET 树内全部他票收据的 (base, head)；只收审查通过的。"""
    listed = git('ls-tree', '-r', '--name-only', target, '--', RECORD_PREFIX.rstrip('/'))
    if listed.returncode != 0:
        return []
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
        if body.get('verdict') not in PASS_VERDICTS:
            continue
        base_sha, head_sha = body.get('base_sha'), body.get('head_sha')
        if not (is_sha(base_sha) and is_sha(head_sha)):
            continue
        ranges.append((base_sha, head_sha))
    return ranges


def in_range(commit, base_sha, head_sha):
    return (git('merge-base', '--is-ancestor', base_sha, commit).returncode == 0
            and git('merge-base', '--is-ancestor', commit, head_sha).returncode == 0)


def record_only(commit):
    """该提交是否只碰记录层：一个产品路径都不许有。"""
    shown = git('show', '--name-only', '--format=', commit)
    if shown.returncode != 0:
        return False
    paths = [p for p in shown.stdout.splitlines() if p]
    if not paths:
        return False
    return all(p.startswith(RECORD_PREFIX) or p == RECORD_LEDGER for p in paths)


def main():
    ranges = receipt_ranges()
    verdict_cache = {}
    diff = git('diff', '--name-only', r_head, target)
    if diff.returncode != 0:
        print('PASS')
        return 0
    for path in diff.stdout.splitlines():
        if not path or path == evidence_rel or path in allow_after:
            continue
        commits = git('log', '--format=%H', '%s..%s' % (r_head, target), '--', path)
        shas = [s for s in commits.stdout.splitlines() if s] if commits.returncode == 0 else []
        for commit in shas:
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
      p_pass P04 review-boundary-clean "$EVIDENCE_REL:$(field_line "$EVIDENCE" head_sha) — head 之后仅证据文件、显式允许集文件、归属他票审查通过提交或仅改记录层的改动（边界干净）"
      ;;
    FAIL*)
      _p04_path=$(printf '%s' "$_p04_out" | cut -f2)
      _p04_commit=$(printf '%s' "$_p04_out" | cut -f3)
      p_fail P04 review-boundary-clean "$_p04_path:1 — head 之后出现证据文件与显式允许集以外的改动（审阅边界被污染）；不可归属的改动提交: ${_p04_commit}（既不在任何审查通过收据的 base..head 区间内，也不是仅改记录层的提交）"
      ;;
    *)
      p_unknown P04 review-boundary-clean "$EVIDENCE_REL:$(field_line "$EVIDENCE" head_sha) — 边界判定未产出可判读结果（python3 或 git 不可用）"
      ;;
  esac
fi
}

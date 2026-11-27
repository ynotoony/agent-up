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
#      ——verdict 受控三值中 PASS / PASS_WITH_NOTES（与引擎 P10 同口径）；schema_version
#      ＝1、receipt_kind＝review；ticket_id 在 TARGET 树票索引中真实登记且该票本体存在；
#      base≠head 且均为合法 sha；reviewer_identity 与收据提交 author 均属可信审查者名单、
#      且不在实现者身份集内。票 362 一轮审查 B1：只读 verdict 与两个 sha 时，一份三行伪
#      JSON 即可放行任意未审查改动。
#   ② 该提交只改动「免判面」——记录层（票表目录与变更账本）＋显式允许集（--allow-after），
#      一行产品代码都没动——收口面派生写由记录载体承载，本就不该有审查收据，也无法被自己
#      的收据覆盖。
#      免判面的路径判定按 --name-status --find-renames 取「每一行的全部路径」：改名提交的
#      源路径必须一并判定，否则「产品件改名进记录层」可凭空洗白（票 362 二轮审查 BLK-2 实测
#      --name-only 只报新路径）。顶层改动清单同样用 --no-renames 兜住同一面（三轮审查 A：
#      git mv 产品件→progress-current.md 曾判 conformant；该面由逐提交判定独立覆盖，
#      --no-renames 是冗余防线，单撤它不会翻红，实测见套件）。
#      免判面内不得出现可执行载体：后缀在册即拒，另按记录载体正向白名单判内容——只放行
#      `json/jsonl/md/yaml/yml`、无 NUL、可解码 UTF-8、JSON(L) 可真正解析的文本，且不以
#      `#!` 开头。黑名单（只认 #!、ELF 等魔数）漏下整类包装：BOM 前缀的 shebang、前导空格、
#      `.pyc`、`Makefile`、把 `; rm -rf /` 塞进 `{}` 的 `evil.json`（四轮审查 C 实测）。
#      白名单依据（实测，口径严格区分）：记录层 `facts/requirements/tickets/` 全历史
#      **2647 个 blob / 649 条路径**，后缀只有 `.json`(1549) 与 `.md`(1098)，权限位全部
#      `100644`；允许集载体（`artifacts.yaml`、`changes.jsonl`）另计 601 个 blob。两者合计
#      3248，但**三者范围不同，不可混称「记录层 3248」**。唯一被白名单拒掉的历史版本是票
#      164 那份「JSON 后拼 Markdown」的畸形文件，本就该拒。
#      允许集路径不整条跳过，而是并入免判面：某提交若既改允许集路径又顺带改产品件，就不是
#      「只碰免判面」，仍须归属收据——既保住 --allow-after 既有语义（派生写照旧放行），
#      又堵住「新建或改名进允许集路径」的洗白通道（三轮审查 A/A2）。
# 他票收据一律取自 TARGET 树（git ls-tree/git show），不读工作盘：工作盘里现写一份未提交
# 的"收据"若能放行，边界门就等于没有。
# 收据的作者核验取「全部触及该收据内容的提交」，不是只看最后一个：本仓「审查证据复绑」
# （rebase 后重绑 base/head/diff）属常规动作，若只核最后作者，实现者伪造的旧收据只要被
# 审查者复绑一次即转为合格（三轮审查 B 实测）。
# 单条「按路径回溯」不够：四轮审查实测，一次改名即把改名前的提交整段截断（暂存名 git mv
# 到规范路径，作者核验只见改名那一次）；五轮审查进一步实测，先删除、再从规范路径新建同内容，
# `--follow` 连删除点之前的历史也一并丢掉，现役引擎对该夹具判 conformant、未审产品件放行。
# 故作者核验取两条通道的并集：
#   ① `git log --follow`：沿改名链回溯（管「改名」这一种搬移）。
#   ② 非可信身份「仅空白差异」副本：按内容认同一份记录（管「删除后重建」与「改空白再重建」，
#      改名也在其覆盖内）。候选集由 `git log -S<40 位裸 sha>` 交 git 筛，不逐提交扫描——
#      逐提交扫描会把真实仓审计从 45 秒拖到 5 分钟以上仍未完。
#      检索键必须是排版无关的片段：用 `"head_sha": "<sha>"` 整行时，暂存件写成紧凑 JSON
#      （`"head_sha":"…"`）就选不中，预筛严于终判、绕过链复活（六轮审查实测）。候选路径
#      同样按记录载体白名单判，不写死 `.json`（暂存名写成 `.md` 时曾整段漏掉）。
#      「新建时内容有实质差异」这一情形②认不出，见残余风险④。
# 两条都是「多核几个作者」的方向；任一通道出错一律 fail-closed。
# 任何一次 git 调用失败都不得当作「没有改动」：diff、ls-tree、票索引取不到整条判 UNKNOWN；
# log 失败该路径判污染；name-status 取不到即判「不是记录层」（票 362 一轮审查 B2/B3）。
#
# 残余风险（已在票面记录，非本分片可解）：
#   ① 记录层/允许集仍是可免审的写入面，故「一份字段齐全的收据 + 一个只碰免判面的提交」仍能
#      让该收据进入归属通道。收窄到此为止的理由：收据文件本身就是记录层提交（实测排除它会使
#      356 收口区间内真收据全部不可归属）。
#   ② 该通道的门槛是「提交作者须属可信审查者名单」——三轮审查实测：冒充审查者 Git 身份提交
#      即可通过（`GIT_AUTHOR_EMAIL=reviewer@…`）；这是本分片的能力上限，不是遗漏。
#   ③ 本分片不核收据自身的 P09 时效与 P10 验收明细（他票收据只核 verdict 三值与字段形态），
#      故一份「verdict=PASS 但 acceptance 全 fail」的他票收据仍被采信。收紧会误伤历史收据，
#      属另一张票的范围。
#   ④ 两条通道都在「按内容或按路径找历史」这一层。仍未堵住的是「先删除、再从规范路径
#      **新建**，且新建内容与暂存件在**去全部空白后也不相等**」——此时 ① 断链、② 认不出，
#      那份收据在系统眼里就是审查者新写的一份。须另立兜底（提交签名）。
#      注：六轮审查把 ② 的两处退化补齐了（检索键改 40 位裸 sha，候选路径改按记录载体
#      白名单判），故「紧凑 JSON」「暂存名非 .json」不再构成绕过；但「内容有实质差异」
#      这一类仍在 ④ 的范围之内，不可按本条以为 ② 覆盖了所有重建方式。
#   ⑤ merge 提交的逐提交路径判定依赖 combined diff：`git show --name-status` 对 merge 只列
#      「相对两个父提交都不同」的文件。实测本仓 95 个 merge：59 个输出为空、19 个含产品件
#      路径、17 个只含记录层路径。前两类都不满足「仅改记录层」，只能走 base..head 区间归属；
#      故「把未审产品改动藏进 merge、再让该 merge 落进某张已批准票的区间」这一面没有独立
#      断言，属存量行为。
#   ⑥ 记录层路径若是 symlink(120000) 或 gitlink(160000)，白名单只按后缀与 blob 判，不核
#      对象类型。实测本仓全历史记录层权限位只有 100644，此形态在本仓不出现。
#   ⑦ 作者核验通道②的结构性风险：预筛（`git log -S`）与终判（去空白等价）用不同判据，
#      凡是让「检索键」不再逐字节出现的排版，候选集都会漏项——六轮审查的紧凑 JSON 即其
#      第一个实例。后续扩展该通道时，检索键必须取与排版无关的片段（如 sha 裸串）。
# 要彻底关闭 ①②④ 须引入提交签名，属另一张票的范围。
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
EXECUTABLE_SUFFIXES = ('.sh', '.bash', '.zsh', '.py', '.pl', '.rb', '.js', '.ts',
                       '.jar', '.bat', '.ps1', '.exe', '.bin', '.so', '.dylib')
# 记录载体白名单：本仓记录层与允许集的真实载体只有这些后缀（实测：记录层 2647 blob 为
# .json/.md，允许集 601 blob 为 .yaml/.jsonl；合计 3248，三者口径不同，见文件头）。
RECORD_SUFFIXES = ('.json', '.jsonl', '.md', '.yaml', '.yml')


def git(*args):
    return subprocess.run(('git', '-C', repo) + args, capture_output=True, text=True)


def is_sha(value):
    return isinstance(value, str) and len(value) == 40 and set(value) <= SHA_CHARS


def ticket_ids():
    """TARGET 树内票索引登记的票 id 集；索引缺失或不可解析即 None（改用票本体核验）。"""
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
    """收据资格核验：字段齐全、票号真实登记、审查者与提交作者均属可信审查者。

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
    # 作者核验取「全部触及该收据内容的提交」，不是只看最后一个。本仓的「审查证据复绑」
    # （rebase 后重绑 base/head/diff，属常规动作）会改写收据，若只核最后作者，则任意
    # 实现者伪造的旧收据只要之后被审查者复绑一次即转为合格（三轮审查 B 实测）。
    #
    # 两条通道取并集（各自堵住对方的一种绕过，实测见文件头）：
    #   ① git log --follow —— 沿改名链回溯。不带 --follow 时一次改名即截断前缀历史
    #      （四轮审查实测：暂存名 git mv 到规范路径，作者核验只见改名那一次）。
    #   ② 非可信身份「仅空白差异」副本 —— 按内容认同一份记录。堵住 --follow 的断链：先删除、
    #      再从规范路径新建（或改一处空白再新建），--follow 只看到新建那一次（五轮审查实测）。
    # 都是「多核几个作者」的方向，不会漏出可冒充的提交；任一通道失败一律 fail-closed。
    authors = git('log', '--follow', '--format=%ae', target, '--', shown_path)
    if authors.returncode != 0:
        return False
    seen = [a for a in authors.stdout.split() if a]
    near = _p04_untrusted_same_content_authors(target, shown_path)
    if near is None:
        return False
    seen.extend(near)
    seen = [a for a in seen if a]
    if not seen:
        return False
    for author in seen:
        if author not in trusted or author in implementers:
            return False
    return True


def _p04_untrusted_same_content_authors(target, shown_path):
    """非可信身份的提交里，有没有与本案收据「仅空白差异」的副本；返回那些提交的作者。

    判据是「规范化后逐字节相等」——去掉全部空白与 BOM 再比较。不用行集合：行集合会漏掉
    「同一行里改一个字符」的变体，也会把「行序被打乱的独立文件」误判成同一份。

    候选集由 git 自己筛，不逐提交扫描：`git log -S<检索键>` 只回带该键增删的提交，再在
    这批提交里排除可信审查者、比对规范化全文。

    检索键必须是**与排版无关**的那一段：取收据里 head_sha 的 40 位裸串，不取
    `"head_sha": "<sha>"` 整行。整行做键时预筛比终判严——实现者把暂存件写成紧凑 JSON
    （`"head_sha":"…"`，无空格）后该行不再逐字节相同，`-S` 选不中，去空白后完全相等的
    内容根本进不了候选集（六轮审查实测：紧凑件与规范件 squash 相等，仍判 conformant）。
    裸 sha 串在两种排版下都连续出现，预筛与终判因此对齐。

    候选路径按**记录载体白名单**判，不写死 `.json`：暂存件写成 `staging.md` 时同样进候选
    （六轮审查实测漏判）。读不到任何一环即 None（fail-closed）。
    """
    shown = git('show', '%s:%s' % (target, shown_path))
    if shown.returncode != 0:
        return None
    wanted = _p04_squash(shown.stdout)
    if not wanted:
        return None
    try:
        body = json.loads(shown.stdout)
    except ValueError:
        return None
    anchor = body.get('head_sha') if isinstance(body, dict) else None
    if not is_sha(anchor):
        return None
    cands = git('log', '-S%s' % anchor, '--format=%ae%x09%H', target)
    if cands.returncode != 0:
        return None
    hits = []
    for row in cands.stdout.splitlines():
        fields = row.split('\t')
        if len(fields) != 2:
            continue
        author, commit = fields
        if author in trusted and author not in implementers:
            continue
        names = git('show', '--name-only', '--diff-filter=AM', '--format=', commit)
        if names.returncode != 0:
            return None
        for path in names.stdout.splitlines():
            if os.path.splitext(path)[1].lower() not in RECORD_SUFFIXES:
                continue
            body = git('show', '%s:%s' % (commit, path))
            if body.returncode != 0:
                continue
            if _p04_squash(body.stdout) == wanted:
                hits.append(author)
                break
    return hits


def _p04_squash(text):
    """去掉全部空白与 BOM 后的文本指纹（用于「仅空白差异」的比较）。"""
    return ''.join(text.replace('\ufeff', '').split())


def receipt_ranges(known_ids):
    """TARGET 树内全部他票收据里通过资格核验的 (base, head)；取不到目录列表即 None。"""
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


def commit_paths(commit):
    """该提交触及的全部路径；改名/复制行的源路径一并纳入。取不到即 None。"""
    shown = git('show', '--name-status', '--find-renames', '--format=', commit)
    if shown.returncode != 0:
        return None
    paths = []
    for line in shown.stdout.splitlines():
        fields = line.split('\t')
        if len(fields) < 2:
            continue
        paths.extend(p for p in fields[1:] if p)
    return paths


def record_only(commit):
    """该提交是否只碰「免判面」：记录层＋显式允许集，且不含可执行载体。

    显式允许集（--allow-after）才算免判面，不是「整条路径无条件跳过」：若某提交既改了
    允许集路径、又顺带改了一件产品件，它就不是「只碰免判面」，仍须归属到审查收据。
    这样既保住 --allow-after 的既有语义（记录层派生写照旧放行），又堵住「把产品件改名
    或新建进允许集路径」的洗白通道（票 362 三轮审查 A/A2）。

    可执行判定不看后缀：后缀可改大小写、可整段省略（三轮审查实测 `evil.JSON`、
    无后缀 `#!/bin/sh`、无后缀 Mach-O 全部漏过），故在路径形态之外再按内容判载体类型。
    """
    paths = commit_paths(commit)
    if not paths:
        return False
    for path in paths:
        if path.endswith(EXECUTABLE_SUFFIXES):
            return False
        if not (path.startswith(RECORD_PREFIX) or path == RECORD_LEDGER or path in allow_after):
            return False
        if not is_record_payload(commit, path):
            return False
    return True


def is_record_payload(commit, path):
    """该提交里该路径的内容是否是「记录载体」——正向白名单，不是黑名单补丁。

    黑名单（只认 `#!`、ELF 等魔数）永远漏下一种包装：带 BOM 的 shebang、前导空格、
    `.pyc`、`Makefile`、以及把 `; rm -rf /` 塞进 `{}` 里冒充 JSON 的 `evil.json`。
    改为只放行「有明确结构的记录载体」：后缀在三类之内、无 NUL、可解码 UTF-8，
    且 JSON/JSONL 必须能真正解析。依据是本仓全历史实测——记录层 2647 个 blob 的载体
    全在 `.json`(1549) 与 `.md`(1098) 两类之内、权限位全 `100644`，允许集 601 个 blob
    为 `.yaml`/`.jsonl`；三元组之外没有真实载体被误伤。

    读该提交的 blob（不是工作盘）：工作盘内容不构成提交内容。该提交没有这个路径的 blob
    时按「删除」对待——删除记录文件不引入任何载体内容，属记录层动作；改名源路径本就不在
    记录层前缀内，由 record_only 的路径形态先行拒绝。
    """
    blob = subprocess.run(('git', '-C', repo, 'cat-file', 'blob',
                           '%s:%s' % (commit, path)), capture_output=True)
    if blob.returncode != 0:
        return True
    suffix = os.path.splitext(path)[1].lower()
    if suffix not in RECORD_SUFFIXES:
        return False
    blob = blob.stdout
    if not blob or b'\x00' in blob:
        return False
    try:
        text = blob.decode('utf-8')
    except UnicodeDecodeError:
        return False
    if text.startswith('\ufeff'):
        text = text[1:]
    if text.lstrip().startswith('#!'):
        return False
    if suffix == '.json':
        try:
            json.loads(text)
        except ValueError:
            return False
    elif suffix == '.jsonl':
        for line in text.splitlines():
            if line.strip():
                try:
                    json.loads(line)
                except ValueError:
                    return False
    return True


def main():
    known_ids = ticket_ids()
    ranges = receipt_ranges(known_ids)
    if ranges is None:
        print('UNKNOWN')
        return 0
    verdict_cache = {}
    # 顶层清单也按 --no-renames：默认的改名检测只报新路径，于是「产品件改名进允许集
    # 路径」在顶层就消失了（三轮审查实测：git mv 产品件→progress-current.md 判 conformant，
    # 端到端可经 flip 利用）。逐提交面早已用 --name-status 取源路径，顶层这一处曾漏。
    diff = git('diff', '--no-renames', '--name-only', r_head, target)
    if diff.returncode != 0:
        print('UNKNOWN')
        return 0
    for path in diff.stdout.splitlines():
        if not path or path == evidence_rel:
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

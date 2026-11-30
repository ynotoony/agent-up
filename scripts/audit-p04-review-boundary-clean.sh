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
#   ② 非可信身份「内容等价」副本：按内容认同一份记录（管「删除后重建」与「改排版再重建」，
#      改名也在其覆盖内）。命中判据对记录层全部 blob 逐个算一次规范化：JSON 解析后对字符串值
#      去全部空白并小写、对象按键排序，解析失败退回「原文去空白去 BOM 小写」；内容规范化后
#      相等即同一份记录，再用 `git log --find-object=<blob>` 反查引入它的提交取作者。
#      这里刻意**不做**任何文本检索预筛：六轮审查实测紧凑 JSON（`"head_sha":"…"`）会漏，
#      七轮审查再实测 sha 值内插空格、`\\u` 转义、大写十六进制的写法全部漏——凡「预筛用文本、
#      终判用语义」两套判据的方案，下一种合法写法就能破。
#      但八轮审查证明「去掉文本预筛」还不等于「只有一套判据」：只要输入形态能把两份等价内容
#      分到不同分支，就仍是两套。实测 BOM 前缀让暂存件落 raw 支、审查者重建的收据落 json 支，
#      两支值域不相交，实现者那两笔提交从未进入核验集。故三个前提是硬要求：
#        · BOM 在解析之前剥掉（分支只由「能否解析」决定，不由偶发字节决定）；
#        · blob 严格 UTF-8 解码，解不开即跳过该校验（不 replace 静默改写）；
#        · 枚举带 --full-history（带 pathspec 时默认历史简化会把侧分支暂存件挤出清单）。
#      一次全量枚举 + batch 读 + 规范化约 0.6 秒；结果按进程缓存，否则 111 份收据 × 1.8 秒。
#      「新建时内容有实质差异」这一情形②认不出，见残余风险④；分支换支见⑦。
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
#      注：六轮、七轮、八轮审查把 ② 的退化逐层补齐后，「紧凑 JSON」「sha 内插空格」「转义写
#      sha」「大写十六进制」「暂存名非 .json」「BOM 前缀」「非法 UTF-8 字节」「侧分支迁出
#      索引」都不再构成绕过；但「内容有实质差异」这一类仍在 ④ 的范围之内，不可按本条以为
#      ② 覆盖了所有重建方式。
#   ⑤ merge 提交按第一父 diff 逐路径判定（票 362 九轮办工）：`git show --name-status` 对
#      merge 只列 combined diff（相对两个父提交都不同）的文件，干净合并恒为空，旧口径使
#      record_only() 对 merge 恒判 False——真实票 349/350 的 merge 相对分支只动记录层、
#      却被 --full-history 列在别的票已审查的产品路径下，于是整票永久误拒。现口径：
#       · 路径不在第一父 diff 里 → 该 merge 不是此路径的改动者（改由清单中其他提交承担）；
#       · 第一父 diff 里的免判面路径且载体合法 → 记录层合并照旧免审；
#       · 相对其余父都不同 → merge 自身引入内容（夹带/冲突合并），无收据可覆盖，拒收；
#       · 与某个其余父一致 → 改动来自该侧提交，侧提交（M^1..M 的非 merge 提交）逐条归属。
#      merge 自身落在合格收据区间内时照旧按区间放行（review 覆盖过该 merge 结果）。
#      残余：merge 结果若与「已审查侧提交」的并集不一致而恰好与某父一致，本分片只核归属
#      不核最终内容（全分片都不核 diff_sha），故仍需更下一层的提交签名，属另一张票范围。
#   ⑥ 记录层路径若是 symlink(120000) 或 gitlink(160000)，白名单只按后缀与 blob 判，不核
#      对象类型。实测本仓全历史记录层权限位只有 100644，此形态在本仓不出现。
#   ⑦ 未关闭。「一套判据」不是「一套代码」，而是「输入的任何差异都不会把两份等价内容分到
#      不同分支」。八轮审查实测：本通道仍是「先决定走哪支、再在支内比较」，于是又出现两套
#      判据——BOM 前缀让暂存件落到 raw 支、审查者重建的收据落到 json 支，两支值域不相交，
#      实现者那两笔提交从未进入核验集，未审产品件放行（旧版反而拦住）。
#      六轮（文本检索键）、七轮（检索键排版假设）、八轮（解析分支）是同一个结构的三种形态：
#      只要「候选的进入」与「判等」不是同一个函数同一个键，下一种写法就能破。
#      现已收到的三条：BOM 在解析前剥掉、blob 严格 UTF-8（解不开即跳过）、枚举带
#      --full-history（带 pathspec 时默认历史简化会把侧分支暂存件挤出清单）。
#      改动本通道时：**不得再引入文本检索预筛，也不得让任何输入形态影响分支选择**；
#      新增任何一种「先分类后比较」的逻辑，都要先问「换一种写法会不会换到另一支」。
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
    """历史上存在与本案收据「语义等价」的副本时，返回那些副本的提交作者。

    判据只有一套：`_p04_canon`。分支判据只看「BOM 剥离后的文本能否 JSON 解析」，不看
    任何一次偶发字节：能解析就按树递归规范化（字符串值去全部空白并折小写、字典按键排序、
    其余原样），不能解析就退回「去空白＋小写」的文本指纹（覆盖 `.md` 等非 JSON 载体）。
    规范化后相等的两份内容就是「同一份记录」，与它是怎么排版的无关。

    这里刻意**不做文本检索预筛**。前一轮用 `git log -S<裸 sha>` 做候选集，等于让预筛依赖
    「sha 在源文件里连续出现且是小写」这条排版假设——终判却是语义等价，两套判据，实现者
    只要在 sha 中间插一个空格、写成 `\\u0037\\u0037…` 转义、或用大写十六进制，预筛就失明
    而终判照样认定「同一份」（七轮审查三种形态实测全部放行，未审产品件被放行）。
    换成任何「更像样」的检索键都只是换一条排版假设。

    改为按内容建索引：一次性枚举记录层全部 blob、一次 `cat-file --batch` 批量取内容、逐个
    用同一套判据算规范形，建成「规范形 → blob 列表」的倒排表；此后每份收据只做一次字典
    查找。候选集与终判是同一个函数、同一个键，**不存在「先筛后判」的两步**。

    但「一套判据」不等于「一套判据就够」：八轮审查实测，只要还留第二种内容形态（BOM 前缀、
    非法 UTF-8 字节）能落到另一个分支，就等于又出现了两套判据。故：
      · BOM 在**解析之前**剥掉，解析与否不再取决于有没有 BOM；
      · blob 严格按 UTF-8 解码，解不开即判整体污染（这些 blob 不进索引，见下）；
      · 枚举带 `--full-history`——带 pathspec 时 git 默认开历史简化，侧分支上的暂存件
        会被整段挤出清单，`--find-object` 再准也查不到没进索引的 blob（八轮审查实测）。

    索引必须全局复用：一份收据一次全量扫描在真仓是 1.8 秒，而他票收据有 111 份，逐份重扫
    会把单票审计拖到三分半（实测）。故索引与 `--find-object` 结果都按进程缓存。

    命中的 blob 用 `git log --find-object` 反查「哪些提交引入了这个 blob」，作者全部纳入
    核验。`--find-object` 按对象 id 匹配，与路径与文本都无关，因此改名、删除重建、改排版
    重建都在覆盖内——**前提是那个 blob 在索引里**，这也是枚举必须 `--full-history` 的原因。

    取不到任何一环即 None（fail-closed）。
    """
    shown = git('show', '%s:%s' % (target, shown_path))
    if shown.returncode != 0:
        return None
    wanted = _p04_canon(shown.stdout)
    if wanted is None:
        return None

    index = _p04_record_index()
    if index is None:
        return None
    shas = index.get(wanted) or []
    authors = []
    for sha in shas:
        found = _p04_blob_authors(sha)
        if found is None:
            return None
        authors.extend(found)
    return authors


_RECORD_INDEX = None
_BLOB_AUTHORS = {}


def _p04_record_index():
    """记录层全历史 blob 的「规范形 → [blob]」倒排表；进程内只建一次。

    字典本身**不够**：记录层里只要有一个 blob 解不开或算不出规范形，就说明有提交没被索引，
    而被漏掉的那个可能是实现者。故同时返回「是否完整」；不完整的索引不得用来判「查无此
    内容」，调用方据此判 UNKNOWN（fail-closed）。

    取不到对象清单或批量读失败即 None（fail-closed，调用方据此判污染）。
    """
    global _RECORD_INDEX
    if _RECORD_INDEX is not None:
        return _RECORD_INDEX

    # 带 pathspec 时 git 默认开历史简化（TREESAME），侧分支上「先建后删」的暂存件会被整段
    # 挤出清单；而 --find-object 只能查到进了索引的 blob。八轮审查实测：默认口径命中 0 笔，
    # --full-history 命中 1 笔。代价实测 0.04 秒，与默认同。
    listed = git('rev-list', '--objects', '--all', '--full-history',
                 '--', RECORD_PREFIX, RECORD_LEDGER)
    if listed.returncode != 0:
        return None
    blobs = []
    for line in listed.stdout.splitlines():
        fields = line.split(' ', 1)
        if len(fields) != 2:
            continue
        sha, path = fields
        if os.path.splitext(path)[1].lower() in RECORD_SUFFIXES:
            blobs.append(sha)
    if not blobs:
        return None

    batch = subprocess.run(('git', '-C', repo, 'cat-file', '--batch'),
                           input=('\n'.join(blobs) + '\n').encode(),
                           capture_output=True)
    if batch.returncode != 0:
        return None
    data = batch.stdout
    index = {}
    tainted = False
    pos = 0
    for sha in blobs:
        if pos >= len(data):
            return None
        nl = data.find(b'\n', pos)
        if nl < 0:
            return None
        header = data[pos:nl].split()
        pos = nl + 1
        if len(header) < 3:
            # 形如 `<sha> missing`：该对象不存在，跳过这一个。
            continue
        if header[1] != b'blob':
            continue
        try:
            size = int(header[2])
        except ValueError:
            return None
        body = data[pos:pos + size]
        pos += size + 1
        # 严格解码，不做 replace：静默改写非法字节会让「含非法字节的暂存件」与收据走同一条
        # 分支却内容不等，等于把实现者的那笔提交从核验集里丢掉（八轮审查实测旧口径放行）。
        #
        # 解不开**不能跳过**：跳过的 blob 在索引里等于不存在，核验集因此少一个作者，而被少
        # 掉的那个作者恰恰可能是实现者——跳过即放行（八轮返工实测 P04am 因此翻绿）。
        # 也不能「跳过但只在查无内容时判未知」：查到的那几个 blob 同样不可信，被漏掉的可能
        # 正是同一份收据的等价副本（同一夹具第二版实测仍放行）。故只要出现一个解不开的
        # blob，整表判不可用（返回 None → P04 判 UNKNOWN）。
        # 这是 fail-closed 该有的方向：宁可判不出，也不要把实现者的提交当成不存在。
        # 实测本仓全历史记录层 3183 个 blob 中无法严格解码者 0 个，故现役不会触发；将来若
        # 触发，正确做法是把二进制文件移出记录层（内容白名单本来就拒这类提交），而不是
        # 在这里放宽。
        try:
            text = body.decode('utf-8')
        except UnicodeDecodeError:
            return None
        canon = _p04_canon(text)
        if canon is None:
            return None
        index.setdefault(canon, []).append(sha)
    _RECORD_INDEX = index
    return index


def _p04_blob_authors(sha):
    """引入该 blob 的全部提交作者（同一 blob 只查一次）。"""
    if sha in _BLOB_AUTHORS:
        return _BLOB_AUTHORS[sha]
    log = git('log', '--all', '--format=%ae', '--find-object=%s' % sha)
    if log.returncode != 0:
        return None
    found = [a for a in log.stdout.split() if a]
    _BLOB_AUTHORS[sha] = found
    return found


def _p04_canon(text):
    """收据内容的规范形：JSON 语义等价即同一份记录，与排版无关。

    字符串值去掉全部空白并折小写——`"verdict":   "PASS"`、`"PASS"`、`"pass"` 视为同一值；
    字典按键排序——字段顺序不影响身份；数组保序（顺序变了的不是同一份）。非 JSON 文本
    退回「去全部空白＋折叠 BOM＋小写」的文本指纹，覆盖 `.md` 等非 JSON 记录载体。
    """
    if not isinstance(text, str):
        return None
    # BOM 必须在**解析之前**剥掉，否则「加一个 BOM」就换到 raw 分支：暂存件走 raw、审查者
    # 重建的收据走 json，两支值域不相交，永不相认，实现者那两笔提交于是从未进入核验集
    # （八轮审查实测端到端放行）。分支只能由「能否解析」决定，不能由偶发字节决定。
    text = text.replace('\ufeff', '')
    try:
        body = json.loads(text)
    except ValueError:
        return ('raw', ''.join(text.split()).lower())

    def walk(node):
        if isinstance(node, str):
            return ('s', ''.join(node.split()).lower())
        if isinstance(node, bool) or node is None or isinstance(node, (int, float)):
            return ('v', node)
        if isinstance(node, list):
            return ('l', tuple(walk(x) for x in node))
        if isinstance(node, dict):
            return ('d', tuple(sorted((k, walk(v)) for k, v in node.items())))
        return ('?', repr(node))

    return ('json', walk(body))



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
    """该提交触及的全部路径；改名/复制行的源路径一并纳入。取不到即 None。

    merge 提交必须用第一父 diff：`git show --name-status` 对 merge 只给 combined diff
    （相对两个父提交都不同），干净合并恒为空——旧口径下 record_only() 对 merge 恒判
    False，真实票 349/350 因此被误拒（票 362 九轮审查阻断 1）。第一父 diff 回答的正是
    「这个 merge 相对分支引入了什么」，与逐路径归属同一口径，不看提交标题。
    """
    parents = commit_parents(commit)
    if parents is None:
        return None
    if len(parents) > 1:
        return diff_paths(commit, parents[0])
    shown = git('show', '--name-status', '--find-renames', '--format=', commit)
    if shown.returncode != 0:
        return None
    return _name_status_paths(shown.stdout)


def _name_status_paths(out):
    """--name-status 输出逐行取「全部路径」：改名行的源路径必须一并判定。"""
    paths = []
    for line in out.splitlines():
        fields = line.split('\t')
        if len(fields) < 2:
            continue
        paths.extend(p for p in fields[1:] if p)
    return paths


_PARENT_LISTS = {}
_DIFF_PATHS = {}


def commit_parents(commit):
    """该提交的父提交；取不到即 None（fail-closed）。merge 判定靠父数区分单亲与多亲。"""
    if commit in _PARENT_LISTS:
        return _PARENT_LISTS[commit]
    shown = git('rev-list', '--parents', '-n', '1', commit)
    if shown.returncode != 0:
        return None
    fields = shown.stdout.split()
    if not fields or fields[0] != commit:
        return None
    parents = fields[1:]
    _PARENT_LISTS[commit] = parents
    return parents


def diff_paths(commit, parent):
    """commit 相对指定父提交的改动路径（第一父与其余父同一口径）。取不到即 None。"""
    key = (commit, parent)
    if key in _DIFF_PATHS:
        return _DIFF_PATHS[key]
    shown = git('diff', '--name-status', '--find-renames', parent, commit)
    if shown.returncode != 0:
        return None
    paths = _name_status_paths(shown.stdout)
    _DIFF_PATHS[key] = paths
    return paths


def exempt_path(path):
    """免判面的路径形态：记录层（票表目录＋变更账本）或显式允许集。"""
    return (path.startswith(RECORD_PREFIX) or path == RECORD_LEDGER
            or path in allow_after)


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
        if not exempt_path(path):
            return False
        if not is_record_payload(commit, path):
            return False
    return True


def plain_verdict(commit, ranges, cache):
    """单亲提交的归属判定：仅改免判面，或落在某张合格收据的 base..head 区间内。"""
    ok = cache.get(commit)
    if ok is None:
        ok = record_only(commit) or any(in_range(commit, b, h) for b, h in ranges)
        cache[commit] = ok
    return ok


_IN_RANGE = {}


def in_any_range(commit, ranges):
    """该提交是否落在任一合格收据区间内；同进程内按提交缓存（路径无关）。

    merge 在 --full-history 清单里可能出现在上百条路径下，逐路径重算 111 份收据区间
    意味着上万次 git 子进程（实测 349 全量判读 219 秒的主因），故按提交缓存一次。
    """
    if commit in _IN_RANGE:
        return _IN_RANGE[commit]
    ok = any(in_range(commit, b, h) for b, h in ranges)
    _IN_RANGE[commit] = ok
    return ok


def merge_verdict(commit, path, ranges, cache):
    """merge 提交在该路径上的归属判定——逐路径，不整体放过 merge。

    ① 路径不在第一父 diff 里：该 merge 相对分支未动此路径，它不是本路径的改动者；
       实际改动由 --full-history 清单里的其他提交承担（票 349/350 的 merge 只动记录层，
       被 --full-history 列出的是它 TREESAME 到第一父的别票产品路径）。
    ② 第一父 diff 里的免判面路径且载体合法：记录层合并免审（与单亲提交同口径）。
    ③ merge 自身落在合格收据区间内：review 覆盖过 merge 结果，照旧放行。
    ④ 相对其余父都不同：merge 自身引入了内容（夹带/冲突合并），没有收据可覆盖 → 拒收。
    ⑤ 与某个其余父一致：改动来自该侧提交，取 M^1..M 的非 merge 提交逐条归属，
       全部可归属（记录层或合格收据区间）才放行；侧提交为空说明 merge 自己造了内容 → 拒收。
    任一 git 子命令失败一律 fail-closed（判拒收，不判「没有改动」）。
    """
    parents = commit_parents(commit)
    if parents is None or len(parents) < 2:
        return False
    first = diff_paths(commit, parents[0])
    if first is None:
        return False
    if path not in first:
        return True
    if exempt_path(path) and is_record_payload(commit, path):
        return True
    if in_any_range(commit, ranges):
        return True
    matches_side = False
    for parent in parents[1:]:
        side = diff_paths(commit, parent)
        if side is None:
            return False
        if path not in side:
            matches_side = True
            break
    if not matches_side:
        return False
    seen = git('log', '--no-merges', '--full-history', '--format=%H',
               '%s..%s' % (parents[0], commit), '--', path)
    if seen.returncode != 0:
        return False
    side_ids = [s for s in seen.stdout.splitlines() if s]
    if not side_ids:
        return False
    for side_id in side_ids:
        if not plain_verdict(side_id, ranges, cache):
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
            # merge 与单亲分开判：merge 的归属是路径相关的（第一父 diff 决定它动了什么），
            # 不能按提交缓存；单亲判定的结果与路径无关，照旧缓存。
            parents = commit_parents(commit)
            if parents is None:
                ok = False
            elif len(parents) > 1:
                # merge 的归属是路径相关的：先按第一父 diff 排除「不是本路径改动者」，
                # 区间放行与逐侧归属都在 merge_verdict 内按同一顺序判定。
                ok = merge_verdict(commit, path, ranges, verdict_cache)
            else:
                ok = plain_verdict(commit, ranges, verdict_cache)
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

#!/bin/sh
# Input: 仓库根目录与行式提交合同（lane/ticket/whitelist/message/verify/record-only/verdict_quote/verdict_at/flips），或 --record-commit 记录提交入口形式。
# Output: 门禁核对、白名单产品提交、记录写入代理化（索引翻转经 ticket-ops flip-index、Review Checkpoint 经 checkpoint-write、微账本经 ledger-append）与两段提交回报；微账本行族参照 references/schemas/ledger-row.schema.json；失败 fail-closed 零提交。
# Pos: 分级交付道快道收尾脚本（行为基线＝rules/project.md §12.5 道脚本承载注记与 R-RC-003 先产品提交后纯记录提交）；权限边界＝提交合同白名单。

# 用法、合同行格式与输出格式见同目录 README.md。


FACTS_TICKETS_INDEX='facts/requirements/tickets/index.json'
FACTS_TICKETS_PROGRESS='facts/requirements/tickets/progress-current.md'
FACTS_TICKETS_README='facts/requirements/tickets/README.md'
FACTS_PROJECT_MICRO='facts/project/micro.jsonl'
RULES_SCRIPTS_DIR='rules/implementation/scripts'

set -eu
set -f  # 关闭文件名展开：脚本不依赖 glob

# Source common helper functions（die 兜底副本清零，统一 source common-helpers.sh）
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  printf 'lane-commit: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

# 记录写入 module：索引条目只读扫描 record_store_index_scan
# 的唯一实现所在；缺失即 fail-closed
load_module "$(dirname "$0")/record-store.sh" '记录写入 module 缺失'

NL='
'
TAB=$(printf '\t')

# 换行集合表示＝「元素+换行」顺序拼接（元素内不含换行；查重按整元素匹配，不按子串）。
lc_nlset_put() {
  # 结果经 lc_nlset_result 回传（不用命令替换：$( ) 会剥掉尾换行，破坏集合表示）
  _lnp_set=$1
  _lnp_val=$2
  case "${NL}${_lnp_set}" in
    *"${NL}${_lnp_val}${NL}"*) lc_nlset_result=${_lnp_set}; return 0 ;;
  esac
  lc_nlset_result="${_lnp_set}${_lnp_val}${NL}"
}
# 统一 TAB 记录（flips 规范化行）第 N 段解析：与合同解析阶段同源（TAB 分隔、末段无尾 TAB）。
lc_flip_field() {
  _lff_rest=$1
  _lff_n=$2
  _lff_i=1
  while [ "${_lff_i}" -lt "${_lff_n}" ]; do
    _lff_rest=${_lff_rest#*"${TAB}"}
    _lff_i=$((_lff_i + 1))
  done
  printf '%s' "${_lff_rest%%"${TAB}"*}"
}
# 代理定位（同目录优先、PATH 回退；落位脚本不要求可执行位，恒经 sh 调用，故手动迭代
# PATH 而不用 command -v）唯一实现已上提至 common-helpers.sh 的 lc_locate：

# 用途: 打印用法、合同行格式、翻转语义与退出码说明（本脚本的唯一人读规格入口）。
# 参数: 无。
usage() {
  cat <<'USAGE'
用法: sh lane-commit.sh [repo-root] <contract-file>
      sh lane-commit.sh --record-commit <repo-root> <message> <记录路径>...
参数:
  repo-root      仓库根目录；缺省取当前目录所在 Git 仓库顶层（仅合同形式可缺省）。
  contract-file  行式提交合同文件（临时输入，不落仓库），行格式（均以行首列为准）:
                   lane: user-review|micro            （micro 道预检，票 58：白名单 ≤3 条目
                                                       且改动集零新建（??）零删除（D），
                                                       违者 exit 1；user-review 不受限）
                   ticket: <仓库根相对路径>          （user-review 必填；micro 不得出现；
                                                       票体 .md 或 .json——.md 票 Checkpoint
                                                       追加票尾，.json 票零追加、Checkpoint
                                                       落独立 facts/requirements/tickets/<id>-review-
                                                       checkpoint.md（<id>＝票文件去后缀），
                                                       票 108；写入经 checkpoint-write.sh）
                   whitelist: <逗号分隔相对路径>      （必填，单项或逗号多项；条目按换行计、
                                                       路径可含空格；micro 道上限 3 条目）
                   message: <产品提交说明>            （必填）
                   verify: <验证命令>                 （一行一条，可多行；普通快道至少一条）
                   record-only: <纯记录理由>          （仅纯记录例外；须同时带唯一 verify: N/A）
                   verdict_quote: <用户裁决原文>      （user-review 必填；micro 不得出现）
                   verdict_at: <裁决时间>             （user-review 必填；micro 不得出现）
                   actual: <净工时（净工时口径文本）>  （micro 可选，票 100：记本次微收口
                                                       净工时，经 ledger-append --micro 落
                                                       微账本 actual 键；缺省空串既有六键行
                                                       向后兼容；user-review 不得出现——实际
                                                       用时落票本体 actual_time）
                   flips: <file>:<field>:<value>      （行翻转：一行一条，可多行；field
                                                       不得为 status 或 index；index.json
                                                       及其 realpath 别名不得作为通用目标）
                   flips: facts/requirements/tickets/index.json:index:<id>:<status>:<updated_at>
                                                     （索引条目翻转：user-review 道专用，
                                                       至多一条；id 须与 ticket 票文件名去
                                                       .md/.json 后缀一致；status 为状态机
                                                       裸值；updated_at 允许冒号，取行尾余段）
                 # 注释（行首 #）与空行忽略；其余行判合同格式错误（exit 1）。
                 行翻转语义: 锚点为字面子串，须恰命中一行，整行换成 value；通用 flips
                 直写 index.json 或其 realpath 别名于预检 exit 1，索引仅经专用 index 段
                 委托 ticket-ops。
                 索引条目翻转语义（单写机制，票 37；票 228 起经 ticket-ops 代理）: 调同目录
                 ticket-ops.sh flip-index 承载索引单写（"id" 锚点整行替换，仅改
                 status/updated_at 两值，其余字段原样保留；依赖一条目一行排版）→ 投影再生
                 （generate-progress.sh）并 --check 核对（收尾链全仓仅 ticket-ops 一处，票 228
                 F1/F2 写入方收敛；ticket-ops 同目录优先、PATH 回退，缺失＝预检停止
                 fail-closed）→ 机械回写 ticket 票正文 **Status:** 行（.json 票体无 Status 行，
                 跳过回写，票 108；投影打印件 `value`）。目标 status=done 时 flip-index 另过
                 ticket-ops 的双证门（actual_time＋ticket-audit --operation merge conformant，
                 票 237）与目录 README 两检（结构 --check＋生成块 --freshness，取锁前预检，
                 票 266）：
                 证据未提交/diff 失配/unknown/README 结构不合规即收尾停止（产品提交已创建、
                 记录提交未创建，decision-required），不采信自报 PASS。
                 记录写入委托（票 229，本脚本零 checkpoint/账本写入面）: user-review 道经
                 checkpoint-write.sh review-checkpoint 追加 User Review Checkpoint（stdout
                 末行 `checkpoint-write: 目标文件: <rel>` 为机器契约，目标登记进记录提交）；
                 micro 道经 ledger-append.sh --micro 落微账本行（唯一写入方）。两件均同目录
                 优先、PATH 回退，缺失＝收尾预检停止 fail-closed（先于产品提交）。
  -h / --help    打印本用法。
记录提交入口（--record-commit，票 247；票 288 迁出）: 两段式第二段的单点入口，也可独立
  调用。提交实现已独立为同目录 record-commit.sh（全仓唯一提交 plumbing），本入口以
  --name lane-commit 委托透传——输出行（记录提交门/记录提交/记录文件）与失败语义逐字不变；
  记录路径白名单、部分暂存/前缀/混提拒绝、私有索引 CAS 与测试钩子语义见 record-commit.sh
  -h 与 README「record-commit.sh」专节。
退出码: 0 全部完成；1 门禁不过或合同 fail-closed 条件（合同格式/车道组合/白名单条目数或越界/
        写入代理缺失/索引排版或锚点/正文 Status 行/翻转锚点/暂存越界/记录提交门断言失败；
        停止时未产生任何写入或提交；记录写入阶段之后的停止保留已创建的产品提交并输出指路）；
        2 用法或环境错误（参数数量、仓库根非 Git、合同文件不可读、同目录 check-gates.sh 缺失等）。
环境与测试钩子: RECORD_COMMIT_TEST_MARKER（私有索引快照后写标记文件）、
        RECORD_COMMIT_TEST_HOLD_MS（标记后延迟毫秒，未设或 0＝零开销）、
        RECORD_LOCK_TEST_HOLD_MS／RECORD_LOCK_BREAK_STALE／TICKET_OPS_LOCK_TIMEOUT／
        TICKET_OPS_LOCK_STALE（记录层写锁，语义见 common-helpers.sh）。
USAGE
}

# 用途: 校验一个仓库根相对路径是否属本脚本写入面（仓库根内普通相对文件），三道检查
lc_in_repo() {
  _lir_root=$1
  _lir_path=$2
  _lir_what=$3
  case ${_lir_path} in
    ..|../*|*/..|*/../*|./*|*.|*/./*)
      printf 'lane-commit: FAIL: %s 不得含 .. 或 ./ 路径段: %s\n' "${_lir_what}" "${_lir_path}" >&2
      return 1
      ;;
    /*)
      printf 'lane-commit: FAIL: %s 须为仓库根相对路径，不得为绝对路径: %s\n' "${_lir_what}" "${_lir_path}" >&2
      return 1
      ;;
  esac
  _lir_probe=$(CDPATH='' cd -- "${_lir_root}" 2>/dev/null && pwd -P) || {
    printf 'lane-commit: FAIL: 仓库根不可解析为物理路径: %s\n' "${_lir_root}" >&2
    return 1
  }
  _lir_real=$(realpath "${_lir_root}/${_lir_path}" 2>/dev/null) || {
    printf 'lane-commit: FAIL: %s realpath 解析失败（目标不存在或中途断链）: %s\n' "${_lir_what}" "${_lir_path}" >&2
    return 1
  }
  case ${_lir_real} in
    "${_lir_probe}"/*) : ;;
    *)
      printf 'lane-commit: FAIL: %s 越出仓库根（realpath containment 失败）: %s → %s\n' "${_lir_what}" "${_lir_path}" "${_lir_real}" >&2
      return 1
      ;;
  esac
  [ ! -h "${_lir_root}/${_lir_path}" ] || {
    printf 'lane-commit: FAIL: %s 不得为 symlink: %s\n' "${_lir_what}" "${_lir_path}" >&2
    return 1
  }
  [ -f "${_lir_root}/${_lir_path}" ] || {
    printf 'lane-commit: FAIL: %s 须为仓库根内普通文件: %s\n' "${_lir_what}" "${_lir_path}" >&2
    return 1
  }
  return 0
}

tmp_gate=''
tmp_flip=''
lock_owned=0


# 用途: EXIT/HUP/INT/TERM 陷阱体，清理本脚本创建的临时文件并释放本进程自取的记录层
# 写锁（独立记录提交失败路径不遗留锁；继承锁归父进程，不在此释放）。
cleanup() {
  if [ -n "${tmp_gate}" ]; then rm -f "${tmp_gate}"; fi
  if [ -n "${tmp_flip}" ]; then rm -f "${tmp_flip}"; tmp_flip=''; fi
  if [ "${lock_owned}" -eq 1 ]; then record_lock_release; lock_owned=0; fi
}
trap cleanup EXIT HUP INT TERM

record_mode=0
rc_message=''
if [ "${1:-}" = '--record-commit' ]; then
  record_mode=1
  shift
  if [ $# -lt 3 ]; then
    usage >&2
    exit 2
  fi
  repo_root=$1
  rc_message=$2
  shift 2
fi

if [ "${record_mode}" -eq 0 ]; then
  case $# in
    2)
      repo_root=$1
      contract=$2
      ;;
    1)
      case $1 in
        -h|--help) usage; exit 0 ;;
      esac
      # 仓库根推导统一经 resolve_repo_root（--git 口径＝当前目录所在仓库顶层）
      repo_root=$(resolve_repo_root --git) || die2 '当前目录不在 Git 仓库内，且未提供 repo-root'
      contract=$1
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
fi

[ -d "${repo_root}" ] || die2 "仓库根不存在: ${repo_root}"
if [ "${record_mode}" -eq 0 ]; then
  [ -r "${contract}" ] || die2 "合同文件不可读: ${contract}"
fi
git -C "${repo_root}" rev-parse --git-dir >/dev/null 2>&1 || die2 "仓库根不是 Git 仓库: ${repo_root}"
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)

IFS=${NL}

# 记录提交入口：提交实现独立为同目录 record-commit.sh，本入口只做参数透传
# 委托（--name lane-commit 保持迁出前的输出行与失败报文）；缺失即环境错误停止。
if [ "${record_mode}" -eq 1 ]; then
  record_commit_cmd="${script_dir}/record-commit.sh"
  [ -r "${record_commit_cmd}" ] || \
    die2 "记录提交实现 record-commit.sh 缺失（同目录定位）: ${record_commit_cmd}"
  exec sh "${record_commit_cmd}" --name lane-commit "${repo_root}" "${rc_message}" "$@"
fi

[ -r "${script_dir}/check-gates.sh" ] || die2 '同目录 check-gates.sh 缺失，无法执行门禁核对'

# ---- 解析合同 ----

lane_seen=0
lane=''
ticket_seen=0
ticket=''
ticket_is_json=0
message_seen=0
message=''
vq_seen=0
verdict_quote=''
va_seen=0
verdict_at=''
actual_seen=0
actual=''
whitelist=''
verifies=''
record_only_seen=0
record_only=''
flips=''
n_index_flip=0

while IFS= read -r line || [ -n "${line}" ]; do
  case ${line} in
    ''|'#'*) continue ;;
    *:*)
      key=${line%%:*}
      val=${line#*:}
      val=$(trim "${val}")
      case ${key} in
        lane)
          [ "${lane_seen}" -eq 0 ] || die1 'lane 行重复'
          lane_seen=1
          lane=${val}
          ;;
        ticket)
          [ "${ticket_seen}" -eq 0 ] || die1 'ticket 行重复'
          ticket_seen=1
          ticket=${val}
          ;;
        message)
          [ "${message_seen}" -eq 0 ] || die1 'message 行重复'
          message_seen=1
          message=${val}
          ;;
        verdict_quote)
          [ "${vq_seen}" -eq 0 ] || die1 'verdict_quote 行重复'
          vq_seen=1
          verdict_quote=${val}
          ;;
        verdict_at)
          [ "${va_seen}" -eq 0 ] || die1 'verdict_at 行重复'
          va_seen=1
          verdict_at=${val}
          ;;
        actual)
          [ "${actual_seen}" -eq 0 ] || die1 'actual 行重复'
          actual_seen=1
          case ${val} in
            *"${TAB}"*) die1 "actual 行不得含制表符（JSON 行安全）: ${val}" ;;
          esac
          actual=${val}
          ;;
        whitelist)
          rest=${val}
          while [ -n "${rest}" ]; do
            entry=${rest%%,*}
            case ${rest} in
              *,*) rest=${rest#*,} ;;
              *) rest='' ;;
            esac
            entry=$(trim "${entry}")
            [ -n "${entry}" ] || die1 'whitelist 含空条目'
            whitelist="${whitelist}${entry}${NL}"
          done
          ;;
        verify)
          [ -n "${val}" ] || die1 'verify 行缺少命令'
          verifies="${verifies}${val}${NL}"
          ;;
        record-only)
          [ "${record_only_seen}" -eq 0 ] || die1 'record-only 行重复'
          [ -n "${val}" ] || die1 'record-only 行缺少理由'
          record_only_seen=1
          record_only=${val}
          ;;
        flips)
          [ -n "${val}" ] || die1 'flips 行缺少内容'
          case ${val} in
            *"${TAB}"*) die1 "flips 行各段不得含制表符: ${val}" ;;
          esac
          f_file=${val%%:*}
          f_rest=${val#*:}
          case ${f_rest} in
            *:*) f_field=${f_rest%%:*} ; f_rest2=${f_rest#*:} ;;
            *) die1 "flips 行须为 file:field:value 三段: ${val}" ;;
          esac
          f_file=$(trim "${f_file}")
          f_field=$(trim "${f_field}")
          [ -n "${f_file}" ] || die1 "flips 行文件名为空: ${val}"
          [ -n "${f_field}" ] || die1 "flips 行 field 为空: ${val}"
          if [ "${f_field}" = 'index' ]; then
            # 索引条目翻转: <file>:index:<id>:<status>:<updated_at>（updated_at 取行尾余段，允许冒号）
            f_id=${f_rest2%%:*}
            f_rest3=${f_rest2#*:}
            case ${f_rest3} in
              "${f_rest2}") die1 "索引条目翻转须为 file:index:<id>:<status>:<updated_at> 五段: ${val}" ;;
            esac
            case ${f_rest3} in
              *:*) : ;;
              *) die1 "索引条目翻转缺 updated_at 段: ${val}" ;;
            esac
            f_status=${f_rest3%%:*}
            f_updated=${f_rest3#*:}
            case ${f_id} in
              *"${TAB}"*) die1 "flips 行各段不得含制表符: ${val}" ;;
            esac
            [ "${f_file}" = "${FACTS_TICKETS_INDEX}" ] || \
              die1 "索引条目翻转目标须为 ${FACTS_TICKETS_INDEX}: ${f_file}"
            [ -n "${f_id}" ] || die1 "索引条目翻转 id 为空: ${val}"
            [ -n "${f_status}" ] || die1 "索引条目翻转 status 为空: ${val}"
            [ -n "${f_updated}" ] || die1 "索引条目翻转 updated_at 为空: ${val}"
            flips="${flips}${f_file}${TAB}index${TAB}${f_id}${TAB}${f_status}${TAB}${f_updated}${NL}"
            n_index_flip=$((n_index_flip + 1))
          else
            f_val=${f_rest2}
            f_val=$(trim "${f_val}")
            [ -n "${f_val}" ] || die1 "flips 行 value 为空: ${val}"
            case ${f_val} in
              *"${TAB}"*) die1 "flips 行各段不得含制表符: ${val}" ;;
            esac
            flips="${flips}${f_file}${TAB}${f_field}${TAB}${f_val}${NL}"
          fi
          ;;
        *)
          die1 "无法识别的合同行: ${line}"
          ;;
      esac
      ;;
    *)
      die1 "无法识别的合同行: ${line}"
      ;;
  esac
done < "${contract}"

# ---- 合同语义校验（fail-closed，先于任何写入） ----

[ "${lane_seen}" -eq 1 ] || die1 '合同缺少 lane 行'
[ "${message_seen}" -eq 1 ] && [ -n "${message}" ] || die1 '合同缺少 message 行'
[ -n "${whitelist}" ] || die1 '合同缺少 whitelist 行或白名单为空'

# 普通快道必须有真实验证；纯记录例外必须显式声明理由并使用唯一 N/A 哨兵。
n_verify_lines=0
n_real_verify=0
n_na_verify=0
for vcmd in ${verifies}; do
  n_verify_lines=$((n_verify_lines + 1))
  if [ "${vcmd}" = 'N/A' ]; then
    n_na_verify=$((n_na_verify + 1))
  else
    n_real_verify=$((n_real_verify + 1))
  fi
done
if [ "${record_only_seen}" -eq 1 ]; then
  [ "${n_real_verify}" -eq 0 ] || die1 'record-only 不能同时携带真实 verify 命令'
  [ "${n_na_verify}" -eq 1 ] && [ "${n_verify_lines}" -eq 1 ] || die1 'record-only 必须携带唯一 verify: N/A'
else
  [ "${n_real_verify}" -gt 0 ] || die1 '普通快道至少需要一条 verify；纯记录请显式声明 record-only: <理由> 与 verify: N/A'
  [ "${n_na_verify}" -eq 0 ] || die1 'verify: N/A 仅允许与 record-only 一起使用'
fi

case ${lane} in
  user-review)
    { [ "${ticket_seen}" -eq 1 ] && [ -n "${ticket}" ]; } || die1 'user-review 道缺少 ticket 行'
    { [ "${vq_seen}" -eq 1 ] && [ -n "${verdict_quote}" ]; } || die1 'user-review 道缺少 verdict_quote 行'
    { [ "${va_seen}" -eq 1 ] && [ -n "${verdict_at}" ]; } || die1 'user-review 道缺少 verdict_at 行'
    [ "${actual_seen}" -eq 0 ] || die1 'user-review 道不得携带 actual 行（user-review 道实际用时落票本体 actual_time 字段，ticket-ops flip 收口硬拦——票 100）'
    [ -f "${repo_root}/${ticket}" ] || die1 "user-review 道票文件不存在: ${ticket}"
    lc_in_repo "${repo_root}" "${ticket}" 'ticket 票文件' || die1 'ticket 票文件路径边界校验未通过（票 144：须为仓库根内普通相对文件，写入前拒绝）'
    ;;
  micro)
    [ "${ticket_seen}" -eq 0 ] || die1 'micro 道免票，不得携带 ticket 行'
    [ "${vq_seen}" -eq 0 ] || die1 'micro 道不得携带 verdict_quote 行'
    [ "${va_seen}" -eq 0 ] || die1 'micro 道不得携带 verdict_at 行'
    # actual 行：微道记净工时的合同行，落微账本 actual 键；既有六键行
    # （不带 actual 行）向后兼容，缺省空串（开放性口径：可后补不强制）。
    [ -n "$(printf '%s' "${actual}" | tr -d '[:space:]')" ] || actual=''
    ;;
  *)
    die1 "lane 取值须为 user-review 或 micro: ${lane}"
    ;;
esac

# 票体形态分类：user-review 道票文件为 .json 时剥 .json 后缀得纯 id——flips id
# 校验与 checkpoint 独立承载分派的共同依据；其余票体沿用 .md 剥离口径（.md 之外不加新
if [ "${lane}" = 'user-review' ]; then
  t_stem=${ticket##*/}
  case ${t_stem} in
    *.json)
      t_stem=${t_stem%.json}
      ticket_is_json=1
      ;;
    *)
      t_stem=${t_stem%.md}
      ticket_is_json=0
      ;;
  esac
fi

if [ "${n_index_flip}" -gt 0 ]; then
  [ "${lane}" = 'user-review' ] || die1 '索引条目翻转仅限 user-review 道（micro 道免票，无票状态可翻）'
  [ "${n_index_flip}" -eq 1 ] || die1 '索引条目翻转至多一条（单写口径，票 37）'
fi

# whitelist 条目与 flips 目标逐一过 lc_in_repo：仓库根内普通相对文件（拒 ..、绝对路径、

while IFS= read -r wpath; do
  [ -n "${wpath}" ] || continue
  lc_in_repo "${repo_root}" "${wpath}" 'whitelist 条目' || \
    die1 "whitelist 条目路径边界校验未通过: ${wpath}（票 144：须为仓库根内普通相对文件）"
done <<EOF_WL
${whitelist}
EOF_WL

for flip in ${flips}; do
  f_file=$(lc_flip_field "${flip}" 1)
  f_field=$(lc_flip_field "${flip}" 2)
  if [ "${f_file}" = "${FACTS_TICKETS_INDEX}" ] && [ "${f_field}" != 'index' ]; then
    die1 "通用 flips 不得直写索引文件: ${f_file}（index.json 唯一写入方＝ticket-ops.sh；索引翻转须用专用 index 段）"
  fi
  lc_in_repo "${repo_root}" "${f_file}" 'flips 目标' || \
    die1 "flips 目标路径边界校验未通过: ${f_file}（票 144：须为仓库根内普通相对文件）"
  if [ "${f_field}" != 'index' ] && [ -f "${repo_root}/${FACTS_TICKETS_INDEX}" ]; then
    _gf_target_real=$(realpath "${repo_root}/${f_file}" 2>/dev/null) || \
      die1 "通用 flips 目标 realpath 解析失败: ${f_file}"
    _gf_index_real=$(realpath "${repo_root}/${FACTS_TICKETS_INDEX}" 2>/dev/null) || \
      die1 "索引文件 realpath 解析失败: ${FACTS_TICKETS_INDEX}"
    if [ "${_gf_target_real}" = "${_gf_index_real}" ]; then
      die1 "通用 flips 不得直写索引文件: ${f_file}（与 ${FACTS_TICKETS_INDEX} 为同一物理文件；index.json 唯一写入方＝ticket-ops.sh）"
    fi
  fi
done

# 两断言：①白名单条目 ≤3（条目按换行计、路径可含空格；超出属非微任务，改走 user-review 道开票收尾）；

if [ "${lane}" = 'micro' ]; then
  n_wl=$(printf '%s' "${whitelist}" | LC_ALL=C awk 'NF { n++ } END { print n + 0 }')
  [ "${n_wl}" -le 3 ] || die1 "微道白名单条目 ${n_wl} 个（须 ≤3，票 58；按换行条目计数，路径可含空格）——超出属非微任务，改走 user-review 道开票收尾"
  st_out=$(git -C "${repo_root}" status --porcelain)
  while IFS= read -r stline; do
    [ -n "${stline}" ] || continue
    case ${stline} in
      '??'*) die1 "微道改动集含未跟踪新增（??）: ${stline#?? }——微道零新建（票 58），先入库或移出改动集" ;;
      'D'*|?'D'*) die1 "微道改动集含删除（D）: ${stline}——微道零删除（票 58）" ;;
    esac
  done <<EOF_ST
${st_out}
EOF_ST
fi

n_flip=0
record_files=''
for flip in ${flips}; do
  n_flip=$((n_flip + 1))
  f_file=$(lc_flip_field "${flip}" 1)
  f_field=$(lc_flip_field "${flip}" 2)
  [ -f "${repo_root}/${f_file}" ] || {
    if [ "${f_field}" = 'index' ]; then
      die1 "索引文件缺失: ${f_file}（票状态真相源，单写不可执行）——先由对应阶段执行体建立索引（issue-index.schema），或改走非快道收尾"
    fi
    die1 "翻转目标文件不存在: ${f_file}"
  }
  lc_nlset_put "${record_files}" "${f_file}"; record_files=${lc_nlset_result}
done

# ---- 翻转锚点与索引/生成器预检（只扫描不写入；任何不合规在写入前停止） ----

# 用途: 对单个文件做一次翻转运算并输出结果（不落地）——body 模式整行替换 `**Status:**` 行
#       （投影打印件形态），line 模式把字面锚点所在行整行换成新值；命中行数须恰为 1，用作
flip_run() {
  MODE=$3 ANCHOR=$4 VALUE=$5 awk '
    BEGIN {
      MODE = ENVIRON["MODE"]
      anchor = ENVIRON["ANCHOR"]
      value = ENVIRON["VALUE"]
    }
    MODE == "body" && $0 ~ /^\*\*Status:\*\*/ {
      body++
      print "**Status:** `" value "`"
      next
    }
    MODE == "line" && index($0, anchor) > 0 {
      hits++
      print value
      next
    }
    { print }
    END {
      rc = 0
      if (MODE == "body") {
        if (body != 1) { printf "lane-commit: FAIL: %s 正文 Status 行命中 %d 行（须恰 1 行）\n", FILENAME, body > "/dev/stderr"; rc = 1 }
      } else {
        if (hits != 1) { printf "lane-commit: FAIL: %s 翻转锚点命中 %d 行（须恰 1 行）\n", FILENAME, hits > "/dev/stderr"; rc = 1 }
      }
      exit rc
    }
  ' "${repo_root}/$1" > "$2"
}

# 用途: 索引单写前的只读预检——核对 index.json 的「一条目一行」排版未被破坏（每个条目行
#       须同行带 status/updated_at），且目标 id 锚点全文恰命中 1 行；零命中或多命中即不执行单写。
index_precheck() {
  _id=$1
  record_store_index_scan 'lane-commit' flip "${_id}" "${repo_root}/${FACTS_TICKETS_INDEX}"
}

# 用途:索引单写代理定位（写入方收敛：索引翻转改调同目录 ticket-ops.sh
#       flip-index 子命令承载索引单写＋投影再生＋--check 收尾链，本件零直接 index.json
to_cmd=''
if [ "${n_index_flip}" -gt 0 ]; then
  if to_cmd=$(lc_locate ticket-ops.sh); then
    case ${to_cmd} in
      "${script_dir}/"*) printf 'lane-commit: 票务代理定位: 同目录 %s\n' "${to_cmd}" ;;
      *) printf 'lane-commit: 票务代理定位: PATH %s\n' "${to_cmd}" ;;
    esac
  else
    die1 "票务代理 ticket-ops.sh 不可用（同目录与 PATH 均未找到）——收尾预检停止：index.json 唯一写入方＝ticket-ops.sh（票 228 F1/F2 写入方收敛，索引单写→投影再生→--check 收尾链全仓仅其一处），将 ticket-ops.sh 落位到本脚本同目录（${RULES_SCRIPTS_DIR}/）或 PATH 后重跑"
  fi
fi

# 用途: 同目录优先、PATH 回退定位记录写入方（口径同票务代理定位：落位脚本不要求可执行位，

# 预检先于产品提交：任一记录写入方缺失即收尾停止（停止时零提交零写入）。
cw_cmd=''
la_cmd=''
if [ "${lane}" = 'user-review' ]; then
  cw_cmd=$(lc_locate checkpoint-write.sh) || die1 "记录写入代理 checkpoint-write.sh 不可用（同目录与 PATH 均未找到）——收尾预检停止：User Review Checkpoint 唯一写入方＝checkpoint-write.sh（票 229 职责拆分），将其落位到本脚本同目录（${RULES_SCRIPTS_DIR}/）或 PATH 后重跑"
  printf 'lane-commit: 记录写入代理定位: %s\n' "${cw_cmd}"
fi
if [ "${lane}" = 'micro' ]; then
  la_cmd=$(lc_locate ledger-append.sh) || die1 "记录写入代理 ledger-append.sh 不可用（同目录与 PATH 均未找到）——收尾预检停止：微账本 facts/project/micro.jsonl 唯一写入方＝ledger-append.sh（票 229 职责拆分），将其落位到本脚本同目录（${RULES_SCRIPTS_DIR}/）或 PATH 后重跑"
  printf 'lane-commit: 记录写入代理定位: %s\n' "${la_cmd}"
fi

for flip in ${flips}; do
  f_field=$(lc_flip_field "${flip}" 2)
  f_file=$(lc_flip_field "${flip}" 1)
  if [ "${f_field}" = 'index' ]; then
    f_id=$(lc_flip_field "${flip}" 3)
    f_status=$(lc_flip_field "${flip}" 4)
    f_updated=$(lc_flip_field "${flip}" 5)
    printf '%s' "${f_id}" | grep -Eq '^[0-9]{2,}-[a-z0-9-]+$' || \
      die1 "索引条目 id 不合 issue-index schema 口径（^[0-9]{2,}-[a-z0-9-]+\$）: ${f_id}"
    # 状态机九值含 planned 计划态（索引枚举同源 issue-index.schema.json）；快道
    # 翻转与投影识别口径与 ticket-ops flip-index 逐字一致。
    is_status "${f_status}" || \
      die1 "索引条目 status 不合状态机取值（裸值，不带冒号后缀）: ${f_status}"
    printf '%s' "${f_updated}" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2})?$' || \
      die1 "索引条目 updated_at 不合 ISO 8601 口径（YYYY-MM-DDTHH:MM[:SS]）: ${f_updated}"
    [ "${f_id}" = "${t_stem}" ] || \
      die1 "索引条目 id 与 ticket 票文件不符: ${f_id} ≠ ${t_stem}（正文 Status 回写目标由 ticket 行决定）"
    index_precheck "${f_id}" || die1 "索引预检未通过: ${FACTS_TICKETS_INDEX}（${f_id}）——单写已取消，未产生任何写入或提交"
    if [ "${ticket_is_json}" -eq 0 ]; then
      flip_run "${ticket}" /dev/null body '' "${f_status}" || \
        die1 "正文 Status 回写预检未通过: ${ticket}"
    fi
  elif [ "${f_field}" = 'status' ]; then
    die1 "flips 行 field=status 已退役：票状态经索引条目翻转承载（flips: ${FACTS_TICKETS_INDEX}:index:<id>:<status>:<updated_at>，票 37）"
  else
    f_val=$(lc_flip_field "${flip}" 3)
    flip_run "${f_file}" /dev/null line "${f_field}" "${f_val}" || \
      die1 "翻转锚点预校验未通过: ${f_file}（${f_field}）"
  fi
done

# ---- 门禁核对（调用同目录 check-gates.sh，只读） ----

t_dir=${TMPDIR:-/tmp}
tmp_gate=$(mktemp "${t_dir%/}/lane-gates.XXXXXX")
{
  printf 'whitelist: %s\n' "$(printf '%s' "${whitelist}" | paste -sd, -)"
  if [ "${record_only_seen}" -eq 1 ]; then
    printf 'record-only: %s\n' "${record_only}"
  fi
  for vcmd in ${verifies}; do
    printf 'verify: %s\n' "${vcmd}"
  done
} > "${tmp_gate}"

grc=0
sh "${script_dir}/check-gates.sh" "${repo_root}" "${tmp_gate}" || grc=$?
if [ "${grc}" -eq 1 ]; then
  die1 '门禁核对未通过（见上方 check-gates 输出），未产生任何写入或提交'
fi
if [ "${grc}" -ne 0 ]; then
  die2 "check-gates.sh 用法或环境错误（exit ${grc}）"
fi

# ---- 产品提交（白名单内暂存，防御性核对后提交） ----

whitelist_commit "${repo_root}" "${whitelist}" "${message}" \
  '白名单内无实际改动，无提交可创建' '防御性核对失败：暂存内容越出白名单'
cid1=$(git -C "${repo_root}" rev-parse HEAD)
subject1=$(git -C "${repo_root}" log -1 --format=%s "${cid1}")
diffsum1=$(git -C "${repo_root}" diff-tree --root --no-commit-id --name-status -r "${cid1}" | tr '\t' ' ' | paste -sd, -)

# ---- 记录写入（索引单写 → 正文 Status 回写 → 行翻转 → Checkpoint / 微账本 → 投影再生） ----

date_today=$(date +%F)

for flip in ${flips}; do
  f_field=$(lc_flip_field "${flip}" 2)
  f_file=$(lc_flip_field "${flip}" 1)
  if [ "${f_field}" = 'index' ]; then
    f_id=$(lc_flip_field "${flip}" 3)
    f_status=$(lc_flip_field "${flip}" 4)
    f_updated=$(lc_flip_field "${flip}" 5)
    # 索引单写经 ticket-ops flip-index 代理：索引锚点整行替换
    # ＋投影再生＋--check 收尾链由代理一处承载；目标状态 done 时代理另在取锁与写入前
    sh "${to_cmd}" "${repo_root}" flip-index --id "${f_id}" --status "${f_status}" --updated-at "${f_updated}" || \
      die1 "索引翻转代理未过（ticket-ops flip-index fail-closed，详见上方输出）——收尾停止：产品提交 ${cid1} 已创建、记录提交未创建；核对索引排版与代理报因后重跑（幂等，已翻条目再跑无副作用）"
    printf "lane-commit: 索引翻转已代理: ${FACTS_TICKETS_INDEX}（%s → %s，updated_at %s；索引单写＋投影再生 --check 经 ticket-ops flip-index 承载；至 done 时另含目录 README --check/--freshness）\n" "${f_id}" "${f_status}" "${f_updated}"
    if [ "${ticket_is_json}" -eq 1 ]; then
      # .json 票体无 **Status:** 行（状态唯一真相源＝索引），跳过正文回写
      printf 'lane-commit: 跳过正文 Status 回写: %s（.json 票体无 **Status:** 行，状态唯一真相源＝索引）\n' "${ticket}"
    else
      tmp_flip=$(mktemp "${t_dir%/}/lane-flip.XXXXXX")
      flip_run "${ticket}" "${tmp_flip}" body '' "${f_status}" || {
        rm -f "${tmp_flip}"
        tmp_flip=''
        die1 "正文 Status 回写未通过锚点校验: ${ticket}——收尾停止：产品提交 ${cid1} 已创建、索引已单写、记录提交未创建"
      }
      mv "${tmp_flip}" "${repo_root}/${ticket}"
      tmp_flip=''
      # shellcheck disable=SC2016  # sed/awk 程序刻意字面 $（引号形态由程序语义决定；wiki 长尾误报）
      printf 'lane-commit: 正文 Status 回写（投影打印件）: %s → **Status:** `%s`\n' "${ticket}" "${f_status}"
    fi
    proj_file=${FACTS_TICKETS_PROGRESS}
    lc_nlset_put "${record_files}" "${proj_file}"; record_files=${lc_nlset_result}
    # 票表生成块随索引翻转由生成器重算，作为记录面一并收编（不改写其内容文本）
    readme_file=${FACTS_TICKETS_README}
    lc_nlset_put "${record_files}" "${readme_file}"; record_files=${lc_nlset_result}
  else
    f_val=$(lc_flip_field "${flip}" 3)
    tmp_flip=$(mktemp "${t_dir%/}/lane-flip.XXXXXX")
    flip_run "${f_file}" "${tmp_flip}" line "${f_field}" "${f_val}" || {
      rm -f "${tmp_flip}"
      tmp_flip=''
      die1 "翻转写入未通过锚点校验: ${f_file}（${f_field}）"
    }
    mv "${tmp_flip}" "${repo_root}/${f_file}"
    tmp_flip=''
    printf 'lane-commit: 翻转: %s:%s:%s\n' "${f_file}" "${f_field}" "${f_val}"
  fi
done

# Review Checkpoint 经 checkpoint-write.sh 写入（.md 票追加票尾；.json 票体零追加，落独立

if [ "${lane}" = 'user-review' ]; then
  ck_out=$(sh "${cw_cmd}" "${repo_root}" review-checkpoint \
    --ticket "${ticket}" \
    --verdict-quote "${verdict_quote}" \
    --verdict-at "${verdict_at}" \
    --commit "${cid1}" \
    --commit-subject "${subject1}" \
    --diff-summary "${diffsum1}" \
    --date "${date_today}") || die1 "User Review Checkpoint 写入代理未过（checkpoint-write.sh fail-closed，详见上方输出）——收尾停止：产品提交 ${cid1} 已创建、记录提交未创建"
  printf '%s\n' "${ck_out}"
  ck_target=$(printf '%s\n' "${ck_out}" | sed -n 's/^checkpoint-write: 目标文件: //p' | tail -n 1)
  [ -n "${ck_target}" ] || die1 'User Review Checkpoint 写入代理未返回目标文件行（checkpoint-write 输出契约破坏）——收尾停止：产品提交已创建、记录提交未创建'
  tneedle="${NL}${ck_target}${NL}"
  case "${NL}${record_files}" in
    *"${tneedle}"*) : ;;
    *) record_files="${record_files}${ck_target}${NL}" ;;
  esac
fi

if [ "${lane}" = 'micro' ]; then
  wl_joined=$(printf '%s' "${whitelist}" | paste -sd, -)
  n_verify=$(printf '%s' "${verifies}" | grep -c . || true)
  sh "${la_cmd}" "${repo_root}" --micro \
    --date "${date_today}" \
    --whitelist "${wl_joined}" \
    --verify "${n_verify}" \
    --commit "${cid1}" \
    --actual "${actual}" || die1 "微账本落行代理未过（ledger-append.sh --micro fail-closed，详见上方输出）——收尾停止：产品提交 ${cid1} 已创建、记录提交未创建"
  record_files="${record_files}${FACTS_PROJECT_MICRO}${NL}"
fi

# 投影再生与 --check 已随索引翻转在 ticket-ops flip-index 代理内完成（
# 写索引→generate-progress 再生→--check 收尾链全仓仅 ticket-ops 一处承载，本件零直接

# 记录路径经独立入口 record-commit.sh（--name lane-commit）提交：同锁串行（与

record_commit_cmd="${script_dir}/record-commit.sh"
[ -r "${record_commit_cmd}" ] || die2 "记录提交实现 record-commit.sh 缺失（同目录定位）: ${record_commit_cmd}"
set -f
# shellcheck disable=SC2086  # 路径清单按换行分隔、刻意不加引号切分（记录路径不含空白与通配符；set -f 已关通配）
sh "${record_commit_cmd}" --name lane-commit "${repo_root}" "chore(lane): 记录翻转 — ${message}" ${record_files} || \
  die1 "记录提交未创建（record-commit.sh fail-closed，详见上方输出）——收尾停止：产品提交 ${cid1} 已创建、记录提交未创建"
set +f
cid2=$(git -C "${repo_root}" rev-parse HEAD)

# ---- 回报 ----

c1_files=$(git -C "${repo_root}" diff-tree --root --no-commit-id --name-only -r "${cid1}" | paste -sd, -)
c2_files=$(git -C "${repo_root}" diff-tree --root --no-commit-id --name-only -r "${cid2}" | paste -sd, -)
printf 'lane-commit: 产品提交 %s\n' "${cid1}"
printf 'lane-commit: 产品文件: %s\n' "${c1_files}"
printf 'lane-commit: 记录提交 %s\n' "${cid2}"
printf 'lane-commit: 记录文件: %s\n' "${c2_files}"
printf 'lane-commit: PASS（两段式完成：门禁 PASS、索引单写 %d 处、翻转 %d 项、投影与目录 README 收口已核对、记录已落盘）\n' "${n_index_flip}" "${n_flip}"

#!/bin/sh
# Input: 调用方脚本环境与记录键、写动词参数（record_write/record_append/record_set_json 的 --doc-set 规格）；JSON 序列化经唯一引擎。
# Output: 记录层六类路径表 record_path 与三个写动词（原子替换、追加＋前缀断言、字段级改写）＋锁与 realpath containment；不打印业务进度行。
# Pos: agent-up 记录层写面 module——路径字面量只在本表出现；ticket-ops/ledger-append/checkpoint-write/ticket-run 只经本库写入。

# ---- 记录路径表（六类；记录路径字面量的唯一承载点）----
RECORD_STORE_TICKETS_DIR='facts/requirements/tickets'
RECORD_STORE_INDEX='facts/requirements/tickets/index.json'
RECORD_STORE_TICKETS_README='facts/requirements/tickets/README.md'
RECORD_STORE_CHANGES='facts/project/changes.jsonl'
RECORD_STORE_MICRO='facts/project/micro.jsonl'
RECORD_STORE_TICKET_SUFFIX='.json'
RECORD_STORE_CHECKPOINT_SUFFIX='-review-checkpoint.md'

_rs_nl='
'

# 公共依赖兜底：调用方通常已 source common-helpers.sh；未加载时按脚本落位同目录加载，
# 缺失即 fail-closed（无锁语义不写入）。
if ! command -v record_lock_assert >/dev/null 2>&1; then
  _rs_helper_dir=$(dirname -- "$0")
  if [ -f "${_rs_helper_dir}/common-helpers.sh" ]; then
    # shellcheck source=agent-up/scripts/common-helpers.sh  # 动态同目录加载
    # shellcheck disable=SC1091  # 共享库由运行时同目录定位，单文件分析无法跟随动态路径
    . "${_rs_helper_dir}/common-helpers.sh"
  else
    printf 'record-store: FAIL: 共享库缺失（common-helpers.sh）: %s——拒绝在无锁语义下写入\n' \
      "${_rs_helper_dir}/common-helpers.sh" >&2
    exit 2
  fi
fi

# record_store_valid_id <id>：票 id 形态，口径＝ticket-record.schema.json 读侧 id pattern
# ^(REQ-[0-9]{8}-[0-9]{3}|[0-9]{2,}-[a-z0-9-]+) 形态——存量 request 票 REQ-YYYYMMDD-NNN 与任务票
record_store_valid_id() {
  case ${1:-} in
    '') return 1 ;;
  esac
  printf '%s' "$1" | LC_ALL=C grep -Eq '^(REQ-[0-9]{8}-[0-9]{3}|[0-9]{2,}-[a-z0-9-]+)$'
}

# record_path <记录键>：打印仓库根相对记录路径；未登记键 fail-closed（exit 2）
record_path() {
  case ${1:-} in
    index) printf '%s\n' "$RECORD_STORE_INDEX" ;;
    changes) printf '%s\n' "$RECORD_STORE_CHANGES" ;;
    micro) printf '%s\n' "$RECORD_STORE_MICRO" ;;
    tickets-readme) printf '%s\n' "$RECORD_STORE_TICKETS_README" ;;
    ticket:*)
      _rp_id=${1#ticket:}
      record_store_valid_id "$_rp_id" || \
        die2 "record_path: 票 id 形态不合（schema 读侧允许集＝REQ-YYYYMMDD-NNN 或 NN-slug）: ${_rp_id}"
      printf '%s/%s%s\n' "$RECORD_STORE_TICKETS_DIR" "$_rp_id" "$RECORD_STORE_TICKET_SUFFIX"
      ;;
    checkpoint:*)
      _rp_id=${1#checkpoint:}
      record_store_valid_id "$_rp_id" || \
        die2 "record_path: 票 id 形态不合（schema 读侧允许集＝REQ-YYYYMMDD-NNN 或 NN-slug）: ${_rp_id}"
      printf '%s/%s%s\n' "$RECORD_STORE_TICKETS_DIR" "$_rp_id" "$RECORD_STORE_CHECKPOINT_SUFFIX"
      ;;
    '')
      die2 'record_path: 记录键缺失'
      ;;
    *)
      die2 "record_path: 未登记的记录键: ${1}（路径表＝index|changes|micro|tickets-readme|ticket:<id>|checkpoint:<id>；记录路径只经本表解析）"
      ;;
  esac
}

# ---- 索引只读扫描（ticket-ops index_entry_state／index_check 与 lane-commit
#      index_precheck 三处同构 awk 合一；判定语义一字未改——一行一条、锚点命中计数、

# record_store_index_scan <消息前缀> <模式> <id> <索引文件>
# 模式:
record_store_index_scan() {
  [ $# -eq 4 ] || \
    die2 'record_store_index_scan 用法: record_store_index_scan <消息前缀> <模式> <id> <索引文件>'
  _rsi_prefix=$1
  _rsi_mode=$2
  case ${_rsi_mode} in
    state|open|flip) ;;
    *) die2 "record_store_index_scan 模式不合（state|open|flip）: ${_rsi_mode}" ;;
  esac
  RSI_PREFIX=${_rsi_prefix} RSI_MODE=${_rsi_mode} RSI_ID=$3 awk '
    BEGIN {
      prefix = ENVIRON["RSI_PREFIX"]
      mode = ENVIRON["RSI_MODE"]
      id = ENVIRON["RSI_ID"]
      anchor = "\"id\": \"" id "\""
    }
    index($0, "\"id\": \"") > 0 {
      n++
      if ($0 !~ /"status": "/ || $0 !~ /"updated_at": "/) {
        bad = 1
        if (mode != "state") {
          printf "%s: FAIL: 索引第 %d 行条目行缺同行的 status/updated_at 字段——一条目一行排版被破坏（票 33 终裁 T2）\n", prefix, FNR > "/dev/stderr"
        }
      }
      if (index($0, anchor) > 0) {
        hits++
        p = index($0, "\"status\": \"")
        if (p > 0) {
          s = substr($0, p + 11)
          st = substr(s, 1, index(s, "\"") - 1)
        }
      }
    }
    END {
      if (mode == "state") {
        if (bad) { printf "%s: FAIL: 索引条目行缺同行 status/updated_at 字段——一条目一行排版被破坏（票 33 终裁 T2）\n", prefix > "/dev/stderr"; exit 2 }
        if (hits == 0) { print "absent"; exit 0 }
        if (hits > 1) { printf "%s: FAIL: 索引条目 id 命中 %d 行（须恰 1 行）: %s\n", prefix, hits, id > "/dev/stderr"; exit 2 }
        print "present " st
        exit 0
      }
      rc = 0
      # open 语义＝断言 id 尚未存在：空索引正是合法首票场景，零条目不是错误；
      # state/flip 仍要求至少一条锚点行（索引结构损坏即拒）。
      if (n == 0 && mode != "open") { printf "%s: FAIL: 索引中未找到条目行（\"id\": 锚点零命中）\n", prefix > "/dev/stderr"; rc = 1 }
      if (mode == "open") {
        if (hits != 0) { printf "%s: FAIL: 索引条目 id 已存在（open 非幂等，命中 %d 行）: %s\n", prefix, hits, id > "/dev/stderr"; rc = 1 }
      } else {
        if (hits != 1) { printf "%s: FAIL: 索引条目锚点命中 %d 行（须恰 1 行）: %s\n", prefix, hits, id > "/dev/stderr"; rc = 1 }
      }
      if (bad) rc = 1
      exit rc
    }
  ' "$4"
}

# record_store_resolve <记录键或仓库根相对记录路径>：打印仓库根相对路径。
# 记录键走 record_path；含 / 的字面路径视为调用方显式传入的记录路径（如 .md 票文件），
record_store_resolve() {
  _rsr_key=${1:-}
  case ${_rsr_key} in
    ''|/*) die1 "记录键或记录路径非法（空或绝对路径）: ${_rsr_key}" ;;
    */*) printf '%s\n' "$_rsr_key" ;;
    *) record_path "$_rsr_key" ;;
  esac
}

# record_store_contain <repo-root> <仓库根相对路径> <create-parent 0|1>：打印目标绝对路径。
# 校验顺序：空/绝对路径 → .. 与 ./ 段 → 父目录 realpath containment（create-parent=1 时
record_store_contain() {
  _rsc_root=$1
  _rsc_rel=$2
  _rsc_create=${3:-0}
  case ${_rsc_rel} in
    ''|/*) die1 "记录路径须为仓库根相对路径（不得为空或绝对路径）: ${_rsc_rel}" ;;
  esac
  case "/${_rsc_rel}/" in
    */../*|*/./*) die1 "记录路径不得含 .. 或 ./ 路径段: ${_rsc_rel}" ;;
  esac
  [ -d "${_rsc_root}" ] || die1 "仓库根不存在: ${_rsc_root}"
  _rsc_root_real=$(realpath "${_rsc_root}" 2>/dev/null) || \
    die1 "仓库根 realpath 解析失败: ${_rsc_root}"
  _rsc_parent=$(dirname -- "${_rsc_rel}")
  if [ "${_rsc_create}" = '1' ] && [ ! -d "${_rsc_root}/${_rsc_parent}" ]; then
    _rsc_probe=${_rsc_parent}
    while [ "${_rsc_probe}" != '.' ] && [ "${_rsc_probe}" != '/' ] && \
      [ ! -d "${_rsc_root}/${_rsc_probe}" ]; do
      _rsc_probe=$(dirname -- "${_rsc_probe}")
    done
    _rsc_probe_real=$(realpath "${_rsc_root}/${_rsc_probe}" 2>/dev/null) || \
      die1 "记录路径父目录 realpath 解析失败: ${_rsc_rel}"
    case ${_rsc_probe_real} in
      "${_rsc_root_real}"|"${_rsc_root_real}"/*) : ;;
      *) die1 "记录路径越出仓库根（父目录 realpath containment 失败）: ${_rsc_rel} → ${_rsc_probe_real}" ;;
    esac
    mkdir -p "${_rsc_root}/${_rsc_parent}" || \
      die1 "记录路径父目录创建失败: ${_rsc_rel}"
  fi
  [ -d "${_rsc_root}/${_rsc_parent}" ] || \
    die1 "记录路径父目录不存在（record_write 不代建父目录）: ${_rsc_rel}"
  _rsc_parent_real=$(realpath "${_rsc_root}/${_rsc_parent}" 2>/dev/null) || \
    die1 "记录路径父目录 realpath 解析失败: ${_rsc_rel}"
  case ${_rsc_parent_real} in
    "${_rsc_root_real}"|"${_rsc_root_real}"/*) : ;;
    *) die1 "记录路径越出仓库根（父目录 realpath containment 失败）: ${_rsc_rel} → ${_rsc_parent_real}" ;;
  esac
  [ ! -h "${_rsc_root}/${_rsc_rel}" ] || \
    die1 "记录路径不得为 symlink（symlink 外指 fail-closed）: ${_rsc_rel}"
  printf '%s\n' "${_rsc_root}/${_rsc_rel}"
}

# record_store_lock_begin <repo-root>：调用方已持锁则接管同一把锁（继承或自取皆可），
# 否则经 record_lock_ensure 自取并在 record_store_lock_end 按所有权释放；写点前另经
record_store_lock_begin() {
  RECORD_STORE_LOCK_ACQUIRED=0
  if [ "${RECORD_LOCK_HELD:-0}" = '1' ]; then
    record_lock_assert
    return 0
  fi
  record_lock_ensure "$1"
  record_lock_assert
  if [ "${RECORD_LOCK_OWNED:-0}" = '1' ]; then
    RECORD_STORE_LOCK_ACQUIRED=1
  fi
  return 0
}

record_store_lock_end() {
  if [ "${RECORD_STORE_LOCK_ACQUIRED:-0}" = '1' ]; then
    record_lock_release_owned
  fi
  RECORD_STORE_LOCK_ACQUIRED=0
  return 0
}

# record_store_test_hold：测试钩子——追加前缀窗口放大（未设或 0＝零开销）
record_store_test_hold() {
  case ${RECORD_STORE_TEST_APPEND_HOLD_MS:-} in
    ''|*[!0-9]*|0) return 0 ;;
  esac
  sleep "$((RECORD_STORE_TEST_APPEND_HOLD_MS / 1000)).$(printf '%03d' "$((RECORD_STORE_TEST_APPEND_HOLD_MS % 1000))")"
}

# record_store_mode <文件>：取原文件权限八进制（stat 两形态探测；取不到回退 644）
record_store_mode() {
  _rsm_mode=''
  if [ -e "$1" ]; then
    _rsm_mode=$(stat -f '%Lp' "$1" 2>/dev/null) || _rsm_mode=''
    if [ -z "${_rsm_mode}" ]; then
      _rsm_mode=$(stat -c '%a' "$1" 2>/dev/null) || _rsm_mode=''
    fi
  fi
  printf '%s' "${_rsm_mode:-644}"
}

# record_store_engine：同目录唯一 JSON 引擎定位（安装闭包，缺失 fail-closed）
record_store_engine() {
  _rse_engine=${RECORD_STORE_ENGINE:-"$(dirname -- "$0")/json-validator.py"}
  [ -f "${_rse_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_rse_engine}——记录层字段级改写经唯一 JSON 引擎承载，拒绝旁路（本次零写入）"
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——记录层字段级改写无法执行（fail-closed，本次零写入）'
  printf '%s\n' "${_rse_engine}"
}

# record_write <repo-root> <记录键或记录路径> <内容文件>
# 整文件原子替换：同目录 mktemp＋mv（崩溃只留完整旧版或完整新版，不留半文件）；
record_write() {
  [ $# -eq 3 ] || die2 'record_write 用法: record_write <repo-root> <记录键或记录路径> <内容文件>'
  _rsw_root=$1
  _rsw_key=$2
  _rsw_src=$3
  [ -f "${_rsw_src}" ] || die1 "record_write 内容文件不存在: ${_rsw_src}"
  _rsw_rel=$(record_store_resolve "${_rsw_key}") || exit $?
  _rsw_target=$(record_store_contain "${_rsw_root}" "${_rsw_rel}" 0) || exit $?
  record_store_lock_begin "${_rsw_root}"
  _rsw_dir=$(dirname -- "${_rsw_target}")
  _rsw_tmp=$(mktemp "${_rsw_dir}/.record-store.XXXXXX") || \
    die1 "记录写入临时件创建失败: ${_rsw_rel}"
  if ! cat "${_rsw_src}" > "${_rsw_tmp}"; then
    rm -f "${_rsw_tmp}"
    die1 "记录写入临时件生成失败: ${_rsw_rel}"
  fi
  # 权限还原（票面复审 R2）：既有记录保持原 mode（不因 mktemp 落成 600），目标缺失首建按 644
  if ! chmod "$(record_store_mode "${_rsw_target}")" "${_rsw_tmp}"; then
    rm -f "${_rsw_tmp}"
    die1 "记录写入临时件权限还原失败: ${_rsw_rel}"
  fi
  record_lock_assert
  if ! mv "${_rsw_tmp}" "${_rsw_target}"; then
    rm -f "${_rsw_tmp}"
    die1 "记录文件原子替换失败: ${_rsw_rel}"
  fi
  record_store_lock_end
}

# record_append <repo-root> <记录键或记录路径> <追加片段文件>
# 追加＋前缀断言：先取旧内容现场，直接追加（保持既有 inode 与权限），随后断言旧内容仍是
record_append() {
  [ $# -eq 3 ] || die2 'record_append 用法: record_append <repo-root> <记录键或记录路径> <追加片段文件>'
  _rsa_root=$1
  _rsa_key=$2
  _rsa_src=$3
  [ -f "${_rsa_src}" ] || die1 "record_append 内容文件不存在: ${_rsa_src}"
  _rsa_rel=$(record_store_resolve "${_rsa_key}") || exit $?
  _rsa_target=$(record_store_contain "${_rsa_root}" "${_rsa_rel}" 1) || exit $?
  record_store_lock_begin "${_rsa_root}"
  record_lock_assert
  if [ ! -f "${_rsa_target}" ]; then
    : > "${_rsa_target}" || die1 "记录文件懒创建失败: ${_rsa_rel}"
  fi
  _rsa_snap=$(mktemp "${TMPDIR:-/tmp}/record-store-prefix.XXXXXX") || \
    die1 "追加前缀现场创建失败: ${_rsa_rel}"
  if ! cp "${_rsa_target}" "${_rsa_snap}"; then
    rm -f "${_rsa_snap}"
    die1 "追加前缀现场复制失败: ${_rsa_rel}"
  fi
  record_lock_assert
  record_store_test_hold
  if ! cat "${_rsa_src}" >> "${_rsa_target}"; then
    rm -f "${_rsa_snap}"
    die1 "记录追加失败: ${_rsa_rel}"
  fi
  if ! record_prefix_ok "${_rsa_snap}" "${_rsa_target}"; then
    rm -f "${_rsa_snap}"
    die1 "追加前缀断言失败：记录文件在追加窗口内被改写或截断（旧内容不再是新内容的字节前缀）: ${_rsa_rel}"
  fi
  rm -f "${_rsa_snap}"
  record_store_lock_end
}

# record_set_json <repo-root> <记录键或记录路径> --doc-set <dotted.path>=<json-value> [...]
# 字段级改写：按序对每个 --doc-set 调唯一 JSON 引擎 json set 序列化到同目录临时件
record_set_json() {
  [ $# -ge 4 ] || \
    die2 'record_set_json 用法: record_set_json <repo-root> <记录键或记录路径> --doc-set <dotted.path>=<json-value> [...]'
  _rsj_root=$1
  _rsj_key=$2
  shift 2
  _rsj_specs=''
  while [ $# -gt 0 ]; do
    case $1 in
      --doc-set)
        [ $# -ge 2 ] || die2 '--doc-set 缺值'
        _rsj_specs="${_rsj_specs}${2}${_rs_nl}"
        shift 2
        ;;
      *) die2 "record_set_json 未知参数: $1" ;;
    esac
  done
  [ -n "${_rsj_specs}" ] || die2 'record_set_json 至少需要一个 --doc-set'
  _rsj_rel=$(record_store_resolve "${_rsj_key}") || exit $?
  _rsj_target=$(record_store_contain "${_rsj_root}" "${_rsj_rel}" 0) || exit $?
  [ -f "${_rsj_target}" ] || \
    die1 "记录文件不存在（record_set_json 只做字段级改写，不代创建）: ${_rsj_rel}"
  _rsj_engine=$(record_store_engine) || exit $?
  record_store_lock_begin "${_rsj_root}"
  _rsj_dir=$(dirname -- "${_rsj_target}")
  _rsj_work=$(mktemp "${_rsj_dir}/.record-store.XXXXXX") || \
    die1 "字段级改写临时件创建失败: ${_rsj_rel}"
  if ! cp "${_rsj_target}" "${_rsj_work}"; then
    rm -f "${_rsj_work}"
    die1 "字段级改写现场复制失败: ${_rsj_rel}"
  fi
  _rsj_oldifs=$IFS
  IFS=${_rs_nl}
  for _rsj_spec in ${_rsj_specs}; do
    IFS=${_rsj_oldifs}
    [ -n "${_rsj_spec}" ] || { IFS=${_rs_nl}; continue; }
    case ${_rsj_spec} in
      *=*) _rsj_path=${_rsj_spec%%=*}; _rsj_val=${_rsj_spec#*=} ;;
      *)
        rm -f "${_rsj_work}"
        die1 "record_set_json 字段规格须为 <dotted.path>=<json-value>: ${_rsj_spec}"
        ;;
    esac
    _rsj_next=$(mktemp "${_rsj_dir}/.record-store.XXXXXX") || {
      rm -f "${_rsj_work}"
      die1 "字段级改写临时件创建失败: ${_rsj_rel}"
    }
    if ! python3 "${_rsj_engine}" json set "${_rsj_work}" "${_rsj_path}" "${_rsj_val}" > "${_rsj_next}"; then
      rm -f "${_rsj_work}" "${_rsj_next}"
      die1 "记录字段级改写失败（唯一 JSON 引擎 json set）: ${_rsj_rel}（${_rsj_path}）"
    fi
    if ! python3 "${_rsj_engine}" json get "${_rsj_next}" "${_rsj_path}" > /dev/null; then
      rm -f "${_rsj_work}" "${_rsj_next}"
      die1 "记录字段级改写回读核对失败: ${_rsj_rel}（${_rsj_path}）"
    fi
    mv "${_rsj_next}" "${_rsj_work}" || {
      rm -f "${_rsj_next}" "${_rsj_work}"
      die1 "字段级改写临时件收敛失败: ${_rsj_rel}"
    }
    IFS=${_rs_nl}
  done
  IFS=${_rsj_oldifs}
  chmod "$(record_store_mode "${_rsj_target}")" "${_rsj_work}" || {
    rm -f "${_rsj_work}"
    die1 "字段级改写临时件权限还原失败: ${_rsj_rel}"
  }
  record_lock_assert
  if ! mv "${_rsj_work}" "${_rsj_target}"; then
    rm -f "${_rsj_work}"
    die1 "记录字段级改写原子替换失败: ${_rsj_rel}"
  fi
  record_store_lock_end
}

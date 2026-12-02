#!/bin/sh
# Input: 调用方脚本环境（set -eu）与锁超时等运行开关。
# Output: 错误报文、仓库根推导、公共小件（模块装载、状态判定、trim、白名单提交、代理定位）、账本前缀语义、标准边界清单、记录层写锁原语与证据门允许集判定；本库不直接写业务载体。
# Pos: agent-up 脚本共享库——锁原语、前缀语义、Review Checkpoint 允许集与公共小件全仓唯一实现点；调用方只调用不复制；更新须同步镜像与 README。

_script_name() {
  basename "$0" | sed 's/\.sh$//'
}

die1() {
  printf '%s: FAIL: %s\n' "$(_script_name)" "$1" >&2
  exit 1
}

die2() {
  printf '%s: %s\n' "$(_script_name)" "$1" >&2
  exit 2
}

warn() {
  printf '%s: WARNING: %s\n' "$(_script_name)" "$1" >&2
}


# load_module <模块文件> <缺失报文中段>
# 同目录模块装载唯一实现：文件在场即同进程 source；缺失打印
load_module() {
  _lm_file=$1
  _lm_label=$2
  if [ -f "$_lm_file" ]; then
    # shellcheck disable=SC1090  # 模块路径由调用方同目录推导（动态源），静态分析无法跟随
    . "$_lm_file"
  else
    printf '%s: FAIL: %s: %s\n' "$(_script_name)" "$_lm_label" "$_lm_file" >&2
    exit 2
  fi
}

# require_repo_root <路径>
# 仓库根物理归一唯一实现：打印物理绝对路径（CDPATH 清空＋pwd -P，与历史内联写法同口径）；
require_repo_root() {
  (CDPATH='' cd -- "$1" && pwd -P)
}

# is_status <值>
# 索引状态机九值判定唯一实现（0＝合法；词表与 issue-index.schema.json 枚举同源）。
is_status() {
  printf '%s' "$1" | LC_ALL=C grep -Eq '^(planned|ready|in_progress|blocked|review_ready|review_pass|review_fail|done|superseded)$'
}

# trim <字符串>
# 首尾空白去除唯一实现（两替换 sed，逐字等价于历史内联管道）；结果打印到 stdout。
trim() {
  printf '%s' "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

# lc_locate <脚本名> [<搜索目录>]
# 代理定位唯一实现（原 lane-commit 私有实现上提共享，lane-commit 与 ticket-ops
lc_locate() {
  _llt_name=$1
  if [ $# -ge 2 ]; then
    _llt_home=$2
  else
    _llt_home=${script_dir-}
    if [ -z "${_llt_home}" ]; then
      _llt_home=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
    fi
  fi
  if [ -f "${_llt_home}/${_llt_name}" ] && [ -r "${_llt_home}/${_llt_name}" ]; then
    printf '%s\n' "${_llt_home}/${_llt_name}"
    return 0
  fi
  _llt_rest=${PATH:-}
  while [ -n "${_llt_rest}" ]; do
    _llt_dir=${_llt_rest%%:*}
    case ${_llt_rest} in
      *:*) _llt_rest=${_llt_rest#*:} ;;
      *) _llt_rest='' ;;
    esac
    [ -n "${_llt_dir}" ] || continue
    if [ -f "${_llt_dir}/${_llt_name}" ] && [ -r "${_llt_dir}/${_llt_name}" ]; then
      printf '%s\n' "${_llt_dir}/${_llt_name}"
      return 0
    fi
  done
  return 1
}


# sha256_probe：SHA-256 工具链四级探测，探测序逐字对齐仓内先例（generate-module-map.sh
# 探测序；run-record.sh 同款）：sha256sum → shasum -a 256 → cksum -a sha256（先探测
sha256_probe() {
  if [ "${_sha_probed-}" = 1 ]; then
    [ -n "${_sha_cmd-}" ]
    return
  fi
  _sha_probed=1
  _sha_cmd=''
  if command -v sha256sum >/dev/null 2>&1; then
    _sha_cmd='sha256sum'
  elif command -v shasum >/dev/null 2>&1; then
    _sha_cmd='shasum -a 256'
  elif command -v cksum >/dev/null 2>&1 && cksum -a sha256 </dev/null >/dev/null 2>&1; then
    _sha_cmd='cksum -a sha256'
  elif command -v openssl >/dev/null 2>&1; then
    _sha_cmd='openssl dgst -sha256'
  fi
  [ -n "$_sha_cmd" ]
}

# sha256_of <文件路径>
# 打印文件内容的 SHA-256 全长 64 位小写十六进制指纹到 stdout（后处理与仓内先例同款：
sha256_of() {
  sha256_probe || return 1
  # shellcheck disable=SC2086  # ${_sha_cmd} 刻意不带引号：含空格工具命令（shasum -a 256 等）按词切分（run-record.sh 同款）
  _s256_fp=$(LC_ALL=C ${_sha_cmd} < "$1" | sed -n 's/.*\([0-9a-f]\{64\}\).*/\1/p')
  case $_s256_fp in
    *[!0-9a-f]*) return 1 ;;
  esac
  [ "${#_s256_fp}" -eq 64 ] || return 1
  printf '%s\n' "$_s256_fp"
}

# 标准稀疏集（标准稀疏集）：任何票站都无条件并入的运行依赖面；目录以尾斜杠登记。
# 单源供 worktree-add/wm_derive 与 repair 站体检共用，避免各脚本各写一份。
standard_sparse_paths() {
  printf '%s\n' '.gitignore' 'facts/requirements/research/' 'tests/fixtures/' \
    'facts/project/artifacts.yaml' 'dev/package-manifest.rules'
}

# 标准边界清单：ready 路径（open --status ready / authorize）核 boundaries.may_change 标准项，
# 单源供 ticket-ops 与套件共用；$1=票 id（缺省打印 `<id>` 占位，供测试点名与报文展示）。
standard_boundary_paths() {
  _sbp_id=${1:-<id>}
  printf '%s\n' \
    'facts/project/changes.jsonl' \
    'facts/requirements/tickets/README.md' \
    'facts/requirements/tickets/index.json' \
    'facts/requirements/tickets/progress-current.md' \
    "facts/requirements/tickets/${_sbp_id}.json" \
    "facts/requirements/tickets/${_sbp_id}.review-evidence.json" \
    'facts/requirements/runs/' \
    'facts/project/artifacts.yaml' \
    '.gitignore' \
    'tests/fixtures/' \
    'dev/package-manifest.rules'
}

# whitelist_commit <仓库根> <白名单集合> <提交信息> [<空暂存报文>] [<越界报文>]
# 白名单产品提交唯一实现（ticket-run 与 lane-commit 两条流水线同一实现）：
whitelist_commit() {
  _wc_root=$1
  _wc_set=$2
  _wc_message=$3
  _wc_empty=${4:-}
  _wc_overflow=${5:-}
  _wc_nl='
'
  [ -n "$_wc_empty" ] || _wc_empty='白名单内无实际改动，不创建空提交'
  [ -n "$_wc_overflow" ] || _wc_overflow='暂存内容越出白名单'
  _wc_oldifs=$IFS
  IFS=$_wc_nl
  for _wc_path in $_wc_set; do
    [ -n "$_wc_path" ] || continue
    git -C "$_wc_root" add -- "$_wc_path" || die1 "git add 失败: ${_wc_path}"
  done
  _wc_staged=$(git -c core.quotePath=false -C "$_wc_root" diff --cached --name-only)
  [ -n "$_wc_staged" ] || die1 "$_wc_empty"
  for _wc_path in $_wc_staged; do
    case "${_wc_nl}${_wc_set}${_wc_nl}" in
      *"${_wc_nl}${_wc_path}${_wc_nl}"*) ;;
      *) IFS=$_wc_oldifs; die1 "${_wc_overflow}: ${_wc_path}" ;;
    esac
  done
  IFS=$_wc_oldifs
  git -C "$_wc_root" commit -m "$_wc_message" || die1 '产品提交创建失败'
}

_ch_self_dir=${COMMON_HELPERS_DIR:-}
[ -n "$_ch_self_dir" ] || _ch_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
# shellcheck disable=SC1090,SC1091  # 证据门模块路径由调用方脚本目录推导（动态源）
. "$_ch_self_dir/evidence-gate.sh"
# resolve_repo_root [--git|--marker|--layout] [override]
# 仓库根推导唯一实现（三套根推导约定统一改调本函数）。
resolve_repo_root() {
  _rr_mode='' _rr_override=''
  for _rr_arg in "$@"; do
    case $_rr_arg in
      --git|--marker|--layout) _rr_mode=$_rr_arg ;;
      '') : ;;
      *) _rr_override=$_rr_arg ;;
    esac
  done
  if [ -n "$_rr_override" ]; then
    (CDPATH='' cd -- "$_rr_override" 2>/dev/null && pwd -P)
    return
  fi
  case $_rr_mode in
    --git)
      git rev-parse --show-toplevel 2>/dev/null
      return
      ;;
    --marker)
      _rr_dir=$(dirname -- "$0")
      _rr_i=0
      while [ "$_rr_i" -lt 4 ]; do
        _rr_dir=$(CDPATH='' cd -- "$_rr_dir/.." 2>/dev/null && pwd -P) || return 1
        if [ -f "${_rr_dir}/facts/project/changes.jsonl" ]; then
          printf '%s\n' "$_rr_dir"
          return 0
        fi
        _rr_i=$((_rr_i + 1))
      done
      return 1
      ;;
    *)
      _rr_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" 2>/dev/null && pwd -P) || return 1
      case $_rr_dir in
        */rules/implementation/scripts) _rr_root=${_rr_dir%/*/*/*} ;;
        */agent-up/scripts) _rr_root=${_rr_dir%/*/*} ;;
        *)
          if [ "$_rr_mode" = '--layout' ]; then
            return 1
          fi
          _rr_root=${_rr_dir%/*/*}
          ;;
      esac
      printf '%s\n' "$_rr_root"
      ;;
  esac
}

# 前缀判定的唯一实现点：校验「旧内容是否为新的字节前缀」与首个违规行号定位均在此，
RECORD_APPEND_ONLY_PATHS='facts/project/changes.jsonl
facts/project/micro.jsonl'

# 判定路径是否属只追加账本清单（0＝是，1＝否）
record_append_only_path() {
  _rao_path=$1
  for _rao_known in ${RECORD_APPEND_ONLY_PATHS}; do
    if [ "$_rao_path" = "$_rao_known" ]; then
      return 0
    fi
  done
  return 1
}

# 前缀判定：$1=旧内容文件 $2=新内容文件；0＝旧内容是新的字节前缀（合法尾部追加），
# 1＝不是（中间插入/改写/截断/删除任一）。字节口径（head -c 截取后 cmp），不做行归一。
record_prefix_ok() {
  _rpo_old_size=$(wc -c < "$1" | tr -d ' ')
  _rpo_new_size=$(wc -c < "$2" | tr -d ' ')
  [ "$_rpo_new_size" -ge "$_rpo_old_size" ] || return 1
  head -c "$_rpo_old_size" "$2" | cmp -s - "$1"
}

# 首个违规行号（新内容文件行号）：旧行与新行逐一相等比对，首个不等行即输出；新内容行数
# 少于旧内容（截断）时输出缺失位置（新行数+1）；无行级差异时无输出（恒 0，行号经 stdout
record_first_bad_line() {
  LC_ALL=C awk '
    NR == FNR { old[FNR] = $0; on = FNR; next }
    FNR <= on && $0 != old[FNR] { print FNR; found = 1; exit }
    END { if (!found && FNR < on) print FNR + 1 }
  ' "$1" "$2"
}

# shellcheck disable=SC1090,SC1091  # 锁原语模块路径由调用方脚本目录推导（动态源）
. "$_ch_self_dir/record-lock.sh"

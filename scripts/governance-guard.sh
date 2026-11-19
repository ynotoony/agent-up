#!/bin/sh
# Input: 待写路径（仓库根相对或绝对）、仓库根（--root，缺省按本脚本落位推导）与同目录
#        拦截清单 governance-paths.rules（唯一源，本脚本零路径专名）。
# Output: 逐路径判定行：命中拦截面（治理层包生成路径）exit 3 并打印清单与两条合法路径；
#        放行面 exit 0；--list 打印清单 exit 0；--ack <commit> 核对知情覆盖双证
#        （提交说明 Governance-Override: 尾注＋changes.jsonl 决策账本行）——双证齐 exit 0，
#        缺任一 exit 1；用法、清单结构、含 .. 段的路径或 Git 环境错误 exit 2（fail-closed）。
# Pos: 治理层写前机械守卫（包侧载荷件，随 fast-lane／ticket-ops 门控落位）。判定只读，
#      零外部依赖（POSIX sh 与 POSIX 工具、Git 只读子命令）；消费者语境与源仓语境两套
#      话术，消费者话术不引用包内路径。清单增删只改 governance-paths.rules，本脚本零改动。

set -eu
set -f

prog=governance-guard
tab=$(printf '\t')

_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 2
rules_file="$_self_dir/governance-paths.rules"
root_opt=''

die2() {
  printf '%s: 错误: %s\n' "$prog" "$1" >&2
  exit 2
}

usage() {
  cat <<'USAGE'
用法: sh governance-guard.sh [--root <repo-root>] [--list] [--ack <commit>] [<path>...]
参数:
  <path>...        待写路径（仓库根相对或绝对）；全部未命中拦截面才 exit 0
  --root <dir>     仓库根（缺省：包内 agent-up/scripts/ 落位取包父目录；
                   落位 rules/implementation/scripts/ 取上三级；其余取当前目录）
  --list           打印拦截清单后 exit 0
  --ack <commit>   知情覆盖双证核对：提交说明须含 Governance-Override: 尾注，且
                   facts/project/changes.jsonl 须有同一提交的决策账本行
拦截清单: 同目录 governance-paths.rules（唯一源；本脚本不含路径专名）
退出码: 0 放行／双证齐备；1 知情覆盖缺证；3 命中拦截面；2 用法、清单结构、含 .. 段路径或环境错误
USAGE
}

# ---- 仓库根缺省推导（包内／落位两形态；不臆造）----

default_root() {
  if [ -d "$_self_dir/../references/templates" ]; then
    CDPATH='' cd -- "$_self_dir/../.." && pwd
  elif [ -d "$_self_dir/../roles" ]; then
    CDPATH='' cd -- "$_self_dir/../../.." && pwd
  else
    pwd
  fi
}

# ---- 清单结构校验与行解析（唯一解析实现：read 循环内逐行核验，任一不合即 exit 2）----

# parse_row <line>：成功时置 _row_path 与 _row_desc；不合格式返回 1（调用方 fail-closed）。
parse_row() {
  _line=$1
  case $_line in
    *"$tab"*) return 1 ;;
  esac
  case $_line in
    *' '*)
      _dir=${_line%% *}
      ;;
    *)
      return 1
      ;;
  esac
  [ "$_dir" = 'gp_path' ] || return 1
  _rest=${_line#* }
  _row_path=${_rest%% *}
  case $_rest in
    "$_row_path")
      _row_desc=''
      ;;
    "$_row_path "*)
      _desc=${_rest#"$_row_path "}
      case $_desc in
        \'*\')
          _row_desc=${_desc#\'}
          _row_desc=${_row_desc%\'}
          ;;
        *) return 1 ;;
      esac
      ;;
    *) return 1 ;;
  esac
  [ -n "$_row_path" ] || return 1
  case $_row_path in
    /*) return 1 ;;
    *..*) return 1 ;;
    *"$tab"*) return 1 ;;
  esac
  return 0
}

load_rows() {
  [ -f "$rules_file" ] || die2 "拦截清单缺失: $rules_file"
  _n_rows=0
  while IFS= read -r _line || [ -n "$_line" ]; do
    case $_line in
      ''|'#'*) continue ;;
    esac
    parse_row "$_line" || die2 "拦截清单结构无效（第 $((_n_rows + 1)) 条数据行）: $_line"
    _n_rows=$((_n_rows + 1))
  done < "$rules_file"
  [ "$_n_rows" -gt 0 ] || die2 "拦截清单为空: $rules_file"
}

print_rows() {
  while IFS= read -r _line || [ -n "$_line" ]; do
    case $_line in
      ''|'#'*) continue ;;
    esac
    parse_row "$_line" || die2 "拦截清单结构无效: $_line"
    if [ -n "$_row_desc" ]; then
      printf '%s:   - %s  %s\n' "$prog" "$_row_path" "$_row_desc"
    else
      printf '%s:   - %s\n' "$prog" "$_row_path"
    fi
  done < "$rules_file"
}

# governance_hit <repo-rel-path>：命中任一行返回 0（以 / 结尾＝整棵子树，否则精确单件）。
governance_hit() {
  _hp=$1
  _hit=1
  while IFS= read -r _line || [ -n "$_line" ]; do
    case $_line in
      ''|'#'*) continue ;;
    esac
    parse_row "$_line" || die2 "拦截清单结构无效: $_line"
    case $_row_path in
      */)
        _base=${_row_path%/}
        if [ "$_hp" = "$_base" ]; then
          _hit=0
        else
          case $_hp in
            "$_base"/*) _hit=0 ;;
          esac
        fi
        ;;
      *)
        if [ "$_hp" = "$_row_path" ]; then
          _hit=0
        fi
        ;;
    esac
    [ "$_hit" -eq 0 ] && break
  done < "$rules_file"
  return "$_hit"
}

# normalize_path <arg>：仓库根前缀剥除后逐段折叠——`.` 段与空段丢弃、尾随 / 丢弃；
# 含 `..` 段（无论出现在何处）一律 exit 2 fail-closed：不解析符号链接、不臆造不存在的
# 路径目标，任何形式的回溯都无法在不触碰文件系统的前提下安全规范化；拒绝而非折叠，
# 让调用方给出规范路径，判定面不因构造型写法扩大或漏拦。绝对路径不在根内时原样返回。
normalize_path() {
  _np=$1
  _lead=''
  case $_np in
    "$root") _np='' ;;
    "$root"/*) _np=${_np#"$root"/} ;;
    /*) _lead='/' ;;
  esac
  _out=''
  while [ -n "$_np" ]; do
    case $_np in
      */*) _seg=${_np%%/*}; _np=${_np#*/} ;;
      *) _seg=$_np; _np='' ;;
    esac
    case $_seg in
      ''|.) continue ;;
      ..) die2 "路径含 .. 段（不解析回溯，请给规范路径）: $1" ;;
    esac
    if [ -z "$_out" ]; then _out=$_seg; else _out=$_out/$_seg; fi
  done
  printf '%s' "$_lead$_out"
}

# list_source：清单路径的仓库根相对形态（拒绝话术展示用）。
list_source() {
  case $rules_file in
    "$root"/*) printf '%s' "${rules_file#"$root"/}" ;;
    *) printf '%s' 'governance-paths.rules' ;;
  esac
}

block_message() {
  _bp=$1
  printf '%s: BLOCK: %s（治理层包生成路径，禁止直接改写）\n' "$prog" "$_bp"
  printf '%s: 拦截清单（唯一源＝%s）:\n' "$prog" "$(list_source)"
  print_rows
  if [ -d "$root/agent-up" ]; then
    printf '%s: 合法路径 ① 改包：改 agent-up/ 内模板或脚本，再经包同步落到本项目（改包 → 同步本机技能 → 升级目标仓）\n' "$prog"
  else
    printf '%s: 合法路径 ① 改技能源：到安装本治理体系的那份技能源改模板或脚本，再跑升级流程同步进本项目；不在本项目直改治理层\n' "$prog"
  fi
  printf '%s: 合法路径 ② 知情覆盖：提交说明含 Governance-Override: 尾注，且 facts/project/changes.jsonl 有同一提交的决策账本行；双证缺一拒绝，齐备后跑 governance-guard.sh --ack <commit>\n' "$prog"
}

# ---- 知情覆盖双证核对 ----

ack_commit() {
  _want=$1
  [ -d "$root/.git" ] || git -C "$root" rev-parse --git-dir >/dev/null 2>&1 \
    || die2 "仓库根不是 Git 仓库: $root"
  _full=$(git -C "$root" rev-parse --verify --quiet "$_want^{commit}") \
    || die2 "提交不存在: $_want"
  _short=$(git -C "$root" rev-parse --short "$_full")
  _msg=$(git -C "$root" log -1 --format=%B "$_full")
  _trailer=1
  printf '%s\n' "$_msg" | grep -q '^Governance-Override:' && _trailer=0
  _ledger=1
  _ledger_file="$root/facts/project/changes.jsonl"
  if [ -f "$_ledger_file" ]; then
    _ledger_hit=$(LC_ALL=C awk -v a="$_short" -v b="$_full" '
      index($0, "Governance-Override") > 0 && (index($0, a) > 0 || index($0, b) > 0) { print; exit }
    ' "$_ledger_file")
    [ -n "$_ledger_hit" ] && _ledger=0
  fi
  if [ "$_trailer" -eq 0 ] && [ "$_ledger" -eq 0 ]; then
    printf '%s: ACK: 知情覆盖双证齐备（提交 trailer ＋ 账本行，commit %s）\n' "$prog" "$_short"
    return 0
  fi
  [ "$_trailer" -eq 0 ] || printf '%s: DENY: 知情覆盖缺提交 trailer（提交说明须含 Governance-Override: 行）\n' "$prog"
  [ "$_ledger" -eq 0 ] || printf '%s: DENY: 知情覆盖缺账本行（%s 无同一提交的决策账本行）\n' "$prog" "facts/project/changes.jsonl"
  return 1
}

# ---- 参数解析 ----

mode='paths'
ack_ref=''
while [ $# -gt 0 ]; do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --root)
      [ $# -ge 2 ] || die2 '--root 缺值'
      root_opt=$2
      shift 2
      ;;
    --list) mode='list'; shift ;;
    --ack)
      [ $# -ge 2 ] || die2 '--ack 缺值'
      mode='ack'
      ack_ref=$2
      shift 2
      ;;
    --) shift; break ;;
    -*) die2 "未知选项: $1" ;;
    *) break ;;
  esac
done

if [ -n "$root_opt" ]; then
  [ -d "$root_opt" ] || die2 "仓库根不存在: $root_opt"
  root=$(CDPATH='' cd -- "$root_opt" && pwd) || die2 "仓库根不可用: $root_opt"
else
  root=$(default_root) || die2 '仓库根推导失败'
fi

load_rows

case $mode in
  list)
    printf '%s: 拦截清单（唯一源＝%s，共 %s 条）:\n' "$prog" "$(list_source)" "$_n_rows"
    print_rows
    exit 0
    ;;
  ack)
    ack_commit "$ack_ref"
    exit $?
    ;;
esac

[ $# -gt 0 ] || { usage >&2; exit 2; }

rc=0
blocked=0
for arg in "$@"; do
  case $arg in
    '') die2 '空路径参数' ;;
  esac
  rel=$(normalize_path "$arg")
  case $rel in
    '') printf '%s: OK: %s（仓库根本身，不在拦截清单内）\n' "$prog" "$arg" ;;
    /*)
      printf '%s: OK: %s（仓库根外绝对路径，不属本仓治理层）\n' "$prog" "$arg"
      ;;
    *)
      if governance_hit "$rel"; then
        blocked=$((blocked + 1))
        block_message "$rel"
      else
        printf '%s: OK: %s（不在治理层拦截清单内）\n' "$prog" "$rel"
      fi
      ;;
  esac
done

if [ "$blocked" -gt 0 ]; then
  printf '%s: 结论: 拒绝 %s 条治理层写入路径（先在包侧改，或走知情覆盖双证）\n' "$prog" "$blocked"
  rc=3
fi
exit "$rc"

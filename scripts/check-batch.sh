#!/bin/sh
# Input: --group <组名>（必填）与可选 --rules <规则表>、--log <日志文件>、--repo-root <目录>、-h/--help；规则表＝脚本同目录 check-batch.rules（缺省）＋项目级叠加表。
# Output: stdout 恰一行结论（PASS/FAIL＋首条失败指名）＋日志绝对路径；完整输出落仓外日志；退出码 0 全过／1 有命令非零／2 用法或环境错误。
# Pos: 批量检查单入口（把一组检查收进一次调用，ticket-run verify-full 经本件跑全量）；零网络、仓内零写入；规则表非执行式解析，坏行 fail-closed。

set -eu
set -f

cb_name='check-batch'
cb_group=''
cb_rules_arg=''
cb_log_arg=''
cb_repo_arg=''
cb_repo_root=''
cb_toplevel=''
cb_overlay=''
cb_log=''
cb_append=0
cb_declared=0
cb_count=0
cb_fail_n=0
cb_first_label=''
cb_first_rc=''
cb_labels=''
cb_tab=$(printf '\t')
cb_tmpdir=${TMPDIR:-/tmp}

cb_usage() {
  cat <<'USAGE'
用法: sh check-batch.sh --group <组名> [--rules <规则表>] [--log <日志文件>] [--repo-root <目录>]
参数:
  --group <组名>      必填；取规则表 cb_group 声明的组名。未知组（未声明）与空组（已声明但零条
                      cb_cmd）均 exit 2，且不跑任何命令。
  --rules <规则表>    基础规则表；缺省＝脚本同目录 check-batch.rules（包侧默认表，缺件 exit 2）。
  --log <日志文件>    完整输出落点（追加写；所在目录须已在位）。缺省＝$TMPDIR 下按组名与 UTC 戳
                      新建（截断写）。
  --repo-root <目录>  仓库根（项目级叠加表与仓内零写入守卫的基准）；缺省＝当前目录所在 Git 工作树
                      顶层（不在 Git 工作树内即无叠加表、日志只落 ${TMPDIR}）。
  -h / --help         打印本用法。
规则表查找顺序（写定）:
  1) 基础表＝--rules 显式路径；缺省为脚本同目录 check-batch.rules（包侧默认，必需，缺件 exit 2）。
  2) 项目级叠加表＝<repo-root>/rules/implementation/scripts/check-batch.project.rules（可选；存在即
     逐行叠加，缺件不报错）。
  3) 组内命令执行顺序＝基础表行序，接叠加表行序（同一组跨两表按此串接）。
规则表文法（每行一指令；字段以单空格分隔；禁行内制表符与行首尾空白）:
  cb_group <组名>
  cb_cmd <组名> <标签> '<命令文本>'
  注释行以 # 开头，空行忽略。命令文本须为单引号段且内部不含单引号，运行时经 sh -c 执行（stdin
  接 /dev/null）。cb_cmd 的组须在同一张表内已由 cb_group 声明；同一组内标签须唯一。
输出与退出码:
  stdout 恰一行：
    check-batch: PASS: 组 <组名>：<n> 条命令全过；日志 <绝对路径>
    check-batch: FAIL: 组 <组名>：首条失败 <标签>（exit <码>）；日志 <绝对路径>
  0 全部命令 exit 0；1 至少一条命令非零（全部命令仍按序跑完，日志逐条记 exit，首条失败进结论行）；
  2 用法或环境错误（stdout 零输出）。
  日志落点守卫：日志路径位于仓内工作树且不在 .git/ 下即 exit 2（仓内零写入）。
USAGE
}

cb_die2() {
  printf '%s: FAIL: %s\n' "$cb_name" "$1" >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case $1 in
    --group)
      [ $# -ge 2 ] || { cb_usage >&2; cb_die2 '--group 需要 <组名>'; }
      cb_group=$2
      shift 2
      ;;
    --rules)
      [ $# -ge 2 ] || { cb_usage >&2; cb_die2 '--rules 需要 <规则表路径>'; }
      cb_rules_arg=$2
      shift 2
      ;;
    --log)
      [ $# -ge 2 ] || { cb_usage >&2; cb_die2 '--log 需要 <日志文件路径>'; }
      cb_log_arg=$2
      shift 2
      ;;
    --repo-root)
      [ $# -ge 2 ] || { cb_usage >&2; cb_die2 '--repo-root 需要 <目录>'; }
      cb_repo_arg=$2
      shift 2
      ;;
    -h|--help)
      cb_usage
      exit 0
      ;;
    *)
      cb_usage >&2
      cb_die2 "未知参数: $1"
      ;;
  esac
done

[ -n "$cb_group" ] || { cb_usage >&2; cb_die2 '--group 必填且不得为空'; }
case $cb_group in
  *[!A-Za-z0-9._-]*) cb_die2 "组名不合口径（只允许字母、数字与 . _ -）: ${cb_group}" ;;
esac

cb_script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P) || cb_die2 '脚本目录不可解析'

# ---- 仓库根与项目级叠加表（AC6 查找顺序第 2 项）----
if [ -n "$cb_repo_arg" ]; then
  [ -d "$cb_repo_arg" ] || cb_die2 "仓库根不存在: ${cb_repo_arg}"
  cb_repo_root=$(CDPATH='' cd -- "$cb_repo_arg" && pwd -P) || cb_die2 "仓库根物理路径不可解析: ${cb_repo_arg}"
else
  cb_repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || cb_repo_root=''
fi
if [ -n "$cb_repo_root" ]; then
  cb_toplevel=$cb_repo_root
  if [ -f "${cb_repo_root}/rules/implementation/scripts/check-batch.project.rules" ]; then
    cb_overlay="${cb_repo_root}/rules/implementation/scripts/check-batch.project.rules"
  fi
fi

# ---- 基础表（AC6 查找顺序第 1 项；缺件 fail-closed）----
if [ -n "$cb_rules_arg" ]; then
  cb_base=$cb_rules_arg
else
  cb_base="${cb_script_dir}/check-batch.rules"
fi
[ -f "$cb_base" ] || cb_die2 "基础规则表缺失: ${cb_base}（包侧默认表＝脚本同目录 check-batch.rules，或经 --rules 显式指定）"
[ -r "$cb_base" ] || cb_die2 "基础规则表不可读: ${cb_base}"

# ---- 日志落点（AC2/AC5：完整输出落仓外；仓内零写入守卫）----
cb_tmp_abs=''
if [ -d "$cb_tmpdir" ]; then
  cb_tmp_abs=$(CDPATH='' cd -- "$cb_tmpdir" && pwd -P) || cb_tmp_abs=''
fi
# TMPDIR 落仓内工作树时命令清单暂存件会写进仓内：与日志同口径 fail-closed。
if [ -n "$cb_toplevel" ] && [ -n "$cb_tmp_abs" ]; then
  case $cb_tmp_abs in
    "$cb_toplevel"/*)
      case $cb_tmp_abs in
        */.git/*) : ;;
        *) cb_die2 "TMPDIR 落在仓内工作树（仓内零写入）: ${cb_tmp_abs}" ;;
      esac
      ;;
  esac
fi
if [ -n "$cb_log_arg" ]; then
  cb_append=1
  cb_log_dir=$(dirname -- "$cb_log_arg")
  [ -d "$cb_log_dir" ] || cb_die2 "日志目录不在位（须先建好，日志落仓外）: ${cb_log_dir}"
  cb_log_dir=$(CDPATH='' cd -- "$cb_log_dir" && pwd -P) || cb_die2 "日志目录不可解析: ${cb_log_dir}"
  cb_log="${cb_log_dir}/$(basename -- "$cb_log_arg")"
else
  cb_append=0
  [ -n "$cb_tmp_abs" ] || cb_die2 "TMPDIR 不存在或不可解析: ${cb_tmpdir}"
  cb_log_dir=$cb_tmp_abs
  cb_log="${cb_log_dir}/check-batch-${cb_group}-$(date -u +%Y%m%dT%H%M%SZ).log"
fi
if [ -n "$cb_toplevel" ]; then
  case $cb_log in
    "$cb_toplevel"/*)
      case $cb_log in
        */.git/*) : ;;
        *) cb_die2 "日志落点违规（须落仓外：TMPDIR 或 .git/ticket-run）: ${cb_log}" ;;
      esac
      ;;
  esac
fi

cb_cmdfile=$(mktemp "${cb_tmpdir%/}/check-batch-cmds.XXXXXX") || cb_die2 '命令清单暂存文件创建失败'
trap 'rm -f "$cb_cmdfile"' EXIT HUP INT TERM

# ---- 规则表解析（非执行式；坏行 fail-closed 指名 文件:行号）----
cb_parse_groups() {
  # $1=表路径 $2=表角色：只收 cb_group 声明行（组名集合存 cb_tbl_groups）
  _pg_file=$1
  _pg_role=$2
  _pg_ln=0
  cb_tbl_groups=''
  while IFS= read -r _pg_line || [ -n "$_pg_line" ]; do
    _pg_ln=$((_pg_ln + 1))
    case $_pg_line in
      ''|'#'*) continue ;;
      *"$cb_tab"*) cb_die2 "${_pg_role} ${_pg_file}:${_pg_ln}: 行内制表符不合文法（字段以单空格分隔）" ;;
      ' '*|*' ') cb_die2 "${_pg_role} ${_pg_file}:${_pg_ln}: 行首尾空白不合文法" ;;
    esac
    case $_pg_line in
      'cb_group '*) : ;;
      'cb_cmd '*) continue ;;
      *) cb_die2 "${_pg_role} ${_pg_file}:${_pg_ln}: 未知指令（只认 cb_group / cb_cmd）" ;;
    esac
    _pg_name=${_pg_line#cb_group }
    case $_pg_name in
      '') cb_die2 "${_pg_role} ${_pg_file}:${_pg_ln}: cb_group 缺组名" ;;
      *' '*) cb_die2 "${_pg_role} ${_pg_file}:${_pg_ln}: cb_group 恰一个组名（多余字段）" ;;
      *[!A-Za-z0-9._-]*) cb_die2 "${_pg_role} ${_pg_file}:${_pg_ln}: 组名不合口径: ${_pg_name}" ;;
    esac
    cb_tbl_groups="${cb_tbl_groups} ${_pg_name} "
    if [ "$_pg_name" = "$cb_group" ]; then
      cb_declared=1
    fi
  done < "$_pg_file"
}

cb_parse_rows() {
  # $1=表路径 $2=表角色：校验全部 cb_cmd 行，把命中 --group 的行按行序写入命令清单
  _pr_file=$1
  _pr_role=$2
  _pr_ln=0
  while IFS= read -r _pr_line || [ -n "$_pr_line" ]; do
    _pr_ln=$((_pr_ln + 1))
    case $_pr_line in
      ''|'#'*) continue ;;
      'cb_group '*) continue ;;
      'cb_cmd '*) : ;;
      *) continue ;;
    esac
    _pr_rest=${_pr_line#cb_cmd }
    case $_pr_rest in
      *' '*) : ;;
      *) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 缺组名/标签/命令段" ;;
    esac
    _pr_grp=${_pr_rest%% *}
    _pr_rest=${_pr_rest#* }
    case $_pr_rest in
      *' '*) : ;;
      *) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 缺标签/命令段" ;;
    esac
    _pr_lbl=${_pr_rest%% *}
    _pr_cmd=${_pr_rest#* }
    case $_pr_grp in
      ''|*[!A-Za-z0-9._-]*) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 组名不合口径: ${_pr_grp}" ;;
    esac
    case $_pr_lbl in
      ''|*[!A-Za-z0-9._-]*) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 标签不合口径: ${_pr_lbl}" ;;
    esac
    case $_pr_cmd in
      "'"*"'") : ;;
      *) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 命令段须为单引号段且以单引号收尾" ;;
    esac
    _pr_cmd=${_pr_cmd#\'}
    _pr_cmd=${_pr_cmd%\'}
    case $_pr_cmd in
      '') cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 命令文本为空" ;;
      *\'*) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 命令文本内不得含单引号" ;;
    esac
    case $cb_tbl_groups in
      *" ${_pr_grp} "*) : ;;
      *) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: cb_cmd 组 ${_pr_grp} 未在本表由 cb_group 声明" ;;
    esac
    [ "$_pr_grp" = "$cb_group" ] || continue
    case $cb_labels in
      *" ${_pr_lbl} "*) cb_die2 "${_pr_role} ${_pr_file}:${_pr_ln}: 组 ${cb_group} 内标签重复: ${_pr_lbl}" ;;
    esac
    cb_labels="${cb_labels} ${_pr_lbl} "
    cb_count=$((cb_count + 1))
    printf '%s%s%s\n' "$_pr_lbl" "$cb_tab" "$_pr_cmd" >> "$cb_cmdfile"
  done < "$_pr_file"
}

cb_parse_groups "$cb_base" '基础表'
cb_parse_rows "$cb_base" '基础表'
if [ -n "$cb_overlay" ]; then
  cb_parse_groups "$cb_overlay" '项目级叠加表'
  cb_parse_rows "$cb_overlay" '项目级叠加表'
fi

[ "$cb_declared" -eq 1 ] || cb_die2 "未知组: ${cb_group}（规则表未声明 cb_group ${cb_group}）"
[ "$cb_count" -gt 0 ] || cb_die2 "空组: ${cb_group}（已声明但零条 cb_cmd）"

# ---- 执行（按规则表行序；全部跑完，日志逐条记 exit）----
if [ "$cb_append" -eq 1 ]; then
  : >> "$cb_log" || cb_die2 "日志不可写: ${cb_log}"
else
  : > "$cb_log" || cb_die2 "日志不可写: ${cb_log}"
fi
printf '%s: 开始: 组 %s（命令 %s 条；基础表 %s；叠加表 %s）\n' \
  "$cb_name" "$cb_group" "$cb_count" "$cb_base" "${cb_overlay:-无}" >> "$cb_log"

cb_i=0
while IFS="$cb_tab" read -r cb_lbl cb_cmd; do
  [ -n "$cb_lbl" ] || continue
  cb_i=$((cb_i + 1))
  printf '%s: 命令 %s/%s: %s\n' "$cb_name" "$cb_i" "$cb_count" "$cb_lbl" >> "$cb_log"
  printf '%s: 命令文本: %s\n' "$cb_name" "$cb_cmd" >> "$cb_log"
  cb_rc=0
  sh -c "$cb_cmd" < /dev/null >> "$cb_log" 2>&1 || cb_rc=$?
  printf '%s: 结果: %s exit=%s\n' "$cb_name" "$cb_lbl" "$cb_rc" >> "$cb_log"
  if [ "$cb_rc" -ne 0 ]; then
    cb_fail_n=$((cb_fail_n + 1))
    if [ -z "$cb_first_label" ]; then
      cb_first_label=$cb_lbl
      cb_first_rc=$cb_rc
    fi
  fi
done < "$cb_cmdfile"

if [ "$cb_fail_n" -eq 0 ]; then
  printf '%s: 汇总: 组 %s 命令 %s 条全过\n' "$cb_name" "$cb_group" "$cb_count" >> "$cb_log"
  printf '%s: PASS: 组 %s：%s 条命令全过；日志 %s\n' "$cb_name" "$cb_group" "$cb_count" "$cb_log"
  exit 0
fi

printf '%s: 汇总: 组 %s 命令 %s 条，失败 %s 条，首条失败 %s（exit %s）\n' \
  "$cb_name" "$cb_group" "$cb_count" "$cb_fail_n" "$cb_first_label" "$cb_first_rc" >> "$cb_log"
printf '%s: FAIL: 组 %s：首条失败 %s（exit %s）；日志 %s\n' \
  "$cb_name" "$cb_group" "$cb_first_label" "$cb_first_rc" "$cb_log"
exit 1

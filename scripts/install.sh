#!/bin/sh
# Input: 命令行参数（--target、门控开关）与同目录 install-policy.rules（门控集合与复制基线唯一承载点）。
# Output: 按门控复制脚本件、数据件与脚手架件并逐件 cmp 核验（落位件权限位随源件，umask 不参与；内容一致的存量件按源件对齐权限位）；政策忽略项缺失才追加（原内容与行尾保留、忽略项新件权限随 umask、变更入清单）；装机指纹锁合并写；升级备份到 .install-backup 并落变更清单；首装打印固定七行提示。
# Pos: 安装脚本（单源化＋默认全装与保留/备份语义）；fail-closed 预检先于复制零半套；包内误运行与链接 worktree 自拒。

# 用法、安装政策数据格式与退出码见同目录 README.md 专节。

scripts_dir_rel='rules/implementation/scripts'
scripts_readme_rel='rules/implementation/scripts/README.md'

set -eu
set -f  # 关闭文件名展开：脚本不依赖 glob

# Source common helper functions
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  die1() { printf 'install: FAIL: %s\n' "$1" >&2; exit 1; }
  die2() { printf 'install: %s\n' "$1" >&2; exit 2; }
  # 共享库缺失时的降级副本（唯一实现＝common-helpers.sh 的 sha256_probe/sha256_of；
  # 签名、探测序与失败姿态逐字同源——无共享库语境装机指纹锁保底可用）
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
  sha256_of() {
    sha256_probe || return 1
    _s256_fp=$(LC_ALL=C ${_sha_cmd} < "$1" | sed -n 's/.*\([0-9a-f]\{64\}\).*/\1/p')
    case $_s256_fp in
      *[!0-9a-f]*) return 1 ;;
    esac
    [ "${#_s256_fp}" -eq 64 ] || return 1
    printf '%s\n' "$_s256_fp"
  }
fi
# ---- 共享非执行式规则表词法器（与 check-package／generate-module-map／
#      generate-adapter-diffs 同源；词法核心唯一实现＝同目录 rules-lexer.sh）----
_lexer_script=$(dirname "$0")/rules-lexer.sh
if [ -f "$_lexer_script" ]; then
  # shellcheck source=agent-up/scripts/rules-lexer.sh  # 路径动态计算，显式声明基线位置
  . "$_lexer_script"
else
  die2 "共享规则表词法器缺失: ${_lexer_script}（词法核心唯一实现＝同目录 rules-lexer.sh）"
fi

NL='
'
TAB=$(printf '\t')

usage() {
  cat <<'USAGE'
用法: sh scripts/install.sh [--target <dir>] [--fast-lane] [--ticket-ops] [--module-map] [--follow-lag]
参数:
  --target <dir>  目标项目根目录（须已存在；缺省＝当前目录）。脚本件复制落位于
                  <dir>/rules/implementation/scripts/，数据件按规则表行内落位路径落位，
                  脚手架件（目录 README 等静态模板件）缺失才补位、已存在即跳过。
  （不带门控开关）全装：安装政策登记的全部门控——票务、交付道、模块地图与升级对账能力。
  --fast-lane     只装所选部分：道脚本集合（构成见同目录 install-policy.rules）。
  --ticket-ops    只装所选部分：票务运维脚本集合（含生成器回退依赖与 schema/profile
                  运行时数据依赖）。
  --module-map    只装所选部分：模块地图生成器及其规则/依赖件。
  --follow-lag    行为参数（非门控）：滞后件跟新通道——人工升级决定的承接。仅带该参数时，
                  预检对「目标已存在且与包内基线不一致」的件逐件查装机指纹锁
                  （<target>/rules/implementation/scripts/.install-state），三条件齐备才放行
                  覆盖：锁记录合法＋该件 SHA-256 与锁记录一致＋该件相对 HEAD 无未提交改动。
                  不带该参数时不一致件按「保留」处理：逐条点名、原文件进备份目录、不覆盖。
  -h / --help     打印本用法。
行为: 按启用门控（缺省全部）自查同目录 install-policy.rules 得复制集合（引擎零脚本名零门控
      专名），脚本件与数据件逐件复制并 cmp 核验；脚手架件存在即跳过、绝不重写或合并。目标
      已有装机件或锁＝升级运行：不一致件原文件备份到
      rules/implementation/scripts/.install-backup/<UTC>/，本次新增/跟新/保留逐条写入
      .install-changes/<UTC>.txt。落位件权限位一律随包内源件（可执行位不被 umask 或临时件
      0600 抹掉）；内容一致但权限位与源件不同的存量件按源件对齐并逐条出 MODE-FIX 行（只改
      权限位，不动内容、不写锁）。全部复制与核验通过后合并写装机指纹锁（行式四字段 TAB
      分隔；仅实际装入或跟新内容时写）。首装（目标无任何装机件且无锁）末尾打印固定七行
      提示：收需求、查进度、升级三条可复制命令与记录位置。零变化重装只打一行无变化提示，
      不写任何件。
退出码: 0 安装/升级完成或零变化（保留件不算失败）；1 fail-closed（包内误运行守卫、目标
        不存在或不可写、源缺失、目标同名路径不是普通文件、--follow-lag 三条件不成立）；
        2 用法或环境错误（未知参数、规则表缺失或结构校验不过）。
USAGE
}

# ---- 临时文件与清理（全部落 TMPDIR，目标项目只写复制件与运行状态）----

t_dir=${TMPDIR:-/tmp}
tmp_gates=''
tmp_rows=''
tmp_data=''
tmp_scaffold=''
tmp_ignore=''
tmp_ignore_need=''
tmp_copied=''
tmp_data_copied=''
tmp_changes=''
tmp_created=''
tmp_replaced=''
tmp_modes=''
install_rules_tmp=''
tmp_lag=''
tmp_lock_new=''
tmp_lock_old=''
lock_stage=''
script_dir=''
# shellcheck disable=SC2329  # cleanup 经 trap EXIT/HUP/INT/TERM 引用真实生效（shellcheck 单文件视野误报）
cleanup() {
  rm -f "$tmp_gates" "$tmp_rows" "$tmp_data" "$tmp_scaffold" "$tmp_ignore" "$tmp_ignore_need" "$tmp_copied" "$tmp_data_copied" \
    "$tmp_changes" "$tmp_created" "$tmp_replaced" "$tmp_modes" "$install_rules_tmp" "$tmp_lag" \
    "$tmp_lock_new" "$tmp_lock_old" "$lock_stage"
}
trap cleanup EXIT HUP INT TERM
tmp_gates=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_rows=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_data=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_scaffold=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_ignore=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_ignore_need=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_copied=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_data_copied=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_changes=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_created=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_replaced=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_modes=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_lag=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_lock_new=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_lock_old=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")

# install_parse_lock <锁文件> <合法记录输出件>：合法行（TAB 四字段）重写输出件；三态字符串
install_parse_lock() {
  LC_ALL=C awk -F'\t' -v rec_out="$2" '
    /^#/ || $0 == "" { next }
    {
      if (NF != 4 || $1 != "sha256") { bad++; next }
      if ($2 == "" || $2 ~ /^\// || $2 ~ /\/\// || $2 ~ /\/$/ || $2 ~ /(^|\/)\.\.(\/|$)/) { bad++; next }
      if (length($3) != 64 || $3 ~ /[^0-9a-f]/) { bad++; next }
      if ($4 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) { bad++; next }
      ok++
      print > rec_out
    }
    END {
      if (ok == 0) print "broken"
      else if (bad > 0) print "badline"
      else print "legal"
    }
  ' "$1"
}

# install_lag_verdict <仓根相对键> <目标件绝对路径> <锁合法记录件>：三条件齐备打印 OK，
install_lag_repo=''
install_lock_state='absent'
install_lag_verdict() {
  _lv_key=$1
  _lv_dst=$2
  _lv_recs=$3
  case $install_lock_state in
    legal) : ;;
    badline) printf '%s' '锁含不合法行（写面 fail-closed，绝不据部分可信锁放行）'; return 0 ;;
    broken) printf '%s' '锁整体不可解析（写面 fail-closed，零锁证明不放行）'; return 0 ;;
    *) printf '%s' '装机指纹锁缺失（无锁证明，不放行）'; return 0 ;;
  esac
  _lv_fp=$(LC_ALL=C awk -F'\t' -v k="$_lv_key" '$2 == k { print $3; exit }' "$_lv_recs")
  if [ -z "$_lv_fp" ]; then
    printf '%s' '锁无该件记录（无装机指纹证明，不放行）'
    return 0
  fi
  if ! _lv_now=$(sha256_of "$_lv_dst"); then
    printf '%s' 'SHA-256 指纹计算失败（工具链异常，无法核验装机指纹，不放行）'
    return 0
  fi
  if [ "$_lv_now" != "$_lv_fp" ]; then
    printf '%s' '装机指纹不符（在盘内容与锁记录不一致——人工改动嫌疑，fail-closed 不放行）'
    return 0
  fi
  _lv_gw=$(git -C "$install_lag_repo" rev-parse --is-inside-work-tree 2>/dev/null) || _lv_gw=''
  if [ "$_lv_gw" != 'true' ]; then
    printf '%s' '非 Git 语境（无法确认被跟新件可恢复性，不放行）'
    return 0
  fi
  if ! git -C "$install_lag_repo" rev-parse --verify -q HEAD >/dev/null 2>&1; then
    printf '%s' 'Git 语境无 HEAD 提交（无基线可比对，无法确认可恢复性，不放行）'
    return 0
  fi
  _lv_st=$(git -C "$install_lag_repo" status --porcelain -- "$_lv_key")
  if [ -n "$_lv_st" ]; then
    printf '%s' '该件相对 HEAD 有未提交改动（逐件可恢复性不成立，不放行）'
    return 0
  fi
  printf 'OK'
}

# ---- 安装政策规则表加载（外置数据＋引擎零专名；非执行式解析 fail-closed）----
# 行格式（数据文件头部注释为权威口径）：
install_rules_tmp=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
script_dir=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
pkg_root_dir=$(CDPATH='' cd -P "$script_dir/.." && pwd)
rules_path="$script_dir/install-policy.rules"
[ -f "$rules_path" ] || die2 "安装政策规则表缺失: $rules_path"
# shellcheck disable=SC2016  # awk 程序刻意单引号形态：程序内 $0/$1 等禁 shell 展开（形态必需非缺陷）
install_dispatch_awk='
{
  if (!lex_line($0)) next
  ar = L_cmd == "ip_gate" ? 3 : L_cmd == "ip_file" ? 4 : L_cmd == "ip_data" ? 5 : L_cmd == "ip_scaffold" ? 4 : L_cmd == "ip_ignore" ? 3 : -1
  if (ar < 0) { lex_bad("未知指令或非指令行: " substr(L_raw, 1, 40)); next }
  if (L_nf != ar) { lex_bad("参数数量不合预期（" L_cmd " 须恰 " ar " 个参数）: " L_nf); next }
  print L_cmd "\t" substr(L_out, 1, length(L_out) - 1)
}
END { if (n > 0) exit 1 }
'
install_parse_bad=''
LC_ALL=C awk -v lex_progin="$rules_path" -v lex_style=pkg -v lex_allow_bt=0 \
  -v lex_lead='^[[:space:]]+' \
  -v lex_tabmsg='行内制表符（字段边界污染，TAB 为解析器注入唯一边界符）' \
  -v lex_noargmsg='未知指令或非指令行（无参数）' \
  -v lex_dollarsuffix='——非执行式解析拒绝' \
  -v q="'" "$RULES_LEXER_AWK$install_dispatch_awk" "$rules_path" > "$install_rules_tmp" || install_parse_bad=1
install_parse_bad=${install_parse_bad:-}
if [ -n "$install_parse_bad" ]; then
  printf 'install: FAIL: 安装政策规则表非执行式解析不合预期（fail-closed）: %s\n' "$rules_path" >&2
  rm -f "$install_rules_tmp"
  exit 2
fi
install_row=''
while IFS= read -r install_row; do
  install_cmd=${install_row%%"$TAB"*}
  install_rest=${install_row#*"$TAB"}
  case $install_cmd in
    ip_gate) printf '%s\n' "$install_rest" >> "$tmp_gates" ;;
    ip_file) printf '%s\n' "$install_rest" >> "$tmp_rows" ;;
    ip_data) printf '%s\n' "$install_rest" >> "$tmp_data" ;;
    ip_scaffold) printf '%s\n' "$install_rest" >> "$tmp_scaffold" ;;
    ip_ignore) printf '%s\n' "$install_rest" >> "$tmp_ignore" ;;
  esac
done < "$install_rules_tmp"
rm -f "$install_rules_tmp"
[ -s "$tmp_gates" ] || die2 "安装政策规则表未定义任何门控行: $rules_path"
[ -s "$tmp_rows" ] || die2 "安装政策规则表未登记任何文件行: $rules_path"

# ---- 规则表结构校验（fail-closed：任何不合预期即 exit 2，不写任何文件）----
# 字段数、gate/flag/lifecycle/路径字符集、flag 跨行唯一、(文件/数据件,门控) 唯一、
ip_bad=$(LC_ALL=C awk -F'\t' -v scripts_rel="$scripts_dir_rel" '
  function bad(msg) { printf "%s第 %d 行: %s\n", seg, FNR, msg; badn++ }
  function segok(p,   n, i, arr) {
    if (p ~ /\/\//) return 0
    if (p ~ /\/$/) return 0
    n = split(p, arr, "/")
    if (n < 1) return 0
    for (i = 1; i <= n; i++) if (arr[i] !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) return 0
    return 1
  }
  FNR == 1 { fidx++ }
  fidx == 1 {
    seg = "门控段"
    if (NF != 3) { bad("ip_gate 字段数 " NF "（预期 3）"); next }
    if ($1 !~ /^[a-z][a-z0-9-]*$/) { bad("gate token 不合预期（小写字母开头，小写字母/数字/连字符）: " $1); next }
    if ($2 !~ /^--[a-z][a-z0-9-]*$/) { bad("flag 不合预期（-- 加小写 token）: " $2); next }
    if ($2 == "--target" || $2 == "-h" || $2 == "--help" || $2 == "--follow-lag") { bad("flag 与引擎保留参数冲突: " $2); next }
    if ($3 == "") { bad("ip_gate 缺说明"); next }
    if ($1 in gseen) { bad("gate 跨行重复定义: " $1) } else { gseen[$1] = 1 }
    if ($2 in fseen) { bad("flag 跨行重复定义: " $2) } else { fseen[$2] = 1 }
    next
  }
  fidx == 2 {
    seg = "文件段"
    if (NF != 4) { bad("ip_file 字段数 " NF "（预期 4）"); next }
    if ($1 !~ /^agent-up\/scripts\/[A-Za-z0-9][A-Za-z0-9._-]*$/) { bad("基线路径不合预期（须 agent-up/scripts/ 前缀加单段文件名，禁 .. 与斜杠入名）: " $1); next }
    if ($2 !~ /^[A-Za-z][A-Za-z0-9_-]*$/) { bad("lifecycle 不合预期（非空 token；枚举权威＝artifacts-yaml.tmpl）: " $2); next }
    if (!($3 in gseen)) { bad("引用未定义门控: " $3); next }
    if ($4 == "") { bad("ip_file 缺说明"); next }
    key = $1 SUBSEP $3
    if (key in pseen) { bad("(文件,门控) 跨行重复: " $1 " @ " $3) } else { pseen[key] = 1 }
    if ($1 in flc && flc[$1] != $2) { bad("同文件跨行 lifecycle 不一致: " $1 "（" flc[$1] " vs " $2 "）") }
    flc[$1] = $2
    gcount[$3]++
    next
  }
  fidx == 3 {
    seg = "数据段"
    if (NF != 5) { bad("ip_data 字段数 " NF "（预期 5）"); next }
    if ($1 !~ /^agent-up\// || !segok($1)) { bad("源路径不合预期（须 agent-up/ 前缀多段路径，各段字母/数字起点 token，禁 .. 段与斜杠异常）: " $1); next }
    if (!segok($2)) { bad("落位路径不合预期（须目标根相对多段路径，禁前导斜杠、.. 段与斜杠异常）: " $2); next }
    if ($2 == scripts_rel || index($2, scripts_rel "/") == 1) { bad("落位路径侵入脚本落位目录（脚本件归 ip_file 承载）: " $2); next }
    if (!($4 in gseen)) { bad("引用未定义门控: " $4); next }
    if ($3 !~ /^[A-Za-z][A-Za-z0-9_-]*$/) { bad("lifecycle 不合预期（非空 token；枚举权威＝artifacts-yaml.tmpl）: " $3); next }
    if ($5 == "") { bad("ip_data 缺说明"); next }
    dkey = $1 SUBSEP $4
    if (dkey in dseen) { bad("(数据件,门控) 跨行重复: " $1 " @ " $4) } else { dseen[dkey] = 1 }
    if ($1 in dtgt && dtgt[$1] != $2) { bad("同数据件跨行落位路径不一致: " $1 "（" dtgt[$1] " vs " $2 "）") }
    dtgt[$1] = $2
    if ($2 in tseen) { bad("落位路径跨行重复（两数据件写同一目的地）: " $2) } else { tseen[$2] = 1 }
    dgcount[$4]++
    next
  }
  END {
    if (badn > 0) exit 1
    for (g in gseen) {
      if (!((g in gcount) || (g in dgcount))) { printf "门控无任何文件行: %s\n", g; badn++ }
    }
    if (badn > 0) exit 1
  }
' "$tmp_gates" "$tmp_rows" "$tmp_data") || true
if [ -n "$ip_bad" ]; then
  printf 'install: FAIL: 安装政策规则表不合预期: %s\n' "$rules_path" >&2
  printf '%s\n' "$ip_bad" >&2
  exit 2
fi
# 脚手架段单独校验（避免空数据段造成段序错位）：源须为 references/templates/ 单段文件，
# 落位路径多段 token，引用门控须已定义，落位路径跨行唯一、同源跨行落位一致。
ip_scaf_bad=$(LC_ALL=C awk -F'\t' '
  function bad(msg) { printf "脚手架段第 %d 行: %s\n", FNR, msg; badn++ }
  function segok(p,   n, i, arr) {
    if (p ~ /\/\//) return 0
    if (p ~ /\/$/) return 0
    n = split(p, arr, "/")
    if (n < 1) return 0
    for (i = 1; i <= n; i++) if (arr[i] !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) return 0
    return 1
  }
  NR == FNR { g[$1] = 1; next }
  {
    if (NF != 4) { bad("ip_scaffold 字段数 " NF "（预期 4）"); next }
    if ($1 !~ /^agent-up\/references\/templates\/[A-Za-z0-9][A-Za-z0-9._-]*$/) { bad("模板源路径不合预期（须 agent-up/references/templates/ 前缀加单段文件名）: " $1); next }
    if (!segok($2)) { bad("落位路径不合预期（须目标根相对多段路径，禁前导斜杠、.. 段与斜杠异常）: " $2); next }
    if (!($3 in g)) { bad("引用未定义门控: " $3); next }
    if ($4 == "") { bad("ip_scaffold 缺说明"); next }
    if (($2 in tsrc) && tsrc[$2] != $1) { bad("脚手架落位路径跨行冲突（同一目的地来自不同模板）: " $2) }
    tsrc[$2] = $1
    if ($1 in stgt && stgt[$1] != $2) { bad("同模板源跨行落位路径不一致: " $1) }
    stgt[$1] = $2
    next
  }
  END { if (badn > 0) exit 1 }
' "$tmp_gates" "$tmp_scaffold") || true
if [ -n "$ip_scaf_bad" ]; then
  printf 'install: FAIL: 安装政策规则表脚手架段不合预期: %s\n' "$rules_path" >&2
  printf '%s\n' "$ip_scaf_bad" >&2
  exit 2
fi
# 忽略段校验：目标根相对路径、非空无空白且非注释/否定的模式、(目标,模式) 跨行唯一。
ip_ignore_bad=$(LC_ALL=C awk -F'\t' '
  function bad(msg) { printf "忽略段第 %d 行: %s\n", FNR, msg; badn++ }
  function pathok(p,   n, i, arr) {
    if (p ~ /^\// || p ~ /\/$/ || p ~ /\/\//) return 0
    n = split(p, arr, "/")
    if (n < 1) return 0
    for (i = 1; i <= n; i++) {
      if (arr[i] == "." || arr[i] == "..") return 0
      if (arr[i] !~ /^[A-Za-z0-9._][A-Za-z0-9._-]*$/) return 0
    }
    return 1
  }
  {
    if (NF != 3) { bad("ip_ignore 字段数 " NF "（预期 3）"); next }
    if (!pathok($1)) { bad("目标文件路径不合预期（目标根相对多段路径，禁前导斜杠、.. 段与斜杠异常）: " $1); next }
    if ($2 == "" || $2 ~ /[[:space:]]/ || $2 ~ /^[!#]/) { bad("忽略模式不合预期（非空、无空白、非注释或否定前缀）: " $2); next }
    if ($3 == "") { bad("ip_ignore 缺说明"); next }
    key = $1 SUBSEP $2
    if (key in iseen) { bad("(忽略目标,模式) 跨行重复: " $1 " " $2) } else { iseen[key] = 1 }
  }
  END { if (badn > 0) exit 1 }
' "$tmp_ignore") || true
if [ -n "$ip_ignore_bad" ]; then
  printf 'install: FAIL: 安装政策规则表忽略段不合预期: %s\n' "$rules_path" >&2
  printf '%s\n' "$ip_ignore_bad" >&2
  exit 2
fi
plan_ignore=$(cat "$tmp_ignore")

# ---- 参数解析（门控 flag 自规则表读取，引擎零门控专名）----

target=''
enabled=''
follow_lag=0
gate_flags=0
while [ $# -gt 0 ]; do
  case $1 in
    --target)
      [ $# -ge 2 ] || die2 '--target 缺值'
      if [ -n "$target" ]; then
        die2 '--target 重复给出'
      fi
      target=$2
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --follow-lag)
      follow_lag=1
      shift
      ;;
    *)
      hit=$(LC_ALL=C awk -F'\t' -v f="$1" '$2 == f { print $1 }' "$tmp_gates")
      if [ -z "$hit" ]; then
        usage >&2
        die2 "未知参数（未登记的门控 flag 或非法参数）: $1"
      fi
      case "$hit" in
        *"$NL"*) die2 "flag 命中多个门控（规则表 flag 重复）: $1" ;;
      esac
      gate_flags=$((gate_flags + 1))
      case " $enabled " in
        *" $hit "*) ;;
        *) enabled="$enabled $hit" ;;
      esac
      shift
      ;;
  esac
done
# 零门控开关＝全装：启用集合＝规则表登记的全部门控。
if [ "$gate_flags" -eq 0 ]; then
  enabled=$(LC_ALL=C awk -F'\t' 'BEGIN { ORS = " " } { print $1 }' "$tmp_gates")
  enabled=${enabled% }
fi
enabled=${enabled# }
# 全装判定（用于首装提示措辞）：启用集合与规则表全部门控一致才算全装。
all_gates_sorted=$(LC_ALL=C awk -F'\t' 'NF { print $1 }' "$tmp_gates" | LC_ALL=C sort)
enabled_sorted=$(printf '%s\n' "$enabled" | tr ' ' '\n' | LC_ALL=C sort)
full_install=0
if [ -n "$all_gates_sorted" ] && [ "$all_gates_sorted" = "$enabled_sorted" ]; then
  full_install=1
fi
# --target 缺省＝当前目录（空目录零参数安装即全装）。
if [ -z "$target" ]; then
  target=$(pwd)
fi

# ---- 包内误运行守卫与目标解析（fail-closed，exit 1）----

# worktree 自拒：站内
# 副本在主检出跑也拒、主检出副本在站内跑照常——安全边界随脚本走，换目录绕不过。
_it_self=$script_dir/$(basename "$0")
while [ -L "$_it_self" ]; do
  _it_link=$(readlink "$_it_self") || break
  case $_it_link in
    /*) _it_self=$_it_link ;;
    *) _it_self=$(dirname "$_it_self")/$_it_link ;;
  esac
done
_it_dir=$(CDPATH='' cd -P "$(dirname "$_it_self")" 2>/dev/null && pwd) || _it_dir=''
if [ -n "$_it_dir" ]; then
  _it_gd=$(git -C "$_it_dir" rev-parse --absolute-git-dir 2>/dev/null) || _it_gd=''
fi
if [ -n "${_it_gd:-}" ]; then
  _it_gcd=$(git -C "$_it_dir" rev-parse --git-common-dir 2>/dev/null) || _it_gcd=''
  if [ -n "$_it_gcd" ]; then
    case $_it_gcd in
      /*) ;;
      *) _it_gcd=$(CDPATH='' cd -P "$_it_dir/$_it_gcd" && pwd) ;;
    esac
    if [ "$_it_gd" != "$_it_gcd" ]; then
      die1 "worktree 自拒：本脚本位于链接 worktree（脚本位置 ${_it_dir}，git-dir ${_it_gd} ≠ common-dir ${_it_gcd}）。安装属 main-only 动作（R-DP-036）：站内副本一律拒跑，包基线须由主检出副本提供——判定看脚本自身位置，换工作目录绕不过。"
    fi
  fi
fi

[ -d "$target" ] || die1 "目标目录不存在: $target"
target_abs=$(CDPATH='' cd -P "$target" && pwd) || die1 "目标目录不可进入: $target"
# 包内误运行守卫：拦自写自毁三场景（target 即包根本体／target＝本脚本所在目录／
# target 落位目录＝本脚本所在目录）。
if [ -e "$target_abs/SKILL.md" ]; then
  die1 "包内误运行守卫：目标含裸 SKILL.md（疑似包根本体）: $target_abs"
fi
if [ "$target_abs" = "$script_dir" ]; then
  die1 "包内误运行守卫：目标为本脚本所在目录: $target_abs"
fi
_it_dst=$(CDPATH='' cd -P "$target_abs/$scripts_dir_rel" 2>/dev/null && pwd) || _it_dst=''
if [ -n "$_it_dst" ] && [ "$_it_dst" = "$script_dir" ]; then
  die1 "包内误运行守卫：目标落位目录即本脚本所在目录（复制源＝目的地，自写复制基线）: $target_abs/$scripts_dir_rel"
fi

lock_rel="${scripts_dir_rel}/.install-state"
lock_path="$target_abs/$lock_rel"
lock_enabled=0
lock_disable_reason=''
if sha256_probe; then
  lock_enabled=1
else
  lock_disable_reason='no-tool'
fi
install_date=$(date +%Y-%m-%d)
install_lag_repo=$target_abs
dst_dir="$target_abs/${scripts_dir_rel}"

# ---- 复制集合选取（按启用门控取行，按文件路径/落位路径去重）----

plan=$(LC_ALL=C awk -F'\t' -v en="$enabled" '
  BEGIN {
    n = split(en, ev, " ")
    for (i = 1; i <= n; i++) on[ev[i]] = 1
  }
  {
    if ($3 in on) {
      if (!($1 in sel)) { sel[$1] = 1; ord[++k] = $1; lc[$1] = $2; hit[$1] = $3; note[$1] = $4 }
      else hit[$1] = hit[$1] " " $3
    }
  }
  END {
    for (i = 1; i <= k; i++) printf "%s\t%s\t%s\t%s\n", ord[i], lc[ord[i]], hit[ord[i]], note[ord[i]]
  }
' "$tmp_rows")
[ -n "$plan" ] || die1 '启用门控未选中任何文件（规则表与门控状态不一致）——fail-closed'

plan_data=$(LC_ALL=C awk -F'\t' -v en="$enabled" '
  BEGIN {
    n = split(en, ev, " ")
    for (i = 1; i <= n; i++) on[ev[i]] = 1
  }
  {
    if ($4 in on) {
      if (!($1 in sel)) { sel[$1] = 1; ord[++k] = $1; tg[$1] = $2; lc[$1] = $3; hit[$1] = $4; note[$1] = $5 }
      else hit[$1] = hit[$1] " " $4
    }
  }
  END {
    for (i = 1; i <= k; i++) printf "%s\t%s\t%s\t%s\t%s\n", ord[i], tg[ord[i]], lc[ord[i]], hit[ord[i]], note[ord[i]]
  }
' "$tmp_data")

plan_scaffold=$(LC_ALL=C awk -F'\t' -v en="$enabled" '
  BEGIN {
    n = split(en, ev, " ")
    for (i = 1; i <= n; i++) on[ev[i]] = 1
  }
  {
    if ($3 in on) {
      if (!($2 in sel)) { sel[$2] = 1; ord[++k] = $2; src[$2] = $1; hit[$2] = $3; note[$2] = $4 }
      else hit[$2] = hit[$2] " " $3
    }
  }
  END {
    for (i = 1; i <= k; i++) printf "%s\t%s\t%s\t%s\n", ord[i], src[ord[i]], hit[ord[i]], note[ord[i]]
  }
' "$tmp_scaffold")

n_scripts=$(printf '%s\n' "$plan" | LC_ALL=C awk 'NF { n++ } END { print n + 0 }')
n_data=$(printf '%s\n' "$plan_data" | LC_ALL=C awk 'NF { n++ } END { print n + 0 }')
n_scaffold=$(printf '%s\n' "$plan_scaffold" | LC_ALL=C awk 'NF { n++ } END { print n + 0 }')
n_total=$((n_scripts + n_data + n_scaffold))

# ---- 预检（先于任何写入：源缺失／目标路径形态／目标目录可写性；失败指名并零半套）----
# --follow-lag：已存在且与基线不一致的目标件逐件查锁三条件，放行件记入 tmp_lag

missing_src=''
nonfile=''
lag_conflict=''
prefail=''
pre_existing=0
sep='
'
if [ "$follow_lag" -eq 1 ] && [ -f "$lock_path" ]; then
  install_lock_state=$(install_parse_lock "$lock_path" "$tmp_lock_old")
fi
# install_ignore_present <文件> <模式>：该文件是否已有等价忽略行（去注释、首斜杠、尾 /*、尾 / 后比较）。
install_ignore_present() {
  LC_ALL=C awk -v p="$2" '
    BEGIN { q = p; sub(/^\//, "", q); sub(/\/\*$/, "", q); sub(/\/$/, "", q) }
    {
      line = $0
      sub(/\r$/, "", line)
      sub(/^[ \t]+/, "", line); sub(/[ \t]+$/, "", line)
      if (line == "" || line ~ /^#/) next
      sub(/^\//, "", line); sub(/\/\*$/, "", line); sub(/\/$/, "", line)
      if (line == q) found = 1
    }
    END { exit(found ? 0 : 1) }
  ' "$1"
}

# install_ignore_eol <文件>：既有忽略文件的追加行尾；混合时按主流行尾、平票取最后行尾，
# 结果加 mixed- 前缀供调用方提示。
install_ignore_eol() {
  _ie_lf=$(LC_ALL=C tr -cd '\012' < "$1" | wc -c | tr -d ' ')
  _ie_cr=$(LC_ALL=C tr -cd '\015' < "$1" | wc -c | tr -d ' ')
  if [ "$_ie_lf" -eq 0 ] || [ "$_ie_cr" -eq 0 ]; then
    printf 'lf\n'
  elif [ "$_ie_cr" -ge "$_ie_lf" ]; then
    printf 'crlf\n'
  elif [ $((_ie_lf - _ie_cr)) -gt "$_ie_cr" ]; then
    printf 'mixed-lf\n'
  elif [ $((_ie_lf - _ie_cr)) -lt "$_ie_cr" ]; then
    printf 'mixed-crlf\n'
  else
    _ie_last=$(LC_ALL=C od -An -v -t x1 "$1" | LC_ALL=C awk '
      { for (i = 1; i <= NF; i++) { if ($i == "0a") last = (prev == "0d") ? "crlf" : "lf"; prev = $i } }
      END { print (last == "" ? "lf" : last) }
    ')
    printf 'mixed-%s\n' "$_ie_last"
  fi
}

# 记录需要写入的目标目录（dir<TAB>样件相对路径），供写探测去重。
writedirs=''
install_need_dir() {
  _nd_dir=$1
  _nd_sample=$2
  case "$writedirs" in
    *"$_nd_dir$TAB"*) : ;;
    *) writedirs="$writedirs$_nd_dir$TAB$_nd_sample$NL" ;;
  esac
}
oldifs=$IFS
IFS=$NL
for row in $plan; do
  IFS=$oldifs
  p=${row%%"$TAB"*}
  base=${p##*/}
  src="$script_dir/$base"
  dst="$target_abs/${scripts_dir_rel}/$base"
  rel="${scripts_dir_rel}/$base"
  if [ ! -f "$src" ]; then
    missing_src="$missing_src$sep  - ${p}（包内缺失: ${src}；处置建议：重拉/重装技能包后重跑）"
  fi
  if [ -L "$dst" ] || { [ -e "$dst" ] && [ ! -f "$dst" ]; }; then
    nonfile="$nonfile$sep  - ${rel}（目标同名路径不是普通文件；处置建议：移走该路径后重跑，本次零写入）"
  elif [ -e "$dst" ]; then
    pre_existing=1
    if ! cmp -s "$src" "$dst"; then
      if [ "$follow_lag" -eq 1 ]; then
        _verdict=$(install_lag_verdict "$rel" "$dst" "$tmp_lock_old")
        if [ "$_verdict" = 'OK' ]; then
          printf '%s\n' "$rel" >> "$tmp_lag"
        else
          lag_conflict="$lag_conflict$sep  - ${base}（${_verdict}；处置建议：先 reconcile 该件或去掉 --follow-lag 重跑）"
        fi
      fi
      install_need_dir "$dst_dir" "$rel"
    fi
  else
    install_need_dir "$(dirname "$dst")" "$rel"
  fi
done
IFS=$NL
for row in $plan_data; do
  IFS=$oldifs
  p=${row%%"$TAB"*}
  rest=${row#*"$TAB"}
  tgt=${rest%%"$TAB"*}
  src="$pkg_root_dir/${p#agent-up/}"
  dst="$target_abs/$tgt"
  if [ ! -f "$src" ]; then
    missing_src="$missing_src$sep  - ${p}（包内缺失: ${src}；处置建议：重拉/重装技能包后重跑）"
  fi
  if [ -L "$dst" ] || { [ -e "$dst" ] && [ ! -f "$dst" ]; }; then
    nonfile="$nonfile$sep  - ${tgt}（目标同名路径不是普通文件；处置建议：移走该路径后重跑，本次零写入）"
  elif [ -e "$dst" ]; then
    pre_existing=1
    if ! cmp -s "$src" "$dst"; then
      if [ "$follow_lag" -eq 1 ]; then
        _verdict=$(install_lag_verdict "$tgt" "$dst" "$tmp_lock_old")
        if [ "$_verdict" = 'OK' ]; then
          printf '%s\n' "$tgt" >> "$tmp_lag"
        else
          lag_conflict="$lag_conflict$sep  - ${tgt}（${_verdict}；处置建议：先 reconcile 该件或去掉 --follow-lag 重跑）"
        fi
      fi
      install_need_dir "$dst_dir" "$tgt"
    fi
  else
    install_need_dir "$(dirname "$dst")" "$tgt"
  fi
done
IFS=$NL
for row in $plan_scaffold; do
  IFS=$oldifs
  tgt=${row%%"$TAB"*}
  rest=${row#*"$TAB"}
  p=${rest%%"$TAB"*}
  src="$pkg_root_dir/${p#agent-up/}"
  dst="$target_abs/$tgt"
  if [ ! -f "$src" ]; then
    missing_src="$missing_src$sep  - ${p}（包内缺失: ${src}；处置建议：重拉/重装技能包后重跑）"
  fi
  if [ -L "$dst" ] || { [ -e "$dst" ] && [ ! -f "$dst" ]; }; then
    nonfile="$nonfile$sep  - ${tgt}（目标同名路径不是普通文件；处置建议：移走该路径后重跑，本次零写入）"
  elif [ -e "$dst" ]; then
    pre_existing=1
  else
    install_need_dir "$(dirname "$dst")" "$tgt"
  fi
done
IFS=$NL
for row in $plan_ignore; do
  IFS=$oldifs
  tgt=${row%%"$TAB"*}
  pat=${row#*"$TAB"}
  pat=${pat%%"$TAB"*}
  dst="$target_abs/$tgt"
  if [ -L "$dst" ] || { [ -e "$dst" ] && [ ! -f "$dst" ]; }; then
    nonfile="$nonfile$sep  - ${tgt}（目标同名路径不是普通文件；处置建议：移走该路径后重跑，本次零写入）"
  elif [ -e "$dst" ]; then
    if ! install_ignore_present "$dst" "$pat"; then
      printf '%s\t%s\n' "$tgt" "$pat" >> "$tmp_ignore_need"
      install_need_dir "$(dirname "$dst")" "$tgt"
    fi
  else
    printf '%s\t%s\n' "$tgt" "$pat" >> "$tmp_ignore_need"
    install_need_dir "$(dirname "$dst")" "$tgt"
  fi
done
IFS=$oldifs
if [ -f "$lock_path" ]; then
  pre_existing=1
fi
if [ -n "$missing_src" ]; then
  die1 "复制源缺失（fail-closed，零半套）:$missing_src"
fi
if [ -n "$nonfile" ]; then
  die1 "目标同名路径不是普通文件（fail-closed，零半套）:$nonfile"
fi
if [ -n "$lag_conflict" ]; then
  die1 "装机指纹锁放行不成立（--follow-lag 写面 fail-closed，零覆盖零半套）:$lag_conflict"
fi
# 写探测：对每个将写入的目录（或其最近的已存在祖先）做一次临时件创建与删除；失败即
# 指名受影响样件与目录、给处置建议，零写入（探测件创建后立即删除，不留任何安装件）。
IFS=$NL
for wd_row in $writedirs; do
  IFS=$oldifs
  [ -n "$wd_row" ] || continue
  wd_dir=${wd_row%%"$TAB"*}
  wd_sample=${wd_row#*"$TAB"}
  _wd_probe=$wd_dir
  while [ -n "$_wd_probe" ] && [ ! -e "$_wd_probe" ]; do
    _wd_probe=$(dirname "$_wd_probe")
  done
  if [ -z "$_wd_probe" ] || [ ! -d "$_wd_probe" ] || [ ! -w "$_wd_probe" ]; then
    prefail="$prefail$sep  - ${wd_sample}（目标目录不可写: ${wd_dir}；处置建议：修正目录权限后重跑，本次零写入）"
    continue
  fi
  if ! _wd_touch=$(mktemp "$_wd_probe/.install-write-probe.XXXXXX" 2>/dev/null); then
    prefail="$prefail$sep  - ${wd_sample}（目标目录不可写: ${wd_dir}；处置建议：修正目录权限后重跑，本次零写入）"
    continue
  fi
  rm -f "$_wd_touch"
done
IFS=$oldifs
if [ -n "$prefail" ]; then
  die1 "目标目录不可写（fail-closed，零半套）:$prefail"
fi

first_install=0
if [ "$pre_existing" -eq 0 ]; then
  first_install=1
fi

# ---- 复制与逐件 cmp 核验（新件复制、跟新件覆盖、保留件备份后不动；失败回滚零半套）----

dst_dir="$target_abs/${scripts_dir_rel}"
created_scripts=0
copied=0
skipped=0
copied_data=0
skipped_data=0
updated=0
preserved=0
scaffold_copied=0
scaffold_skipped=0
mode_fixed=0
stamp=$(date -u +%Y%m%dT%H%M%SZ)
backup_root_rel="${scripts_dir_rel}/.install-backup/${stamp}"
backup_dir="$target_abs/$backup_root_rel"
changes_root_rel="${scripts_dir_rel}/.install-changes"
changes_file="$target_abs/$changes_root_rel/${stamp}.txt"
changes_file_rel="${changes_root_rel}/${stamp}.txt"
backup_used=0

# ---- 权限位：install_mode_of <件> 打印八进制权限位（3/4 位），探测不出返回 1（调用方按「不动」处理）----
# 探测序：GNU stat -c → BSD stat -f → ls -ld 逐位折算（遇 setuid/setgid/sticky 即放弃；临时件 0600 不外泄）
install_mode_of() {
  _mo_v=''
  if _mo_v=$(stat -c '%a' "$1" 2>/dev/null) && [ -n "$_mo_v" ]; then
    :
  elif _mo_v=$(stat -f '%Lp' "$1" 2>/dev/null) && [ -n "$_mo_v" ]; then
    :
  else
    # shellcheck disable=SC2016,SC2012  # awk 须单引号防 $1 展开；只取 ls -ld 首行首字段权限位（与文件名形态无关），stat 的 GNU/BSD 两级已覆盖主路径、此为第三级兜底，异常形态一律放弃不猜
    _mo_v=$(LC_ALL=C ls -ld "$1" 2>/dev/null | LC_ALL=C awk '
      function tri(s,   i, c, v, b) {
        v = 0
        for (i = 1; i <= 3; i++) {
          c = substr(s, i, 1)
          if (c == "r") b = 4
          else if (c == "w") b = 2
          else if (c == "x") b = 1
          else if (c == "-") b = 0
          else return -1
          v = v * 8 + b
        }
        return v
      }
      NR == 1 {
        p = substr($1, 2, 9)
        if (length(p) != 9) exit 1
        u = tri(substr(p, 1, 3)); g = tri(substr(p, 4, 3)); o = tri(substr(p, 7, 3))
        if (u < 0 || g < 0 || o < 0) exit 1
        printf "%d%d%d\n", u, g, o
      }
    ') || return 1
  fi
  case $_mo_v in
    ''|*[!0-7]*) return 1 ;;
  esac
  [ "${#_mo_v}" -ge 3 ] && [ "${#_mo_v}" -le 4 ] || return 1
  printf '%s\n' "$_mo_v"
}

# install_sync_mode <源件> <目标件> <目标相对键>：内容一致件权限位按源件对齐（存量 0600
# 修复点：install_put 够不到 cmp 相同的 skip 分支）。返回 0 已对齐／1 不动／2 chmod 被拒。
install_sync_mode() {
  if ! _sm_want=$(install_mode_of "$1"); then
    printf 'install: NOTE: 源件权限位不可判定（%s）——该件权限位保持现状，未按源件对齐\n' "$3"
    return 1
  fi
  _sm_have=$(install_mode_of "$2") || return 1
  if [ "$_sm_want" = "$_sm_have" ]; then
    return 1
  fi
  chmod "$_sm_want" "$2" 2>/dev/null || return 2
  _sm_from=$_sm_have
  _sm_to=$_sm_want
  printf '%s|%s|%s\n' "$3" "$_sm_have" "$_sm_want" >> "$tmp_modes"
  return 0
}

install_put() {
  _ip_d=$(dirname "$2")
  _ip_t=$(mktemp "$_ip_d/.install-copy.XXXXXX" 2>/dev/null) || return 1
  if cp "$1" "$_ip_t" && cmp -s "$1" "$_ip_t"; then
    # 临时件由 mktemp 建为 0600：落位前按源件权限位对齐（umask 077 亦成立）。
    if _ip_m=$(install_mode_of "$1"); then
      if ! chmod "$_ip_m" "$_ip_t" 2>/dev/null; then
        rm -f "$_ip_t"
        return 1
      fi
    else
      printf 'install: NOTE: 源件权限位不可判定（%s）——该件落位权限位未按源件对齐\n' "$1"
    fi
    if mv -f "$_ip_t" "$2"; then
      return 0
    fi
  fi
  rm -f "$_ip_t"
  return 1
}

install_backup() {
  _ib_dst="$backup_dir/$1"
  mkdir -p "$(dirname "$_ib_dst")" || return 1
  cp -p "$target_abs/$1" "$_ib_dst" || return 1
  backup_used=1
  return 0
}

install_rollback() {
  if [ -s "$tmp_created" ]; then
    while IFS= read -r _rbc; do
      [ -n "$_rbc" ] && rm -f "$target_abs/$_rbc"
    done < "$tmp_created"
  fi
  if [ -s "$tmp_replaced" ]; then
    while IFS='|' read -r _rbr _rbk; do
      [ -n "$_rbr" ] && cp -p "$_rbk" "$target_abs/$_rbr" 2>/dev/null || :
    done < "$tmp_replaced"
  fi
  if [ -s "$tmp_modes" ]; then
    while IFS='|' read -r _rbm _rbo _rbn; do
      [ -n "$_rbm" ] && chmod "$_rbo" "$target_abs/$_rbm" 2>/dev/null || :
    done < "$tmp_modes"
  fi
}

install_fail() {
  install_rollback
  die1 "复制失败（fail-closed，本次已回滚、其余件未动——零半套）: $1（原因: $2；处置建议: 修正该件/目标后重跑）"
}

if [ ! -d "$dst_dir" ]; then
  mkdir -p "$dst_dir" || die1 "目标落位目录创建失败: $dst_dir"
  created_scripts=1
fi

IFS=$NL
for row in $plan; do
  IFS=$oldifs
  p=${row%%"$TAB"*}
  rest=${row#*"$TAB"}
  lc=${rest%%"$TAB"*}
  rest=${rest#*"$TAB"}
  gates=${rest%%"$TAB"*}
  note=${rest##*"$TAB"}
  base=${p##*/}
  src="$script_dir/$base"
  dst="$dst_dir/$base"
  rel="${scripts_dir_rel}/${base}"
  if [ -e "$dst" ]; then
    if cmp -s "$src" "$dst"; then
      skipped=$((skipped + 1))
      # 内容一致的存量件：权限位按源件对齐（存量 0600 修复点；只改权限位，不动内容）。
      _sm_rc=0
      install_sync_mode "$src" "$dst" "$rel" || _sm_rc=$?
      if [ "$_sm_rc" -eq 0 ]; then
        mode_fixed=$((mode_fixed + 1))
        printf 'install: MODE-FIX: %s（内容一致；权限位 %s -> %s 按源件对齐）\n' "$rel" "$_sm_from" "$_sm_to"
        printf '权限\t%s\t%s -> %s\n' "$rel" "$_sm_from" "$_sm_to" >> "$tmp_changes"
      elif [ "$_sm_rc" -eq 2 ]; then
        install_fail "$rel" "权限位按源件对齐失败（chmod 被拒；包内基线 ${p}）"
      fi
      # 幂等跳过件在「本次确有写入」的锁写轮次中一并记指纹（锁丢失/损坏时可借任一
      # 变更轮重建全集记录；零变化轮次不进锁写段，见下方零变化提前返回）。
      if [ "$lock_enabled" -eq 1 ]; then
        if _fp=$(sha256_of "$src"); then
          printf '%s\t%s\t%s\t%s\n' 'sha256' "$rel" "$_fp" "$install_date" >> "$tmp_lock_new"
        else
          lock_enabled=0
          lock_disable_reason='hash-fail'
        fi
      fi
    elif [ "$follow_lag" -eq 1 ] && grep -Fxq "$rel" "$tmp_lag"; then
      if ! install_backup "$rel"; then
        install_fail "$rel" "跟新前备份原文件失败（备份目录 ${backup_root_rel}）"
      fi
      printf '%s\n' "$rel|$backup_dir/$rel" >> "$tmp_replaced"
      if ! install_put "$src" "$dst"; then
        install_fail "$rel" "复制或 cmp 核验失败（包内基线 ${p}）"
      fi
      printf 'install: FOLLOW-LAG: %s（滞后件跟新：装机指纹一致，原文件已备份: %s；覆盖为包新基线）\n' "$base" "$backup_root_rel/$rel"
      updated=$((updated + 1))
      printf '%s\n' "$row" >> "$tmp_copied"
      printf '跟新\t%s\t备份\t%s\n' "$rel" "$backup_root_rel/$rel" >> "$tmp_changes"
      if [ "$lock_enabled" -eq 1 ]; then
        if _fp=$(sha256_of "$src"); then
          printf '%s\t%s\t%s\t%s\n' 'sha256' "$rel" "$_fp" "$install_date" >> "$tmp_lock_new"
        else
          lock_enabled=0
          lock_disable_reason='hash-fail'
        fi
      fi
    else
      if ! install_backup "$rel"; then
        install_fail "$rel" "保留件备份原文件失败（备份目录 ${backup_root_rel}）"
      fi
      printf 'install: 保留: %s（与包内基线不同；未覆盖；原文件已备份: %s）\n' "$rel" "$backup_root_rel/$rel"
      preserved=$((preserved + 1))
      printf '保留\t%s\t备份\t%s\n' "$rel" "$backup_root_rel/$rel" >> "$tmp_changes"
    fi
  else
    if ! install_put "$src" "$dst"; then
      install_fail "$rel" "复制或 cmp 核验失败（包内基线 ${p}）"
    fi
    printf '%s\n' "$rel" >> "$tmp_created"
    printf 'install: OK: %s -> %s（lifecycle %s；门控 %s；%s）\n' "$p" "$dst" "$lc" "$gates" "$note"
    printf '%s\n' "$row" >> "$tmp_copied"
    printf '新增\t%s\n' "$rel" >> "$tmp_changes"
    copied=$((copied + 1))
    if [ "$lock_enabled" -eq 1 ]; then
      if _fp=$(sha256_of "$src"); then
        printf '%s\t%s\t%s\t%s\n' 'sha256' "$rel" "$_fp" "$install_date" >> "$tmp_lock_new"
      else
        lock_enabled=0
        lock_disable_reason='hash-fail'
      fi
    fi
  fi
done

# 数据件复制与逐件 cmp 核验（安装后运行时依赖闭包）。
IFS=$NL
for row in $plan_data; do
  IFS=$oldifs
  p=${row%%"$TAB"*}
  rest=${row#*"$TAB"}
  tgt=${rest%%"$TAB"*}
  rest=${rest#*"$TAB"}
  lc=${rest%%"$TAB"*}
  rest=${rest#*"$TAB"}
  gates=${rest%%"$TAB"*}
  note=${rest##*"$TAB"}
  src="$pkg_root_dir/${p#agent-up/}"
  dst="$target_abs/$tgt"
  dst_parent=$(dirname "$dst")
  if [ ! -d "$dst_parent" ]; then
    mkdir -p "$dst_parent" || install_fail "$tgt" "目标数据目录创建失败: $dst_parent"
    printf 'install: NOTE: %s 为本脚本新建（数据目录，无 README 生成义务）\n' "$dst_parent"
  fi
  if [ -e "$dst" ]; then
    if cmp -s "$src" "$dst"; then
      skipped_data=$((skipped_data + 1))
      # 数据件同款：内容一致的存量件权限位按源件对齐（只改权限位，不动内容）。
      _sm_rc=0
      install_sync_mode "$src" "$dst" "$tgt" || _sm_rc=$?
      if [ "$_sm_rc" -eq 0 ]; then
        mode_fixed=$((mode_fixed + 1))
        printf 'install: MODE-FIX: %s（内容一致；权限位 %s -> %s 按源件对齐）\n' "$tgt" "$_sm_from" "$_sm_to"
        printf '权限\t%s\t%s -> %s\n' "$tgt" "$_sm_from" "$_sm_to" >> "$tmp_changes"
      elif [ "$_sm_rc" -eq 2 ]; then
        install_fail "$tgt" "权限位按源件对齐失败（chmod 被拒；包内基线 ${p}）"
      fi
      if [ "$lock_enabled" -eq 1 ]; then
        if _fp=$(sha256_of "$src"); then
          printf '%s\t%s\t%s\t%s\n' 'sha256' "$tgt" "$_fp" "$install_date" >> "$tmp_lock_new"
        else
          lock_enabled=0
          lock_disable_reason='hash-fail'
        fi
      fi
    elif [ "$follow_lag" -eq 1 ] && grep -Fxq "$tgt" "$tmp_lag"; then
      if ! install_backup "$tgt"; then
        install_fail "$tgt" "跟新前备份原文件失败（备份目录 ${backup_root_rel}）"
      fi
      printf '%s\n' "$tgt|$backup_dir/$tgt" >> "$tmp_replaced"
      if ! install_put "$src" "$dst"; then
        install_fail "$tgt" "复制或 cmp 核验失败（包内基线 ${p}）"
      fi
      printf 'install: FOLLOW-LAG: %s（滞后件跟新：装机指纹一致，原文件已备份: %s；覆盖为包新基线）\n' "$tgt" "$backup_root_rel/$tgt"
      updated=$((updated + 1))
      printf '%s\n' "$row" >> "$tmp_data_copied"
      printf '跟新\t%s\t备份\t%s\n' "$tgt" "$backup_root_rel/$tgt" >> "$tmp_changes"
      if [ "$lock_enabled" -eq 1 ]; then
        if _fp=$(sha256_of "$src"); then
          printf '%s\t%s\t%s\t%s\n' 'sha256' "$tgt" "$_fp" "$install_date" >> "$tmp_lock_new"
        else
          lock_enabled=0
          lock_disable_reason='hash-fail'
        fi
      fi
    else
      if ! install_backup "$tgt"; then
        install_fail "$tgt" "保留件备份原文件失败（备份目录 ${backup_root_rel}）"
      fi
      printf 'install: 保留: %s（与包内基线不同；未覆盖；原文件已备份: %s）\n' "$tgt" "$backup_root_rel/$tgt"
      preserved=$((preserved + 1))
      printf '保留\t%s\t备份\t%s\n' "$tgt" "$backup_root_rel/$tgt" >> "$tmp_changes"
    fi
  else
    if ! install_put "$src" "$dst"; then
      install_fail "$tgt" "复制或 cmp 核验失败（包内基线 ${p}）"
    fi
    printf '%s\n' "$tgt" >> "$tmp_created"
    printf 'install: OK: %s -> %s（数据件，lifecycle %s；门控 %s；%s）\n' "$p" "$dst" "$lc" "$gates" "$note"
    printf '%s\n' "$row" >> "$tmp_data_copied"
    printf '新增\t%s\n' "$tgt" >> "$tmp_changes"
    copied_data=$((copied_data + 1))
    if [ "$lock_enabled" -eq 1 ]; then
      if _fp=$(sha256_of "$src"); then
        printf '%s\t%s\t%s\t%s\n' 'sha256' "$tgt" "$_fp" "$install_date" >> "$tmp_lock_new"
      else
        lock_enabled=0
        lock_disable_reason='hash-fail'
      fi
    fi
  fi
done

# 脚手架件：缺失才从模板补位；已存在即跳过，绝不重写、不合并（无内容比较、无备份）。
IFS=$NL
for row in $plan_scaffold; do
  IFS=$oldifs
  tgt=${row%%"$TAB"*}
  rest=${row#*"$TAB"}
  p=${rest%%"$TAB"*}
  rest=${rest#*"$TAB"}
  gates=${rest%%"$TAB"*}
  note=${rest##*"$TAB"}
  src="$pkg_root_dir/${p#agent-up/}"
  dst="$target_abs/$tgt"
  dst_parent=$(dirname "$dst")
  if [ -e "$dst" ]; then
    scaffold_skipped=$((scaffold_skipped + 1))
  else
    if [ ! -d "$dst_parent" ]; then
      mkdir -p "$dst_parent" || install_fail "$tgt" "目标脚手架目录创建失败: $dst_parent"
      printf 'install: NOTE: %s 为本脚本新建（脚手架目录）\n' "$dst_parent"
    fi
    if ! install_put "$src" "$dst"; then
      install_fail "$tgt" "脚手架件复制或 cmp 核验失败（模板 ${p}）"
    fi
    printf '%s\n' "$tgt" >> "$tmp_created"
    printf 'install: OK: %s -> %s（脚手架件；存在即跳过语义；门控 %s；%s）\n' "$p" "$dst" "$gates" "$note"
    printf '新增\t%s\n' "$tgt" >> "$tmp_changes"
    scaffold_copied=$((scaffold_copied + 1))
  fi
done
IFS=$oldifs

# 忽略项补缺：先写同目录临时件再原子替换；新建文件与追加文件都保持原内容字节。
ignore_written=0
while IFS="$TAB" read -r tgt pat; do
  dst="$target_abs/$tgt"
  _ig_new=0
  _ig_eol='lf'
  if [ -f "$dst" ]; then
    if install_ignore_present "$dst" "$pat"; then
      continue
    fi
    _ig_eol=$(install_ignore_eol "$dst") || _ig_eol='lf'
    case $_ig_eol in
      mixed-crlf) printf 'install: NOTE: %s 行尾混合，按主流行尾（平票取末行）CRLF 追加忽略行\n' "$tgt" ;;
      mixed-lf) printf 'install: NOTE: %s 行尾混合，按主流行尾（平票取末行）LF 追加忽略行\n' "$tgt" ;;
    esac
  else
    _ig_new=1
  fi
  _ig_cr=''
  case $_ig_eol in
    crlf|mixed-crlf) _ig_cr=$(printf '\r') ;;
  esac
  _ig_tmp=$(mktemp "$(dirname "$dst")/.install-ignore.XXXXXX" 2>/dev/null) || install_fail "$tgt" '忽略项临时件创建失败'
  if [ -f "$dst" ] && ! cp -p "$dst" "$_ig_tmp"; then
    rm -f "$_ig_tmp"
    install_fail "$tgt" '忽略项原文件复制失败'
  fi
  _ig_last=''
  if [ -s "$_ig_tmp" ]; then
    _ig_last=$(tail -c 1 "$_ig_tmp")
  fi
  if [ -n "$_ig_last" ]; then
    _ig_fill=''
    if [ -n "$_ig_cr" ] && [ "$_ig_last" != "$_ig_cr" ]; then
      _ig_fill=$_ig_cr
    fi
    if ! printf '%s\n' "$_ig_fill" >> "$_ig_tmp"; then
      rm -f "$_ig_tmp"
      install_fail "$tgt" '忽略项结尾换行补齐失败'
    fi
  fi
  if ! printf '%s%s\n' "$pat" "$_ig_cr" >> "$_ig_tmp"; then
    rm -f "$_ig_tmp"
    install_fail "$tgt" '忽略项追加失败'
  fi
  if [ "$_ig_new" -eq 1 ]; then
    _ig_umask=$(umask)
    chmod "$(printf '%o' "$((0666 & ~(0$_ig_umask)))")" "$_ig_tmp" 2>/dev/null || :
  fi
  if ! mv -f "$_ig_tmp" "$dst"; then
    rm -f "$_ig_tmp"
    install_fail "$tgt" '忽略项原子落盘失败'
  fi
  if [ "$_ig_new" -eq 1 ]; then
    printf '%s\n' "$tgt" >> "$tmp_created"
  fi
  printf 'install: 忽略项: %s 追加 %s（只追加，既有内容逐字节保留）\n' "$tgt" "$pat"
  printf '忽略\t%s\t%s\n' "$tgt" "$pat" >> "$tmp_changes"
  ignore_written=$((ignore_written + 1))
done < "$tmp_ignore_need"

# 脚手架段全部被跳过时，若 dh 目录先前不存在，不额外创建（零写入语义）。

if [ $((copied + copied_data + updated + preserved + scaffold_copied + ignore_written + mode_fixed)) -eq 0 ]; then
  printf 'install: 无变化：%s 件均已在位（能力件与包内基线一致，脚手架件存在即跳过），未写入任何文件。\n' "$n_total"
  exit 0
fi

if [ "$created_scripts" -eq 1 ]; then
  printf "install: NOTE: %s 为本脚本新建——目录索引 %s 由脚手架件随安装补位（存在即跳过）\n" "$dst_dir" "$scripts_readme_rel"
fi

# ---- 变更清单（升级运行留档；首装不写）----
changes_written=0
if [ "$first_install" -eq 0 ] && [ -s "$tmp_changes" ]; then
  if mkdir -p "$target_abs/$changes_root_rel" 2>/dev/null; then
    {
      printf '# install 变更清单 %s（新增 %s、跟新 %s、保留 %s、忽略 %s；备份目录 %s）\n' \
        "$stamp" "$((copied + copied_data + scaffold_copied))" "$updated" "$preserved" "$ignore_written" "$backup_root_rel"
      cat "$tmp_changes"
    } > "$changes_file" 2>/dev/null && changes_written=1
  fi
  if [ "$changes_written" -eq 0 ]; then
    printf 'install: NOTE: 变更清单写入失败（%s）——不影响安装结果\n' "$changes_file_rel"
  fi
fi

# ---- 装机指纹锁合并写入（仅实际装入/跟新内容时；零变化重装不写锁）----
lock_write_done=0
if [ $((copied + copied_data + updated)) -gt 0 ]; then
  if [ "$lock_enabled" -eq 1 ]; then
    if [ -f "$lock_path" ]; then
      install_lock_state=$(install_parse_lock "$lock_path" "$tmp_lock_old")
      case $install_lock_state in
        legal) : ;;
        badline)
          printf 'install: NOTE: 既有装机指纹锁含不合法行（fail-soft：坏行已丢弃，合法记录保留合并）\n'
          ;;
        *)
          printf 'install: NOTE: 既有装机指纹锁不可解析（本次重建为合法内容）\n'
          : > "$tmp_lock_old"
          ;;
      esac
    fi
    lock_stage=$(mktemp "$dst_dir/.install-state.XXXXXX") || lock_stage=''
    if [ -n "$lock_stage" ]; then
      # shellcheck disable=SC2016  # awk 程序刻意单引号形态：程序内 $2 等禁 shell 展开（形态必需非缺陷）
      if LC_ALL=C awk -F'\t' 'NR == FNR { new[$2] = 1; print; next } !($2 in new) { print }' \
        "$tmp_lock_new" "$tmp_lock_old" > "$lock_stage"; then
        if mv -f "$lock_stage" "$lock_path"; then
          lock_write_done=1
          lock_stage=''
        else
          printf 'install: NOTE: 装机指纹锁原子落盘失败（mv）——锁不写，安装照常收尾\n'
        fi
      else
        printf 'install: NOTE: 装机指纹锁合并失败——锁不写，安装照常收尾\n'
      fi
    else
      printf 'install: NOTE: 装机指纹锁临时件创建失败——锁不写，安装照常收尾\n'
    fi
  elif [ "$lock_disable_reason" = 'no-tool' ]; then
    printf 'install: NOTE: 未找到可用 SHA-256 工具（sha256sum/shasum/cksum -a sha256/openssl 任一）——本次安装不写装机指纹锁（消费仓按缺锁现口径对账）\n'
  fi
fi

# 消费仓 artifacts.yaml 登记建议行（锁是消费仓运行时状态 Record；建议非动作）。
if [ "$lock_write_done" -eq 1 ] && [ $((copied + copied_data)) -gt 0 ]; then
  printf "install: 登记建议（消费仓自主登记面，建议非动作）: rules/implementation/scripts/.install-state: Record '装机指纹锁（install.sh 写入的运行时状态；勿手改；upgrade-check 三态对账依据）'\n"
fi

# ---- 登记建议块（每新复制件一行 artifacts.yaml 十三字段建议值；不代写目标治理文件）----

# 升级语境提示（升级一等流程②）：目标仓已落位同件或已有 delivery.rules ＝ 已治理仓，
# 新增模板的生成义务在此指路（引擎零模板专名——探测包内模板与目标文件存在性差）。
if [ -f "$target_abs/${scripts_dir_rel}/install-policy.rules" ] || [ -f "$target_abs/delivery.rules" ]; then
  if [ -f "$script_dir/../references/templates/delivery-rules.tmpl" ] && [ ! -f "$target_abs/delivery.rules" ]; then
    printf 'install: 升级提示: 本包含 delivery.rules 分发模板（references/templates/delivery-rules.tmpl）而目标仓尚无 delivery.rules——按模板生成到仓根（锚点逐字匹配，禁手抄）；升级流程全貌见包内 references/upgrade.md，落地面差距核对跑同目录 upgrade-check.sh。\n'
  fi
fi

if [ "$copied" -gt 0 ]; then
  printf 'install: 登记建议块（artifacts.yaml 十三字段建议值，可粘贴；写入归执行体，本脚本不代写目标治理文件）:\n'
  IFS=$NL
  while IFS= read -r row; do
    p=${row%%"$TAB"*}
    rest=${row#*"$TAB"}
    lc=${rest%%"$TAB"*}
    base=${p##*/}
    idbase=${base%.*}
    printf "  {id: script-%s, path: ${scripts_dir_rel}/%s, kind: script, authority: 权威层级第 4 级（流程规则；按目标项目权威层级定级）, owner: 经用户确认的执行体, lifecycle: %s, trigger: 对应门控启用（用户在差异清单确认时）, read_when: 目标项目运行该脚本时, sync_on: 无（包基线同源演化须登记差异）, depends_on: [assessment, discipline, project], generated_from: %s, platform: neutral, update_policy: 禁止覆盖（人工漂移走 reconcile，检出即停报告）}\n" "$idbase" "$base" "$lc" "$p"
  done < "$tmp_copied"
  IFS=$oldifs
  printf 'install: 登记提醒: 每复制件按登记建议块同步登记 artifacts.yaml 条目（生成件登记并入条目单本账，见包内拆三规则模板）；建议块仅为可粘贴建议值。\n'
fi

if [ "$copied_data" -gt 0 ]; then
  printf 'install: 登记建议块（数据件，artifacts.yaml 十三字段建议值，可粘贴；写入归执行体，本脚本不代写目标治理文件）:\n'
  IFS=$NL
  while IFS= read -r row; do
    p=${row%%"$TAB"*}
    rest=${row#*"$TAB"}
    tgt=${rest%%"$TAB"*}
    rest=${rest#*"$TAB"}
    lc=${rest%%"$TAB"*}
    base=${p##*/}
    idbase=${base%.*}
    printf "  {id: data-%s, path: %s, kind: spec, authority: 权威层级第 4 级（流程规则配套数据；按目标项目权威层级定级）, owner: 经用户确认的执行体, lifecycle: %s, trigger: 对应门控启用（用户在差异清单确认时）, read_when: 目标项目运行消费脚本时, sync_on: 无（包基线同源演化须登记差异）, depends_on: [assessment, discipline, project], generated_from: %s, platform: neutral, update_policy: 禁止覆盖（人工漂移走 reconcile，检出即停报告）}\n" "$idbase" "$tgt" "$lc" "$p"
  done < "$tmp_data_copied"
  IFS=$oldifs
  printf 'install: 登记提醒: 数据件为安装闭包运行时依赖，登记可并入消费脚本条目或按建议块单列；建议块仅为可粘贴建议值。\n'
fi

printf 'install: DONE: 复制 %s 件（脚本 %s＋数据 %s）、脚手架 %s 件、跟新 %s 件、保留 %s 件、幂等跳过 %s 件 -> %s（集合与登记 lifecycle 值出自 install-policy.rules）\n' \
  "$((copied + copied_data + scaffold_copied))" "$copied" "$copied_data" "$scaffold_copied" "$updated" "$preserved" "$((skipped + skipped_data + scaffold_skipped))" "$dst_dir"

if [ "$mode_fixed" -gt 0 ]; then
  printf 'install: 权限修复: %s 件内容一致的存量件权限位已按源件对齐（只改权限位；内容与装机指纹锁未动）\n' "$mode_fixed"
fi

# 升级运行（非首装）由脚本给可核对事实：三数＋备份目录＋变更清单（能力条目由 agent 按
# references/upgrade.md 固定格式转述，脚本不替它下结论）。
if [ "$first_install" -eq 0 ]; then
  if [ "$backup_used" -eq 1 ]; then
    _bk_show="$backup_root_rel"
  else
    _bk_show='无（本次无备份）'
  fi
  if [ "$changes_written" -eq 1 ]; then
    _ch_show="$changes_file_rel"
  else
    _ch_show='无（本次无变更清单）'
  fi
  printf 'install: 升级事实: 新增 %s 件、跟新 %s 件、保留 %s 件；备份目录 %s；变更清单 %s\n' \
    "$((copied + copied_data + scaffold_copied))" "$updated" "$preserved" "$_bk_show" "$_ch_show"
fi

if [ "$first_install" -eq 1 ] && [ "$full_install" -eq 1 ]; then
  cat <<'FIRST'
install: 首装完成：票务、交付道、模块地图、升级对账四类能力已装齐；以下命令在项目根执行。
install:   收需求： sh rules/implementation/scripts/ticket-ops.sh . open --id <NN-slug> --complexity <C0-C3> --title '<标题>' --ledger-line '<账本行JSON>'
install:   查进度： sh rules/implementation/scripts/generate-progress.sh --check .
install:   升级：   sh rules/implementation/scripts/upgrade-check.sh <包目录> .
install:   记录落在：facts/requirements/tickets/index.json（票状态真相源）、facts/project/changes.jsonl（变更账本）、rules/implementation/scripts/.install-state（装机指纹锁）
install:   启动入口：按技能主流程生成治理骨架后从 AGENTS.md 路由进入；本安装器只装能力件，不写治理文档。
install:   保留约定：脚手架件存在即跳过（不重写不合并）；你改过的件逐条点名、原文件进备份目录、不覆盖。
FIRST
fi

exit 0

#!/bin/sh
# Input: 命令行参数（--target <dir> 必选＋门控启用 flag）与安装政策数据文件
#        install-policy.rules（与脚本同目录；门控集合构成、每脚本件复制基线路径、每数据件
#        落位路径与登记 lifecycle 值的唯一承载点，票 56 单源化）。
# Output: 按启用门控自数据读复制集合（引擎零脚本名零门控专名）：脚本件（ip_file 行）逐件
#         cp 自包 scripts/ 至 <target>/rules/implementation/scripts/；数据件（ip_data 行）
#         逐件 cp 自包内源路径至 <target>/<行内落位路径>（安装后运行时依赖闭包——
#         schema/profile 等数据件随消费脚本同门控落位，消费脚本按自身落位形态邻接定位）；
#         逐件 cmp 核验字节一致；两处 cmp 核验点顺带累计装机指纹（SHA-256，含幂等跳过件），
#         全部复制与核验通过后读旧锁按键合并、原子写 <target>/rules/implementation/scripts/
#         .install-state（行式四字段 TAB 分隔：算法、仓根相对路径、SHA-256、安装日期；
#         消费仓运行时状态，不进包分发集与 install-policy）；stdout 输出逐件 OK/SKIP 行＋
#         新建目录提示行（目录缺失时）＋登记建议块（每复制件一行 artifacts.yaml 十三字段
#         建议值，脚本件 kind: script、数据件 kind: spec，生成件登记随条目单本账承载）＋
#         --follow-lag 放行件的 FOLLOW-LAG 行；stderr 报告失败原因。不代写目标治理文件
#         （artifacts.yaml、rules/implementation/scripts/README.md 均归执行体）。
# Pos: 安装脚本（票 56）。POSIX sh、零外部依赖（仅 POSIX 标准工具与内建，无 jq/python）、
#      set -eu、fail-closed：规则表缺失或结构校验不过 exit 2 不写任何文件；预检（源存在、
#      目标可写、目标同名件冲突）先于复制，停止零半套；包内误运行守卫（--target 解析后
#      含 agent-up/SKILL.md 或 SKILL.md、或等于本脚本所在目录）exit 1；源缺失/目标不存在
#      或不可写/目标同名件与基线不一致 exit 1（reconcile 纪律：人工漂移不覆盖，检出即
#      停报告）；已存在且字节一致的同名件幂等跳过；复制后 cmp 逐件核验。安装后运行时
#      依赖闭包：规则表以 ip_data 行登记消费脚本的数据依赖（schema/profile 等），预检对
#      数据件与脚本件同口径核验源存在——删除任一已登记依赖即安装明确失败（exit 1 指名
#      缺失路径，零半套）。规则表自票 145
#      起非执行式解析：不再 source install-policy.rules——规则表只作为受控文本数据解析，
#      未知指令、恶意 shell 片段与结构破坏统一 exit 2 fail-closed（先例 check-package.sh
#      票 145 同款解析器）；本脚本为包侧工具（复制基线安装器），不落本仓
#      rules/implementation/scripts/ 镜像；落位语境不存在——引擎只在包内运行，目标目录即
#      落位目的地。装机指纹锁（票 347，SPEC-347 Confirmed）：写面在两处 cmp 核验点累计
#      指纹、全过后一次性合并原子写（预检冲突／复制中途失败零锁写入）；合并读旧锁
#      fail-soft（坏行丢弃，整体不可解析重建＋NOTE）；--follow-lag 放行判定 fail-closed
#      （三条件：锁记录合法＋该件 SHA-256 与锁记录一致＋该件相对 HEAD 无未提交改动；
#      锁不合法／指纹不符／非 Git 语境一律照旧停，逐件判定不要求整个工作树干净）；
#      缺省路径（不带该参数）行为与输出逐字节不变。SHA-256 工具链四级探测复用共享库
#      sha256_probe/sha256_of（探测序先例 generate-module-map.sh），全缺则不写锁仅 NOTE
#      （不落弱哈希兜底）。

# 用法、安装政策数据格式与退出码见同目录 README.md 专节。

# ---- 路径常量区（票 111 波②收拢；票 112 波③ R19 翻值：落位目的地＝rules/implementation/scripts）----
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
  # 签名、探测序与失败姿态逐字同源——无共享库语境装机指纹锁保底可用，票 347）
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
# ---- 共享非执行式规则表词法器（票 286 D1：与 check-package／generate-module-map／
#      generate-adapter-diffs 同源；词法核心唯一实现＝同目录 rules-lexer.sh，本件只保留
#      ip_* 指令分发表）----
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
用法: sh scripts/install.sh --target <dir> [--fast-lane] [--ticket-ops] [--module-map] [--follow-lag]
参数:
  --target <dir>  目标项目根目录（须已存在）；脚本件复制落位于 <dir>/rules/implementation/scripts/，
                  数据件按规则表行内落位路径落位（安装后运行时依赖闭包）。
  --fast-lane     门控启用 flag 之一：复制道脚本集合（构成见同目录 install-policy.rules）。
  --ticket-ops    门控启用 flag 之一：复制票务运维脚本集合（含生成器回退依赖与 schema/
                  profile 运行时数据依赖）。
  --module-map    门控启用 flag 之一：复制模块地图生成器及其规则/依赖件（用到再装，与
                  快道/票务两套独立）。
  --follow-lag    行为参数（非门控，须与门控 flag 搭配使用）：滞后件跟新通道——人工升级
                  决定的承接，不是自动化常驻参数。仅带该参数时，预检对「目标已存在且与包
                  内基线不一致」的件逐件查装机指纹锁（<target>/rules/implementation/
                  scripts/.install-state），三条件齐备才放行覆盖：锁记录合法＋该件 SHA-256
                  与锁记录一致＋该件相对 HEAD 无未提交改动（逐件判定，只看被跟新件，不
                  要求整个工作树干净）；放行件先出 FOLLOW-LAG 行再走复制与 cmp 核验并
                  刷新锁记录。锁整体不可解析、行不合法、算法未知、指纹不符、被跟新件相对
                  HEAD 有未提交改动或非 Git 语境（无法确认可恢复性）——一律按 conflict
                  停（写面 fail-closed，零覆盖零半套）。不带该参数时预检冲突照旧停，行为
                  与输出逐字节不变。
  -h / --help     打印本用法。
行为: 按启用门控自查同目录 install-policy.rules 得复制集合（引擎零脚本名零门控专名，
      加门控＝加规则行零引擎改动），脚本件逐件 cp 自包 scripts/ 至
      <target>/rules/implementation/scripts/，数据件逐件 cp 自包内源路径至
      <target>/<行内落位路径>，并 cmp 核验字节一致；两处 cmp 核验点顺带累计装机指纹
      （SHA-256，含幂等跳过件），全部复制与核验通过后读旧锁按键合并、原子写
      <target>/rules/implementation/scripts/.install-state（行式四字段 TAB 分隔：算法、
      仓根相对路径、SHA-256、安装日期；预检冲突或复制中途失败零锁写入；SHA-256 工具
      全缺则不写锁仅 NOTE）；目标目录缺失时创建并输出提示行（scripts 目录 README 生成
      不归本脚本）；末尾输出登记建议块（每复制件一行 artifacts.yaml 十三字段建议值，
      生成件登记随条目单本账承载），不代写目标治理文件。已存在且字节一致的同名件幂等
      跳过；与基线不一致即停（不覆盖人工漂移，reconcile 纪律）。
退出码: 0 全部复制并核验通过；1 fail-closed（包内误运行守卫、目标不存在或不可写、源
        缺失（脚本件与数据件同口径）、目标同名件与基线不一致、cmp 核验失败、--follow-lag
        放行三条件不成立（锁不合法／指纹不符／相对 HEAD 有未提交改动／非 Git 语境）；
        预检先于复制，停止零半套）；2 用法或环境错误（缺 --target、未知参数、零启用门控、
        规则表缺失或结构校验不过）。
USAGE
}

# ---- 临时文件与清理（全部落 TMPDIR，目标项目只写复制件）----

t_dir=${TMPDIR:-/tmp}
tmp_gates=''
tmp_rows=''
tmp_data=''
tmp_copied=''
tmp_data_copied=''
install_rules_tmp=''
tmp_lag=''
tmp_lock_new=''
tmp_lock_old=''
lock_stage=''
script_dir=''
# shellcheck disable=SC2329  # cleanup 经 trap EXIT/HUP/INT/TERM 引用真实生效（shellcheck 单文件视野误报，151 同款先例）
cleanup() {
  rm -f "$tmp_gates" "$tmp_rows" "$tmp_data" "$tmp_copied" "$tmp_data_copied" "$install_rules_tmp" \
    "$tmp_lag" "$tmp_lock_new" "$tmp_lock_old" "$lock_stage"
}
trap cleanup EXIT HUP INT TERM
tmp_gates=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_rows=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_data=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_copied=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_data_copied=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_lag=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_lock_new=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
tmp_lock_old=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")

# ---- 装机指纹锁解析器（票 347 §9：合法／行坏／整体坏三态；合并读面 fail-soft）----
# install_parse_lock <锁文件> <合法记录输出件>：合法行（TAB 四字段）清空重写输出件
# （awk 的 print > file 语义＝本次运行首次打开即截断——同一进程对同一锁多次解析不重复
# 追加，审查返工 P1 订正：预检与合并写锁两段各解析一次时计划外既有记录不得按解析次数
# 翻倍）；三态字符串（legal／badline／broken）打印 stdout。行合法性＝恰四字段＋算法
# sha256＋仓根相对路径（禁前导斜杠、//、尾斜杠、.. 段与空段）＋64 位小写十六进制摘要＋
# YYYY-MM-DD 日期；# 注释行与空行跳过不计。空文件或有内容但零合法行＝broken（整体
# 不可解析）；有合法行且有坏行＝badline；全部行合法＝legal。
# shellcheck disable=SC2016  # awk 程序刻意单引号形态：程序内 $0/$1 等禁 shell 展开（形态必需非缺陷）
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

# ---- --follow-lag 放行判定（票 347 §6.3 三条件；写面 fail-closed）----
# install_lag_verdict <仓根相对键> <目标件绝对路径> <锁合法记录件>：三条件齐备打印 OK，
# 否则打印一行失败原因（调用方计入 die1 逐件清单）。三条件＝锁记录合法＋该件 SHA-256
# 与锁记录一致＋该件相对 HEAD 无未提交改动（逐件判定，只看被跟新件，不要求整个工作树
# 干净）；非 Git 语境与无 HEAD＝无法确认可恢复性，指名不放行。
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

# ---- 安装政策规则表加载（外置数据＋引擎零专名，先例 generate-module-map.sh；票 145
#      非执行式解析：不再 source 规则表——规则表只作为受控文本数据解析，未知指令、恶意
#      shell 片段与结构破坏统一 exit 2 fail-closed，先例 check-package.sh 同款解析器）----
# 行格式（数据文件头部注释为权威口径）：
#   ip_gate <gate> <flag> <说明>
#   ip_file <pkg-rel-path> <lifecycle> <gate> <说明>
#   ip_data <pkg-rel-path> <target-rel-path> <lifecycle> <gate> <说明>
# 逐行 TAB 连接落 tmp_gates / tmp_rows，供结构校验与集合选取。解析口径与两兄弟引擎同款：
# awk 逐逻辑行（续行拼接）单引号词法取段、引号外空白分词；引号外禁 shell shell 保留元字符
# （` $ ( ) ; & | < >），引号内禁命令替换形态（` 与 $( 与 ${）；指令名与参数数由引擎
# 核验（ip_gate 恰 3、ip_file 恰 4、ip_data 恰 5），未登记指令即 exit 2；行内制表符与 CR 为污染形态
# 直接拒绝；解析先落临时文件、末尾按指令名原子分发（all-or-nothing：解析失败零行落账）。
install_rules_tmp=$(mktemp "${t_dir%/}/installpolicy.XXXXXX")
script_dir=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
# 包根目录（本脚本居 <包根>/scripts/）：ip_data 行源路径（agent-up/ 前缀）的解析基準。
pkg_root_dir=$(CDPATH='' cd -P "$script_dir/.." && pwd)
rules_path="$script_dir/install-policy.rules"
[ -f "$rules_path" ] || die2 "安装政策规则表缺失: $rules_path"
# shellcheck disable=SC2016  # awk 程序刻意单引号形态：程序内 $0/$1 等禁 shell 展开（形态必需非缺陷）
install_dispatch_awk='
{
  if (!lex_line($0)) next
  ar = L_cmd == "ip_gate" ? 3 : L_cmd == "ip_file" ? 4 : L_cmd == "ip_data" ? 5 : -1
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
  esac
done < "$install_rules_tmp"
rm -f "$install_rules_tmp"
[ -s "$tmp_gates" ] || die2 "安装政策规则表未定义任何门控行: $rules_path"
[ -s "$tmp_rows" ] || die2 "安装政策规则表未登记任何文件行: $rules_path"

# ---- 规则表结构校验（fail-closed：任何不合预期即 exit 2，不写任何文件）----
# 字段数与字段内制表符（由 -F'\t' 字段数承载）、gate/flag/lifecycle/路径字符集、flag 跨行
# 唯一且不与引擎保留参数冲突、(文件/数据件,门控) 唯一、同文件 lifecycle 一致、未定义门控
# 引用、零文件门控（文件段与数据段并集计数）、ip_data 源/落位路径形态（多段 token，禁 ..
# 段与斜杠异常；落位路径跨行唯一且不侵入脚本落位目录）——先例 generate-module-map.sh
# 对 module-map.rules 的处理。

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
    if ($2 == "--target" || $2 == "-h" || $2 == "--help") { bad("flag 与引擎保留参数冲突: " $2); next }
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
    ord[++n] = $0
    next
  }
  {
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
    dord[++dn] = $0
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

# ---- 参数解析（门控 flag 自规则表读取，引擎零门控专名）----

target=''
enabled=''
follow_lag=0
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
      case " $enabled " in
        *" $hit "*) ;;
        *) enabled="$enabled $hit" ;;
      esac
      shift
      ;;
  esac
done
if [ -z "$target" ]; then
  usage >&2
  die2 '缺少 --target <dir>'
fi
if [ -z "$(printf '%s' "$enabled" | tr -d ' ')" ]; then
  usage >&2
  die2 '零启用门控：至少给出一个门控 flag（本包登记的 flag 见同目录 install-policy.rules）'
fi
enabled=${enabled# }

# ---- 包内误运行守卫与目标解析（fail-closed，exit 1）----

# worktree 自拒（R-DP-036；票 349 起判定按本脚本自身位置，不看当前工作目录）：站内
# 副本在主检出跑也拒、主检出副本在站内跑照常——安全边界随脚本走，换目录绕不过。
# 判别：解析脚本真实路径（逐级 readlink）所在目录的 git-dir ≠ git-common-dir 即
# 链接 worktree 内的副本；非 Git 语境不适用本守卫照常走。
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
# 包内误运行守卫（票 124 精确化）：拦截面＝真正的自写/自毁场景，不以仓根存在包文件一票
# 否决——源仓/含包副本的仓落位目的地（rules/implementation/scripts/）与复制基线
# （agent-up/scripts/）是不同目录，属合法落位（升级流程 §4 步骤 1 依赖此路径）。
# 三条拒绝：①target 含裸 SKILL.md（target 即包根本体，复制会污染包）；②target＝本脚本
# 所在目录；③target 落位目录＝本脚本所在目录（cp 源与目的地同一，自写复制基线）。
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

# ---- 装机指纹锁准备（票 347：唯一路径＝<target>/rules/implementation/scripts/.install-state；
#      SHA-256 工具链全缺则锁停用（不落弱哈希兜底），安装侧不写锁仅 NOTE）----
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

# ---- 复制集合选取（按启用门控取行，按文件路径去重）----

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

# 数据件集合选取（按启用门控取 ip_data 行，按源路径去重；空集合合法＝规则表未登记
# 数据件。安装后运行时依赖闭包的承载面：数据件随消费脚本同门控复制）。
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

# ---- 预检（先于任何写入：源缺失/目标同名件漂移即停，零半套）----
# --follow-lag（票 347）：仅带该参数时，对「已存在且与基线不一致」的目标件逐件查装机
# 指纹锁三条件放行（锁记录合法＋该件指纹与锁一致＋该件相对 HEAD 无未提交改动），放行
# 件记入 tmp_lag 待复制循环覆盖；不成立件计入 lag_conflict 独立 die1（指名原因）。
# 不带该参数时行为与输出逐字节不变（conflict 原样）。

missing_src=''
conflict=''
lag_conflict=''
sep='
'
if [ "$follow_lag" -eq 1 ] && [ -f "$lock_path" ]; then
  install_lock_state=$(install_parse_lock "$lock_path" "$tmp_lock_old")
fi
oldifs=$IFS
IFS=$NL
for row in $plan; do
  IFS=$oldifs
  p=${row%%"$TAB"*}
  base=${p##*/}
  src="$script_dir/$base"
  dst="$target_abs/${scripts_dir_rel}/$base"
  if [ ! -f "$src" ]; then
    missing_src="$missing_src$sep  - ${p}（包内缺失: ${src}）"
  fi
  if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
    if [ "$follow_lag" -eq 1 ]; then
      _verdict=$(install_lag_verdict "${scripts_dir_rel}/${base}" "$dst" "$tmp_lock_old")
      if [ "$_verdict" = 'OK' ]; then
        printf '%s\n' "${scripts_dir_rel}/${base}" >> "$tmp_lag"
      else
        lag_conflict="$lag_conflict$sep  - ${base}（${_verdict}）"
      fi
    else
      conflict="$conflict$sep  - ${base}（目标已存在且与包内基线不一致——人工漂移，reconcile 纪律不覆盖）"
    fi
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
    missing_src="$missing_src$sep  - ${p}（包内缺失: ${src}）"
  fi
  if [ -e "$dst" ] && ! cmp -s "$src" "$dst"; then
    if [ "$follow_lag" -eq 1 ]; then
      _verdict=$(install_lag_verdict "$tgt" "$dst" "$tmp_lock_old")
      if [ "$_verdict" = 'OK' ]; then
        printf '%s\n' "$tgt" >> "$tmp_lag"
      else
        lag_conflict="$lag_conflict$sep  - ${tgt}（${_verdict}）"
      fi
    else
      conflict="$conflict$sep  - ${tgt}（目标已存在且与包内基线不一致——人工漂移，reconcile 纪律不覆盖）"
    fi
  fi
done
IFS=$oldifs
if [ -n "$missing_src" ]; then
  die1 "复制源缺失（fail-closed，零半套）:$missing_src"
fi
if [ -n "$conflict" ]; then
  die1 "目标同名件与包内基线不一致（fail-closed，零半套，请先走 reconcile 处理漂移）:$conflict"
fi
if [ -n "$lag_conflict" ]; then
  die1 "装机指纹锁放行不成立（--follow-lag 写面 fail-closed，零覆盖零半套）:$lag_conflict"
fi

# ---- 复制与逐件 cmp 核验（目标 scripts/ 缺失时创建并提示 README 事项）----

dst_dir="$target_abs/${scripts_dir_rel}"
created_scripts=0
if [ ! -d "$dst_dir" ]; then
  mkdir -p "$dst_dir" || die1 "目标落位目录创建失败: $dst_dir"
  created_scripts=1
fi
[ -w "$dst_dir" ] || die1 "目标落位目录不可写: $dst_dir"

copied=0
skipped=0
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
  if [ -e "$dst" ]; then
    if [ "$follow_lag" -eq 1 ] && grep -Fxq "${scripts_dir_rel}/${base}" "$tmp_lag"; then
      printf 'install: FOLLOW-LAG: %s（滞后件跟新：装机指纹一致，覆盖为包新基线）\n' "$base"
      cp "$src" "$dst" || die1 "复制失败: $p -> $dst"
      if ! cmp -s "$src" "$dst"; then
        die1 "cmp 核验失败（复制后与基线字节不一致）: $dst"
      fi
      printf 'install: OK: %s -> %s（lifecycle %s；门控 %s；%s）\n' "$p" "$dst" "$lc" "$gates" "$note"
      printf '%s\n' "$row" >> "$tmp_copied"
      copied=$((copied + 1))
    else
      printf 'install: SKIP: %s（目标已存在且与基线字节一致，幂等跳过）\n' "$base"
      skipped=$((skipped + 1))
    fi
  else
    cp "$src" "$dst" || die1 "复制失败: $p -> $dst"
    if ! cmp -s "$src" "$dst"; then
      die1 "cmp 核验失败（复制后与基线字节不一致）: $dst"
    fi
    printf 'install: OK: %s -> %s（lifecycle %s；门控 %s；%s）\n' "$p" "$dst" "$lc" "$gates" "$note"
    printf '%s\n' "$row" >> "$tmp_copied"
    copied=$((copied + 1))
  fi
  # 装机指纹累计（票 347：复制与 SKIP 两分支同录；SKIP 件与包内基线字节一致已由预检
  # 保证，指纹取包内源件即等价于落地件；计算失败＝锁停用＋NOTE，安装继续）
  if [ "$lock_enabled" -eq 1 ]; then
    if _fp=$(sha256_of "$src"); then
      printf '%s\t%s\t%s\t%s\n' 'sha256' "${scripts_dir_rel}/${base}" "$_fp" "$install_date" >> "$tmp_lock_new"
    else
      lock_enabled=0
      lock_disable_reason='hash-fail'
      printf 'install: NOTE: SHA-256 指纹计算失败（%s）——本次安装不写装机指纹锁，安装继续\n' "$src"
    fi
  fi
done
IFS=$oldifs

# ---- 数据件复制与逐件 cmp 核验（安装后运行时依赖闭包；落位目录缺失即创建）----

copied_data=0
skipped_data=0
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
    mkdir -p "$dst_parent" || die1 "目标数据目录创建失败: $dst_parent"
    printf 'install: NOTE: %s 为本脚本新建（数据目录，无 README 生成义务）\n' "$dst_parent"
  fi
  [ -w "$dst_parent" ] || die1 "目标数据目录不可写: $dst_parent"
  if [ -e "$dst" ]; then
    if [ "$follow_lag" -eq 1 ] && grep -Fxq "$tgt" "$tmp_lag"; then
      printf 'install: FOLLOW-LAG: %s（滞后件跟新：装机指纹一致，覆盖为包新基线）\n' "$tgt"
      cp "$src" "$dst" || die1 "复制失败: $p -> $dst"
      if ! cmp -s "$src" "$dst"; then
        die1 "cmp 核验失败（复制后与基线字节不一致）: $dst"
      fi
      printf 'install: OK: %s -> %s（数据件，lifecycle %s；门控 %s；%s）\n' "$p" "$dst" "$lc" "$gates" "$note"
      printf '%s\n' "$row" >> "$tmp_data_copied"
      copied_data=$((copied_data + 1))
    else
      printf 'install: SKIP: %s（目标已存在且与基线字节一致，幂等跳过）\n' "$tgt"
      skipped_data=$((skipped_data + 1))
    fi
  else
    cp "$src" "$dst" || die1 "复制失败: $p -> $dst"
    if ! cmp -s "$src" "$dst"; then
      die1 "cmp 核验失败（复制后与基线字节不一致）: $dst"
    fi
    printf 'install: OK: %s -> %s（数据件，lifecycle %s；门控 %s；%s）\n' "$p" "$dst" "$lc" "$gates" "$note"
    printf '%s\n' "$row" >> "$tmp_data_copied"
    copied_data=$((copied_data + 1))
  fi
  if [ "$lock_enabled" -eq 1 ]; then
    if _fp=$(sha256_of "$src"); then
      printf '%s\t%s\t%s\t%s\n' 'sha256' "$tgt" "$_fp" "$install_date" >> "$tmp_lock_new"
    else
      lock_enabled=0
      lock_disable_reason='hash-fail'
      printf 'install: NOTE: SHA-256 指纹计算失败（%s）——本次安装不写装机指纹锁，安装继续\n' "$src"
    fi
  fi
done
IFS=$oldifs

if [ "$created_scripts" -eq 1 ]; then
  printf "install: NOTE: %s 为本脚本新建——需生成 ${scripts_readme_rel}（目录索引；README 生成不归本脚本，由执行体按包内模板补齐）\n" "$dst_dir"
fi

# ---- 装机指纹锁合并写入（票 347 §9：全部复制与 cmp 核验通过后一次性原子落盘；预检
#      冲突或复制中途 die1 到不了这里＝零锁写入，零半套纪律延伸到锁）----
# 合并语义：本次安装计划内（含 SKIP）按键覆盖，计划外既有记录原样保留（分套门控天然
# 支持）；旧锁读面 fail-soft（坏行丢弃＋NOTE，整体不可解析重建＋NOTE）；写同目录临时件
# 后 mv 原子落盘；锁任何写失败只 NOTE，安装照常收尾（锁是辅助证据非载荷）。
lock_write_done=0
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

# 消费仓 artifacts.yaml 登记建议行（票 347 §13：锁是消费仓运行时状态 Record；建议非动作，
# 不采纳亦不影响功能）
if [ "$lock_write_done" -eq 1 ] && [ "$((copied + copied_data))" -gt 0 ]; then
  printf "install: 登记建议（消费仓自主登记面，建议非动作）: rules/implementation/scripts/.install-state: Record '装机指纹锁（install.sh 写入的运行时状态；勿手改；upgrade-check 三态对账依据）'\n"
fi

# ---- 登记建议块（每复制件一行 artifacts.yaml 十三字段建议值；不代写目标治理文件）----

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

printf 'install: DONE: 复制 %s 件（脚本 %s＋数据 %s）、幂等跳过 %s 件 -> %s（集合与登记 lifecycle 值出自 install-policy.rules）\n' "$((copied + copied_data))" "$copied" "$copied_data" "$((skipped + skipped_data))" "$dst_dir"
exit 0

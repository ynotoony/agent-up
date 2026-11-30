#!/bin/sh
# Input: 包基线目录 <pkg-dir> 与目标项目根 <repo-root>（升级意图由调用者确认）。
# Output: 只读核对布局、已启用脚本、脚手架件、delivery.rules 锚点、规则块 ID 集、受控
#         词表全集及定制件存在性；末尾一行「升级事实」（上次装机日期、新增/跟新/保留
#         三数、备份目录、变更清单文件、更新日志待读日期区间）。
# Pos: Agent Up 已治理仓升级对账器；模糊布局与包基线缺件返回 2。受控词表比对数据件
#      enum-parity.rules（可选）登记四组词表权威源与载体，抽取失败 fail-closed。

set -eu
set -f

# Source common helper functions（票 227 F5：die 兜底副本清零，统一 source common-helpers.sh）
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  printf 'upgrade-check: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

prog=upgrade-check
tab=$(printf '\t')

usage() {
  cat <<'USAGE'
用法: sh upgrade-check.sh <pkg-dir> <repo-root>
参数:
  pkg-dir    包基线目录（含 scripts/ 与 references/）。
  repo-root  已由用户选择升级模式的目标项目根目录。
对账口径（全程只读）:
  以完整信号组合识别现代、旧式或混合治理布局；部分/歧义布局 fail-closed。
  install-policy.rules 中已启用脚本与数据件分别检查 rules/implementation/scripts/ 与 scripts/；
  双落位逐份 cmp 并报告冲突，不静默选择一份。未启用门控显示 N/A。
  脚手架件（ip_scaffold 行）只核对存在性：在盘＝同步（存在即跳过、内容不比较），缺失＝
  落后（可经 install.sh 补位）。
  retired-files.rules（在场时）对「仓内在场、包分发集已不含」的落位件查表：在册输出
  退役提示与去向（提示非动作，去留裁决归消费仓，不影响退出码）；不在册维持现口径。
  enum-parity.rules（在场时）按组抽取权威源受控词表，与各载体抽取集双向比对：缺词报
  落后、未登记词报漂移，均指名组与文件；任一抽取失败（标记缺失/源不可读/空集）
  exit 2 指名，不把空集当一致；数据件缺件按 N/A 退化、结构坏即 fail-closed。
  delivery.rules 仅在快道有证据时要求（证据＝delivery.rules 在场，或快道专属脚本已装；
  多门控共享脚本不构成快道证据）；规则块只核 ID 集；README、artifacts 与 Derived
  Conditional README emits 从 references/templates/README.md manifest 读取；目录存在时检查，
  未生成目录显示 N/A。旧 docs/ 条件目录只在旧/混合布局下映射检查。artifacts 与 Derived
  只报告存在性或人工回访，不把人工核对说成内容同步。
  末尾输出「升级事实」行：上次装机日期、新增/跟新/保留三数、备份目录、变更清单文件、
  更新日志待读日期区间。这是可核对事实，不是能力结论；能力条目由 agent 按
  references/upgrade.md 固定格式转述（三条约束见该手册）。
退出码: 0 自动检查面无差距；1 有落后/漂移/双布局冲突；2 用法、环境或布局不明确。
USAGE
}

[ $# -ge 1 ] || { usage >&2; exit 2; }
case $1 in
  -h|--help) usage; exit 0 ;;
esac
[ $# -eq 2 ] || { usage >&2; exit 2; }
pkg_dir=$1
repo_root=$2
[ -d "$pkg_dir" ] || die2 "包基线目录不存在: $pkg_dir"
[ -d "$repo_root" ] || die2 "目标项目根不存在: $repo_root"
pkg_dir=$(CDPATH='' cd "$pkg_dir" && pwd)
# 目标项目根规范化统一经 resolve_repo_root（票 227 F4：override 规范化为物理绝对路径）
repo_root=$(resolve_repo_root "$repo_root") || die2 "目标项目根不可用: $repo_root"

policy="$pkg_dir/scripts/install-policy.rules"
[ -f "$policy" ] || die2 "包基线缺 install-policy.rules: $policy"
[ -f "$pkg_dir/scripts/upgrade-check.sh" ] || die2 "包基线缺 upgrade-check.sh: $pkg_dir/scripts/upgrade-check.sh"
for _required in \
  references/templates/delivery-rules.tmpl \
  references/templates/AGENTS.md.tmpl \
  references/templates/core.md.tmpl \
  references/templates/assessment.md.tmpl \
  references/templates/discipline.md.tmpl \
  references/templates/project.md.tmpl \
  references/templates/agents-implementation.md.tmpl \
  references/templates/agents-review.md.tmpl \
  references/templates/agents-commit.md.tmpl \
  references/templates/README.md
do
  [ -f "$pkg_dir/$_required" ] || die2 "包基线缺 $_required"
done

tmp_files=$(mktemp "${TMPDIR:-/tmp}/upchk-files.XXXXXX")
tmp_data=$(mktemp "${TMPDIR:-/tmp}/upchk-data.XXXXXX")
tmp_scaf=$(mktemp "${TMPDIR:-/tmp}/upchk-scaf.XXXXXX")
tmp_anchors=$(mktemp "${TMPDIR:-/tmp}/upchk-anchors.XXXXXX")
tmp_readmes=$(mktemp "${TMPDIR:-/tmp}/upchk-readmes.XXXXXX")
tmp_retired=$(mktemp "${TMPDIR:-/tmp}/upchk-retired.XXXXXX")
tmp_dist=$(mktemp "${TMPDIR:-/tmp}/upchk-dist.XXXXXX")
tmp_lock=$(mktemp "${TMPDIR:-/tmp}/upchk-lock.XXXXXX")
tmp_enum_groups=$(mktemp "${TMPDIR:-/tmp}/upchk-egroups.XXXXXX")
tmp_enum_rows=$(mktemp "${TMPDIR:-/tmp}/upchk-erows.XXXXXX")
tmp_enum_auth=$(mktemp "${TMPDIR:-/tmp}/upchk-eauth.XXXXXX")
tmp_enum_words=$(mktemp "${TMPDIR:-/tmp}/upchk-ewords.XXXXXX")
tmp_enum_missing=$(mktemp "${TMPDIR:-/tmp}/upchk-emiss.XXXXXX")
tmp_enum_extra=$(mktemp "${TMPDIR:-/tmp}/upchk-extra.XXXXXX")
# shellcheck disable=SC2329  # shellcheck 0.11.0 伪影：cleanup 经 trap 引用真实生效（运行期逐字节等价），末行无条件 exit 0 与 trap 组合触发误报——最小复现：trap f EXIT 后接无条件 exit 0
cleanup() { rm -f "$tmp_files" "$tmp_data" "$tmp_scaf" "$tmp_anchors" "$tmp_readmes" "$tmp_retired" "$tmp_dist" "$tmp_lock" "$tmp_enum_groups" "$tmp_enum_rows" "$tmp_enum_auth" "$tmp_enum_words" "$tmp_enum_missing" "$tmp_enum_extra"; }
trap cleanup 0 HUP INT TERM

# Keep policy data as data and fail closed on malformed rows relevant to this checker.
LC_ALL=C awk -v data="$tmp_data" -v scaf="$tmp_scaf" '
  /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
  $1 == "ip_file" {
    if (NF < 5 || $2 !~ /^agent-up\/scripts\/[A-Za-z0-9][A-Za-z0-9._-]*$/ || $4 !~ /^[a-z][a-z0-9-]*$/) { bad = 1; next }
    p = $2; sub(/^agent-up\/scripts\//, "", p)
    if (!(p in seen)) { order[++n] = p; seen[p] = 1 }
    gates[p] = gates[p] " " $4
    next
  }
  $1 == "ip_data" {
    if (NF < 5 || $2 !~ "^agent-up/[A-Za-z0-9][A-Za-z0-9._/-]*$" || $3 !~ "^[A-Za-z0-9][A-Za-z0-9._/-]*$" || $4 !~ /^[A-Za-z][A-Za-z-]*$/ || $5 !~ /^[a-z][a-z0-9-]*$/) { bad = 1; next }
    print $2 "\t" $3 "\t" $4 "\t" $5 > data
    next
  }
  $1 == "ip_scaffold" {
    if (NF < 5 || $2 !~ /^agent-up\/references\/templates\/[A-Za-z0-9][A-Za-z0-9._-]*$/ || $3 !~ "^[A-Za-z0-9][A-Za-z0-9._/-]*$" || $4 !~ /^[a-z][a-z0-9-]*$/) { bad = 1; next }
    print $2 "\t" $3 "\t" $4 "\t" $5 > scaf
    next
  }
  $1 == "ip_gate" { next }
  { bad = 1 }
  END {
    if (n == 0) bad = 1
    if (bad) exit 1
    for (i = 1; i <= n; i++) print order[i] "\t" gates[order[i]]
  }
' "$policy" > "$tmp_files" || die2 "install-policy.rules 结构无效或没有落位件: $policy"

# Retired-file tombstone table (ticket 346): same external-data discipline as
# install-policy.rules. The file is optional (fixture packages and older baselines may
# not carry it; the report section then shows N/A and the checker keeps current
# behavior), but when present every row is validated and any malformed row fails closed.
retired_rules="$pkg_dir/scripts/retired-files.rules"
have_retired=0
if [ -f "$retired_rules" ]; then
  have_retired=1
  LC_ALL=C awk -v retired="$tmp_retired" '
    BEGIN { q = "\047" }
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    index($0, "\t") != 0 { bad = 1; next }
    $1 == "rf_file" {
      if (NF < 4 || $2 !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ || $3 !~ /^[A-Za-z0-9][A-Za-z0-9.-]*$/) { bad = 1; next }
      line = $0
      sub(/[[:space:]]+$/, "", line)
      lastq = length(line)
      start = index(line, q)
      if (start == 0 || start == lastq || substr(line, lastq, 1) != q) { bad = 1; next }
      desc = substr(line, start + 1, lastq - start - 1)
      if (desc == "" || index(desc, q) != 0) { bad = 1; next }
      if ($2 in seen) { bad = 1; next }
      seen[$2] = 1
      print $2 "\t" $3 "\t" desc > retired
      next
    }
    { bad = 1 }
    END { if (bad) exit 1 }
  ' "$retired_rules" || die2 "retired-files.rules 结构无效: $retired_rules"
  # Current distribution set: install-policy ip_file names plus ip_data target basenames.
  # A retired name still in the distribution set is a live file owned by the normal cmp
  # loop and must never be tombstoned.
  {
    LC_ALL=C cut -f1 "$tmp_files"
    while IFS="$tab" read -r _ds _ddst _dlife _dgate; do
      printf '%s\n' "${_ddst##*/}"
    done < "$tmp_data"
  } | LC_ALL=C sort -u > "$tmp_dist"
fi

# Read fixed README Emits from the live template manifest. Generic <目录>/README.md has no
# fixed path and remains a manual directory-inventory check; conditional outputs activate if present.
LC_ALL=C awk -F'|' '
  function trim(s) { sub(/^[[:space:]]*/, "", s); sub(/[[:space:]]*$/, "", s); gsub(/`/, "", s); return s }
  /^## 目录清单/ { manifest = 1; next }
  manifest && /^\|/ {
    name = trim($2)
    target = trim($4)
    if (name ~ /README[.]md[.]tmpl$/ && name !~ /^dir-/ && target ~ /\/README[.]md$/) {
      if (target ~ /^\// || target ~ /(^|\/)\.\.(\/|$)/) { bad = 1; next }
      print target
      count++
    }
  }
  END { if (bad || count == 0) exit 1 }
' "$pkg_dir/references/templates/README.md" > "$tmp_readmes" \
  || die2 "模板 manifest 的条件 README emits 无法解析: $pkg_dir/references/templates/README.md"

# A docs path alone is never legacy evidence. Only complete combinations select a layout.
# core.md 不参与布局判定（存量仓无该件仍判 modern），缺失由规则块比对报「落后 缺失」
modern_complete=1
for _p in AGENTS.md rules/assessment.md rules/implementation/discipline.md rules/project.md facts/project/artifacts.yaml; do
  [ -f "$repo_root/$_p" ] || modern_complete=0
done
legacy_complete=1
for _p in AGENTS.md docs/development-process.md docs/agent/artifacts.yaml; do
  [ -f "$repo_root/$_p" ] || legacy_complete=0
done
modern_partial=0
for _p in rules/assessment.md rules/implementation/discipline.md rules/project.md facts/project/artifacts.yaml; do
  [ -e "$repo_root/$_p" ] && modern_partial=1
done
if [ "$modern_complete" -eq 1 ] && [ "$legacy_complete" -eq 1 ]; then
  layout=mixed
elif [ "$modern_complete" -eq 1 ]; then
  layout=modern
elif [ "$legacy_complete" -eq 1 ] && [ "$modern_partial" -eq 0 ]; then
  layout=legacy
else
  die2 "治理布局不明确；现代完整信号=AGENTS.md+rules 三件+facts/project/artifacts.yaml，旧式完整信号=AGENTS.md+docs/development-process.md+docs/agent/artifacts.yaml；请先确认布局并补全盘点（docs/ 单一路径不构成旧式信号）"
fi

uc_sync=0
uc_behind=0
uc_drift=0
uc_lag=0
uc_conflict=0
uc_manual=0
uc_new=0
uc_keep=0

# ---- 装机指纹锁读面（票 347：唯一路径＝<repo-root>/rules/implementation/scripts/.install-state，
#      唯一写入者＝install.sh；读面 fail-soft——坏行逐行丢弃、对应件退现口径；锁整体不可解析
#      ＝按缺锁处理并提示「锁不可读」；锁的一切问题不改退出码语义，绝不 exit 2）----
# 解析口径与 install.sh install_parse_lock 同源：TAB 四字段（算法 sha256、仓根相对路径、
# 64 位小写十六进制摘要、YYYY-MM-DD 日期），# 注释行与空行跳过；legal＝全合法行，
# badline＝有合法行有坏行（坏行丢弃合法行仍可用），broken＝有内容但零合法行（整体不可解析）。
uc_lock_usable=0
uc_lock_n=0
uc_sha_missing=0
uc_lock_hint=''
uc_lock_path="$repo_root/rules/implementation/scripts/.install-state"
if [ -f "$uc_lock_path" ]; then
  # shellcheck disable=SC2016  # awk 程序刻意单引号形态：程序内 $2 等禁 shell 展开（形态必需非缺陷）
  uc_lock_state=$(LC_ALL=C awk -F'\t' -v rec_out="$tmp_lock" '
    /^#/ || $0 == "" { next }
    {
      if (NF != 4 || $1 != "sha256") { bad++; next }
      if ($2 == "" || $2 ~ /^\// || $2 ~ /\/\// || $2 ~ /\/$/ || $2 ~ /(^|\/)\.\.(\/|$)/) { bad++; next }
      if (length($3) != 64 || $3 ~ /[^0-9a-f]/) { bad++; next }
      if ($4 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) { bad++; next }
      ok++
      print >> rec_out
    }
    END {
      if (ok == 0) print "broken"
      else if (bad > 0) print "badline"
      else print "legal"
    }
  ' "$uc_lock_path")
  case $uc_lock_state in
    legal|badline) uc_lock_usable=1 ;;
    *) uc_lock_hint='锁不可读（按现口径对账；重装可重建）' ;;
  esac
else
  uc_lock_hint='锁缺失（按现口径对账；重装可启用滞后三态，见 references/upgrade.md）'
fi

# uc_lag_is_lag <仓根相对键> <仓内件绝对路径>：cmp 失配件的滞后判定——锁可用且该件有锁
# 记录且 sha256(在盘内容)==锁记录指纹＝滞后（return 0，不计入退出码）；否则漂移（return 1，
# 现口径原样）。作用面仅 modern 落位脚本件与数据件（锁唯一写入者 install.sh 固定 modern
# 落位；legacy 落位（scripts/）件无锁记录恒现口径，调用面即不查）。指纹计算失败（SHA-256
# 工具链缺失等）＝该记录退现口径＋置退化旗标（汇总后一行提示，不改退出码语义）。
uc_lag_is_lag() {
  [ "$uc_lock_usable" -eq 1 ] || return 1
  _ulg_fp=$(LC_ALL=C awk -F'\t' -v k="$1" '$2 == k { print $3; exit }' "$tmp_lock")
  [ -n "$_ulg_fp" ] || return 1
  _ulg_now=$(sha256_of "$2") || { uc_sha_missing=1; return 1; }
  [ "$_ulg_now" = "$_ulg_fp" ]
}

printf '%s: 布局: %s（模式由用户意图确认；布局由完整信号组合识别）\n' "$prog" "$layout"

# Fast evidence has two independent sources: the delivery.rules file itself (the
# conditional product is installed = lane active), and an installed fast-lane-exclusive
# script (a policy row gated only by fast-lane = scripts shipped while the config went
# missing, a real upgrade gap). Shared files carry multiple gate rows in
# install-policy.rules — a ticket-ops install of generate-progress.sh must never light
# the fast lane; with no fast evidence the conditional product stays N/A.
fast_enabled=0
ticket_enabled=0
[ -f "$repo_root/delivery.rules" ] && fast_enabled=1
[ -f "$repo_root/facts/requirements/tickets/index.json" ] && ticket_enabled=1
[ -f "$repo_root/docs/issues/index.json" ] && ticket_enabled=1
while IFS="$tab" read -r _f _gates; do
  _new="$repo_root/rules/implementation/scripts/$_f"
  _old="$repo_root/scripts/$_f"
  if [ -f "$_new" ] || [ -f "$_old" ]; then
    case " $_gates " in *" ticket-ops "*) ticket_enabled=1 ;; esac
    case " $_gates " in
      *" fast-lane "*)
        case " $_gates " in
          *" ticket-ops "*) : ;;
          *) fast_enabled=1 ;;
        esac
        ;;
    esac
  fi
done < "$tmp_files"

printf '%s: 落位脚本（install-policy.rules 中已启用门控逐份核对）:\n' "$prog"
while IFS="$tab" read -r _f _gates; do
  _active=0
  case " $_gates " in *" fast-lane "*) [ "$fast_enabled" -eq 1 ] && _active=1 ;; esac
  case " $_gates " in *" ticket-ops "*) [ "$ticket_enabled" -eq 1 ] && _active=1 ;; esac
  case " $_gates " in
    *" fast-lane "*|*" ticket-ops "*) : ;;
    *) if [ -f "$repo_root/rules/implementation/scripts/$_f" ] || [ -f "$repo_root/scripts/$_f" ]; then _active=1; fi ;;
  esac
  if [ "$_active" -eq 0 ]; then
    printf '%s:   N/A  %s（门控未启用/无安装证据）\n' "$prog" "$_f"
    continue
  fi
  _new="$repo_root/rules/implementation/scripts/$_f"
  _old="$repo_root/scripts/$_f"
  _pkg="$pkg_dir/scripts/$_f"
  [ -f "$_pkg" ] || die2 "install-policy 登记件不在包基线: $_pkg"
  _has_new=0; _has_old=0
  [ -f "$_new" ] && _has_new=1
  [ -f "$_old" ] && _has_old=1
  if [ "$_has_new" -eq 1 ] && [ "$_has_old" -eq 1 ]; then
    printf '%s:   冲突  %s 同时位于 rules/implementation/scripts/ 与 scripts/；两份均独立对比，需人工收敛\n' "$prog" "$_f"
    uc_conflict=$((uc_conflict + 1))
  fi
  if [ "$_has_new" -eq 0 ] && [ "$_has_old" -eq 0 ]; then
    printf '%s:   落后  %s 两种落位均缺失（门控已启用）\n' "$prog" "$_f"
    uc_behind=$((uc_behind + 1))
    uc_new=$((uc_new + 1))
    continue
  fi
  if [ "$_has_new" -eq 1 ]; then
    if cmp -s "$_pkg" "$_new"; then
      printf '%s:   同步  rules/implementation/scripts/%s（与包基线 cmp 一致）\n' "$prog" "$_f"
      uc_sync=$((uc_sync + 1))
    elif uc_lag_is_lag "rules/implementation/scripts/$_f" "$_new"; then
      printf '%s:   滞后  rules/implementation/scripts/%s（与装机指纹一致，包基线已更新；可机械跟新——见 references/upgrade.md）\n' "$prog" "$_f"
      uc_lag=$((uc_lag + 1))
    else
      printf '%s:   漂移  rules/implementation/scripts/%s（与包基线不同）\n' "$prog" "$_f"
      uc_drift=$((uc_drift + 1))
      uc_keep=$((uc_keep + 1))
    fi
  fi
  if [ "$_has_old" -eq 1 ]; then
    if cmp -s "$_pkg" "$_old"; then
      printf '%s:   同步  scripts/%s（旧布局，与包基线 cmp 一致）\n' "$prog" "$_f"
      uc_sync=$((uc_sync + 1))
    else
      printf '%s:   漂移  scripts/%s（旧布局，与包基线不同）\n' "$prog" "$_f"
      uc_drift=$((uc_drift + 1))
      uc_keep=$((uc_keep + 1))
    fi
  fi
done < "$tmp_files"

printf '%s: 落位数据件（install-policy.rules 中已启用门控逐份核对）:\n' "$prog"
if [ -s "$tmp_data" ]; then
  while IFS="$tab" read -r _dsrc _ddst _dlife _dgate; do
    _dact=0
    case " $_dgate " in *" fast-lane "*) [ "$fast_enabled" -eq 1 ] && _dact=1 ;; esac
    case " $_dgate " in *" ticket-ops "*) [ "$ticket_enabled" -eq 1 ] && _dact=1 ;; esac
    if [ "$_dact" -eq 0 ]; then
      printf '%s:   N/A  %s（门控未启用/无安装证据）\n' "$prog" "$_ddst"
      continue
    fi
    _dpkg="$pkg_dir/${_dsrc#agent-up/}"
    [ -f "$_dpkg" ] || die2 "install-policy 登记数据件不在包基线: $_dpkg"
    if [ ! -f "$repo_root/$_ddst" ]; then
      printf '%s:   落后  %s 缺失（门控已启用）\n' "$prog" "$_ddst"
      uc_behind=$((uc_behind + 1))
      uc_new=$((uc_new + 1))
    elif cmp -s "$_dpkg" "$repo_root/$_ddst"; then
      printf '%s:   同步  %s（与包基线 cmp 一致）\n' "$prog" "$_ddst"
      uc_sync=$((uc_sync + 1))
    elif uc_lag_is_lag "$_ddst" "$repo_root/$_ddst"; then
      printf '%s:   滞后  %s（与装机指纹一致，包基线已更新；可机械跟新——见 references/upgrade.md）\n' "$prog" "$_ddst"
      uc_lag=$((uc_lag + 1))
    else
      printf '%s:   漂移  %s（与包基线不同）\n' "$prog" "$_ddst"
      uc_drift=$((uc_drift + 1))
      uc_keep=$((uc_keep + 1))
    fi
  done < "$tmp_data"
else
  printf '%s:   N/A  install-policy.rules 未登记数据件\n' "$prog"
fi

# Scaffold pieces (ticket 354): template-derived directory READMEs placed by install.sh only
# when absent. Existing scaffold files are never rewritten or merged, so their content is not
# compared — presence is the whole check. A missing scaffold is behind and counted as new.
printf '%s: 落位脚手架件（存在即跳过，内容不比较）:\n' "$prog"
if [ -s "$tmp_scaf" ]; then
  while IFS="$tab" read -r _ssrc _sdst _sgate _sdesc; do
    _sact=0
    case " $_sgate " in *" fast-lane "*) [ "$fast_enabled" -eq 1 ] && _sact=1 ;; esac
    case " $_sgate " in *" ticket-ops "*) [ "$ticket_enabled" -eq 1 ] && _sact=1 ;; esac
    case " $_sgate " in
      *" fast-lane "*|*" ticket-ops "*) : ;;
      *)
        if [ -f "$repo_root/$_sdst" ]; then
          _sact=1
        else
          while IFS="$tab" read -r _sf _sgates; do
            case " $_sgates " in
              *" $_sgate "*)
                if [ -f "$repo_root/rules/implementation/scripts/$_sf" ] || [ -f "$repo_root/scripts/$_sf" ]; then
                  _sact=1
                fi
                ;;
            esac
          done < "$tmp_files"
        fi
        ;;
    esac
    if [ "$_sact" -eq 0 ]; then
      printf '%s:   N/A  %s（门控未启用/无安装证据）\n' "$prog" "$_sdst"
      continue
    fi
    if [ -f "$repo_root/$_sdst" ]; then
      printf '%s:   同步  %s（脚手架件在盘；存在即跳过，内容不比较）\n' "$prog" "$_sdst"
      uc_sync=$((uc_sync + 1))
    else
      printf '%s:   落后  %s 缺失（脚手架件，可经 install.sh 补位；存在即跳过）\n' "$prog" "$_sdst"
      uc_behind=$((uc_behind + 1))
      uc_new=$((uc_new + 1))
    fi
  done < "$tmp_scaf"
else
  printf '%s:   N/A  install-policy.rules 未登记脚手架件\n' "$prog"
fi

# Controlled-vocabulary parity table (ticket 353): same external-data discipline as
# install-policy.rules. Optional — fixture packages and older baselines may not carry it;
# the report section then shows N/A and the checker keeps current behavior. When present
# every row is validated and any malformed row, unknown group reference, or group missing
# its authority/carriers fails closed. The engine understands three extraction modes; the
# vocabulary itself is never copied into this script.
enum_rules="$pkg_dir/scripts/enum-parity.rules"
have_enum=0
if [ -f "$enum_rules" ]; then
  have_enum=1
  LC_ALL=C awk -v groups_out="$tmp_enum_groups" -v rows_out="$tmp_enum_rows" '
    BEGIN { q = "\047"; tab = "\t" }
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    {
      line = $0
      sub(/[[:space:]]+$/, "", line)
      lastq = length(line)
      start = index(line, q)
      if (start == 0 || start == lastq || substr(line, lastq, 1) != q) { bad = 1; next }
      text = substr(line, start + 1, lastq - start - 1)
      if (text == "" || index(text, q) != 0 || index(text, tab) != 0) { bad = 1; next }
      head = substr(line, 1, start - 1)
      sub(/[[:space:]]+$/, "", head)
      nh = split(head, f, /[[:space:]]+/)
      if (f[1] == "ep_group") {
        if (nh != 2 || f[2] !~ /^[a-z][a-z0-9-]*$/ || (f[2] in seen)) { bad = 1; next }
        seen[f[2]] = 1
        order[++ng] = f[2]
        print f[2] > groups_out
        next
      }
      if (f[1] == "ep_source" || f[1] == "ep_carrier") {
        if (nh != 5) { bad = 1; next }
        g = f[2]; sc = f[3]; rel = f[4]; mode = f[5]
        if (!(g in seen)) { bad = 1; next }
        if (sc != "pkg" && sc != "repo") { bad = 1; next }
        if (rel !~ /^[A-Za-z0-9]/ || rel ~ /^\// || rel ~ /(^|\/)\.\.(\/|$)/ || rel ~ /\/\// || rel ~ /\/$/) { bad = 1; next }
        if (mode != "sh-fn-regex" && mode != "md-backticks-after" && mode != "md-table-rows") { bad = 1; next }
        if (f[1] == "ep_source") nsrc[g]++
        else ncar[g]++
        print f[1] tab g tab sc tab rel tab mode tab text > rows_out
        next
      }
      bad = 1
    }
    END {
      if (ng == 0) exit 1
      for (i = 1; i <= ng; i++) {
        g = order[i]
        if (nsrc[g] < 1 || ncar[g] < 1) exit 1
      }
      if (bad) exit 1
    }
  ' "$enum_rules" || die2 "enum-parity.rules 结构无效: $enum_rules"
fi

# Tombstone lookup (ticket 346): files still present in the repo but no longer in the
# package distribution set. A hit prints a retirement hint and the successor pointer;
# the consumer decides (hint only — never a gate, never a delete). Unregistered orphans
# keep current behavior (no output, no reclassification), so a missed registry row
# degrades harmlessly. Hits never affect the exit code or the summary counters.
if [ "$have_retired" -eq 1 ]; then
  printf '%s: 退役件墓碑（retired-files.rules 查表；提示非动作，去留裁决归消费仓）:\n' "$prog"
  while IFS="$tab" read -r _rname _rwave _rwhere; do
    if grep -qxF "$_rname" "$tmp_dist"; then continue; fi
    if [ -f "$repo_root/rules/implementation/scripts/$_rname" ]; then
      printf '%s:   退役  rules/implementation/scripts/%s（退役波 %s：%s；已不在包分发集）\n' \
        "$prog" "$_rname" "$_rwave" "$_rwhere"
    fi
    if [ -f "$repo_root/scripts/$_rname" ]; then
      printf '%s:   退役  scripts/%s（退役波 %s：%s；已不在包分发集）\n' \
        "$prog" "$_rname" "$_rwave" "$_rwhere"
    fi
  done < "$tmp_retired"
else
  printf '%s: 退役件墓碑: N/A retired-files.rules（包基线无墓碑表，维持现口径）\n' "$prog"
fi

if [ "$fast_enabled" -eq 0 ]; then
  printf '%s: 配置面: N/A delivery.rules（未启用快道）\n' "$prog"
else
  printf '%s: 配置面（delivery.rules 条件产物）:\n' "$prog"
  if [ ! -f "$repo_root/delivery.rules" ]; then
    printf '%s:   落后  delivery.rules 缺失（快道脚本已装，配置缺失）\n' "$prog"
    uc_behind=$((uc_behind + 1))
  else
    grep '^# ====' "$pkg_dir/references/templates/delivery-rules.tmpl" > "$tmp_anchors"
    [ -s "$tmp_anchors" ] || die2 'delivery-rules.tmpl 没有可核对的节锚点'
    _missing_anchor=0
    while IFS= read -r _anchor; do
      if ! grep -qF "$_anchor" "$repo_root/delivery.rules"; then
        printf '%s:   落后  delivery.rules 缺锚点: %s\n' "$prog" "$_anchor"
        _missing_anchor=1
        uc_behind=$((uc_behind + 1))
      fi
    done < "$tmp_anchors"
    if [ "$_missing_anchor" -eq 0 ]; then
      printf '%s:   锚点齐全 delivery.rules（配置内容属于项目事实，需人工核对）\n' "$prog"
      uc_sync=$((uc_sync + 1))
      uc_manual=$((uc_manual + 1))
    fi
  fi
fi

uc_check_chapters() {
  _target=$1
  _template=$2
  [ -f "$repo_root/$_target" ] || return 0
  [ -f "$pkg_dir/$_template" ] || return 0
  _missing_titles=$(awk '
    FNR==NR {
      if ($0 ~ /^###? /) {
        h=$0; sub(/^###? /,"",h)
        if (h ~ /^[0-9]+(\.[0-9]+)*\.? /) { n=h; sub(/ .*/,"",n); sub(/\.$/,"",n); keys[n]=1 }
        else { sub(/（[^）]*）$/,"",h); keys[h]=1 }
      }
      next
    }
    /^###? / {
      title=$0; sub(/^###? /,"",title)
      h=title
      if (h ~ /^[0-9]+(\.[0-9]+)*\.? /) { n=h; sub(/ .*/,"",n); sub(/\.$/,"",n); key=n }
      else { sub(/（[^）]*）$/,"",h); key=h }
      if (!(key in keys)) print title
    }
  ' "$repo_root/$_target" "$pkg_dir/$_template")
  if [ -n "$_missing_titles" ]; then
    _missing_one=$(printf '%s\n' "$_missing_titles" | tr '\n' ' ')
    printf '%s:   落后  %s 缺章节:%s\n' "$prog" "$_target" "$_missing_one"
    uc_behind=$((uc_behind + 1))
  else
    _tmpl_h=$(grep -cE '^###? ' "$pkg_dir/$_template" 2>/dev/null || true)
    [ -n "$_tmpl_h" ] || _tmpl_h=0
    if [ "$_tmpl_h" -eq 0 ]; then
      printf '%s:   N/A   %s（模板无 H2/H3 章节，跳过章节同步判定）\n' "$prog" "$_target"
    else
      printf '%s:   同步  %s（章节：模板 ⊆ 实例；含子节；项目自有条款不计漂移）\n' "$prog" "$_target"
      uc_sync=$((uc_sync + 1))
    fi
  fi
}

uc_check_blocks() {
  _target=$1
  _template=$2
  if [ ! -f "$repo_root/$_target" ]; then
    printf '%s:   落后  %s 缺失（对应包内 %s）\n' "$prog" "$_target" "$_template"
    uc_behind=$((uc_behind + 1))
    return
  fi
  _tmpl_ids=$(LC_ALL=C grep -oE '^#### R-[A-Z]{2}-[0-9]{3}' "$pkg_dir/$_template" | sed 's/^#### //' | LC_ALL=C sort -u) || _tmpl_ids=''
  _inst_ids=$(LC_ALL=C grep -oE '^#### R-[A-Z]{2}-[0-9]{3}' "$repo_root/$_target" | sed 's/^#### //' | LC_ALL=C sort -u) || _inst_ids=''
  _missing=''
  for _bid in $_tmpl_ids; do
    printf '%s\n' "$_inst_ids" | LC_ALL=C grep -qxF "$_bid" || _missing="$_missing $_bid"
  done
  _extra=''
  for _bid in $_inst_ids; do
    printf '%s\n' "$_tmpl_ids" | LC_ALL=C grep -qxF "$_bid" || _extra="$_extra $_bid"
  done
  if [ -n "$_missing" ]; then
    printf '%s:   落后  %s 缺规则块:%s\n' "$prog" "$_target" "$_missing"
    uc_behind=$((uc_behind + 1))
  fi
  if [ -n "$_extra" ]; then
    printf '%s:   漂移  %s 有包模板没有的规则块:%s\n' "$prog" "$_target" "$_extra"
    uc_drift=$((uc_drift + 1))
  fi
  if [ -z "$_missing" ] && [ -z "$_extra" ]; then
    printf '%s:   同步  %s（规则块 ID 集与包内一致；不比较块内语义）\n' "$prog" "$_target"
    uc_sync=$((uc_sync + 1))
  fi
}

# Controlled-vocabulary extraction (ticket 353): three data-declared modes print one
# word per line or exit non-zero. Callers must treat non-zero, an empty output file, or
# an unreadable source as fatal — an empty set is never "consistent".
uc_enum_extract() {
  _ee_file=$1
  _ee_mode=$2
  _ee_marker=$3
  case $_ee_mode in
    sh-fn-regex)
      LC_ALL=C awk -v marker="$_ee_marker" '
        BEGIN { q = "\047" }
        !infn && index($0, marker) == 1 { infn = 1; next }
        infn && /grep[[:space:]]+-Eq/ {
          line = $0
          while ((rstart = index(line, q)) > 0) {
            line = substr(line, rstart + 1)
            rend = index(line, q)
            if (rend == 0) exit 1
            s = substr(line, 1, rend - 1)
            line = substr(line, rend + 1)
            if (substr(s, 1, 2) != "^(" || substr(s, length(s) - 1, 2) != ")$") continue
            s = substr(s, 3, length(s) - 4)
            n = split(s, a, "|")
            for (i = 1; i <= n; i++) {
              if (a[i] == "" || a[i] ~ /[^A-Za-z0-9_.-]/) exit 1
              print a[i]
              got++
            }
            done = 1
            exit 0
          }
          exit 1
        }
        infn && /^}/ { exit 1 }
        END { if (!done || got == 0) exit 1 }
      ' "$_ee_file"
      ;;
    md-backticks-after)
      LC_ALL=C awk -v marker="$_ee_marker" '
        BEGIN { tick = "\140" }
        !hit && index($0, marker) {
          hit = 1
          rest = substr($0, index($0, marker) + length(marker))
          while ((rstart = index(rest, tick)) > 0) {
            rest = substr(rest, rstart + 1)
            rend = index(rest, tick)
            if (rend == 0) exit 1
            w = substr(rest, 1, rend - 1)
            rest = substr(rest, rend + 1)
            if (w == "" || w ~ /[[:space:]]/) exit 1
            print w
            got++
          }
        }
        END { if (!hit) exit 1; if (got == 0) exit 2 }
      ' "$_ee_file"
      ;;
    md-table-rows)
      LC_ALL=C awk -v marker="$_ee_marker" '
        function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
        !hdr && index($0, marker) == 1 { hdr = 1; next }
        hdr && /^\|/ {
          cell = $0
          sub(/^\|/, "", cell)
          sub(/\|.*$/, "", cell)
          cell = trim(cell)
          if (cell == "" || cell ~ /^[-: ]+$/) next
          print cell
          got++
          next
        }
        hdr && !/^\|/ { exit 0 }
        END { if (!hdr) exit 1; if (got == 0) exit 2 }
      ' "$_ee_file"
      ;;
    *)
      return 1
      ;;
  esac
}

# Join one-word-per-line files into an inline 、-separated list for report lines.
uc_enum_join() {
  LC_ALL=C awk 'NR == 1 { printf "%s", $0; next } { printf "、%s", $0 } END { print "" }' "$1"
}

printf '%s: 规则块与章节集（块内语义不比较）:\n' "$prog"
uc_check_blocks AGENTS.md references/templates/AGENTS.md.tmpl
if [ "$layout" = modern ] || [ "$layout" = mixed ]; then
  uc_check_blocks rules/core.md references/templates/core.md.tmpl
  uc_check_blocks rules/assessment.md references/templates/assessment.md.tmpl
  uc_check_blocks rules/implementation/discipline.md references/templates/discipline.md.tmpl
  uc_check_blocks rules/project.md references/templates/project.md.tmpl
  uc_check_blocks rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl
  uc_check_blocks rules/implementation/roles/review.md references/templates/agents-review.md.tmpl
  uc_check_blocks rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl
  uc_check_blocks rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl
  uc_check_chapters rules/assessment.md references/templates/assessment.md.tmpl
  uc_check_chapters rules/implementation/discipline.md references/templates/discipline.md.tmpl
  uc_check_chapters rules/project.md references/templates/project.md.tmpl
else
  printf '%s:   N/A  rules/ 与 rules/implementation/roles/ 块检查（旧式兼容布局不要求新路径）\n' "$prog"
fi

# Controlled-vocabulary parity (ticket 353): authorities extracted from the live sources
# named in enum-parity.rules; every carrier must contain the full set and no unregistered
# word. Missing repo carriers are N/A (legacy/conditional surfaces); package carriers and
# all extraction failures are fatal (exit 2) — an empty extraction is never "consistent".
if [ "$have_enum" -eq 0 ]; then
  printf '%s: 受控词表: N/A enum-parity.rules（包基线无此数据件：旧版包或未随包分发；词表比对跳过，存量对账继续）\n' "$prog"
elif [ "$layout" = legacy ]; then
  printf '%s: 受控词表: N/A 旧式兼容布局无 rules/ 权威源（词表比对按现代布局口径）\n' "$prog"
else
  printf '%s: 受控词表（enum-parity.rules 权威源抽取 → 载体全集双向比对）:\n' "$prog"
  while IFS= read -r _g; do
    : > "$tmp_enum_auth"
    while IFS="$tab" read -r _ecmd _eg _escope _erel _emode _emarker; do
      [ "$_ecmd" = ep_source ] || continue
      [ "$_eg" = "$_g" ] || continue
      case $_escope in
        pkg) _efile="$pkg_dir/$_erel" ;;
        repo) _efile="$repo_root/$_erel" ;;
      esac
      [ -f "$_efile" ] || die2 "enum-parity.rules: 组 $_g 权威源不在场（${_escope}:${_erel}）"
      _erc=0
      uc_enum_extract "$_efile" "$_emode" "$_emarker" >> "$tmp_enum_auth" || _erc=$?
      if [ "$_erc" -eq 2 ]; then
        die2 "enum-parity.rules: 组 $_g 权威源抽出空集（${_escope}:${_erel}；不得以空集当一致）"
      elif [ "$_erc" -ne 0 ]; then
        die2 "enum-parity.rules: 组 $_g 权威源抽取失败（${_escope}:${_erel}，mode=${_emode}，marker=${_emarker}）"
      fi
    done < "$tmp_enum_rows"
    LC_ALL=C sort -u "$tmp_enum_auth" -o "$tmp_enum_auth"
    [ -s "$tmp_enum_auth" ] || die2 "enum-parity.rules: 组 $_g 权威源抽出空集（不得以空集当一致）"
    _gauth_n=$(LC_ALL=C awk 'END { print NR }' "$tmp_enum_auth")
    while IFS="$tab" read -r _ecmd _eg _escope _erel _emode _emarker; do
      [ "$_ecmd" = ep_carrier ] || continue
      [ "$_eg" = "$_g" ] || continue
      case $_escope in
        pkg) _efile="$pkg_dir/$_erel"; _elabel="pkg:$_erel" ;;
        repo) _efile="$repo_root/$_erel"; _elabel="$_erel" ;;
      esac
      if [ ! -f "$_efile" ]; then
        case $_escope in
          pkg) die2 "enum-parity.rules: 组 $_g 载体不在包基线（${_erel}）" ;;
          repo) printf '%s:   N/A  词表载体 %s（组 %s：文件不在场）\n' "$prog" "$_elabel" "$_g" ;;
        esac
        continue
      fi
      _erc=0
      uc_enum_extract "$_efile" "$_emode" "$_emarker" > "$tmp_enum_words" || _erc=$?
      if [ "$_erc" -eq 2 ]; then
        die2 "enum-parity.rules: 组 $_g 载体抽出空集（${_escope}:${_erel}；不得以空集当一致）"
      elif [ "$_erc" -ne 0 ]; then
        die2 "enum-parity.rules: 组 $_g 载体抽取失败（${_escope}:${_erel}，mode=${_emode}，marker=${_emarker}）"
      fi
      [ -s "$tmp_enum_words" ] || die2 "enum-parity.rules: 组 $_g 载体抽出空集（${_escope}:${_erel}；不得以空集当一致）"
      LC_ALL=C sort -u "$tmp_enum_words" -o "$tmp_enum_words"
      LC_ALL=C comm -23 "$tmp_enum_auth" "$tmp_enum_words" > "$tmp_enum_missing"
      LC_ALL=C comm -13 "$tmp_enum_auth" "$tmp_enum_words" > "$tmp_enum_extra"
      if [ -s "$tmp_enum_missing" ] || [ -s "$tmp_enum_extra" ]; then
        if [ -s "$tmp_enum_missing" ]; then
          printf '%s:   落后  %s 词表缺词（组 %s）：%s\n' \
            "$prog" "$_elabel" "$_g" "$(uc_enum_join "$tmp_enum_missing")"
          uc_behind=$((uc_behind + 1))
        fi
        if [ -s "$tmp_enum_extra" ]; then
          printf '%s:   漂移  %s 词表含未登记词（组 %s）：%s\n' \
            "$prog" "$_elabel" "$_g" "$(uc_enum_join "$tmp_enum_extra")"
          uc_drift=$((uc_drift + 1))
        fi
      else
        printf '%s:   同步  %s（组 %s：词表 %d 词全集一致）\n' "$prog" "$_elabel" "$_g" "$_gauth_n"
        uc_sync=$((uc_sync + 1))
      fi
    done < "$tmp_enum_rows"
  done < "$tmp_enum_groups"
fi

uc_check_presence() {
  _path=$1
  _label=$2
  if [ -f "$repo_root/$_path" ]; then
    printf '%s:   人工核对 %s（仅确认存在，不判定内容同步）\n' "$prog" "$_path"
    uc_manual=$((uc_manual + 1))
  else
    printf '%s:   落后  %s 缺失（%s）\n' "$prog" "$_path" "$_label"
    uc_behind=$((uc_behind + 1))
  fi
}

printf '%s: 定制产物与 manifest README（只核存在性；Conditional 目录未生成时 N/A）:\n' "$prog"
if [ "$layout" = modern ] || [ "$layout" = mixed ]; then
  uc_check_presence rules/README.md '模板 manifest 目录 README'
  uc_check_presence facts/README.md '模板 manifest 目录 README'
  uc_check_presence facts/project/artifacts.yaml '模板 manifest 产物索引'
fi
if [ "$layout" = legacy ] || [ "$layout" = mixed ]; then
  uc_check_presence docs/development-process.md '旧布局流程权威，保留原路径'
  uc_check_presence docs/README.md '旧布局目录 README，保留原路径'
  uc_check_presence docs/agent/artifacts.yaml '旧布局产物索引，保留原路径'
  for _role in implementation review commit; do
    uc_check_presence "docs/agent/roles/$_role.md" '旧布局角色合同，保留并按登记路径读取'
  done
fi
while IFS= read -r _manifest_path; do
  _manifest_dir=${_manifest_path%/README.md}
  if [ -d "$repo_root/$_manifest_dir" ]; then
    uc_check_presence "$_manifest_path" '模板 manifest 中已生成的 Conditional README'
  else
    printf '%s:   N/A  %s（Conditional 目录不存在，未生成）\n' "$prog" "$_manifest_path"
  fi
  if [ "$layout" = legacy ] || [ "$layout" = mixed ]; then
    case $_manifest_path in
      facts/requirements/tickets/README.md) _legacy_path=docs/issues/README.md ;;
      facts/requirements/specs/README.md) _legacy_path=docs/specs/README.md ;;
      facts/requirements/research/README.md) _legacy_path=docs/research/README.md ;;
      rules/implementation/scripts/README.md) _legacy_path=scripts/README.md ;;
      *) _legacy_path='' ;;
    esac
    if [ -n "$_legacy_path" ]; then
      _legacy_dir=${_legacy_path%/README.md}
      if [ -d "$repo_root/$_legacy_dir" ]; then
        uc_check_presence "$_legacy_path" '旧布局中已存在的条件目录 README；保留旧路径'
      else
        printf '%s:   N/A  %s（旧布局 Conditional 目录不存在，未生成）\n' "$prog" "$_legacy_path"
      fi
    fi
  fi
done < "$tmp_readmes"
printf '%s:   人工核对 <目录>/README.md 动态 Emits（按目标仓已登记/新建治理目录逐项检查）\n' "$prog"
uc_manual=$((uc_manual + 1))

printf '%s: Derived 面: 人工回访（本器不验证生成新鲜度；按 references/upgrade.md §5 回访项目地图及其他 Derived）\n' "$prog"
uc_manual=$((uc_manual + 1))
printf '%s: 汇总: 自动同步 %d，落后 %d，漂移 %d，双布局冲突 %d，人工核对 %d\n' \
  "$prog" "$uc_sync" "$uc_behind" "$uc_drift" "$uc_conflict" "$uc_manual"
# 装机指纹汇总行（票 347：汇总行字节不变，其后接一行指纹汇总；缺锁＝一行提示；滞后
# 不计入退出码，退出条件维持 drift/behind/conflict 原样；锁的一切问题不 exit 2）
uc_lock_n=$(LC_ALL=C awk 'END { print NR }' "$tmp_lock")
if [ "$uc_lock_usable" -eq 1 ]; then
  printf '%s: 装机指纹: 锁在位（%d 件记录，算法 sha256），滞后 %d（滞后不计入退出码）\n' \
    "$prog" "$uc_lock_n" "$uc_lag"
  if [ "$uc_sha_missing" -eq 1 ]; then
    printf '%s: 装机指纹: SHA-256 工具不可用——滞后判定退化现口径（按漂移对账）\n' "$prog"
  fi
else
  printf '%s: 装机指纹: %s\n' "$prog" "$uc_lock_hint"
fi

# ---- 升级事实面（票 354）：脚本只给可核对事实——上次装机日期、新增/跟新/保留三数、
#      备份目录、变更清单文件、更新日志待读日期区间。能力条目由 agent 按
#      references/upgrade.md 固定格式转述（只引用本行给出的区间条目、区间无条目须明说、
#      不得从文件名倒推能力），本脚本不替它下结论。----
uc_install_last=$(LC_ALL=C awk -F'\t' '$4 > m { m = $4 } END { if (m != "") print m }' "$tmp_lock" 2>/dev/null || true)
if [ -n "$uc_install_last" ]; then
  uc_last_show="$uc_install_last"
else
  uc_last_show='日期未知（装机指纹锁缺失或不可读）'
fi
uc_backup_rel='rules/implementation/scripts/.install-backup'
uc_changes_rel='rules/implementation/scripts/.install-changes'
uc_backup_show="$uc_backup_rel"
if [ -d "$repo_root/$uc_backup_rel" ]; then
  uc_bk_latest=$(LC_ALL=C find "$repo_root/$uc_backup_rel" -mindepth 1 -maxdepth 1 2>/dev/null | LC_ALL=C sort | tail -n 1)
  uc_bk_latest=${uc_bk_latest##*/}
  [ -z "$uc_bk_latest" ] || uc_backup_show="$uc_backup_rel/$uc_bk_latest"
fi
uc_changes_show="$uc_changes_rel"
if [ -d "$repo_root/$uc_changes_rel" ]; then
  uc_ch_latest=$(LC_ALL=C find "$repo_root/$uc_changes_rel" -mindepth 1 -maxdepth 1 2>/dev/null | LC_ALL=C sort | tail -n 1)
  uc_ch_latest=${uc_ch_latest##*/}
  [ -z "$uc_ch_latest" ] || uc_changes_show="$uc_changes_rel/$uc_ch_latest"
fi
uc_cl_show='无（包基线缺 CHANGELOG.md）'
if [ -f "$pkg_dir/CHANGELOG.md" ]; then
  uc_cl_dates=$(LC_ALL=C sed -n 's/^## \([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\).*/\1/p' "$pkg_dir/CHANGELOG.md")
  if [ -n "$uc_cl_dates" ]; then
    if [ -n "$uc_install_last" ]; then
      uc_cl_todo=$(printf '%s\n' "$uc_cl_dates" | LC_ALL=C awk -v d="$uc_install_last" '$1 > d')
    else
      uc_cl_todo=$uc_cl_dates
    fi
    if [ -z "$uc_cl_todo" ]; then
      uc_cl_show='无（上次装机后包更新日志无新条目）'
    else
      uc_cl_first=$(printf '%s\n' "$uc_cl_todo" | LC_ALL=C sort | head -n 1)
      uc_cl_lastd=$(printf '%s\n' "$uc_cl_todo" | LC_ALL=C sort | tail -n 1)
      uc_cl_n=$(printf '%s\n' "$uc_cl_todo" | LC_ALL=C awk 'NF { n++ } END { print n + 0 }')
      if [ -n "$uc_install_last" ]; then
        uc_cl_show="${uc_cl_first}..${uc_cl_lastd}（${uc_cl_n} 条）"
      else
        uc_cl_show="全部 ${uc_cl_first}..${uc_cl_lastd}（${uc_cl_n} 条；锁缺失无起点）"
      fi
    fi
  fi
fi
printf '%s: 升级事实: 上次装机 %s；新增 %d、跟新 %d、保留 %d；备份目录 %s；变更清单 %s；更新日志待读 %s\n' \
  "$prog" "$uc_last_show" "$uc_new" "$uc_lag" "$uc_keep" "$uc_backup_show" "$uc_changes_show" "$uc_cl_show"

if [ "$uc_drift" -gt 0 ] || [ "$uc_behind" -gt 0 ] || [ "$uc_conflict" -gt 0 ]; then
  printf '%s: 有差距（处置流程见 references/upgrade.md；人工核对项仍须完成）\n' "$prog"
  exit 1
fi
printf '%s: 自动检查面无差距；不代表人工核对面或 Derived 已同步\n' "$prog"
exit 0

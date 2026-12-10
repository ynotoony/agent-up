#!/bin/sh
# Input: 一个或多个仓库根相对路径，可选 --repo-root <dir> 与 --hook <file>；路径→套件映射只读取自映射源内 case "$_g4p" 分支块。
# Output: 逐路径「套件／文档／夹具」三段清单与汇总行；映射未命中写「未识别」并指名回落分支；全程只读（零写入、不建临时文件）。
# Pos: 派发前影响扫描入口——与提交门禁的路径→套件映射同源（解析映射源分支块，不另存映射表）；编排入口的 impact 子步委派本件。

set -eu
set -f

TAB=$(printf '\t')
NL='
'

die2() {
  printf 'impact-scan: %s\n' "$1" >&2
  exit 2
}

usage() {
  cat <<'USAGE'
用法: sh impact-scan.sh [--repo-root <dir>] [--hook <file>] <path>...
参数:
  --repo-root <dir>  仓库根目录；缺省取当前目录所属 Git 工作区顶层，再缺省按脚本落位推导
  --hook <file>      映射源文件；缺省 <repo-root>/.githooks/pre-commit
  <path>...          待扫的仓库根相对路径（可给多个；目录与尚不存在的新件路径均可）
输出:
  逐路径三段——套件（读自映射源分支块；未命中写「未识别」）、文档（登记文档：已登记／待登记／本件）、
  夹具（引用该面的既有测试夹具 file:line）；末行汇总。全程只读：不写工作区、不建临时文件。
退出码: 0 全部路径映射命中；1 存在「未识别」路径（逐条指名，不猜测）；
        2 用法或环境错误（无路径参数、仓库根不可解析、映射源缺失或分支块解析失败）。
USAGE
}

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P) || die2 '脚本目录不可解析'

repo_root=''
hook_file=''
paths_buf=''
n_paths=0
while [ $# -gt 0 ]; do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --repo-root)
      [ $# -ge 2 ] || { usage >&2; die2 '--repo-root 需要 <dir>'; }
      repo_root=$2
      shift 2
      ;;
    --hook)
      [ $# -ge 2 ] || { usage >&2; die2 '--hook 需要 <file>'; }
      hook_file=$2
      shift 2
      ;;
    -*)
      usage >&2
      die2 "未知参数: $1"
      ;;
    *)
      paths_buf="${paths_buf}${1}
"
      n_paths=$((n_paths + 1))
      shift
      ;;
  esac
done
[ "$n_paths" -ge 1 ] || { usage >&2; die2 '至少给一个待扫路径'; }

if [ -n "$repo_root" ]; then
  [ -d "$repo_root" ] || die2 "仓库根不存在: ${repo_root}"
  repo_root=$(CDPATH='' cd -- "$repo_root" && pwd -P) || die2 "仓库根物理路径不可解析: ${repo_root}"
else
  repo_root=$(git rev-parse --show-toplevel 2>/dev/null || true)
  if [ -z "$repo_root" ]; then
    for _cand in "${script_dir}/../.." "${script_dir}/../../.."; do
      [ -d "${_cand}/.githooks" ] || continue
      repo_root=$(CDPATH='' cd -- "$_cand" && pwd -P) || repo_root=''
      if [ -n "$repo_root" ]; then
        break
      fi
    done
  fi
  [ -n "$repo_root" ] || die2 '仓库根不可解析：请显式传 --repo-root <dir>'
fi

hook_rel='.githooks/pre-commit'
[ -n "$hook_file" ] || hook_file="${repo_root}/${hook_rel}"
[ -f "$hook_file" ] || {
  printf 'impact-scan: 仓库根: %s\n' "$repo_root"
  printf 'impact-scan: 映射源: %s（缺失）\n' "$hook_file"
  printf 'impact-scan: 套件: 未识别（映射源缺失，不猜测；与提交门禁同源须先补映射源）\n'
  die2 "映射源缺失: ${hook_file}"
}

# 映射源解析：只认 case "$_g4p" 分支块，逐分支累积到 ;; 后按首个 ) 拆「模式｜动作」；动作分类 suites／fallback／docskip／nondoc，嵌套 case、缺 )、未闭合、零 suites 分支一律 fail-closed。
# shellcheck disable=SC2016  # awk 程序必须单引号防 shell 展开 $0 与 ${_g4p}，展开即破坏语义——SC2016 为形态必需非缺陷
awk_prog='
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
BEGIN { inblk = 0; buf = ""; err = ""; nsuit = 0 }
{
  line = trim($0)
  if (inblk == 0) {
    if (line ~ /^case[ \t]+"?\$_g4p"?[ \t]+in$/) { inblk = 1; buf = "" }
    next
  }
  if (line == "esac") {
    if (buf != "") { err = "分支未以 ;; 结束: " buf }
    inblk = 0
    next
  }
  if (line ~ /^#/) next
  if (line == "") next
  if (line ~ /^case[ \t]/) { err = "映射块内出现嵌套 case: " line; next }
  buf = (buf == "" ? line : buf " " line)
  if (line ~ /;;[ \t]*$/) {
    p = index(buf, ")")
    if (p == 0) { err = "分支缺 ): " buf; buf = ""; next }
    pat = trim(substr(buf, 1, p - 1))
    act = trim(substr(buf, p + 1))
    sub(/;;[ \t]*$/, "", act)
    act = trim(act)
    kind = "other"
    pay = ""
    if (act ~ /suites=/) {
      kind = "suites"
      s = act
      sub(/^[^"]*"/, "", s)
      sub(/".*$/, "", s)
      sub(/^\$\{?suites\}?[ \t]*/, "", s)
      pay = trim(s)
      if (pay == "") { err = "suites 分支载荷为空: " buf }
      nsuit++
    } else if (act ~ /fallback[ \t]*=[ \t]*1/) {
      kind = "fallback"
    } else if (act ~ /(^|[^A-Za-z0-9_])continue([^A-Za-z0-9_]|$)/) {
      kind = "docskip"
    } else if (act ~ /docs_only[ \t]*=[ \t]*0/) {
      kind = "nondoc"
    }
    printf "%s\t%s\t%s\n", kind, pat, pay
    buf = ""
  }
}
END {
  if (err != "") { printf "ERR\t%s\n", err; exit 0 }
  if (inblk == 1) { printf "ERR\t映射块未闭合（缺 esac）\n"; exit 0 }
  if (nsuit == 0) { printf "ERR\t映射块零 suites 分支\n"; exit 0 }
}
'

map_rows=$(LC_ALL=C awk "$awk_prog" "$hook_file") || die2 "映射源读取失败: ${hook_file}"
case $map_rows in
  ERR"$TAB"*)
    printf 'impact-scan: 仓库根: %s\n' "$repo_root"
    printf 'impact-scan: 映射源: %s\n' "$hook_file"
    printf 'impact-scan: 套件: 未识别（映射源解析失败，不猜测）\n'
    die2 "映射源解析失败: ${map_rows#ERR"$TAB"}"
    ;;
esac

# 登记文档种子（扫描输入，非映射副本）：每条的适用性由仓库数据推导——文档含该路径即「已登记」，
# 新件则看同目录含 -／_ 的兄弟件是否在该文档登记；无证据即写「未识别」，不臆断。
doc_seeds='agent-up/scripts/README.md
dev/package-manifest.rules
agent-up/scripts/install-policy.rules
facts/project/artifacts.yaml
dev/checks/registry.rules'

# 夹具面（只读枚举）：套件与测试辅助件＋tests/fixtures 树。
fixture_files=$(
  cd "$repo_root" || exit 2
  find dev/tests -maxdepth 1 -type f -name '*.sh' -print 2>/dev/null
  find tests/fixtures -type f -print 2>/dev/null
) || fixture_files=''

pattern_hit() {
  # $1=路径 $2=| 分隔模式表 → 命中返回 0（case 模式取自未加引号的展开，与映射源同语义）
  _ph_path=$1
  _ph_list=$2
  _ph_old=$IFS
  IFS='|'
  for _ph_p in $_ph_list; do
    [ -n "$_ph_p" ] || continue
    # shellcheck disable=SC2254  # 模式须取自未加引号的展开才具通配语义（与映射源 case 分支同语义），加引号即退化为字面匹配
    case "$_ph_path" in
      $_ph_p) IFS=$_ph_old; return 0 ;;
    esac
  done
  IFS=$_ph_old
  return 1
}

name_distinctive() {
  # 件名含 - 或 _ 才作登记证据（排除 README.md 等通用名，避免误判已登记／待登记）
  case $1 in
    *-*|*_*) return 0 ;;
  esac
  return 1
}

re_escape() {
  # 正则元字符转义（路径与件名进 grep -E 前统一过一遍）
  printf '%s' "$1" | LC_ALL=C sed -e 's/[][\\.*^$+?(){}|]/\\&/g'
}

doc_mentions() {
  # $1=文档绝对路径 $2=仓库根相对路径 $3=件名 → 该文档登记了此路径返回 0；全路径证据须带目录段且两侧非路径字符（裸件名路径无从判定引用对象，不猜），
  # 件名证据只认含 -／_ 的件名，两侧非件名字符（允许前接 / 以覆盖 scripts/<件名> 登记行）。
  _dm_file=$1
  _dm_path=$2
  _dm_base=$3
  case $_dm_path in
    */*)
      _dm_pat=$(printf '(^|[^A-Za-z0-9_./-])%s($|[^A-Za-z0-9_./-])' "$(re_escape "$_dm_path")")
      if LC_ALL=C grep -q -E -- "$_dm_pat" "$_dm_file" 2>/dev/null; then
        return 0
      fi
      ;;
  esac
  name_distinctive "$_dm_base" || return 1
  _dm_pat=$(printf '(^|[^A-Za-z0-9_-])%s($|[^A-Za-z0-9_-])' "$(re_escape "$_dm_base")")
  if LC_ALL=C grep -q -E -- "$_dm_pat" "$_dm_file" 2>/dev/null; then
    return 0
  fi
  return 1
}

sibling_needles() {
  # $1=目录（仓库根相对）→ 该目录内含 -／_ 的同目录件名，每行一个，最多 40 件
  [ -d "${repo_root}/$1" ] || return 0
  _sn_n=0
  find "${repo_root}/$1" -maxdepth 1 -mindepth 1 -type f -print 2>/dev/null |
    while IFS= read -r _sn_f; do
      _sn_b=${_sn_f##*/}
      name_distinctive "$_sn_b" || continue
      printf '%s\n' "$_sn_b"
      _sn_n=$((_sn_n + 1))
      [ "$_sn_n" -lt 40 ] || break
    done
}

scan_path() {
  _sp=$1
  _sp_base=${_sp##*/}
  _sp_dir=${_sp%/*}
  if [ "$_sp_dir" = "$_sp" ]; then
    _sp_dir='.'
  fi
  _sp_hit=0
  _sp_suites=''
  _sp_fb=0
  _sp_doc_decided=0
  _sp_doconly=0
  _sp_old=$IFS
  IFS=$NL
  for _sp_row in $map_rows; do
    IFS=$_sp_old
    _sp_kind=${_sp_row%%"$TAB"*}
    _sp_rest=${_sp_row#*"$TAB"}
    _sp_pat=${_sp_rest%%"$TAB"*}
    _sp_pay=${_sp_rest#*"$TAB"}
    case $_sp_kind in
      suites)
        if [ "$_sp_hit" -eq 0 ] && pattern_hit "$_sp" "$_sp_pat"; then
          _sp_hit=1
          _sp_suites=$_sp_pay
        fi
        ;;
      fallback)
        if pattern_hit "$_sp" "$_sp_pat"; then
          _sp_fb=1
        fi
        ;;
      docskip)
        if [ "$_sp_doc_decided" -eq 0 ] && pattern_hit "$_sp" "$_sp_pat"; then
          _sp_doc_decided=1
          _sp_doconly=1
        fi
        ;;
      nondoc)
        if [ "$_sp_doc_decided" -eq 0 ] && pattern_hit "$_sp" "$_sp_pat"; then
          _sp_doc_decided=1
          _sp_doconly=0
        fi
        ;;
    esac
    IFS=$NL
  done
  IFS=$_sp_old

  printf 'impact-scan: 路径: %s\n' "$_sp"
  if [ "$_sp_hit" -eq 1 ]; then
    printf 'impact-scan:   套件: %s\n' "$_sp_suites"
  else
    printf 'impact-scan:   套件: 未识别（映射源无分支命中）\n'
    if [ "$_sp_fb" -eq 1 ]; then
      printf 'impact-scan:   回落: 映射源 fallback 分支命中（处置由映射源回落分支承载，本件不猜测套件）\n'
    else
      printf 'impact-scan:   回落: 映射源无 fallback 分支命中（不猜测）\n'
    fi
  fi
  if [ "$_sp_doc_decided" -eq 1 ] && [ "$_sp_doconly" -eq 1 ]; then
    printf 'impact-scan:   文档面: 映射源判定为纯文档分支（跳过套件映射）\n'
  fi

  # 文档段：登记文档是否已含该路径；未含者按同目录件登记证据判「待登记」（证据逐条给出，不臆断）。
  _sp_docs=0
  _sp_pending=0
  _sp_penddocs=''
  _sp_sib=$(sibling_needles "$_sp_dir")
  _sp_dold=$IFS
  IFS=$NL
  for _sp_doc in $doc_seeds; do
    IFS=$_sp_dold
    if [ "$_sp_doc" = "$_sp" ]; then
      printf 'impact-scan:   文档: %s 本件\n' "$_sp_doc"
      _sp_docs=$((_sp_docs + 1))
      IFS=$NL
      continue
    fi
    _sp_docabs="${repo_root}/${_sp_doc}"
    if [ ! -f "$_sp_docabs" ]; then
      printf 'impact-scan:   文档: %s 未识别（登记文档不存在）\n' "$_sp_doc"
      IFS=$NL
      continue
    fi
    _sp_reg=0
    if doc_mentions "$_sp_docabs" "$_sp" "$_sp_base"; then
      _sp_reg=1
    fi
    if [ "$_sp_reg" -eq 1 ]; then
      printf 'impact-scan:   文档: %s 已登记（该文档含此路径）\n' "$_sp_doc"
      _sp_docs=$((_sp_docs + 1))
      IFS=$NL
      continue
    fi
    if [ -n "$_sp_sib" ]; then
      _sp_ev=''
      _sp_sold=$IFS
      IFS=$NL
      for _sp_s in $_sp_sib; do
        IFS=$_sp_sold
        _sp_spat=$(printf '(^|[^A-Za-z0-9_-])%s($|[^A-Za-z0-9_-])' "$(re_escape "$_sp_s")")
        if LC_ALL=C grep -q -E -- "$_sp_spat" "$_sp_docabs" 2>/dev/null; then
          _sp_ev=$_sp_s
          break
        fi
        IFS=$NL
      done
      IFS=$_sp_sold
      if [ -n "$_sp_ev" ]; then
        printf 'impact-scan:   文档: %s 待登记（依据：同目录件 %s 在该文档登记）\n' "$_sp_doc" "$_sp_ev"
        _sp_docs=$((_sp_docs + 1))
        _sp_pending=$((_sp_pending + 1))
        _sp_penddocs="${_sp_penddocs}${_sp_doc}
"
      fi
    fi
    IFS=$NL
  done
  IFS=$_sp_dold
  if [ "$_sp_docs" -eq 0 ]; then
    printf 'impact-scan:   文档: 未识别（无登记文档引用该路径或其同目录件）\n'
  fi

  # 夹具段：①映射命中套件的套件文件（会被打红的既有夹具载体）；②既有夹具中直接引用该路径者；
  # ③待登记文档被既有夹具引用者（登记未齐即打红的面）。逐条 file:line，命中上限 8 条。
  if [ "$_sp_hit" -eq 1 ]; then
    _sp_sold=$IFS
    IFS=' '
    for _sp_s in $_sp_suites; do
      IFS=$_sp_sold
      [ -n "$_sp_s" ] || continue
      if [ -f "${repo_root}/dev/tests/suite-${_sp_s}.sh" ]; then
        printf 'impact-scan:   夹具: dev/tests/suite-%s.sh（映射命中套件载体）\n' "$_sp_s"
      else
        printf 'impact-scan:   夹具: dev/tests/suite-%s.sh 未识别（套件文件不存在）\n' "$_sp_s"
      fi
      IFS=' '
    done
    IFS=$_sp_sold
  fi
  _sp_needles=$_sp
  if name_distinctive "$_sp_base"; then
    _sp_needles="${_sp_needles}
${_sp_base}"
  fi
  if [ "$_sp_pending" -ge 1 ]; then
    _sp_pold=$IFS
    IFS=$NL
    for _sp_pd in $_sp_penddocs; do
      IFS=$_sp_pold
      [ -n "$_sp_pd" ] || continue
      _sp_needles="${_sp_needles}
${_sp_pd}"
      _sp_pdb=${_sp_pd##*/}
      if name_distinctive "$_sp_pdb"; then
        _sp_needles="${_sp_needles}
${_sp_pdb}"
      fi
      IFS=$NL
    done
    IFS=$_sp_pold
  fi
  _sp_fh=0
  _sp_fshown=0
  _sp_fold=$IFS
  IFS=$NL
  for _sp_f in $fixture_files; do
    IFS=$_sp_fold
    _sp_out=$(printf '%s\n' "$_sp_needles" | LC_ALL=C grep -n -F -f - "${repo_root}/${_sp_f}" 2>/dev/null || true)
    if [ -n "$_sp_out" ]; then
      _sp_lold=$IFS
      IFS=$NL
      for _sp_l in $_sp_out; do
        IFS=$_sp_lold
        [ -n "$_sp_l" ] || continue
        _sp_fh=$((_sp_fh + 1))
        if [ "$_sp_fshown" -lt 8 ]; then
          _sp_fshown=$((_sp_fshown + 1))
          printf 'impact-scan:   夹具: %s:%s\n' "$_sp_f" "${_sp_l%%:*}"
        fi
        IFS=$NL
      done
      IFS=$_sp_lold
    fi
    IFS=$NL
  done
  IFS=$_sp_fold
  if [ "$_sp_fh" -eq 0 ]; then
    printf 'impact-scan:   夹具: 未识别（无既有夹具引用该面）\n'
  elif [ "$_sp_fh" -gt "$_sp_fshown" ]; then
    printf 'impact-scan:   夹具: 共 %s 处（已列 %s 处，其余略）\n' "$_sp_fh" "$_sp_fshown"
  else
    printf 'impact-scan:   夹具: 共 %s 处\n' "$_sp_fh"
  fi

  return "$((1 - _sp_hit))"
}

printf 'impact-scan: 仓库根: %s\n' "$repo_root"
printf 'impact-scan: 映射源: %s（与提交门禁同源；本件只读零写入）\n' "$hook_file"

n_hit=0
n_miss=0
_old=$IFS
IFS=$NL
for _p in $paths_buf; do
  IFS=$_old
  [ -n "$_p" ] || continue
  if scan_path "$_p"; then
    n_hit=$((n_hit + 1))
  else
    n_miss=$((n_miss + 1))
  fi
  IFS=$NL
done
IFS=$_old

printf 'impact-scan: 汇总: 路径 %s；映射命中 %s；未识别 %s\n' "$((n_hit + n_miss))" "$n_hit" "$n_miss"
[ "$n_miss" -eq 0 ] || exit 1
exit 0

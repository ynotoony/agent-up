#!/bin/sh
# Input: .githooks/pre-commit 的「[pre-commit] 门禁 N/M …」横幅行；--write/--check <file>、可选 --repo-root <dir>、--after <substr>。
# Output: 文件内治理门禁生成块写入或核对报告；--write 只改块内、块外逐字节不动；--check 漂移/缺块 exit 1，用法或环境错误 exit 2。
# Pos: 治理门禁清单生成器（模板与实例共用同一输出）；包侧手写源，仓侧镜像由 generate-mirrors.sh 生成。

set -eu

start_marker='<!-- governance-gates: generated from=.githooks/pre-commit -->'
end_marker='<!-- /governance-gates -->'

usage() {
  cat <<'USAGE'
用法: sh generate-governance-gates.sh --write <file> [--repo-root <dir>] [--after <substr>]
      sh generate-governance-gates.sh --check <file> [--repo-root <dir>]
参数:
  --write <file>   写入/替换文件内治理门禁生成块；块缺失时插到 --after 命中行之后（缺省追加到文件尾）
  --check <file>   重算并与文件内生成块逐字节比对；块缺失或漂移 exit 1，不写文件
  --repo-root <dir> 仓根（其 .githooks/pre-commit 为唯一数据源）；缺省自脚本落位向上查找
  --after <substr> 仅 --write 插入时使用：插到首个含该子串的行之后；未命中 exit 2
  -h / --help      打印本用法
退出码: 0 一致/写入成功；1 生成块缺失或漂移；2 用法或环境错误
USAGE
}

tab=$(printf '\t')

script_dir=$(CDPATH='' cd -- "$(dirname "$0")" && pwd) || exit 2
mode=''
file=''
repo_root=''
after=''
while [ $# -gt 0 ]; do
  case $1 in
    --write)
      [ $# -ge 2 ] || { usage >&2; exit 2; }
      mode='write'; file=$2; shift 2 ;;
    --check)
      [ $# -ge 2 ] || { usage >&2; exit 2; }
      mode='check'; file=$2; shift 2 ;;
    --repo-root)
      [ $# -ge 2 ] || { usage >&2; exit 2; }
      repo_root=$2; shift 2 ;;
    --after)
      [ $# -ge 2 ] || { usage >&2; exit 2; }
      after=$2; shift 2 ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      printf 'generate-governance-gates: 未知参数: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
[ -n "$mode" ] || { usage >&2; exit 2; }
[ -n "$file" ] || { usage >&2; exit 2; }
[ -f "$file" ] || { printf 'generate-governance-gates: 目标文件不存在: %s\n' "$file" >&2; exit 2; }
if [ -n "$after" ] && [ "$mode" != write ]; then
  printf 'generate-governance-gates: --after 仅用于 --write\n' >&2
  exit 2
fi

if [ -z "$repo_root" ]; then
  _dir=$script_dir
  while [ "$_dir" != "/" ]; do
    if [ -f "$_dir/.githooks/pre-commit" ]; then repo_root=$_dir; break; fi
    _dir=$(dirname "$_dir")
  done
fi
if [ -z "$repo_root" ]; then
  printf 'generate-governance-gates: 无法从脚本落位推导 repo-root（未找到 .githooks/pre-commit）；请用 --repo-root 指定\n' >&2
  exit 2
fi
repo_root=$(CDPATH='' cd -- "$repo_root" && pwd) || exit 2
hook="$repo_root/.githooks/pre-commit"
[ -f "$hook" ] || { printf 'generate-governance-gates: 数据源不存在: %s\n' "$hook" >&2; exit 2; }

tmp_block=$(mktemp "${TMPDIR:-/tmp}/govgates-block.XXXXXX") || exit 2
tmp_out=$(mktemp "${TMPDIR:-/tmp}/govgates-out.XXXXXX") || exit 2
tmp_existing=$(mktemp "${TMPDIR:-/tmp}/govgates-existing.XXXXXX") || exit 2
cleanup() { rm -f "$tmp_block" "$tmp_out" "$tmp_existing"; }
trap cleanup 0 HUP INT TERM

# Parse only the banner lines; gate number and total are structural, label is the
# remainder of the line. Duplicate gate numbers, mixed totals, or zero rows fail closed.
parsed=$(LC_ALL=C awk '
  BEGIN { needle = "[pre-commit] 门禁 " }
  function fail() { bad = 1 }
  index($0, needle) > 0 {
    line = substr($0, index($0, needle) + length(needle))
    sub(/\\n[^\n]*$/, "", line)
    sub(/'\''[[:space:]]*$/, "", line)
    n = line; sub(/\/.*$/, "", n)
    rest = line; sub(/^[0-9]+\//, "", rest)
    m = rest; sub(/ .*$/, "", m)
    label = rest; sub(/^[0-9]+ /, "", label)
    cut = index(label, "（")
    if (cut == 0) cut = index(label, "(")
    if (cut > 0) label = substr(label, 1, cut - 1)
    if (n !~ /^[0-9]+$/ || m !~ /^[0-9]+$/ || label == "") { fail(); next }
    if (n in seen) { fail(); next }
    seen[n] = 1
    if (total == "") total = m
    else if (total != m) fail()
    gsub(/\|/, "\\|", label)
    printf "%s\t%s\t%s\n", n, m, label
    count++
    next
  }
  END {
    if (bad || count == 0 || total == "") exit 1
    print "TOTAL\t" total
  }
' "$hook") || { printf 'generate-governance-gates: 数据源无有效门禁横幅行或结构不一致: %s\n' "$hook" >&2; exit 2; }

total=$(printf '%s\n' "$parsed" | LC_ALL=C awk -F"$tab" '$1 == "TOTAL" { print $2 }')
rows=$(printf '%s\n' "$parsed" | LC_ALL=C awk -F"$tab" '$1 != "TOTAL"' | LC_ALL=C sort -n)
row_count=$(printf '%s\n' "$rows" | LC_ALL=C awk 'NF { n++ } END { print n + 0 }')
[ "$row_count" -eq "$total" ] || { printf 'generate-governance-gates: 门禁行数 %s 与横幅总数 %s 不一致: %s\n' "$row_count" "$total" "$hook" >&2; exit 2; }

{
  printf '%s\n' "$start_marker"
  printf '本清单由 .githooks/pre-commit 的「门禁 N/M」横幅行生成，共 %s 门；块由 generate-governance-gates.sh 重建，勿手改。\n' "$total"
  printf '\n'
  printf '| 门号 | 门禁 |\n'
  printf '| --- | --- |\n'
  printf '%s\n' "$rows" | while IFS="$tab" read -r _n _m _label; do
    printf '| %s/%s | %s |\n' "$_n" "$_m" "$_label"
  done
  printf '%s\n' "$end_marker"
} > "$tmp_block"

has_start=$(grep -cxF "$start_marker" "$file" || true)
has_end=$(grep -cxF "$end_marker" "$file" || true)

if [ "$has_start" -eq 1 ] && [ "$has_end" -eq 1 ]; then
  LC_ALL=C awk -v start="$start_marker" -v end="$end_marker" -v block="$tmp_block" '
    $0 == start {
      if (done) { bad = 1; next }
      while ((getline line < block) > 0) print line
      inside = 1; done = 1; next
    }
    $0 == end {
      if (!inside) { bad = 1; next }
      inside = 0; next
    }
    inside { next }
    { print }
    END { if (bad || inside || !done) exit 1 }
  ' "$file" > "$tmp_out" || { printf 'generate-governance-gates: 生成块标记不成对或顺序错误: %s\n' "$file" >&2; exit 2; }
elif [ "$has_start" -eq 0 ] && [ "$has_end" -eq 0 ]; then
  if [ "$mode" = check ]; then
    printf 'generate-governance-gates: 生成块缺失: %s\n' "$file" >&2
    exit 1
  fi
  LC_ALL=C awk -v anchor="$after" -v block="$tmp_block" '
    BEGIN {
      while ((getline line < block) > 0) new[++n] = line
    }
    {
      print
      if (anchor != "" && !inserted && index($0, anchor) > 0) {
        print ""
        for (i = 1; i <= n; i++) print new[i]
        inserted = 1
      }
    }
    END {
      if (anchor != "") {
        if (!inserted) exit 1
      } else {
        print ""
        for (i = 1; i <= n; i++) print new[i]
      }
    }
  ' "$file" > "$tmp_out" || { printf 'generate-governance-gates: --after 未命中: %s\n' "$after" >&2; exit 2; }
else
  printf 'generate-governance-gates: 生成块标记不成对: %s\n' "$file" >&2
  if [ "$mode" = check ]; then exit 1; fi
  exit 2
fi

if [ "$mode" = check ]; then
  LC_ALL=C awk -v start="$start_marker" -v end="$end_marker" '
    $0 == start { inside = 1; print; next }
    $0 == end && inside { print; inside = 0; done = 1; exit }
    inside { print }
    END { if (!done) exit 1 }
  ' "$file" > "$tmp_existing" || { printf 'generate-governance-gates: 生成块不完整: %s\n' "$file" >&2; exit 1; }
  if cmp -s "$tmp_existing" "$tmp_block"; then
    printf 'generate-governance-gates: 同步 %s（与 %s 重算一致）\n' "$file" ".githooks/pre-commit"
    exit 0
  fi
  printf 'generate-governance-gates: 漂移 %s（生成块与 .githooks/pre-commit 重算不一致；重跑 --write 重建）\n' "$file" >&2
  exit 1
fi

if cmp -s "$file" "$tmp_out"; then
  printf 'generate-governance-gates: 同步 %s（已是最新，零写入）\n' "$file"
  exit 0
fi
cat "$tmp_out" > "$file"
printf 'generate-governance-gates: 已写入 %s（共 %s 门）\n' "$file" "$total"

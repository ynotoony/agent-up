#!/bin/sh
# Input: facts/requirements/tickets/index.json（票状态真相源）、--check／--check-readme／--brief 开关与仓库根目录。
# Output: 两处索引派生投影（progress-current.md 四标注头部＋每票一行；README 票表生成块）；--check 不一致 exit 1 不落盘；--brief 只读人读进展摘要（≤10 行，不写文件）。
# Pos: 本仓记录层投影生成器（生成器独占写两处投影，agent 不手写）；JSON 解析经唯一引擎；fail-closed。

# projection-version: 2（投影列形态＋票表生成块；机制版本注记）

# 用法与退出码见同目录 README.md。

issues_index_rel='facts/requirements/tickets/index.json'
progress_current_rel='facts/requirements/tickets/progress-current.md'
gen_script_rel='rules/implementation/scripts/generate-progress.sh'

set -eu
set -f  # 关闭文件名展开：脚本不依赖 glob

# Source common helper functions（die 兜底副本清零，统一 source common-helpers.sh；同目录分发）
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  printf 'generate-progress: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

# 唯一 JSON 引擎定位（同目录分发，缺件 fail-closed 指名）
_engine_file=$(dirname "$0")/json-validator.py
if [ ! -f "$_engine_file" ]; then
  printf 'generate-progress: FAIL: 唯一 JSON 引擎缺失: %s（json-validator.py 与本件同目录分发）\n' "$_engine_file" >&2
  exit 2
fi

usage() {
  cat <<'USAGE'
用法: sh rules/implementation/scripts/generate-progress.sh [--check|--check-readme|--brief] [repo-root]
参数:
  --check         dry-run 模式：与既有 facts/requirements/tickets/progress-current.md 比对（规范化
                  generated_at 行后逐字节比对），一致 exit 0，不一致 exit 1；不写任何文件。
  --check-readme  dry-run 模式：核对 README 票表生成块是否等于索引派生结果（逐行比对）；
                  不一致或块缺失但目录清单表在场（未迁移）exit 1；README 缺失或既无块亦无表 exit 0。
  --brief         只读人读摘要：按索引输出计数、在途、待审、下一步与最近完成，≤10 行；
                  与 --check／--check-readme 互斥，不写任何文件。
  repo-root      仓库根目录；缺省按脚本落位分派推导（agent-up/scripts/ 与
                  rules/implementation/scripts/ 两布局可正确推导，其余落位兜底上两级，
                 亦可显式传入）。
  -h / --help    打印本用法。
退出码: 0 生成成功、核对一致或摘要输出成功；1 核对不一致（投影 stale／生成块漂移或未迁移）；
        2 用法错误、索引文件缺失/不可读或条目行不合预期（fail-closed，不写投影）。
USAGE
}

check_mode=0
readme_check_mode=0
brief_mode=0
repo_root=''
for arg in "$@"; do
  case "$arg" in
    -h|--help) usage; exit 0 ;;
    --check) check_mode=1 ;;
    --check-readme) readme_check_mode=1 ;;
    --brief) brief_mode=1 ;;
    --*) die2 "未知参数: $arg" ;;
    -*) usage >&2; exit 2 ;;
    *) if [ -n "$repo_root" ]; then die2 "多余参数: ${arg}（只接受一个仓库根）"; fi; repo_root=$arg ;;
  esac
done
if [ "$check_mode" -eq 1 ] && [ "$readme_check_mode" -eq 1 ]; then
  die2 '--check 与 --check-readme 互斥（一个模式一类投影）'
fi
if [ "$brief_mode" -eq 1 ] && { [ "$check_mode" -eq 1 ] || [ "$readme_check_mode" -eq 1 ]; }; then
  die2 '--brief 与 --check／--check-readme 互斥（摘要只读，不参与核对模式）'
fi

# 缺省根＝落位分派推导（仓库根推导统一经 resolve_repo_root）
if [ -n "$repo_root" ]; then
  _rr=$(resolve_repo_root "$repo_root") || _rr=''
else
  _rr=$(resolve_repo_root) || _rr=''
fi
if [ -z "$_rr" ]; then
  if [ -n "$repo_root" ]; then
    die2 "仓库根不可用: $repo_root"
  fi
  die2 '仓库根推导失败（脚本落位非两布局，请显式传入仓库根参数，用法见 -h）'
fi
repo_root=$_rr

index_file="$repo_root/$issues_index_rel"
out_file="$repo_root/$progress_current_rel"

[ -f "$index_file" ] || die2 "索引文件不存在: ${index_file}（现役状态投影真相源缺失，fail-closed 不生成；若脚本落位非上述两布局，请显式传入仓库根参数，用法见 -h）"
[ -r "$index_file" ] || die2 "索引文件不可读: $index_file"

# 条目提取依赖一条目一行排版（T2）：行含 `"id": "<数字开头 id>"` 锚点；无命中即排版或内容不合预期，fail-closed。
entries=$(grep '"id": "[0-9]' "$index_file") || {
  printf 'generate-progress: FAIL: %s\n' '索引中未找到条目行（"id": 数字锚点零命中）——确认一条目一行排版' >&2
  exit 2
}

NL='
'
TAB=$(printf '\t')

if [ "$brief_mode" -eq 1 ]; then
  _brief_rows=$(python3 "$_engine_file" json rows "$index_file" issues id status updated_at blocked_by) || die2 "索引解析失败或条目行不合预期: $index_file"
  printf '%s\n' "$_brief_rows" | LC_ALL=C awk -F '\t' 'BEGIN { bad = 0 } { if ($1 == "" || $2 == "" || $3 == "") bad = 1 } END { if (bad) exit 2 }' >/dev/null \
    || die2 '条目行缺必备字段或不合预期'
  _brief_sorted=$(printf '%s\n' "$_brief_rows" | LC_ALL=C sort)
  _brief_plan=$(printf '%s\n' "$_brief_sorted" | LC_ALL=C awk -F '\t' '
    {
      n++
      id[n] = $1; st[n] = $2; up[n] = $3; bl[n] = $4
      if ($2 == "in_progress") bucket[n] = "inflight"
      else if ($2 == "review_ready" || $2 == "review_pass" || $2 == "review_fail") bucket[n] = "review"
      else if ($2 == "ready") bucket[n] = "ready"
      else if ($2 == "planned") bucket[n] = "planned"
      else if ($2 == "done") { bucket[n] = "done"; done_ids[$1] = 1 }
      else if ($2 == "blocked") bucket[n] = "blocked"
      else if ($2 == "superseded") bucket[n] = "superseded"
      else bucket[n] = "other"
    }
    function blockers_ok(b,   m, j, s, arr) {
      gsub(/^\[|\]$/, "", b)
      if (b == "") return 1
      m = split(b, arr, ",")
      for (j = 1; j <= m; j++) {
        s = arr[j]
        gsub(/^[ \t\"]+|[ \t\"]+$/, "", s)
        if (s != "" && !(s in done_ids)) return 0
      }
      return 1
    }
    function emit_bucket(kind, name,   out, shown, total, i) {
      out = ""; shown = 0; total = 0
      for (i = 1; i <= n; i++) {
        if (bucket[i] != name) continue
        total++
        if (shown < 5) {
          if (shown > 0) out = out "|"
          out = out id[i] "|" st[i]
          shown++
        }
      }
      if (total == 0) printf "C\t%s：无\n", kind
      else printf "L\t%s\t%s\t%d\t%d\n", kind, out, shown, total
    }
    END {
      c_in = c_rv = c_rd = c_pl = c_dn = c_bl = c_sp = 0
      for (i = 1; i <= n; i++) {
        if (bucket[i] == "inflight") c_in++
        else if (bucket[i] == "review") c_rv++
        else if (bucket[i] == "ready") c_rd++
        else if (bucket[i] == "planned") c_pl++
        else if (bucket[i] == "done") c_dn++
        else if (bucket[i] == "blocked") c_bl++
        else if (bucket[i] == "superseded") c_sp++
      }
      line = "进展：在途 " c_in "、待审 " c_rv "、待办 " c_rd "、计划 " c_pl "、已完成 " c_dn
      if (c_bl > 0) line = line "、阻塞 " c_bl
      if (c_sp > 0) line = line "、替代 " c_sp
      printf "C\t%s（共 %d）\n", line, n
      emit_bucket("在途", "inflight")
      emit_bucket("待审", "review")
      if (c_bl > 0) emit_bucket("阻塞", "blocked")

      out = ""; shown = 0; total = 0
      for (i = 1; i <= n; i++) {
        if (bucket[i] != "ready" || !blockers_ok(bl[i])) continue
        total++
        if (shown < 5) {
          if (shown > 0) out = out "|"
          out = out id[i] "|" st[i]
          shown++
        }
      }
      if (total == 0) printf "C\t下一步：无（先授权 planned 卡）\n"
      else printf "L\t下一步\t%s\t%d\t%d\n", out, shown, total

      dn = 0
      for (i = 1; i <= n; i++) if (bucket[i] == "done") { dn++; di[dn] = i }
      for (i = 2; i <= dn; i++) {
        key = di[i]; j = i - 1
        while (j >= 1 && (up[di[j]] < up[key] || (up[di[j]] == up[key] && id[di[j]] < id[key]))) {
          di[j + 1] = di[j]; j--
        }
        di[j + 1] = key
      }
      out = ""; shown = 0
      for (i = 1; i <= dn; i++) {
        if (shown >= 3) break
        if (shown > 0) out = out "|"
        out = out id[di[i]] "|" st[di[i]]
        shown++
      }
      if (dn == 0) printf "C\t最近完成：无\n"
      else printf "L\t最近完成\t%s\t%d\t%d\n", out, shown, shown
    }
  ') || die2 '索引条目分类失败'

  _selected=$(printf '%s\n' "$_brief_plan" | LC_ALL=C awk -F '\t' '$1 == "L" { k = split($3, a, "|"); for (i = 1; i <= k; i += 2) print a[i] }' | LC_ALL=C sort -u)
  _title_lines=''
  while IFS= read -r _id; do
    [ -n "$_id" ] || continue
    _ticket_file="$repo_root/facts/requirements/tickets/${_id}.json"
    _title=''
    if [ -f "$_ticket_file" ]; then
      _title=$(python3 "$_engine_file" json get "$_ticket_file" title 2>/dev/null) || _title=''
    fi
    [ -n "$_title" ] || _title=$_id
    _title=$(printf '%s' "$_title" | tr '\n\r\t' '   ')
    _title_lines="${_title_lines}T${TAB}${_id}${TAB}${_title}${NL}"
  done <<EOF
$_selected
EOF

  {
    printf '%s' "$_title_lines"
    printf '%s\n' "$_brief_plan"
  } | LC_ALL=C awk -F '\t' '
    $1 == "T" { title[$2] = $3; next }
    $1 == "C" { print $2; next }
    $1 == "L" {
      kind = $2; items = $3; shown = $4; total = $5
      out = ""; k = split(items, arr, "|"); count = 0
      for (i = 1; i <= k; i += 2) {
        if (count > 0) out = out "、"
        id = arr[i]; st = arr[i + 1]
        t = (id in title) ? title[id] : ""
        if (t == "" || t == id) out = out id "（" st "）"
        else out = out id " " t "（" st "）"
        count++
      }
      line = kind "：" out
      if (total > shown) line = line " 等 " (total - shown) " 张"
      print line
    }
  '
  exit 0
fi

# 每条目行投影一行状态表；字段解析经唯一 JSON 引擎 json fields（TAB 分列，一行一返回）；
# 必备字段（id/status/updated_at）值均非空（schema minLength），故空值即判缺失；
rows=''
entries_tsv=''
while IFS= read -r entry_line; do
  # 一条目一行排版行尾带数组分隔逗号（除末条目），剥除后交引擎解析（引擎输入须为合法 JSON）
  _entry_json=${entry_line%,}
  _fields=$(printf '%s\n' "$_entry_json" | python3 "$_engine_file" json fields - id status updated_at checkpoint_ref) || {
    printf 'generate-progress: FAIL: %s\n' "条目行不合 JSON 或缺字段: $entry_line" >&2
    exit 2
  }
  IFS="$TAB" read -r id status updated_at checkpoint_ref <<EOF
$_fields
EOF

  if [ -z "$id" ] || [ -z "$status" ] || [ -z "$updated_at" ]; then
    die2 "条目行缺必备字段或不合预期: $entry_line"
  fi

  if [ -n "$rows" ]; then
    rows="${rows}
"
  fi
  rows="${rows}| ${id} | ${status} | ${checkpoint_ref} | ${updated_at} |"
  entries_tsv="${entries_tsv}${id}${TAB}${status}${NL}"
done <<EOF
$entries
EOF

t_dir=${TMPDIR:-/tmp}
tmp_out=$(mktemp "${t_dir%/}/genprogress.XXXXXX")
tmp_a=$(mktemp "${t_dir%/}/genprogress.XXXXXX")
tmp_b=$(mktemp "${t_dir%/}/genprogress.XXXXXX")
cleanup() {
  rm -f "$tmp_out" "$tmp_a" "$tmp_b"
  rm -f "${tmp_block:-}" "${tmp_cur:-}" "${tmp_new:-}"
  return 0
}
trap cleanup EXIT HUP INT TERM

generated_at=$(date -u '+%Y-%m-%dT%H:%M:%SZ')

{
  printf '<!-- generated_from: %s + %s -->\n' "$issues_index_rel" "$gen_script_rel"
  printf '<!-- generated_at: %s -->\n' "$generated_at"
  printf '<!-- coverage: %s 登记的全部票，每票一行，按 id 升序 -->\n' "$issues_index_rel"
  printf '<!-- invalidation: 本文件为 Derived 投影，可由生成器整文件重建；与 %s 不一致时以索引为准 -->\n' "$issues_index_rel"
  printf '\n'
  printf '# 现役状态投影（Derived）\n'
  printf '\n'
  printf '| id | status | checkpoint_ref | updated_at |\n'
  printf '| --- | --- | --- | --- |\n'
  printf '%s\n' "$rows" | LC_ALL=C sort
} > "$tmp_out"


_br_lib=$(dirname "$0")/progress-readme.sh
[ -f "$_br_lib" ] || {
  printf 'generate-progress: FAIL: 同目录模块缺失: %s（progress-readme.sh 与本件同目录分发）\n' "$_br_lib" >&2
  exit 2
}
# shellcheck source=agent-up/scripts/progress-readme.sh  # 路径动态计算，显式声明基线位置
. "$_br_lib"


if [ "$check_mode" -eq 1 ]; then
  # --check：规范化两侧 generated_at 行后逐字节比对（该行随生成时间漂移，不参与一致性判定）。
  [ -f "$out_file" ] || die1 "投影文件不存在: ${out_file}（先运行生成器落盘）"
  sed 's|^<!-- generated_at: .*-->$|<!-- generated_at: NORMALIZED -->|' "$tmp_out" > "$tmp_a"
  sed 's|^<!-- generated_at: .*-->$|<!-- generated_at: NORMALIZED -->|' "$out_file" > "$tmp_b"
  if cmp -s "$tmp_a" "$tmp_b"; then
    printf 'generate-progress: CHECK: PASS — 投影与索引一致: %s\n' "$out_file"
    exit 0
  fi
  printf 'generate-progress: FAIL: 投影与索引不一致（stale）: %s\n' "$out_file" >&2
  diff -u "$tmp_b" "$tmp_a" >&2 || true
  exit 1
fi

if [ "$readme_check_mode" -eq 1 ]; then
  readme_check
  exit $?
fi

mv -f "$tmp_out" "$out_file"
printf 'generate-progress: OK: 已生成 %s\n' "$out_file"
readme_sync

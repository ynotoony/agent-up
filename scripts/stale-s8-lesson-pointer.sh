#!/bin/sh
# Input: check-stale-claims.sh 同进程 source 载入的上下文与共享辅助（不单独执行）。
# Output: 单一断言组核对——lesson 沉淀指针存在性与锚点可 grep 性经 emit_stale/emit_warn 输出并计数，不设置退出码。
# Pos: 易腐断言扫描器断言组分片 S8（复盘沉淀指针）；注册表行＝stale-claims-checks.rules，interface＝check_s8。

# shellcheck disable=SC2034,SC2154  # 依赖引擎上下文变量（同进程单 shell），单文件视野误报

check_s8() {
  _ledger="$repo_root/$changes_jsonl_rel"
  if [ ! -f "$_ledger" ]; then
    emit_warn S8 "$changes_jsonl_rel" 'S8 复盘沉淀指针断言跳过：教训账本不存在（记录层账本缺失），按退化语义显式跳过不硬猜（对齐 S3/S6/S7 缺失退化；不再静默返回 0）'
    return 0
  fi
  # 单次 awk 预计算（行号｜指针｜文件｜锚点）：lesson+promoted_to 过滤、首个可 grep 指针
  # 抽取与锚点收窄一并在扫描内完成（原逐行命令替换与整册 cat 已去除）。
  _s8_ptrs=$(LC_ALL=C awk '
    {
      line = $0
      if (line !~ /"kind": ?"lesson"/) next
      if (line !~ /"promoted_to": ?"(rules|validator|test)"/) next
      if (!match(line, /[^A-Za-z0-9._\/-](rules|scripts)\/[A-Za-z0-9._\/-]+(#[^" ]*)?/)) next
      ptr = substr(line, RSTART + 1, RLENGTH - 1)
      file = ptr
      anchor = ""
      h = index(ptr, "#")
      if (h > 0) { file = substr(ptr, 1, h - 1); anchor = substr(ptr, h + 1) }
      if (anchor != "") {
        n = index(anchor, " ")
        if (n > 1) anchor = substr(anchor, 1, n - 1)
        gsub(/[。.,，;；:：)）!！?？"]+$/, "", anchor)
      }
      printf "%d\t%s\t%s\t%s\n", NR, ptr, file, anchor
    }
  ' "$_ledger" 2>/dev/null) || _s8_ptrs=''
  _s8_hit=0
  while IFS="$TAB" read -r _s8_ln _s8_ptr _s8_file _s8_anchor; do
    [ -n "$_s8_ln" ] || continue
    _s8_hit=$((_s8_hit + 1))
    if [ ! -f "$repo_root/$_s8_file" ]; then
      emit_stale "$_ledger:$_s8_ln" "S8 复盘沉淀指针：lesson 行沉淀指针 ${_s8_ptr} 指向的文件不存在——沉淀被删或指针写错（R-DP-041 检查面），修指针或重沉淀"
      continue
    fi
    if [ -n "${_s8_anchor}" ]; then
      _s8_arc_rc=0
      LC_ALL=C grep -qF "${_s8_anchor}" "$repo_root/$_s8_file" 2>/dev/null || _s8_arc_rc=$?
      if [ "$_s8_arc_rc" -eq 1 ]; then
        emit_stale "$_ledger:$_s8_ln" "S8 复盘沉淀指针：lesson 行沉淀指针 ${_s8_ptr} 的锚点在目标文件中不存在——文件已演进或指针写错（R-DP-041 检查面），修指针或落新 lesson 行校正（append-only）"
      elif [ "$_s8_arc_rc" -ge 2 ]; then
        emit_warn S8 "$_ledger:$_s8_ln" "S8 锚点核对异常（目标文件不可读或 grep 错误）：${_s8_ptr}——人工核对"
      fi
    fi
  done <<S8_PTRS
$_s8_ptrs
S8_PTRS
  if [ "$_s8_hit" -eq 0 ]; then
    printf 'NOTE: %s — 无可 grep 沉淀指针的 lesson 行（S8 扫描面零命中，promoted_to 新票/none 或指针不可 grep 形态不在面）\n' "$changes_jsonl_rel"
  fi
  return 0
}

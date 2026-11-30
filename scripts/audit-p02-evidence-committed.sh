#!/bin/sh
# Input: ticket-audit.sh 同进程 source 载入的上下文与共享辅助（不单独执行）。
# Output: 单一谓词判定——经 p_pass/p_fail/p_unknown 输出 PASS/FAIL/UNKNOWN 行并计数，不设置退出码。
# Pos: 证据审计引擎谓词分片 P02（证据已提交）；注册表行＝audit-predicates.rules，interface＝check_p02。

# shellcheck disable=SC2034,SC2154  # 依赖引擎上下文变量（同进程单 shell），单文件视野误报

check_p02() {
# ---- P02 证据已提交 ----

if [ "$EVIDENCE_TRACKED" -eq 1 ] && [ -n "$EVIDENCE_BLOB" ] && [ "$WORKTREE_BLOB" = "$EVIDENCE_BLOB" ]; then
  p_pass P02 evidence-committed "$EVIDENCE_REL:1 — 证据在 HEAD 跟踪且工作树内容与 HEAD blob 一致"
elif [ "$EVIDENCE_TRACKED" -eq 1 ]; then
  p_fail P02 evidence-committed "$EVIDENCE_REL:1 — 工作树内容与 HEAD blob 不一致（提交后又改动）"
else
  p_fail P02 evidence-committed "$EVIDENCE_REL:1 — 证据未被 HEAD 跟踪（未提交不判 conformant）"
fi
}

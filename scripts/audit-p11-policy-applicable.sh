#!/bin/sh
# Input: ticket-audit.sh 同进程 source 载入的上下文与共享辅助（不单独执行）。
# Output: 单一谓词判定——策略适用经 p_pass/p_fail/p_unknown 输出并计数，不设置退出码。
# Pos: 证据审计引擎谓词分片 P11（策略适用）；注册表行＝audit-predicates.rules，interface＝check_p11。

# shellcheck disable=SC2034,SC2154  # 依赖引擎上下文变量（同进程单 shell），单文件视野误报

check_p11() {
# ---- P11 策略适用 ----

if [ "$POLICY_STATE" = 'known' ]; then
  p_pass P11 policy-applicable "$POLICY_REL:$(field_line "$POLICY" effective_from) — 策略合法且适用于 target（生效日 ${POLICY_EFFECTIVE}）"
else
  p_unknown P11 policy-applicable "$POLICY_REL:$(field_line "$POLICY" schema_version) — $POLICY_REASON"
fi
}

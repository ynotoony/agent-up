#!/bin/sh
# Input: ticket-audit.sh 同进程 source 载入（不单独执行）；上下文变量与共享辅助由引擎
#        在分派前准备（REPO/TARGET、EVIDENCE/EVIDENCE_REL、EVIDENCE_TRACKED/
#        EVIDENCE_COMMIT/EVIDENCE_BLOB/WORKTREE_BLOB、TICKET_ID、R_* 字段、POLICY_*、
#        ALLOW_AFTER 与 p_pass/p_fail/p_unknown/field_line/_is_sha/jget/jlen/load_ids/_id_in 等）。
# Output: 单一谓词判定——经 p_pass/p_fail/p_unknown 输出 PASS/FAIL/UNKNOWN 行并计数；
#         只判定，不打印证据位置/操作面/汇总/判定行，不设置退出码。
# Pos: 证据审计引擎谓词分片 P09（审查时间有效）；注册表行＝audit-predicates.rules，interface
#      函数名＝check_p09。新增一条谓词＝加一件分片＋注册表一行，引擎零改动。
# shellcheck disable=SC2034,SC2154  # 依赖引擎上下文变量（同进程单 shell），单文件视野误报

# ---- 时刻级比较辅助（票 350 AC7）：epoch 解析与提交时刻读取 ----
# 分片自带（引擎零改动）：POSIX 无统一 date 解析口径，故双探测——GNU `date -u -d`、
# BSD `date -u -j -f`。两者都不可用时返回空串，由调用方退回日期串比较并打 NOTE。

_p09_epoch() {
  # $1=UTC ISO 8601 秒粒度（YYYY-MM-DDTHH:MM:SSZ）→ epoch 秒；不可解析输出空串
  _pe_v=$1
  [ -n "$_pe_v" ] || return 0
  _pe_out=$(date -u -d "$_pe_v" '+%s' 2>/dev/null) || _pe_out=''
  if [ -z "$_pe_out" ]; then
    _pe_out=$(date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$_pe_v" '+%s' 2>/dev/null) || _pe_out=''
  fi
  case $_pe_out in ''|*[!0-9]*) printf '' ;; *) printf '%s' "$_pe_out" ;; esac
}

_p09_epoch_day() {
  # $1=YYYY-MM-DD → 当日 00:00:00 UTC 的 epoch 秒；不可解析输出空串
  _ped_d=$1
  [ -n "$_ped_d" ] || return 0
  _p09_epoch "${_ped_d}T00:00:00Z"
}

_commit_epoch() {
  # $1=提交 → 提交时刻 epoch 秒（%at 恒为 UTC epoch，不受作者时区表示影响）
  git -C "$REPO" show -s --format=%at "$1" 2>/dev/null
}

check_p09() {
# ---- P09 审查时间有效（票 350 AC7：时刻级比较，跨时区不假红）----

case $R_REVIEWED_AT in
  [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) _ra_ok=1 ;;
  *) _ra_ok=0 ;;
esac
if [ "$_ra_ok" -eq 0 ]; then
  p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at 非 UTC ISO 8601 秒粒度: ${R_REVIEWED_AT:-缺失}"
else
  _ra_date=$(printf '%s' "$R_REVIEWED_AT" | cut -c1-10)
  _head_date=''
  _head_epoch=''
  if _is_sha "$R_HEAD" && git -C "$REPO" cat-file -e "$R_HEAD^{commit}" 2>/dev/null; then
    _head_date=$(_commit_date "$R_HEAD")
    _head_epoch=$(_commit_epoch "$R_HEAD")
  fi
  _ev_date=''
  _ev_epoch=''
  if [ "$EVIDENCE_TRACKED" -eq 1 ] && [ -n "$EVIDENCE_COMMIT" ]; then
    _ev_date=$(_commit_date "$EVIDENCE_COMMIT")
    _ev_epoch=$(_commit_epoch "$EVIDENCE_COMMIT")
  fi
  # 时刻级比较（票 350 AC7）：提交时间按 epoch 比较，author date 的本地时区不再参与
  # 判定。下界＝head 提交 epoch 所在 UTC 日的 00:00:00（保留「不得早于 head 提交日」
  # 的宽松口径，任何时区不假红）；上界＝证据提交 epoch（允许同秒）。
  _ra_epoch=$(_p09_epoch "$R_REVIEWED_AT")
  _head_day_epoch=''
  if [ -n "$_head_epoch" ]; then
    _head_day_epoch=$((_head_epoch - _head_epoch % 86400))
  fi
  if [ -z "$_head_date" ]; then
    p_unknown P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — head 提交日期不可取，时间边界无从判断"
  elif [ -z "$_ev_date" ]; then
    p_unknown P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — 证据未提交，reviewed_at 上界无从判断"
  elif [ -z "$_ra_epoch" ] || [ -z "$_head_epoch" ] || [ -z "$_ev_epoch" ]; then
    # epoch 解析不可用（平台 date 不支持两种探测形态）→ 退回原日期串比较，明示不静默。
    printf 'NOTE P09 reviewed-at-valid: 平台 date 无法解析 epoch，回退日期串比较（时区跨日可能假红）: %s\n' \
      "$EVIDENCE_REL"
    if _date_lt "$_ra_date" "$_head_date"; then
      p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at（${_ra_date}）早于 head 提交日（${_head_date}）"
    elif _date_lt "$_ev_date" "$_ra_date"; then
      p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at（${_ra_date}）晚于证据提交日（${_ev_date}）"
    elif [ "$POLICY_STATE" = 'known' ] && _date_lt "$_ra_date" "$POLICY_EFFECTIVE"; then
      p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — 旧 PASS：reviewed_at（${_ra_date}）早于策略生效日（${POLICY_EFFECTIVE}）"
    else
      p_pass P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at 落在 head 提交日与证据提交日之间$([ "$POLICY_STATE" = 'known' ] && printf '且不早于策略生效日')"
    fi
  elif [ "$_ra_epoch" -lt "$_head_day_epoch" ]; then
    p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at（${_ra_date}）早于 head 提交日（${_head_date}）"
  elif [ "$_ev_epoch" -lt "$_ra_epoch" ]; then
    p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at（${_ra_date}）晚于证据提交日（${_ev_date}）"
  elif [ "$POLICY_STATE" = 'known' ] && [ "$_ra_epoch" -lt "$(_p09_epoch_day "${POLICY_EFFECTIVE}")" ]; then
    p_fail P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — 旧 PASS：reviewed_at（${_ra_date}）早于策略生效日（${POLICY_EFFECTIVE}）"
  else
    p_pass P09 reviewed-at-valid "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewed_at) — reviewed_at 落在 head 提交日与证据提交日之间$([ "$POLICY_STATE" = 'known' ] && printf '且不早于策略生效日')"
  fi
fi
}

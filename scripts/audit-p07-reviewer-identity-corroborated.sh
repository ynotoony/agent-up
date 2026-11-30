#!/bin/sh
# Input: ticket-audit.sh 同进程 source 载入（不单独执行）；上下文变量与共享辅助由引擎
#        在分派前准备（REPO/TARGET、EVIDENCE/EVIDENCE_REL、EVIDENCE_TRACKED/
#        EVIDENCE_COMMIT/EVIDENCE_BLOB/WORKTREE_BLOB、TICKET_ID、R_* 字段、POLICY_*、
#        ALLOW_AFTER 与 p_pass/p_fail/p_unknown/field_line/_is_sha/jget/jlen/load_ids/_id_in 等）。
# Output: 单一谓词判定——经 p_pass/p_fail/p_unknown 输出 PASS/FAIL/UNKNOWN 行并计数；
#         只判定，不打印证据位置/操作面/汇总/判定行，不设置退出码。
# Pos: 证据审计引擎谓词分片 P07（审查者身份可佐证）；注册表行＝audit-predicates.rules，interface
#      函数名＝check_p07。新增一条谓词＝加一件分片＋注册表一行，引擎零改动。
#      票 352 起证据优先：trusted_reviewers 名单降为快捷通道（名单归用户维护，见
#      facts/requirements/audit-policy.json 的 trusted_reviewers_note）；名单外身份改由
#      可核事实佐证——reviewer_identity 与收据提交作者一致（本件），且该身份在被审区间
#      base_sha..HEAD 内有提交（本件实查 Git 作者）。与实现者非同一身份由 P08 判，
#      审查时间晚于被审内容写入时间由 P09 判；三事实齐备才构成独立审查证据。
# shellcheck disable=SC2034,SC2154  # 依赖引擎上下文变量（同进程单 shell），单文件视野误报

check_p07() {
# ---- P07 审查者身份可佐证（票 352：名单快捷通道＋区间提交佐证）----

if [ -z "$R_REVIEWER" ]; then
  p_unknown P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — reviewer_identity 缺失，身份无从佐证"
elif [ "$EVIDENCE_TRACKED" -ne 1 ] || [ -z "$EVIDENCE_COMMIT" ]; then
  p_unknown P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — 证据未提交，收据 author 身份无从读取"
else
  _ev_email=$(_commit_email "$EVIDENCE_COMMIT")
  if [ -z "$_ev_email" ]; then
    p_unknown P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — 证据提交无 author email，身份无从佐证"
  elif [ "$(_lc "$R_REVIEWER")" != "$(_lc "$_ev_email")" ]; then
    p_unknown P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — reviewer_identity 与证据提交 author（${_ev_email}）不一致，无法佐证"
  elif [ "$POLICY_STATE" = 'known' ] && _id_in "$R_REVIEWER" "$POLICY_TRUSTED"; then
    # 快捷通道：策略名单命中（名单由用户维护；命中不等于独立审查证明，P08/P09 仍逐条判定）
    p_pass P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — 与证据提交 author 一致且属策略快捷名单"
  else
    # 证据优先（票 352 AC5）：名单外身份须由被审区间 base_sha..HEAD 内的提交佐证——
    # 该区间包含审查收据提交本身；作者邮箱逐条与 reviewer_identity 比对（大小写不敏感）。
    # 区间不可核（base 缺失/不可解析/非 HEAD 祖先）即 unknown，不以「名单外」直接判死。
    _p07_ok=0
    _p07_who=''
    if _is_sha "$R_BASE" && git -C "$REPO" cat-file -e "$R_BASE^{commit}" 2>/dev/null \
      && git -C "$REPO" merge-base --is-ancestor "$R_BASE" "$TARGET" 2>/dev/null; then
      _p07_log=$(git -C "$REPO" log --format='%H %ae' "$R_BASE..$TARGET" 2>/dev/null) || _p07_log=''
      while read -r _p07_sha _p07_email; do
        [ -n "$_p07_sha" ] || continue
        if [ -n "$_p07_email" ] && [ "$(_lc "$_p07_email")" = "$(_lc "$R_REVIEWER")" ]; then
          _p07_ok=1
          _p07_who=$_p07_sha
          break
        fi
      done <<EOF
$_p07_log
EOF
    fi
    if [ "$_p07_ok" -eq 1 ]; then
      p_pass P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — 名单外身份由被审区间内提交佐证（${_p07_who}）"
    else
      p_unknown P07 reviewer-identity-corroborated "$EVIDENCE_REL:$(field_line "$EVIDENCE" reviewer_identity) — 身份不在策略快捷名单且被审区间（base_sha..HEAD）内无该身份提交，无法佐证"
    fi
  fi
fi
}

#!/bin/sh
# Input: 调用方已定义的报文辅助；参数为票 id、JSON 引擎路径与票体来源。
# Output: review_checkpoint_allow_after——Review Checkpoint 规范路径的允许集形态判定（两段式票无 dispatch 节按规范路径默认纳入）。
# Pos: 证据门策略模块（ticket-ops 证据门与 merge-ticket 合并门共用唯一实现）；通用报文与锁原语不在本件。

# shellcheck disable=SC2154  # 跨件共享状态（调用方报文辅助），单文件视野误报

# review_checkpoint_allow_after <票 id> <JSON 引擎> <票体来源>
# 证据门允许集里 Review Checkpoint 路径的唯一判定实现：<票体来源> 为票体文件路径或
review_checkpoint_allow_after() {
  _rca_id=$1
  _rca_engine=$2
  _rca_src=$3
  [ -f "$_rca_engine" ] || return 0
  # 票体来源 '-'＝stdin：一次读入临时件再判定。stdin 不可重读，而本函数至多查三次
  # （REVIEW_PASS_CHECKPOINT／intent／boundaries），故先固化到临时件，末尾清理。
  _rca_tmp=''
  if [ "$_rca_src" = '-' ]; then
    _rca_tmp=$(mktemp "${TMPDIR:-/tmp}/evidence-gate.XXXXXX") || return 0
    if ! cat > "$_rca_tmp"; then
      rm -f "$_rca_tmp"
      return 0
    fi
    _rca_src=$_rca_tmp
  fi
  _rca_val=$(python3 "$_rca_engine" json get "$_rca_src" 'dispatch.commit.REVIEW_PASS_CHECKPOINT' 2>/dev/null) || _rca_val=''
  if [ -n "$_rca_val" ]; then
    case $_rca_val in
      "facts/requirements/tickets/${_rca_id}-review-checkpoint.md") printf '%s\n' "$_rca_val" ;;
      *) printf '%s: 证据门: REVIEW_PASS_CHECKPOINT 形态不符，不纳入允许集: %s\n' "$(_script_name)" "$_rca_val" >&2 ;;
    esac
  else
    # 两段式票：无 dispatch 节即无从声明 REVIEW_PASS_CHECKPOINT，按规范路径
    # 默认纳入——判据＝票体同时具备 intent 与 boundaries 两节（两节均须为对象），缺一
    _rca_intent=$(python3 "$_rca_engine" json type "$_rca_src" 'intent' 2>/dev/null) || _rca_intent=''
    _rca_boundaries=$(python3 "$_rca_engine" json type "$_rca_src" 'boundaries' 2>/dev/null) || _rca_boundaries=''
    if [ "$_rca_intent" = 'object' ] && [ "$_rca_boundaries" = 'object' ]; then
      printf 'facts/requirements/tickets/%s-review-checkpoint.md\n' "$_rca_id"
    fi
  fi
  [ -z "$_rca_tmp" ] || rm -f "$_rca_tmp"
  return 0
}

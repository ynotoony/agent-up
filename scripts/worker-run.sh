#!/bin/sh
# Input: --ticket <NN-slug> --phase <implementation|review|commit> --contract <path>；可选 --max-rounds <N>（≤60）、--token-budget <N>、--headless <auto|required|off>；宿主 headless 执行器经 AGENT_UP_WORKER_EXEC 传入，用量源经 AGENT_UP_WORKER_USAGE_JSON 或 AGENT_UP_SESSION_ID 显式传入。
# Output: stdout 恰一行 run record 仓库根相对路径（exit 0／1／3）；stderr 为诊断与预算终止说明；exit 2 用法/环境错误、4 headless 不可用且 required；不改票 status/index/progress/changes、不执行 Git 写命令。
# Pos: 阶段执行进程隔离入口（规格 facts/requirements/specs/worker-process-isolation.md §1–§4／§10）：轮次与 token 预算监督、budget checkpoint 落盘、headless 不可用回退留痕；角色合同仍以 rules/implementation/roles/ 为准。

set -eu
set -f

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 2
_helper_script="$SCRIPT_DIR/common-helpers.sh"
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 同目录安装闭包
  # shellcheck disable=SC1091  # 共享库由运行时同目录定位，单文件分析无法跟随动态路径
  . "$_helper_script"
else
  printf 'worker-run: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi
# 记录层写面 module：票面 checkpoint 字段级改写经 record_set_json（同一把记录层写锁＋唯一 JSON 引擎）。
load_module "$SCRIPT_DIR/record-store.sh" '记录写入 module 缺失'

ENGINE="$SCRIPT_DIR/json-validator.py"
[ -f "$ENGINE" ] || { printf 'worker-run: 错误：唯一 JSON 引擎缺失: %s\n' "$ENGINE" >&2; exit 2; }

usage() {
  cat <<'USAGE'
用法: sh worker-run.sh --ticket <NN-slug> --phase <implementation|review|commit>
                         --contract <合同文件> [--max-rounds <N>] [--token-budget <N>]
                         [--headless <auto|required|off>]
参数:
  --ticket <NN-slug>       票 id（^[0-9]{2,}-[a-z0-9-]+$）；须在 facts/requirements/tickets/index.json 登记恰一行
  --phase <p>              阶段枚举 implementation|review|commit
  --contract <path>        派发合同文件；缺固定字段 exit 1，文件缺失 exit 2
  --max-rounds <N>         轮次上限，缺省 60，取值 1..60，高于 60 即 exit 2
  --token-budget <N>       token 上限（≥0）；缺省 N/A。比较值只认计量器 usage JSON 的 totals.total
  --headless <mode>        auto（缺省，不可用回退对话派发并留痕）| required（不可用 exit 4）| off（强制回退）
  --summarize-output <file>  诊断/验证模式：文件超 8 KiB 或 120 行时移入仓外日志目录并只回一行
                           摘要（round/bytes/lines/路径），未超阈值原样输出；不执行阶段、不读票。
执行器与用量源:
  AGENT_UP_WORKER_EXEC     宿主 headless 执行器绝对路径（可执行）。每轮调用：
                           <exec> --ticket <id> --phase <p> --contract <path> --round <N>
                           退出 0＝阶段完成，75＝请求下一轮，其他＝失败。未设置即 headless 不可用。
  AGENT_UP_WORKER_USAGE_JSON  预取的 usage JSON 文件（字段同 usage-report --json）；与 AGENT_UP_SESSION_ID 二选一
  AGENT_UP_SESSION_ID      会话 id；经同目录 usage-report.sh --sessions <id> --json 读取 totals.total
  AGENT_UP_USAGE_HOST / AGENT_UP_USAGE_SESSIONS_DIR / AGENT_UP_USAGE_STORE
                           透传给 usage-report.sh 的宿主与源参数（可选）
输出与退出码:
  stdout 恰一行: facts/requirements/runs/<YYYYMMDD>-t<NN><impl|rev|cmt>.json（exit 0／1／3）
  exit 0 阶段完成或按 --headless auto/off 回退对话派发（回退在 run record 留痕，不等价）
  exit 1 fail-closed（合同字段缺失、执行器失败、落盘失败、计量器调用错误）
  exit 2 用法或环境错误（参数、票未登记/锚点不唯一、工具缺失、嵌套 worker）
  exit 3 预算终止（超轮次或超 token 预算；checkpoint 记 verdict=PARTIAL，按规格 §4 恢复）
  exit 4 headless 不可用且 --headless required
-h / --help               打印本用法
USAGE
}

die_usage() { printf 'worker-run: 错误：%s\n' "$*" >&2; exit 2; }

OUTPUT_MAX_BYTES=8192
OUTPUT_MAX_LINES=120

# 大输出只回一行摘要＋仓外路径：原文移入 $TMPDIR/agent-up-worker/，摘要走 stdout，
# 调用方按需重定向到 stderr（阶段执行时诊断只走 stderr）。
summarize_output() {
  # $1=源文件 $2=round $3=kind
  _so_file=$1
  _so_round=${2:-0}
  _so_kind=${3:-worker}
  [ -f "$_so_file" ] || { printf 'worker-run: 错误：输出文件不存在: %s\n' "$_so_file" >&2; return 2; }
  _so_bytes=$(wc -c < "$_so_file" | tr -d ' ')
  _so_lines=$(wc -l < "$_so_file" | tr -d ' ')
  _so_dir=${TMPDIR:-/tmp}/agent-up-worker
  case $_so_dir in
    "$REPO_ROOT"/*) _so_dir=/tmp/agent-up-worker ;;
    /*) ;;
    *) _so_dir=/tmp/agent-up-worker ;;
  esac
  mkdir -p "$_so_dir" || { printf 'worker-run: FAIL: 仓外日志目录创建失败: %s\n' "$_so_dir" >&2; return 1; }
  _so_ptr="$_so_dir/${TICKET:-worker}-${PHASE:-phase}-r${_so_round}-$(date +%Y%m%dT%H%M%S)-$$.log"
  if ! mv "$_so_file" "$_so_ptr" 2>/dev/null; then
    cp "$_so_file" "$_so_ptr" || { printf 'worker-run: FAIL: 原文落盘失败: %s\n' "$_so_ptr" >&2; return 1; }
    rm -f "$_so_file"
  fi
  printf 'worker-run: 大输出摘要（%s）：round=%s bytes=%s lines=%s；原文：%s（仓外）\n' \
    "$_so_kind" "$_so_round" "$_so_bytes" "$_so_lines" "$_so_ptr"
  return 0
}

emit_executor_output() {
  # $1=本轮输出临时文件 $2=kind；超阈值摘要，否则原样输出（调用方按需重定向）
  _eo_file=$1
  _eo_kind=${2:-executor}
  _eo_bytes=$(wc -c < "$_eo_file" | tr -d ' ')
  _eo_lines=$(wc -l < "$_eo_file" | tr -d ' ')
  if [ "$_eo_bytes" -gt "$OUTPUT_MAX_BYTES" ] || [ "$_eo_lines" -gt "$OUTPUT_MAX_LINES" ]; then
    summarize_output "$_eo_file" "${ROUNDS_USED:-0}" "$_eo_kind"
  else
    cat "$_eo_file"
    rm -f "$_eo_file"
  fi
}

# 诊断/验证模式：不进入阶段执行，只验证大输出指针契约。
if [ "${1:-}" = '--summarize-output' ]; then
  [ $# -ge 2 ] || die_usage '--summarize-output 缺值'
  REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || REPO_ROOT=''
  emit_executor_output "$2" verify || exit 1
  exit 0
fi

TICKET=''
PHASE=''
CONTRACT=''
MAX_ROUNDS=60
TOKEN_BUDGET=''
HEADLESS=auto
while [ $# -gt 0 ]; do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --ticket) [ $# -ge 2 ] || die_usage '--ticket 缺值'; TICKET=$2; shift 2 ;;
    --phase) [ $# -ge 2 ] || die_usage '--phase 缺值'; PHASE=$2; shift 2 ;;
    --contract) [ $# -ge 2 ] || die_usage '--contract 缺值'; CONTRACT=$2; shift 2 ;;
    --max-rounds) [ $# -ge 2 ] || die_usage '--max-rounds 缺值'; MAX_ROUNDS=$2; shift 2 ;;
    --token-budget) [ $# -ge 2 ] || die_usage '--token-budget 缺值'; TOKEN_BUDGET=$2; shift 2 ;;
    --headless) [ $# -ge 2 ] || die_usage '--headless 缺值'; HEADLESS=$2; shift 2 ;;
    *) die_usage "未知参数: $1（-h 见用法）" ;;
  esac
done

[ -n "$TICKET" ] || die_usage '缺少 --ticket'
[ -n "$PHASE" ] || die_usage '缺少 --phase'
[ -n "$CONTRACT" ] || die_usage '缺少 --contract'
printf '%s' "$TICKET" | LC_ALL=C grep -Eq '^[0-9]{2,}-[a-z0-9-]+$' || \
  die_usage "票 id 不合口径（^[0-9]{2,}-[a-z0-9-]+\$）: $TICKET"
case $PHASE in
  implementation) phase_sfx='impl' ;;
  review) phase_sfx='rev' ;;
  commit) phase_sfx='cmt' ;;
  *) die_usage "phase 不合枚举（implementation|review|commit）: $PHASE" ;;
esac
case $HEADLESS in
  auto|required|off) ;;
  *) die_usage "headless 不合枚举（auto|required|off）: $HEADLESS" ;;
esac
printf '%s' "$MAX_ROUNDS" | LC_ALL=C grep -Eq '^[0-9]+$' || \
  die_usage "max-rounds 须为非负整数: $MAX_ROUNDS"
MAX_ROUNDS=$(printf '%s' "$MAX_ROUNDS" | sed 's/^0*//')
[ -n "$MAX_ROUNDS" ] || MAX_ROUNDS=0
[ "$MAX_ROUNDS" -ge 1 ] || die_usage "max-rounds 须 ≥ 1: $MAX_ROUNDS"
[ "$MAX_ROUNDS" -le 60 ] || die_usage "max-rounds 不得高于 60: $MAX_ROUNDS"
if [ -n "$TOKEN_BUDGET" ]; then
  printf '%s' "$TOKEN_BUDGET" | LC_ALL=C grep -Eq '^[0-9]+$' || \
    die_usage "token-budget 须为非负整数: $TOKEN_BUDGET"
  TOKEN_BUDGET=$(printf '%s' "$TOKEN_BUDGET" | sed 's/^0*//')
  [ -n "$TOKEN_BUDGET" ] || TOKEN_BUDGET=0
fi
[ -f "$CONTRACT" ] || die_usage "合同文件不存在: $CONTRACT"
[ -r "$CONTRACT" ] || die_usage "合同文件不可读: $CONTRACT"

# C10：执行体不得创建下级执行体——worker 不嵌套 worker。
[ "${AGENT_UP_WORKER_ACTIVE:-0}" = '1' ] && die_usage 'worker 不嵌套 worker（AGENT_UP_WORKER_ACTIVE=1）'

REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || REPO_ROOT=''
[ -n "$REPO_ROOT" ] || REPO_ROOT=$(resolve_repo_root --marker 2>/dev/null) || REPO_ROOT=''
[ -n "$REPO_ROOT" ] || die_usage '仓库根不可解析（须在 Git 工作区内运行）'
[ -d "$REPO_ROOT" ] || die_usage "仓库根不存在: $REPO_ROOT"
REPO_ROOT=$(require_repo_root "$REPO_ROOT") || die_usage '仓库根物理路径不可解析'

INDEX="$REPO_ROOT/facts/requirements/tickets/index.json"
[ -f "$INDEX" ] || die_usage "票索引缺失: $INDEX"
HITS=$(grep -c -F "\"id\": \"${TICKET}\"" "$INDEX" || true)
[ "$HITS" -eq 1 ] || die_usage "票索引锚点命中 ${HITS} 行（须恰 1 行）: $TICKET"
TICKET_FILE="$REPO_ROOT/facts/requirements/tickets/${TICKET}.json"
[ -f "$TICKET_FILE" ] || die_usage "票本体缺失: $TICKET_FILE"

# 合同固定字段自查（exit 2 环境错误；缺字段 exit 1）。stdout 一律不进本件 stdout。
CONTRACT_ERR=''
CONTRACT_RC=0
CONTRACT_ERR=$(sh "$SCRIPT_DIR/check-dispatch-contract.sh" --check "$CONTRACT" 2>&1 >/dev/null) || CONTRACT_RC=$?
case $CONTRACT_RC in
  0) ;;
  2) printf 'worker-run: 错误：合同自查环境错误：%s\n' "$CONTRACT_ERR" >&2; exit 2 ;;
  *) printf 'worker-run: FAIL: 合同字段不完整：%s\n' "$CONTRACT_ERR" >&2; exit 1 ;;
esac
CONTRACT_TICKET=$(python3 "$ENGINE" contract ticket-id "$CONTRACT" 2>/dev/null) || CONTRACT_TICKET=''
if [ -n "$CONTRACT_TICKET" ] && [ "$CONTRACT_TICKET" != "$TICKET" ]; then
  printf 'worker-run: FAIL: 合同 TICKET_ID 与 --ticket 不符: %s ≠ %s\n' "$CONTRACT_TICKET" "$TICKET" >&2
  exit 1
fi

# ---- headless 能力判定（宿主状态机照抄 adapter-diffs.rules；执行器由宿主适配层显式传入）----
detect_host() {
  case ${AGENT_UP_HOST:-} in
    zcode|claude-code|codex|pi|dsh) printf '%s' "$AGENT_UP_HOST"; return 0 ;;
  esac
  if [ -n "${CLAUDECODE:-}" ]; then printf 'claude-code'
  elif [ -n "${CODEX_HOME:-}" ]; then printf 'codex'
  elif [ -n "${DSH_HOME:-}" ]; then printf 'dsh'
  elif [ -n "${ZCODE_HOME:-}" ]; then printf 'zcode'
  else printf 'unknown'
  fi
}
WORKER_HOST=$(detect_host)
EXEC_CMD=${AGENT_UP_WORKER_EXEC:-}
HEADLESS_REASON=''
HEADLESS_OK=1
if [ "$HEADLESS" = 'off' ]; then
  HEADLESS_OK=0
  HEADLESS_REASON='--headless off 强制对话派发'
elif [ -z "$EXEC_CMD" ]; then
  HEADLESS_OK=0
  case $WORKER_HOST in
    pi) HEADLESS_REASON='宿主 pi 默认无独立 subagent 执行体（adapter-diffs.rules: none），且未提供 AGENT_UP_WORKER_EXEC' ;;
    dsh) HEADLESS_REASON='宿主 dsh 未提供 headless 执行器（AGENT_UP_WORKER_EXEC 未设置；profile-dependent 以运行 profile 为准）' ;;
    unknown) HEADLESS_REASON='宿主未知且未提供 AGENT_UP_WORKER_EXEC' ;;
    *) HEADLESS_REASON="宿主 ${WORKER_HOST} 未提供 headless 执行器（AGENT_UP_WORKER_EXEC 未设置）" ;;
  esac
else
  case $EXEC_CMD in
    /*) ;;
    *) die_usage "AGENT_UP_WORKER_EXEC 须为绝对路径: $EXEC_CMD" ;;
  esac
  [ -x "$EXEC_CMD" ] || die_usage "AGENT_UP_WORKER_EXEC 不可执行: $EXEC_CMD"
fi
if [ "$HEADLESS_OK" -eq 0 ] && [ "$HEADLESS" = 'required' ]; then
  printf 'worker-run: headless 不可用且 --headless required：%s\n' "$HEADLESS_REASON" >&2
  exit 4
fi

# ---- run record（恢复时复用同日同阶段卡；new 非幂等，不覆盖既有记录）----
NN=${TICKET%%-*}
RUN_ID="$(date +%Y%m%d)-t${NN}${phase_sfx}"
RUN_REL="facts/requirements/runs/${RUN_ID}.json"
RUN_ABS="$REPO_ROOT/$RUN_REL"
mkdir -p "$REPO_ROOT/facts/requirements/runs" || die_usage "runs 目录创建失败"
if [ -f "$RUN_ABS" ]; then
  printf 'worker-run: 恢复：复用既有 run record %s\n' "$RUN_REL" >&2
else
  RR_OUT=''
  RR_RC=0
  RR_OUT=$(cd "$REPO_ROOT" && sh "$SCRIPT_DIR/run-record.sh" "$REPO_ROOT" new --ticket "$TICKET" --phase "$PHASE" 2>&1) || RR_RC=$?
  if [ "$RR_RC" -ne 0 ]; then
    if [ ! -f "$RUN_ABS" ]; then
      printf 'worker-run: FAIL: run record 生成失败：%s\n' "$RR_OUT" >&2
      exit 1
    fi
  fi
fi
[ -f "$RUN_ABS" ] || { printf 'worker-run: FAIL: run record 未落盘: %s\n' "$RUN_REL" >&2; exit 1; }

NOW_UA=$(date '+%Y-%m-%dT%H:%M')
START_EPOCH=$(date +%s)
json_quote() { python3 -c 'import json,sys; print(json.dumps(sys.argv[1], ensure_ascii=False))' "$1"; }
SCOPE_JSON=$(python3 "$ENGINE" json get "$TICKET_FILE" scope 2>/dev/null) || SCOPE_JSON='[]'
case $SCOPE_JSON in
  \[*) ;;
  *) SCOPE_JSON='[]' ;;
esac

# ---- 用量源（token 预算只认计量器 totals.total；源不可用记 N/A + reason）----
USAGE_TMP=''
USAGE_NOTE=''
USAGE_TOKENS=0
USAGE_CALLS=0
USAGE_KNOWN=0
ROUND_LOG=''
trap '[ -z "$USAGE_TMP" ] || rm -f "$USAGE_TMP"; [ -z "$ROUND_LOG" ] || rm -f "$ROUND_LOG"' EXIT HUP INT TERM

read_usage() {
  # 0＝可用（USAGE_TOKENS／USAGE_CALLS 已填）；1＝调用错误（exit 1）；2＝不可用（N/A）
  USAGE_NOTE=''
  if [ -n "${AGENT_UP_WORKER_USAGE_JSON:-}" ]; then
    [ -f "$AGENT_UP_WORKER_USAGE_JSON" ] || { USAGE_NOTE="usage JSON 不存在: $AGENT_UP_WORKER_USAGE_JSON"; return 2; }
    _ru_src=$AGENT_UP_WORKER_USAGE_JSON
  elif [ -n "${AGENT_UP_SESSION_ID:-}" ]; then
    USAGE_TMP=$(mktemp "${TMPDIR:-/tmp}/worker-usage.XXXXXX") || return 1
    _ru_args="--sessions $AGENT_UP_SESSION_ID --json"
    [ -z "${AGENT_UP_USAGE_HOST:-}" ] || _ru_args="$_ru_args --host $AGENT_UP_USAGE_HOST"
    [ -z "${AGENT_UP_USAGE_SESSIONS_DIR:-}" ] || _ru_args="$_ru_args --sessions-dir $AGENT_UP_USAGE_SESSIONS_DIR"
    [ -z "${AGENT_UP_USAGE_STORE:-}" ] || _ru_args="$_ru_args --store $AGENT_UP_USAGE_STORE"
    # shellcheck disable=SC2086  # 参数表按空白拆分为固定选项（值不做 eval）
    if ! sh "$SCRIPT_DIR/usage-report.sh" $_ru_args > "$USAGE_TMP" 2>/dev/null; then
      USAGE_NOTE="usage-report.sh 调用错误（exit 非 0）"
      return 1
    fi
    _ru_src=$USAGE_TMP
  else
    USAGE_NOTE='AGENT_UP_SESSION_ID／AGENT_UP_WORKER_USAGE_JSON 均未提供'
    return 2
  fi
  _ru_status=$(python3 "$ENGINE" json get "$_ru_src" status 2>/dev/null) || _ru_status=''
  if [ "$_ru_status" != 'ok' ]; then
    _ru_reason=$(python3 "$ENGINE" json get "$_ru_src" reason 2>/dev/null) || _ru_reason=''
    [ -n "$_ru_reason" ] || _ru_reason='usage 源不可用'
    USAGE_NOTE="$_ru_reason"
    return 2
  fi
  _ru_total=$(python3 "$ENGINE" json get "$_ru_src" totals.total 2>/dev/null) || _ru_total=''
  _ru_calls=$(python3 "$ENGINE" json get "$_ru_src" totals.calls 2>/dev/null) || _ru_calls=''
  case $_ru_total in ''|*[!0-9]*) USAGE_NOTE='usage JSON 缺 totals.total'; return 2 ;; esac
  case $_ru_calls in ''|*[!0-9]*) _ru_calls=0 ;; esac
  USAGE_TOKENS=$_ru_total
  USAGE_CALLS=$_ru_calls
  USAGE_KNOWN=1
  return 0
}

# ---- 票面 checkpoint（只追加：旧对象整体搬进 previous_round；预算终止记 PARTIAL）----
write_budget_checkpoint() {
  # $1=rounds|token $2=rounds_used $3=token_observed 文本
  _wbc_old_file=$(mktemp "${TMPDIR:-/tmp}/worker-checkpoint.XXXXXX") || return 1
  _wbc_new_file=$(mktemp "${TMPDIR:-/tmp}/worker-checkpoint.XXXXXX") || { rm -f "$_wbc_old_file"; return 1; }
  if ! python3 "$ENGINE" json get "$TICKET_FILE" "checkpoint.${PHASE}" > "$_wbc_old_file" 2>/dev/null; then
    : > "$_wbc_old_file"
  fi
  _wbc_changed=$(git -C "$REPO_ROOT" -c core.quotepath=false status --porcelain -uall 2>/dev/null \
    | sed -e 's/^...//' -e 's/.* -> //' | LC_ALL=C sort -u)
  if ! WBC_OLD="$_wbc_old_file" WBC_OUT="$_wbc_new_file" WBC_PHASE="$PHASE" \
    WBC_KIND="$1" WBC_ROUNDS="$2" WBC_MAX="$MAX_ROUNDS" WBC_TOKEN_BUDGET="$TOKEN_BUDGET" \
    WBC_TOKEN_OBS="$3" WBC_RUN="$RUN_REL" WBC_CHANGED="$_wbc_changed" WBC_AT="$NOW_UA" \
    python3 - <<'PY'
import json
import os

old_raw = open(os.environ["WBC_OLD"], encoding="utf-8").read().strip()
old = json.loads(old_raw) if old_raw else None
changed = [line for line in os.environ.get("WBC_CHANGED", "").splitlines() if line]
doc = {
    "stage": os.environ["WBC_PHASE"],
    "verdict": "PARTIAL",
    "stop_reason": "budget-terminated: " + os.environ["WBC_KIND"],
    "worker": "agent-up/scripts/worker-run.sh",
    "rounds_used": int(os.environ["WBC_ROUNDS"]),
    "max_rounds": int(os.environ["WBC_MAX"]),
    "token_budget": os.environ["WBC_TOKEN_BUDGET"] or "N/A",
    "token_observed": os.environ["WBC_TOKEN_OBS"],
    "run_record": os.environ["WBC_RUN"],
    "changed_files": changed,
    "next_step": "按 run record 与 checkpoint 恢复：重跑最后一条验证后继续（不重跑整票）",
    "at": os.environ["WBC_AT"],
}
if old is not None:
    doc["previous_round"] = old
    doc["previous_round_note"] = "上一轮 checkpoint 原样保留；本轮为预算终止追加记录"
with open(os.environ["WBC_OUT"], "w", encoding="utf-8") as handle:
    handle.write(json.dumps(doc, ensure_ascii=False, separators=(",", ":")))
PY
  then
    rm -f "$_wbc_old_file" "$_wbc_new_file"
    printf 'worker-run: FAIL: checkpoint 构造失败\n' >&2
    return 1
  fi
  _wbc_json=$(cat "$_wbc_new_file")
  rm -f "$_wbc_old_file" "$_wbc_new_file"
  record_set_json "$REPO_ROOT" "ticket:${TICKET}" --doc-set "checkpoint.${PHASE}=${_wbc_json}"
}

# ---- run record 内容字段（经记录层字段级改写；不碰 index/progress/changes）----
finish_record() {
  # $1=session 状态 $2=blocker $3=last_verified result $4=next_step $5=source
  _fr_elapsed=$(( $(date +%s) - START_EPOCH ))
  _fr_command="worker-run.sh --ticket ${TICKET} --phase ${PHASE}（headless=${HEADLESS}，executor=${EXEC_CMD:-N/A}）"
  _fr_usage=$(python3 - "$USAGE_TOKENS" "$USAGE_CALLS" "$_fr_elapsed" "$5" "$NOW_UA" <<'PY'
import json
import sys

tokens, calls, duration, source, at = sys.argv[1:6]
print(json.dumps({
    "tokens_total": int(tokens),
    "requests": int(calls),
    "duration_seconds": int(duration),
    "source": source,
    "at": at,
}, ensure_ascii=False, separators=(",", ":")))
PY
)
  record_set_json "$REPO_ROOT" "$RUN_REL" \
    --doc-set "scope=${SCOPE_JSON}" \
    --doc-set "status.session=$(json_quote "$1")" \
    --doc-set "last_verified.command=$(json_quote "$_fr_command")" \
    --doc-set "last_verified.result=$(json_quote "$3")" \
    --doc-set "last_verified.at=$(json_quote "$NOW_UA")" \
    --doc-set "next_step=$(json_quote "$4")" \
    --doc-set "blocker=$(json_quote "$2")" \
    --doc-set "updated_at=$(json_quote "$NOW_UA")" \
    --doc-set "usage=${_fr_usage}"
  printf '%s\n' "$RUN_REL"
}

# ---- 回退：headless 不可用（auto/off）即对话派发并留痕，不声称等价 ----
if [ "$HEADLESS_OK" -eq 0 ]; then
  if [ -n "$TOKEN_BUDGET" ]; then
    read_usage || true
    case $USAGE_KNOWN in 1) ;; *) printf 'worker-run: token 预算 N/A：%s\n' "$USAGE_NOTE" >&2 ;; esac
  fi
  _fb_next="对话派发：主会话按合同 ${CONTRACT} 派发 ${PHASE} 阶段（headless 不可用，回退不等价）"
  _fb_result="N/A: headless 不可用（${HEADLESS_REASON}）——已回退对话派发"
  _fb_source='executor'
  [ "$USAGE_KNOWN" -eq 1 ] || { USAGE_TOKENS=0; USAGE_CALLS=0; }
  finish_record closed "headless-unavailable: ${HEADLESS_REASON}（回退对话派发，不等价）" \
    "$_fb_result" "$_fb_next" "$_fb_source"
  exit 0
fi

# ---- 轮次与 token 预算监督 ----
ROUNDS_USED=0
TOKEN_OBS='N/A'
LAST_RESULT=''
EXEC_FAIL=''
while :; do
  if [ "$ROUNDS_USED" -ge "$MAX_ROUNDS" ]; then
    printf 'worker-run: 预算终止: 超轮次预算（已用 %s／上限 %s）\n' "$ROUNDS_USED" "$MAX_ROUNDS" >&2
    finish_record interrupted 'budget-terminated: rounds' \
      "interrupted: budget-terminated: rounds（${ROUNDS_USED}/${MAX_ROUNDS}）" \
      '按 checkpoint 恢复：重跑最后一条验证后继续（不重跑整票）' executor >/dev/null
    write_budget_checkpoint rounds "$ROUNDS_USED" "$TOKEN_OBS" || exit 1
    printf '%s\n' "$RUN_REL"
    exit 3
  fi
  if [ -n "$TOKEN_BUDGET" ]; then
    _rb_rc=0
    read_usage || _rb_rc=$?
    case $_rb_rc in
      0)
        TOKEN_OBS="$USAGE_TOKENS"
        if [ "$USAGE_TOKENS" -gt "$TOKEN_BUDGET" ]; then
          printf 'worker-run: 预算终止: 超 token 预算（totals.total=%s > %s）\n' "$USAGE_TOKENS" "$TOKEN_BUDGET" >&2
          finish_record interrupted 'budget-terminated: token' \
            "interrupted: budget-terminated: token（totals.total=${USAGE_TOKENS} > ${TOKEN_BUDGET}）" \
            '按 checkpoint 恢复：重跑最后一条验证后继续（不重跑整票）' mixed >/dev/null
          write_budget_checkpoint token "$ROUNDS_USED" "$TOKEN_OBS" || exit 1
          printf '%s\n' "$RUN_REL"
          exit 3
        fi
        ;;
      2)
        TOKEN_OBS="N/A（${USAGE_NOTE}）"
        printf 'worker-run: token 预算 N/A：%s\n' "$USAGE_NOTE" >&2
        ;;
      *)
        printf 'worker-run: FAIL: 计量器调用错误：%s\n' "$USAGE_NOTE" >&2
        exit 1
        ;;
    esac
  fi
  ROUNDS_USED=$((ROUNDS_USED + 1))
  EXEC_RC=0
  ROUND_LOG=$(mktemp "${TMPDIR:-/tmp}/worker-round.XXXXXX") || {
    printf 'worker-run: FAIL: 本轮输出临时文件创建失败\n' >&2
    exit 1
  }
  ( cd "$REPO_ROOT" && AGENT_UP_WORKER_ACTIVE=1 "$EXEC_CMD" \
      --ticket "$TICKET" --phase "$PHASE" --contract "$CONTRACT" --round "$ROUNDS_USED" ) \
    >"$ROUND_LOG" 2>&1 || EXEC_RC=$?
  if ! emit_executor_output "$ROUND_LOG" executor >&2; then
    printf 'worker-run: FAIL: 本轮输出指针化失败（原文保留在临时路径）: %s\n' "$ROUND_LOG" >&2
    ROUND_LOG=''
    exit 1
  fi
  ROUND_LOG=''
  case $EXEC_RC in
    0)
      LAST_RESULT="pass: executor exit 0（rounds=${ROUNDS_USED}）"
      break
      ;;
    75) continue ;;
    *)
      EXEC_FAIL="executor exit ${EXEC_RC}（rounds=${ROUNDS_USED}）"
      break
      ;;
  esac
done

if [ -n "$EXEC_FAIL" ]; then
  printf 'worker-run: FAIL: 阶段执行器失败：%s\n' "$EXEC_FAIL" >&2
  finish_record closed "executor-failed: ${EXEC_FAIL}" "fail: ${EXEC_FAIL}" \
    "停在当前阶段：读 stderr 与 run record，修复后重跑" executor >/dev/null
  printf '%s\n' "$RUN_REL"
  exit 1
fi

# 成功：token 源不可用时在验证结果里留 N/A＋reason（不使用自报 token 顶替）。
if [ -n "$TOKEN_BUDGET" ]; then
  _ok_rc=0
  read_usage || _ok_rc=$?
  case $_ok_rc in
    0) TOKEN_OBS="$USAGE_TOKENS"; LAST_RESULT="${LAST_RESULT}；token totals.total=${USAGE_TOKENS}" ;;
    2) TOKEN_OBS="N/A（${USAGE_NOTE}）"; LAST_RESULT="${LAST_RESULT}；token 预算 N/A（${USAGE_NOTE}）" ;;
    *) printf 'worker-run: FAIL: 计量器调用错误：%s\n' "$USAGE_NOTE" >&2; exit 1 ;;
  esac
fi
case $PHASE in
  implementation) NEXT='派发 Review：由独立执行体按审查阶段合同执行' ;;
  review) NEXT='Review 结论落盘后进入 Commit 收口' ;;
  commit) NEXT='Commit 收口确认（索引翻转与投影由收口阶段承担）' ;;
esac
_ok_source='executor'
[ "$USAGE_KNOWN" -eq 1 ] && _ok_source='mixed'
finish_record closed '' "$LAST_RESULT" "$NEXT" "$_ok_source"
exit 0

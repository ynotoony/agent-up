#!/bin/sh
# Input: 调用方（common-helpers.sh）的报文函数与 RECORD_LOCK_* 等开关。
# Output: 记录层写锁原语（init/new_token/test_hold/steal/acquire/assert/release/inherit/ensure/release_owned）的唯一实现。
# Pos: 记录层写锁原语模块（并发状态机）；ticket-ops/ledger-append/lane-commit/checkpoint-write/ticket-run 经共享库转发共用，零副本。

# shellcheck disable=SC2154,SC2034  # 跨件共享状态（调用方报文函数与锁上下文），单文件视野误报

# mkdir 原子创建语义（POSIX，macOS/BSD 无 flock 亦可用）。锁目录由仓库根的 Git 公共目录
: "${RECORD_LOCK_DIR:=}"
: "${RECORD_LOCK_TOKEN:=}"
: "${RECORD_LOCK_HELD:=0}"
: "${RECORD_LOCK_OWNED:=0}"

# 按仓库根解析锁目录（幂等；每次调用重置持有状态与令牌）
record_lock_init() {
  _rlock_root=$1
  _rlock_phys=$(CDPATH='' cd -- "$_rlock_root" 2>/dev/null && pwd -P) || _rlock_phys=$_rlock_root
  _rlock_common=''
  if command -v git >/dev/null 2>&1; then
    _rlock_common=$(git -C "$_rlock_phys" rev-parse --git-common-dir 2>/dev/null) || _rlock_common=''
  fi
  if [ -n "$_rlock_common" ]; then
    case $_rlock_common in
      /*) ;;
      *) _rlock_common="${_rlock_phys}/${_rlock_common}" ;;
    esac
    _rlock_common=$(CDPATH='' cd -- "$_rlock_common" 2>/dev/null && pwd -P) || _rlock_common=''
  fi
  if [ -n "$_rlock_common" ]; then
    RECORD_LOCK_DIR="${_rlock_common}/agent-up-record.lock"
  else
    RECORD_LOCK_DIR="${TMPDIR:-/tmp}/agent-up-record-$(printf '%s' "${_rlock_phys}" | cksum | awk '{print $1}').lock"
  fi
  RECORD_LOCK_HELD=0
  RECORD_LOCK_TOKEN=''
}

# 生成唯一令牌：pid:时间戳:六位随机代号
record_lock_new_token() {
  printf '%s:%s:%s' "$$" "$(date +%s)" "$(awk 'BEGIN{srand(); printf "%06d", int(rand()*1000000)}')"
}

# 测试钩子：持锁后延迟返回，放大「已持锁 → 下一写点」窗口；未设或 0＝零开销
record_lock_test_hold() {
  case ${RECORD_LOCK_TEST_HOLD_MS:-} in
    ''|*[!0-9]*|0) return 0 ;;
  esac
  sleep "$((RECORD_LOCK_TEST_HOLD_MS / 1000)).$(printf '%03d' "$((RECORD_LOCK_TEST_HOLD_MS % 1000))")"
}

# 显式夺锁：$1=观察到的旧令牌 $2=陈旧判据报文。mv 到唯一旁路名成功的一方获得删除权；
# 旁路令牌与观察值不符即放回（目标已被重建则丢弃旁路，绝不 mv 嵌套）。
record_lock_steal() {
  _rlock_expect=$1
  _rlock_why=$2
  _rlock_bypass="${RECORD_LOCK_DIR}.steal.$$"
  rm -rf "$_rlock_bypass"
  mv "${RECORD_LOCK_DIR}" "$_rlock_bypass" 2>/dev/null || return 1
  _rlock_seen=$(sed -n '1p' "${_rlock_bypass}/token" 2>/dev/null) || _rlock_seen=''
  if [ "$_rlock_seen" != "$_rlock_expect" ]; then
    if [ -e "${RECORD_LOCK_DIR}" ] || [ -L "${RECORD_LOCK_DIR}" ]; then
      rm -rf "$_rlock_bypass"
    elif ! mv "$_rlock_bypass" "${RECORD_LOCK_DIR}" 2>/dev/null; then
      rm -rf "$_rlock_bypass"
    fi
    return 1
  fi
  warn "显式夺锁（${_rlock_why}）: ${RECORD_LOCK_DIR}（原令牌 ${_rlock_expect:-缺失}）"
  rm -rf "$_rlock_bypass"
  return 0
}

# 有界等待取锁；空锁目录 exit 1（不得落到 CWD 相对路径），超时 exit 1「并发冲突」
# （含锁路径与持有者 pid），零写入
record_lock_acquire() {
  if [ -z "${RECORD_LOCK_DIR:-}" ]; then
    die1 "写锁目录未初始化（RECORD_LOCK_DIR 为空）——拒绝取锁，零写入"
  fi
  _rlock_timeout=${TICKET_OPS_LOCK_TIMEOUT:-20}
  case $_rlock_timeout in ''|*[!0-9]*) _rlock_timeout=20 ;; esac
  _rlock_stale=${TICKET_OPS_LOCK_STALE:-600}
  case $_rlock_stale in ''|*[!0-9]*) _rlock_stale=600 ;; esac
  _rlock_stale_min=$((_rlock_stale / 60))
  [ "$_rlock_stale_min" -ge 1 ] || _rlock_stale_min=1
  _rlock_waited_cs=0
  _rlock_diag=0
  while :; do
    if mkdir "${RECORD_LOCK_DIR}" 2>/dev/null; then
      RECORD_LOCK_TOKEN=$(record_lock_new_token)
      printf '%s\n' "$$" > "${RECORD_LOCK_DIR}/pid" 2>/dev/null || true
      printf '%s\n' "$RECORD_LOCK_TOKEN" > "${RECORD_LOCK_DIR}/token" 2>/dev/null || true
      RECORD_LOCK_HELD=1
      record_lock_test_hold
      return 0
    fi
    _rlock_holder=$(sed -n '1p' "${RECORD_LOCK_DIR}/pid" 2>/dev/null) || _rlock_holder=''
    case $_rlock_holder in ''|*[!0-9]*) _rlock_holder='' ;; esac
    _rlock_token=$(sed -n '1p' "${RECORD_LOCK_DIR}/token" 2>/dev/null) || _rlock_token=''
    _rlock_reason=''
    if [ -n "$_rlock_holder" ]; then
      kill -0 "$_rlock_holder" 2>/dev/null || _rlock_reason="持有者 pid ${_rlock_holder} 已不存在"
    elif [ -n "$(find "${RECORD_LOCK_DIR}" -prune -mmin +"${_rlock_stale_min}" 2>/dev/null)" ]; then
      _rlock_reason="pid 字段缺失且锁龄超过 ${_rlock_stale}s"
    fi
    if [ -n "$_rlock_reason" ]; then
      if [ "${RECORD_LOCK_BREAK_STALE:-0}" = '1' ]; then
        if record_lock_steal "$_rlock_token" "$_rlock_reason"; then
          continue
        fi
      elif [ "$_rlock_diag" -eq 0 ]; then
        warn "陈旧写锁（${_rlock_reason}）仅诊断不自动夺锁: ${RECORD_LOCK_DIR}——继续等待至超时；显式加 --break-stale-lock 或 RECORD_LOCK_BREAK_STALE=1 才夺锁"
        _rlock_diag=1
      fi
    fi
    if [ "$_rlock_waited_cs" -ge $((_rlock_timeout * 100)) ]; then
      die1 "并发冲突：等待写锁释放超时 ${_rlock_timeout}s（锁目录: ${RECORD_LOCK_DIR}；持有者 pid ${_rlock_holder:-未知}${_rlock_reason:+；${_rlock_reason}}）——零写入，重跑同一命令即按幂等路径收敛"
    fi
    sleep 0.05
    _rlock_waited_cs=$((_rlock_waited_cs + 5))
  done
}

# 写点前归属校验：令牌不符（锁已被显式夺走）即拒绝写入并 exit 1
record_lock_assert() {
  if [ "${RECORD_LOCK_HELD:-0}" -ne 1 ]; then
    die1 "写锁未持有即试图写入（内部错误；锁目录: ${RECORD_LOCK_DIR:-未初始化}）——零写入"
  fi
  _rlock_seen=$(sed -n '1p' "${RECORD_LOCK_DIR}/token" 2>/dev/null) || _rlock_seen=''
  if [ "$_rlock_seen" != "$RECORD_LOCK_TOKEN" ]; then
    RECORD_LOCK_HELD=0
    die1 "写锁归属已失效（锁已被显式夺走；锁目录: ${RECORD_LOCK_DIR}；本进程令牌 ${RECORD_LOCK_TOKEN}，现锁令牌 ${_rlock_seen:-缺失}）——拒绝写入，零写入；查明夺锁原因后重跑同一命令即按幂等路径收敛"
  fi
}

# 释放：仅在令牌仍归本进程时删除锁目录（绝不删他人锁）；幂等
record_lock_release() {
  [ "${RECORD_LOCK_HELD:-0}" -eq 1 ] || return 0
  # 原子 mv 后再核 token：先整目录搬离公共锁名，避免 check-then-rm 窗口中新持有者
  # 刚建锁被本进程误删；令牌不符即尝试原样归还，归还失败保留私有目录供人工核对。
  _rlock_rel="${RECORD_LOCK_DIR}.release.$$"
  if ! mv "${RECORD_LOCK_DIR}" "${_rlock_rel}" 2>/dev/null; then
    printf 'record-lock: WARN: 释放时无法搬离锁目录（保留 %s 供人工核对，勿当陈旧锁清除）\n' "${RECORD_LOCK_DIR}" >&2
    RECORD_LOCK_HELD=0
    return 0
  fi
  _rlock_seen=$(sed -n '1p' "${_rlock_rel}/token" 2>/dev/null) || _rlock_seen=''
  if [ -n "$RECORD_LOCK_TOKEN" ] && [ "$_rlock_seen" = "$RECORD_LOCK_TOKEN" ]; then
    if ! rm -rf "${_rlock_rel}"; then
      printf 'record-lock: WARN: 释放时删除私有锁目录失败（保留 %s 供人工核对，勿当陈旧锁清除）\n' "${_rlock_rel}" >&2
    fi
  elif ! mv "${_rlock_rel}" "${RECORD_LOCK_DIR}" 2>/dev/null; then
    printf 'record-lock: WARN: 释放时令牌不符且无法原样归还（保留 %s 供人工核对，勿当陈旧锁清除）\n' "${_rlock_rel}" >&2
  fi
  RECORD_LOCK_HELD=0
}

# 嵌套继承：RECORD_LOCK_INHERITED=1 时按父进程传入的锁目录/令牌接管持有状态，跳过取锁与
# 释放（不设 trap，锁生命周期归父进程）；0＝已继承，1＝未设继承标记
record_lock_inherit() {
  [ "${RECORD_LOCK_INHERITED:-0}" = '1' ] || return 1
  if [ -z "${RECORD_LOCK_DIR:-}" ] || [ -z "${RECORD_LOCK_TOKEN:-}" ]; then
    die2 '继承写锁（RECORD_LOCK_INHERITED=1）但 RECORD_LOCK_DIR／RECORD_LOCK_TOKEN 缺失——拒绝在无锁状态下写入'
  fi
  RECORD_LOCK_HELD=1
  return 0
}

# 取锁唯一入口：继承或自取。RECORD_LOCK_INHERITED=1 时接管父进程的锁
# （锁目录与令牌经环境传入），跳过 init/acquire 且不承担释放责任；否则按仓库根
record_lock_ensure() {
  # 同进程重复调用：已自取且令牌仍在手则幂等返回
  if [ "${RECORD_LOCK_OWNED:-0}" -eq 1 ] && [ "${RECORD_LOCK_HELD:-0}" -eq 1 ]; then
    return 0
  fi
  RECORD_LOCK_OWNED=0
  if record_lock_inherit; then
    return 0
  fi
  record_lock_init "$1"
  record_lock_acquire
  RECORD_LOCK_OWNED=1
  return 0
}

# 按所有权释放：自取（RECORD_LOCK_OWNED=1）才删除锁目录；继承时只清本地持有
# 标记，绝不动父进程的锁。幂等，可作 EXIT 陷阱体。
record_lock_release_owned() {
  if [ "${RECORD_LOCK_OWNED:-0}" -eq 1 ]; then
    record_lock_release
  else
    RECORD_LOCK_HELD=0
  fi
  RECORD_LOCK_OWNED=0
  return 0
}

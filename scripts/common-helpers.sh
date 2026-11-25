#!/bin/sh
# Input: 调用方脚本环境（set -eu）与参数——resolve_repo_root 的模式/覆盖根；锁原语的
#        仓库根；TICKET_OPS_LOCK_TIMEOUT／TICKET_OPS_LOCK_STALE／RECORD_LOCK_BREAK_STALE
#        等运行开关。
# Output: 错误与告警报文函数、仓库根推导，六个包侧公共小件（模块装载 load_module、
#         仓库根物理归一 require_repo_root、索引状态机判定 is_status、首尾空白去除 trim、
#         白名单产品提交 whitelist_commit、代理定位 lc_locate），只追加前缀语义（账本清单、
#         字节前缀判定、首个违规行号定位——check-append-only.sh 与记录提交前缀门共用），
#         记录层写锁原语（mkdir 原子取锁、有界等待、陈旧锁只诊断、显式夺锁、令牌归属校验、
#         嵌套继承、继承或自取单一入口 record_lock_ensure 与所有权感知释放），以及证据门
#         Review Checkpoint 允许集的唯一形态判定；本库不直接写业务载体。
# Pos: agent-up 脚本共享库，锁原语（票 246 原语＋票 271 继承/所有权入口）、前缀语义
#      （票 247）、Review Checkpoint 允许集判定（票 237）、包侧公共小件（票 320）与
#      代理定位（票 322 上提）全仓唯一实现点；ticket-ops.sh／merge-ticket.sh／
#      ledger-append.sh／check-append-only.sh／lane-commit.sh／checkpoint-write.sh／
#      ticket-run.sh 只调用不复制。
#      一旦我被更新，务必同步 rules/implementation/scripts/ 镜像件与同目录 README.md。

# Extract script name from $0 for error messages
_script_name() {
  basename "$0" | sed 's/\.sh$//'
}

# Exit 1 with FAIL prefix (validation/logical errors)
die1() {
  printf '%s: FAIL: %s\n' "$(_script_name)" "$1" >&2
  exit 1
}

# Exit 2 with plain prefix (usage/environment errors)
die2() {
  printf '%s: %s\n' "$(_script_name)" "$1" >&2
  exit 2
}

# Warning message (non-fatal)
warn() {
  printf '%s: WARNING: %s\n' "$(_script_name)" "$1" >&2
}

# ---- 包侧公共小件（票 320：装载／根归一／状态机／去空格／白名单提交的唯一实现）----

# load_module <模块文件> <缺失报文中段>
# 同目录模块装载唯一实现：文件在场即同进程 source；缺失打印
# 「<脚本名>: FAIL: <中段>: <文件>」到 stderr 并 exit 2（fail-closed，装载失败不继续）。
# 调用方须已装载本库——本库自身的首步装载仍留在各入口（装载器无法装载自己），
# 其余模块一律经本助手。
load_module() {
  _lm_file=$1
  _lm_label=$2
  if [ -f "$_lm_file" ]; then
    # shellcheck disable=SC1090  # 模块路径由调用方同目录推导（动态源），静态分析无法跟随
    . "$_lm_file"
  else
    printf '%s: FAIL: %s: %s\n' "$(_script_name)" "$_lm_label" "$_lm_file" >&2
    exit 2
  fi
}

# require_repo_root <路径>
# 仓库根物理归一唯一实现：打印物理绝对路径（CDPATH 清空＋pwd -P，与历史内联写法同口径）；
# 不可进入时 return 非 0 且不输出，报文由调用方按自身文案给出。
require_repo_root() {
  (CDPATH='' cd -- "$1" && pwd -P)
}

# is_status <值>
# 索引状态机九值判定唯一实现（0＝合法；词表与 issue-index.schema.json 枚举同源）。
is_status() {
  printf '%s' "$1" | LC_ALL=C grep -Eq '^(planned|ready|in_progress|blocked|review_ready|review_pass|review_fail|done|superseded)$'
}

# trim <字符串>
# 首尾空白去除唯一实现（两替换 sed，逐字等价于历史内联管道）；结果打印到 stdout。
trim() {
  printf '%s' "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

# lc_locate <脚本名> [<搜索目录>]
# 代理定位唯一实现（票 322：原 lane-commit 私有实现上提共享，lane-commit 与 ticket-ops
# 五处查找循环共用）：同目录优先、PATH 回退；落位脚本不要求可执行位（恒经 sh 调用），
# 故手动迭代 PATH 而不用 command -v（command -v 对不可执行文件不报告）。
# 搜索目录约定：显式第二参数 > 调用方全局 script_dir（各入口自行定义；本库不自带该变量，
# 故以 ${script_dir-} 读取——调用方 set -u 下未定义不报错）> 按 $0 物理归一同目录
# （source 时 $0 即调用脚本，落位与调用脚本同目录）。
# 命中打印路径并 return 0；缺失 return 1 且不打印（失败报文由调用方给出）。
lc_locate() {
  _llt_name=$1
  if [ $# -ge 2 ]; then
    _llt_home=$2
  else
    _llt_home=${script_dir-}
    if [ -z "${_llt_home}" ]; then
      _llt_home=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
    fi
  fi
  if [ -f "${_llt_home}/${_llt_name}" ] && [ -r "${_llt_home}/${_llt_name}" ]; then
    printf '%s\n' "${_llt_home}/${_llt_name}"
    return 0
  fi
  _llt_rest=${PATH:-}
  while [ -n "${_llt_rest}" ]; do
    _llt_dir=${_llt_rest%%:*}
    case ${_llt_rest} in
      *:*) _llt_rest=${_llt_rest#*:} ;;
      *) _llt_rest='' ;;
    esac
    [ -n "${_llt_dir}" ] || continue
    if [ -f "${_llt_dir}/${_llt_name}" ] && [ -r "${_llt_dir}/${_llt_name}" ]; then
      printf '%s\n' "${_llt_dir}/${_llt_name}"
      return 0
    fi
  done
  return 1
}

# ---- SHA-256 指纹（票 347：装机指纹锁读写共用的唯一哈希实现）----

# sha256_probe：SHA-256 工具链四级探测，探测序逐字对齐仓内先例（generate-module-map.sh
# 探测序；run-record.sh 同款）：sha256sum → shasum -a 256 → cksum -a sha256（先探测
# 可用性）→ openssl dgst -sha256。macOS 无 sha256sum 有 shasum，GNU/Linux 反之，四级链
# 双平台全覆盖。探测结果缓存全局 _sha_cmd／_sha_probed（首调探测一次，负结果同样缓存，
# 不重复扫描 PATH）；全部缺失 return 1——不落弱哈希兜底（杜绝弱碰撞把漂移误标滞后）。
sha256_probe() {
  if [ "${_sha_probed-}" = 1 ]; then
    [ -n "${_sha_cmd-}" ]
    return
  fi
  _sha_probed=1
  _sha_cmd=''
  if command -v sha256sum >/dev/null 2>&1; then
    _sha_cmd='sha256sum'
  elif command -v shasum >/dev/null 2>&1; then
    _sha_cmd='shasum -a 256'
  elif command -v cksum >/dev/null 2>&1 && cksum -a sha256 </dev/null >/dev/null 2>&1; then
    _sha_cmd='cksum -a sha256'
  elif command -v openssl >/dev/null 2>&1; then
    _sha_cmd='openssl dgst -sha256'
  fi
  [ -n "$_sha_cmd" ]
}

# sha256_of <文件路径>
# 打印文件内容的 SHA-256 全长 64 位小写十六进制指纹到 stdout（后处理与仓内先例同款：
# sed 抽取 64 位十六进制子串，四工具输出同一摘要，跨机跨工具值相同）。工具链缺失、文件
# 不可读或输出不合预期（空／非 64 位十六进制）一律 return 1 且无输出——调用方按各自
# 失败姿态退化（install.sh 写锁累计＝不写锁＋NOTE；--follow-lag 放行判定＝保守停；
# upgrade-check 记录比对＝该记录退现口径＋提示）。
sha256_of() {
  sha256_probe || return 1
  # shellcheck disable=SC2086  # ${_sha_cmd} 刻意不带引号：含空格工具命令（shasum -a 256 等）按词切分（run-record.sh 同款）
  _s256_fp=$(LC_ALL=C ${_sha_cmd} < "$1" | sed -n 's/.*\([0-9a-f]\{64\}\).*/\1/p')
  case $_s256_fp in
    *[!0-9a-f]*) return 1 ;;
  esac
  [ "${#_s256_fp}" -eq 64 ] || return 1
  printf '%s\n' "$_s256_fp"
}

# whitelist_commit <仓库根> <白名单集合> <提交信息> [<空暂存报文>] [<越界报文>]
# 白名单产品提交唯一实现（票 320：ticket-run 与 lane-commit 两条流水线同一实现）：
# 逐条 git add → 取暂存面 → 空暂存拒绝 → 防御性核对暂存面不越出白名单 → 创建提交。
# 白名单集合＝「元素＋换行」顺序拼接（调用方同表示；末元素尾换行可有可无——命令替换
# 会剥掉尾换行，故核对时两侧各补一个换行）；元素与暂存面按调用方当前 IFS 切分
# （保持各调用点原有切分语义）。成功 return 0；任一不过经 die1 停（零提交）。
# 后两参缺省为 ticket-run 文案，lane-commit 显式传入其原有文案（输出逐字不变）。
whitelist_commit() {
  _wc_root=$1
  _wc_set=$2
  _wc_message=$3
  _wc_empty=${4:-}
  _wc_overflow=${5:-}
  _wc_nl='
'
  [ -n "$_wc_empty" ] || _wc_empty='白名单内无实际改动，不创建空提交'
  [ -n "$_wc_overflow" ] || _wc_overflow='暂存内容越出白名单'
  for _wc_path in $_wc_set; do
    git -C "$_wc_root" add -- "$_wc_path" || die1 "git add 失败: ${_wc_path}"
  done
  _wc_staged=$(git -c core.quotePath=false -C "$_wc_root" diff --cached --name-only)
  [ -n "$_wc_staged" ] || die1 "$_wc_empty"
  for _wc_path in $_wc_staged; do
    case "${_wc_nl}${_wc_set}${_wc_nl}" in
      *"${_wc_nl}${_wc_path}${_wc_nl}"*) ;;
      *) die1 "${_wc_overflow}: ${_wc_path}" ;;
    esac
  done
  git -C "$_wc_root" commit -m "$_wc_message" || die1 '产品提交创建失败'
}

# ---- 证据门 Review Checkpoint 允许集判定（票 294：独立为同目录 evidence-gate.sh）----
_ch_self_dir=${COMMON_HELPERS_DIR:-}
[ -n "$_ch_self_dir" ] || _ch_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
# shellcheck disable=SC1090,SC1091  # 证据门模块路径由调用方脚本目录推导（动态源）
. "$_ch_self_dir/evidence-gate.sh"
# resolve_repo_root [--git|--marker|--layout] [override]
# 仓库根推导唯一实现（票 227 F4：三套根推导约定统一改调本函数）。
# 模式:
#   (缺省)     落位分派推导：override（第一非模式参数，存在即规范化为物理绝对路径）>
#              $0 落位推导——*/rules/implementation/scripts/ 上三级、
#              */agent-up/scripts/ 上两级、其余落位兜底上两级（generate-progress
#              票 206 口径）。输出物理绝对路径；推导失败 return 1。
#   --layout   同缺省的落位分派，但仅认两规范落位（agent-up/scripts/ 与
#              rules/implementation/scripts/），其余落位 return 1（check-stale-claims
#              fail-closed 口径：非规范落位不静默错根）。
#   --git      override > git rev-parse --show-toplevel（以当前目录所在仓库为准；
#              check-gates/lane-commit/generate-module-map/worktree-add 口径）。
#   --marker   override > 自 $0 目录逐级向上（至多 4 级）找 facts/project/changes.jsonl
#              标记（absorption-trigger/health-summary 口径；找不到 return 1）。
# 输出: 推导根路径打印到 stdout；失败 return 非 0 且不输出。调用方负责失败报文。
resolve_repo_root() {
  _rr_mode='' _rr_override=''
  for _rr_arg in "$@"; do
    case $_rr_arg in
      --git|--marker|--layout) _rr_mode=$_rr_arg ;;
      '') : ;;
      *) _rr_override=$_rr_arg ;;
    esac
  done
  if [ -n "$_rr_override" ]; then
    (CDPATH='' cd -- "$_rr_override" 2>/dev/null && pwd -P)
    return
  fi
  case $_rr_mode in
    --git)
      git rev-parse --show-toplevel 2>/dev/null
      return
      ;;
    --marker)
      _rr_dir=$(dirname -- "$0")
      _rr_i=0
      while [ "$_rr_i" -lt 4 ]; do
        _rr_dir=$(CDPATH='' cd -- "$_rr_dir/.." 2>/dev/null && pwd -P) || return 1
        if [ -f "${_rr_dir}/facts/project/changes.jsonl" ]; then
          printf '%s\n' "$_rr_dir"
          return 0
        fi
        _rr_i=$((_rr_i + 1))
      done
      return 1
      ;;
    *)
      _rr_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" 2>/dev/null && pwd -P) || return 1
      case $_rr_dir in
        */rules/implementation/scripts) _rr_root=${_rr_dir%/*/*/*} ;;
        */agent-up/scripts) _rr_root=${_rr_dir%/*/*} ;;
        *)
          if [ "$_rr_mode" = '--layout' ]; then
            return 1
          fi
          _rr_root=${_rr_dir%/*/*}
          ;;
      esac
      printf '%s\n' "$_rr_root"
      ;;
  esac
}

# ---- 只追加前缀语义（票 247：check-append-only.sh 与 lane-commit.sh 记录提交门共用）----
# 前缀判定的唯一实现点：校验「旧内容是否为新的字节前缀」与首个违规行号定位均在此，
# 库外零副本；调用方只负责取旧/新两份内容文件并组装报因。
# 只追加账本清单（仓库根相对，逐行一条；换行分隔以免调用方 IFS 差异影响切分）：
# 记录提交前缀门仅对该集合断言 HEAD 前缀；check-append-only.sh 启动时以
# record_append_only_path 自校验本地常量，防清单漂移。
RECORD_APPEND_ONLY_PATHS='facts/project/changes.jsonl
facts/project/micro.jsonl'

# 判定路径是否属只追加账本清单（0＝是，1＝否）
record_append_only_path() {
  _rao_path=$1
  for _rao_known in ${RECORD_APPEND_ONLY_PATHS}; do
    if [ "$_rao_path" = "$_rao_known" ]; then
      return 0
    fi
  done
  return 1
}

# 前缀判定：$1=旧内容文件 $2=新内容文件；0＝旧内容是新的字节前缀（合法尾部追加），
# 1＝不是（中间插入/改写/截断/删除任一）。字节口径（head -c 截取后 cmp），不做行归一。
record_prefix_ok() {
  _rpo_old_size=$(wc -c < "$1" | tr -d ' ')
  _rpo_new_size=$(wc -c < "$2" | tr -d ' ')
  [ "$_rpo_new_size" -ge "$_rpo_old_size" ] || return 1
  head -c "$_rpo_old_size" "$2" | cmp -s - "$1"
}

# 首个违规行号（新内容文件行号）：旧行与新行逐一相等比对，首个不等行即输出；新内容行数
# 少于旧内容（截断）时输出缺失位置（新行数+1）；无行级差异时无输出（恒 0，行号经 stdout
# 传递，避免 set -e 下命令替换非零退出歧义）。
# 注：$1 为空文件时 awk 的 NR==FNR 对 $2 每一行都成立，这些行只被读入 old[] 而不参与
# 比较，函数因此无输出——空旧内容视为任意新内容的字节前缀（与 record_prefix_ok 同口径）。
# 调用方按「无行级差异」处理：前缀门在调用前已由 record_prefix_ok 判定，空旧内容不会
# 走到本函数；部分暂存预检在暂存 blob 为空时无差异行可报，由调用方回退到「暂存行数+1」。
record_first_bad_line() {
  LC_ALL=C awk '
    NR == FNR { old[FNR] = $0; on = FNR; next }
    FNR <= on && $0 != old[FNR] { print FNR; found = 1; exit }
    END { if (!found && FNR < on) print FNR + 1 }
  ' "$1" "$2"
}

# ---- 记录层写锁原语（票 294：独立为同目录 record-lock.sh；本件只转发）----
# shellcheck disable=SC1090,SC1091  # 锁原语模块路径由调用方脚本目录推导（动态源）
. "$_ch_self_dir/record-lock.sh"

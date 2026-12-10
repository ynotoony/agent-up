#!/bin/sh
# Input: <NN> <command>（next/start/contract/record/verify-dispatch/verify-full/repair 与 legacy 三命令）及参数；repo-root 缺省按落位推导。
# Output: 每子命令只做一步、副作用前写 intent（可恢复重跑收敛）；无法判定返回 decision-required；verify-full 全量运行并落检验记录。
# Pos: 主 agent 唯一编排入口（可恢复协调器）——只组合 contract-build/worktree-add/ticket-ops 原子层，状态写入唯一经 ticket-ops；next 在 review_pass 打印收尾四步（只打印不执行）。

set -eu
set -f

_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 动态同目录加载
  # shellcheck disable=SC1091  # 共享库由运行时同目录定位，单文件分析无法跟随动态路径
  . "$_helper_script"
else
  printf 'ticket-run: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

# 记录写入 module：票本体与索引路径经其路径表解析，checkpoint.commit 字段级
# 改写经 record_set_json（同一把记录层写锁＋唯一 JSON 引擎序列化）；缺失即 fail-closed。
load_module "$(dirname "$0")/record-store.sh" '记录写入 module 缺失'

NL='
'
TAB=$(printf '\t')

set_next() {
  # 全局簇唯一的赋值点：$1=步骤 $2=原因
  NEXT_STEP=$1
  NEXT_REASON=$2
}

usage() {
  cat <<'USAGE'
用法: sh ticket-run.sh <NN> <command> [args] [repo-root]
      sh ticket-run.sh <NN> implementation|review|commit [repo-root]   （legacy 三阶段）
参数:
  NN           票号段（^[0-9]{2,}$），定位 facts/requirements/tickets/<NN>-<slug>.json
  repo-root    主仓库根目录；缺省按脚本落位推导
命令（可恢复协调器；每命令只做一步，失败后重跑同一命令收敛）:
  next [--clear-intent]       只读推导下一步，打印「ticket-run: 下一步: <token>」与原因；
                              无副作用、零写入；decision-required 时 exit 1，与「有下一步」
                              的 exit 0 可凭退出码区分。token ∈ open|start|
                              contract implementation|contract review|commit|record|done|
                              decision-required。review_pass 且站就位时另打印收尾四步
                              （落收据／全量检验／合并／翻转确认的命令与真实路径，
                              只打印不执行）。planned 计划态（票 328）不进前沿：next
                              给 decision-required 并指路 authorize。恢复提示先核该命令的
                              索引前置（start 只接受 ready|in_progress；planned 卡须先
                              authorize），前置不满足即 decision-required 并
                              打印登记清除路径。--clear-intent 仅清除已判不可收敛的残留：
                              先打印将被删除的原内容再删日志；残留仍可收敛时拒绝清除并
                              exit 1，指名须重跑的子命令（只删该日志，不碰状态载体）。
  start [--parallel-ok]       生成并打印备料单（票面 scope＋直接依赖＋验证测试与夹具，
                              推导唯一实现＝worktree-add.sh --print-manifest）→ 建站
                              （worktree-add --manifest 两参接口，站内文件集＝备料单，
                              建站即双向对账）→ 领取（ticket-ops take）。
                              站已在位且分支为 ticket/<id> 时跳过建站；索引已 in_progress
                              时经 ticket-ops 幂等重放补齐 README/账本/投影。前置状态
                              ready|in_progress：planned 计划态（票 328）不领取、直接
                              decision-required 并指路 ticket-ops authorize。
                              串行开工闸（票 295）：索引中其他票 status=in_progress 且其站
                              目录在位时拒绝并指名在途票（零写入）——默认一次只开一张票；
                              --parallel-ok 显式豁免并打印「并行豁免」记账行。
                              站基线收敛：站分支为 main 祖先且差异仅 facts/ 记录面时自动
                              merge --ff-only 至 main 并打印「站基线快进至 main」；差异含
                              产品文件即 decision-required（不自动改写产品历史）。
                              输出站路径、票状态与下一步。
  contract <stage>            渲染 stage 合同（implementation|review），stdout 恰两行：
                                ticket-run: 站路径: <绝对 worktree 路径>
                                ticket-run: 合同文件: <绝对合同文件路径>
                              合同文件留 ${TMPDIR}；要求站已存在。
  add-file <path>             补料：把仓库根相对 <path> 补入本站备料单并记账（追加
                              info/material-manifest 一行＋intent 记 add-file done 行），
                              受 Git 跟踪的漏料同时加稀疏放行并物化；重复补料幂等。
                              <path> 是目录时按 HEAD 跟踪面递归展开为逐件文件行（清单不
                              写目录字面量；intent 记 add-file dir-expand 行与件数）。
                              站内无备料单（存量站）即拒——补料通道只对新口径建站生效，
                              禁止手工拖文件。
  impact [repo-root]         派发前影响扫描（只读零写入）：取票面 boundaries.must_change
                              与 boundaries.may_change 逐路径委派同目录 impact-scan.sh，
                              输出受影响套件、登记文档与既有夹具；映射未命中写「未识别」，
                              存在未识别路径即 exit 1，透传扫描件退出码。
  record <receipt-file> [--replace-authorized <授权依据>] [repo-root]
                              收据按 receipt.schema.json 字段合同校验后落位到站内证据路径
                              （review→facts/requirements/tickets/<id>.review-evidence.json；
                              其余→facts/requirements/runs/<id>.<kind>.receipt.json）。
                              同内容重跑收敛；不同内容无授权即返回 decision-required 零改写。
                              带 --replace-authorized 则走重审替换通路：新收据 round 须大于
                              被替换收据（无 round 按 1 起算），通过即就地覆盖并把旧收据留档
                              目标同目录 rounds/ 子目录 <basename>.r<N>.json。授权依据含
                              引号、反斜杠、制表符或换行即拒（exit 2）。参数位置自由，
                              repo-root 至多一个。
  verify-dispatch <stage> [合同文件]
                              重渲染票面 dispatch.<stage> 并与合同文件逐字比对；无合同文件
                              时只核键集恰等与自校验。拒绝：缺阶段对象/缺键/空白值、
                              合同文件缺失、合同漂移。
  verify-full [--keep] [repo-root]
                              检验台（票 350）：在票站内运行，把站工作树（HEAD＋未提交
                              改动）做成快照并 clone 出完整副本，副本内经
                              rules/implementation/scripts/check-batch.sh --group verify-full
                              一次跑完（规则表该组＝runner＋check-package 两条命令）；记录绑树指纹落
                              <git-common-dir>/ticket-run/<NN>.verify-full.json，日志落
                              .../ticket-run/logs/<NN>-<UTC>.log。成功删副本（--keep 保留），
                              失败保留副本与日志并 exit 1；零跳过才算 passed。同一棵树只保留
                              一份 passing 记录（记录内 passing_runs／failed_runs 以树指纹为
                              键累加；失败重跑不计入通过次数，重复通过打印可辨认诊断）。
                              站内无 .git 可解析或分支非 ticket/<NN>-* → exit 2，不写记录。
  repair [repo-root]          安全、幂等、追加式纠偏，四类动作：
                              1) 补建缺失站（worktree-add，分支 ticket/<id>；站已有效即跳过）；
                              2) 重建派生投影（progress-current.md 漂移时由 generate-progress
                                 再生；--check 一致即零写入）；
                              3) 检测 main 直提（main 上未经票分支的产品提交）并打印
                                 cherry-pick 迁移建议——拒绝执行 rebase/amend/force-push
                                 或任何历史改写；
                              4) 缺 Review 只给 pending-review 或 decision-required，
                                 绝不生成审查结论、绝不自动改成已审查。
                              只写站与派生投影；索引/README/账本/票本体零改写。
                              结果 token：converged|repaired|pending-review（exit 0）、
                              decision-required（exit 1）。
  implementation|review       legacy 语义：渲染合同；implementation 缺站时自动建站（两行输出）。
                              可选 --worker <inline|process>：process 时把该阶段交给
                              同目录 worker-run.sh 在独立进程执行，stdout 只留一行 run
                              record 路径；[--max-rounds <N>] [--token-budget <N>]
                              [--headless <auto|required|off>] 原样透传。缺省 inline，两行
                              输出与既有调用形态不变。commit 不接受 --worker process（收口
                              归协调器）。
  commit                      legacy 语义不变：Review 结论位＋check-gates 后产品/记录两段提交
                              （记录提交经同目录 record-commit.sh 统一入口创建，票 288）。
                              FILE_WHITELIST 允许 HEAD 跟踪的删除件（工作树已删＝产品提交
                              收编删除）；未跟踪的缺失路径仍按「白名单文件不存在」拒。
退出码: 0 完成（next＝有下一步；repair＝converged/repaired/pending-review）；
        1 fail-closed（含 next 与 repair 的 decision-required、合同/Review/门禁/收据未过）；
        2 用法或环境错误（参数、仓库根、原子层缺失）。
        逐子命令退出码表见同目录 README.md。
-h / --help  打印本用法
USAGE
}

# ---- 参数解析（子命令与 legacy 三阶段共用 <NN> 首参）----

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac
[ $# -ge 2 ] || { usage >&2; exit 2; }
nn=$1
cmd=$2
shift 2
stage=''
receipt_file=''
contract_arg=''
repo_root=''
clear_intent=0
parallel_ok=0
add_path=''
keep_copy=0
station_path=''
vf_repo_explicit=0
worker_mode='inline'
worker_max_rounds=''
worker_token_budget=''
worker_headless=''
case $cmd in
  next)
    while [ $# -gt 0 ]; do
      case $1 in
        --clear-intent) clear_intent=1 ;;
        *)
          [ -z "$repo_root" ] || { usage >&2; die2 'next 至多接受一个 [repo-root]'; }
          repo_root=$1
          ;;
      esac
      shift
    done
    ;;
  start)
    # 串行开工闸的显式豁免开关（--parallel-ok）；位置自由，repo-root 至多一个。
    parallel_ok=0
    while [ $# -gt 0 ]; do
      case $1 in
        --parallel-ok) parallel_ok=1 ;;
        *)
          [ -z "$repo_root" ] || { usage >&2; die2 "${cmd} 至多接受 [repo-root]"; }
          repo_root=$1
          ;;
      esac
      shift
    done
    ;;
  contract)
    [ $# -ge 1 ] && [ $# -le 2 ] || { usage >&2; die2 'contract 需要 <implementation|review> [repo-root]'; }
    stage=$1
    shift
    repo_root=${1:-}
    case $stage in
      implementation|review) ;;
      *) die2 "contract 的 stage 须为 implementation|review: ${stage}" ;;
    esac
    ;;
  record)
    # 重审替换通路：--replace-authorized 位置自由，repo-root 仍至多一个。
    replace_authorized=''
    replace_given=0
    while [ $# -gt 0 ]; do
      case $1 in
        --replace-authorized)
          [ $# -ge 2 ] || { usage >&2; die2 'record 的 --replace-authorized 需要 <授权依据>'; }
          [ "$replace_given" -eq 0 ] || { usage >&2; die2 'record 的 --replace-authorized 至多给一次'; }
          replace_given=1
          replace_authorized=$2
          shift
          ;;
        *)
          if [ -z "$receipt_file" ]; then
            receipt_file=$1
          elif [ -z "$repo_root" ]; then
            repo_root=$1
          else
            usage >&2
            die2 'record 需要 <receipt-file> [--replace-authorized <授权依据>] [repo-root]'
          fi
          ;;
      esac
      shift
    done
    [ -n "$receipt_file" ] || { usage >&2; die2 'record 需要 <receipt-file> [--replace-authorized <授权依据>] [repo-root]'; }
    if [ "$replace_given" -eq 1 ]; then
      # 授权依据是给人看的单行说明（引用进 replace 诊断行）；引号/反斜杠/制表符/换行
      # 会在拼接与回显处漂移，故按口径直接拒收，不尝试转义。
      case $replace_authorized in
        *\"*|*\'*|*\\*|*"$TAB"*|*"$NL"*)
          die2 'record 的 --replace-authorized 授权依据不得含引号、反斜杠、制表符或换行'
          ;;
      esac
      # 空白授权依据不在此拒绝：与「未给授权」同义，落到 conveyor_record 的
      # decision-required 分支（exit 1 零改写），不是用法错误。
    fi
    ;;
  verify-dispatch)
    [ $# -ge 1 ] && [ $# -le 3 ] || { usage >&2; die2 'verify-dispatch 需要 <stage> [合同文件] [repo-root]'; }
    stage=$1
    shift
    case $stage in
      implementation|review) ;;
      *) die2 "verify-dispatch 的 stage 须为 implementation|review: ${stage}" ;;
    esac
    if [ $# -ge 2 ]; then
      contract_arg=$1
      repo_root=$2
    elif [ $# -eq 1 ]; then
      if [ -d "$1" ]; then repo_root=$1; else contract_arg=$1; fi
    fi
    ;;
  repair)
    [ $# -le 1 ] || { usage >&2; die2 "${cmd} 至多接受 [repo-root]"; }
    repo_root=${1:-}
    ;;
  verify-full)
    # 检验台入口——在站内跑。--keep 成功也保留完整副本；repo-root 至多一个
    # （显式给＝主仓根或站；缺省只按 cwd 所在 worktree 推导，不借脚本落位猜仓库）。
    keep_copy=0
    vf_repo_explicit=0
    while [ $# -gt 0 ]; do
      case $1 in
        --keep) keep_copy=1 ;;
        *)
          [ -z "$repo_root" ] || { usage >&2; die2 "${cmd} 至多接受 [repo-root]"; }
          repo_root=$1
          vf_repo_explicit=1
          ;;
      esac
      shift
    done
    ;;
  add-file)
    [ $# -ge 1 ] && [ $# -le 2 ] || { usage >&2; die2 'add-file 需要 <path> [repo-root]'; }
    add_path=$1
    shift
    repo_root=${1:-}
    ;;
  impact)
    [ $# -le 1 ] || { usage >&2; die2 'impact 至多接受 [repo-root]'; }
    repo_root=${1:-}
    ;;
  implementation|review|commit)
    # --worker process 把阶段执行交给 worker-run（独立进程）；缺省 inline 保持两行输出。
    while [ $# -gt 0 ]; do
      case $1 in
        --worker)
          [ $# -ge 2 ] || { usage >&2; die2 '--worker 缺值（inline|process）'; }
          worker_mode=$2
          shift 2
          ;;
        --max-rounds)
          [ $# -ge 2 ] || { usage >&2; die2 '--max-rounds 缺值'; }
          worker_max_rounds=$2
          shift 2
          ;;
        --token-budget)
          [ $# -ge 2 ] || { usage >&2; die2 '--token-budget 缺值'; }
          worker_token_budget=$2
          shift 2
          ;;
        --headless)
          [ $# -ge 2 ] || { usage >&2; die2 '--headless 缺值（auto|required|off）'; }
          worker_headless=$2
          shift 2
          ;;
        *)
          [ -z "$repo_root" ] || { usage >&2; die2 'legacy 三阶段至多接受一个 [repo-root]'; }
          repo_root=$1
          shift
          ;;
      esac
    done
    case $worker_mode in
      inline|process) ;;
      *) die2 "--worker 须为 inline|process: ${worker_mode}" ;;
    esac
    if [ "$cmd" = 'commit' ] && \
      { [ "$worker_mode" = 'process' ] || [ -n "$worker_max_rounds" ] || \
        [ -n "$worker_token_budget" ] || [ -n "$worker_headless" ]; }; then
      die2 'commit 由协调器收口，不接受 --worker／预算参数（阶段 process 仅 implementation|review）'
    fi
    stage=$cmd
    ;;
  *)
    die2 "命令须为 next|start|contract|record|add-file|impact|verify-dispatch|verify-full|repair 或 legacy implementation|review|commit: ${cmd}"
    ;;
esac
printf '%s' "$nn" | LC_ALL=C grep -Eq '^[0-9]{2,}$' || die2 "NN 不合口径: ${nn}"

if [ -n "$repo_root" ]; then
  _rr=$(resolve_repo_root "$repo_root") || _rr=''
else
  _rr=$(resolve_repo_root) || _rr=''
fi
if [ "$cmd" = 'verify-full' ] && [ "$vf_repo_explicit" = 0 ]; then
  # 检验台缺省语境：主仓根只由 cwd 所在 worktree 的 git-common-dir 推导（下方定位块），
  # 不采信 resolve_repo_root 的脚本落位启发——否则在非站目录执行会「猜中」主仓而误跑全量。
  repo_root=''
else
  [ -n "$_rr" ] || die2 '仓库根不可用，请显式传 repo-root'
  repo_root=$_rr
  [ -d "$repo_root" ] || die2 "仓库根不存在: ${repo_root}"
  repo_root=$(require_repo_root "$repo_root") || die2 '仓库根物理路径不可解析'
fi
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P) || die2 '脚本目录不可解析'

# 检验台在站内跑：站＝cwd 所属 worktree（缺省），须有 .git 可解析且分支为 ticket/<NN>-*；
if [ "$cmd" = 'verify-full' ]; then
  if [ "$vf_repo_explicit" = 1 ]; then
    _vf_common_rel=$(git -C "$repo_root" rev-parse --git-common-dir 2>/dev/null) || \
      die2 "verify-full 显式 repo-root 不是 Git 工作区: ${repo_root}"
  else
    station_path=$(git rev-parse --show-toplevel 2>/dev/null) || \
      die2 'verify-full 须在票站内运行：当前目录不在 Git worktree（无 .git 可解析）'
    station_path=$(require_repo_root "$station_path") || die2 '站点物理路径不可解析'
    [ -e "${station_path}/.git" ] || die2 "verify-full 须在票站内运行：${station_path} 无 .git（主检出不是检验台）"
    _vf_common_rel=$(git -C "$station_path" rev-parse --git-common-dir 2>/dev/null) || \
      die2 "verify-full 无法解析站的 git-common-dir: ${station_path}"
  fi
  case $_vf_common_rel in
    /*) _vf_common_abs=$_vf_common_rel ;;
    *) _vf_common_abs=$(CDPATH='' cd -- "$repo_root/$_vf_common_rel" && pwd -P) || die2 "verify-full 无法归一 git-common-dir: ${_vf_common_rel}" ;;
  esac
  repo_root=$(require_repo_root "$(dirname -- "$_vf_common_abs")") || die2 '主仓根物理路径不可解析'
  station_path="${repo_root}/.worktrees/wt${nn}"
  if [ ! -d "$station_path" ] && [ -d "${repo_root%/*}/$(basename -- "$repo_root")-wt/wt${nn}" ]; then
    station_path="${repo_root%/*}/$(basename -- "$repo_root")-wt/wt${nn}"
  fi
  [ -d "$station_path" ] || die2 "verify-full 站不存在: ${station_path}（先 ticket-run start 建站）"
  _vf_cur_branch=$(git -C "$station_path" symbolic-ref --quiet --short HEAD 2>/dev/null) || \
    die2 "verify-full 站不在票分支（detached 或非 Git worktree）: ${station_path}"
  case $_vf_cur_branch in
    ticket/"${nn}"-*) ;;
    *) die2 "verify-full 站分支不是 ticket/${nn}-<slug>: ${_vf_cur_branch}" ;;
  esac
fi

# 唯一 JSON 引擎只认安装闭包同目录，不读包工作树副本；缺失 fail-closed
_engine="${script_dir}/json-validator.py"
[ -f "$_engine" ] || die2 "唯一 JSON 引擎缺失（安装闭包缺失）: ${_engine}——运行时依赖只认安装闭包（脚本同目录与 ../references/），不回退包工作树副本；缺失即安装不到位——请按 Agent Up 包 references/upgrade.md 升级或运行 scripts/install.sh 修补安装后重跑"
contract_build="${script_dir}/contract-build.sh"
[ -r "$contract_build" ] || die2 "原子层缺失: ${contract_build}"

issues_dir="${repo_root}/$(dirname -- "$(record_path index)")"
[ -d "$issues_dir" ] || die1 "票目录不存在: ${issues_dir}"
# 票本体口径：<NN>-<slug>.json，slug 仅 [a-z0-9-]（与 ticket-record.schema.json 的 id
# 口径同源），故票本体文件名不含点号；派生件（独立审查收据 <id>.review-evidence.json、
set +f
hit_count=0
hit_list=''
ticket_file=''
for _cand in "${issues_dir}/${nn}"-*.json; do
  [ -f "$_cand" ] || continue
  _cand_id=$(basename "$_cand" .json)
  printf '%s' "$_cand_id" | LC_ALL=C grep -Eq '^[0-9]{2,}-[a-z0-9-]+$' || continue
  hit_count=$((hit_count + 1))
  [ -n "$ticket_file" ] || ticket_file=$_cand
  hit_list="${hit_list}${NL}  ${_cand}"
done
set -f
if [ "$hit_count" -eq 0 ]; then
  die1 "票号段 ${nn} 无命中（<NN>-<slug>.json 零匹配，派生件不计票本体）: ${issues_dir}/${nn}-*.json"
elif [ "$hit_count" -gt 1 ]; then
  die1 "票号段 ${nn} 定位命中 ${hit_count} 件票本体，须恰一命中（同 NN 异 slug 撞号，不猜测渲染对象）:${hit_list}"
fi
ticket_id=$(basename "$ticket_file" .json)

repo_parent=$(CDPATH='' cd -- "$repo_root/.." && pwd -P) || die2 '仓库根父目录不可解析'
repo_name=$(basename "$repo_root")
worktree="${repo_root}/.worktrees/wt${nn}"
if [ ! -e "$worktree" ] && [ -d "${repo_parent}/${repo_name}-wt/wt${nn}" ]; then
  worktree="${repo_parent}/${repo_name}-wt/wt${nn}"
fi

# ---- 协调器共享辅助（只读状态推导＋intent 操作记录）----

index_file="${repo_root}/$(record_path index)"

index_status() {
  # 打印索引中该票的 status；索引缺失或该票无条目返回非 0（调用方按空串处理）
  [ -f "$index_file" ] || return 3
  python3 "$_engine" json pick "$index_file" issues id "$ticket_id" status 2>/dev/null
}

index_updated_at() {
  [ -f "$index_file" ] || return 3
  python3 "$_engine" json pick "$index_file" issues id "$ticket_id" updated_at 2>/dev/null
}

worktree_path_valid() {
  [ -d "$worktree" ] && [ ! -L "$worktree" ] && \
    git -C "$worktree" rev-parse --git-dir >/dev/null 2>&1
}

worktree_branch() {
  git -C "$worktree" rev-parse --abbrev-ref HEAD 2>/dev/null
}


station_path_for() {
  # $1=票 id（<NN>-<slug>）：打印该票站目录路径（与 worktree 同源派生，不建目录）
  _sp_id=$1
  _sp_nn=${_sp_id%%-*}
  if [ -d "$repo_root/.worktrees/wt${_sp_nn}" ] || [ ! -d "$repo_parent/$repo_name-wt/wt${_sp_nn}" ]; then
    printf '%s/.worktrees/wt%s' "$repo_root" "$_sp_nn"
  else
    printf '%s/%s-wt/wt%s' "$repo_parent" "$repo_name" "$_sp_nn"
  fi
}

station_is_valid() {
  # $1=站路径：目录存在、非符号链接且可被 Git 识别为 worktree 即视为在位
  [ -d "$1" ] && [ ! -L "$1" ] && git -C "$1" rev-parse --git-dir >/dev/null 2>&1
}

serial_start_gate() {
  # 串行开工闸：索引中除本票外存在 status=in_progress 且站目录在位的票即拒绝，
  # 指名在途票与站路径；--parallel-ok 显式豁免并在 stdout 打印「并行豁免」记账行。
  _ss_rows=$(python3 "$_engine" json rows "$index_file" issues id status 2>/dev/null) || _ss_rows=''
  _ss_busy=''
  _ss_busy_n=0
  if [ -n "$_ss_rows" ]; then
    while IFS="$TAB" read -r _ss_id _ss_status; do
      [ -n "$_ss_id" ] || continue
      [ "$_ss_status" = 'in_progress' ] || continue
      [ "$_ss_id" = "$ticket_id" ] && continue
      _ss_wt=$(station_path_for "$_ss_id")
      station_is_valid "$_ss_wt" || continue
      _ss_busy="${_ss_busy}${_ss_busy:+, }${_ss_id}（站 ${_ss_wt}）"
      _ss_busy_n=$((_ss_busy_n + 1))
    done <<EOF
$_ss_rows
EOF
  fi
  if [ "$_ss_busy_n" -eq 0 ]; then
    return 0
  fi
  if [ "$parallel_ok" -eq 1 ]; then
    printf 'ticket-run: 并行豁免: --parallel-ok 显式放行（在途票站: %s）——本次为显式并行开工，记入输出；未传该开关时默认串行\n' "$_ss_busy"
    return 0
  fi
  die1 "串行开工闸: 检测到其他在途票站: ${_ss_busy}——默认一次只开一张票（一票一会话，避免并行旧基线开工与 rebase 返工）；确需并行请显式传 --parallel-ok（将打印「并行豁免」记账行后放行）"
}

station_baseline_converge() {
  # 站基线收敛：站分支是 main 祖先且差异仅限 facts/ 记录面（无产品文件）时，
  # 自动 git -C <station> merge --ff-only <main-tip> 并打印一行记账；差异含产品文件则
  station_is_valid "$worktree" || return 0
  _bc_main=$(repair_main_ref 2>/dev/null) || return 0
  _bc_head=$(git -C "$worktree" rev-parse HEAD 2>/dev/null) || return 0
  [ "$_bc_head" != "$_bc_main" ] || return 0
  git -C "$repo_root" merge-base --is-ancestor "$_bc_head" "$_bc_main" 2>/dev/null || return 0
  _bc_diff=$(git -C "$repo_root" diff --name-only "${_bc_head}..${_bc_main}" 2>/dev/null) || return 0
  [ -n "$_bc_diff" ] || return 0
  _bc_bad=$(printf '%s\n' "$_bc_diff" | LC_ALL=C grep -v '^facts/' | sed -n '1p')
  if [ -n "$_bc_bad" ]; then
    die1 "decision-required: 站基线落后 main 且差异含产品文件（${_bc_bad}）——不自动快进（不改写产品历史），须人工 rebase 后重跑: ${worktree}"
  fi
  _bc_main_short=$(printf '%s' "$_bc_main" | cut -c1-12)
  _bc_head_short=$(printf '%s' "$_bc_head" | cut -c1-12)
  git -C "$worktree" merge --ff-only "$_bc_main" >/dev/null 2>&1 || \
    die1 "站基线自动快进失败（差异仅记录面但 ff 未成功）——须人工核对后重跑: ${worktree}（${_bc_head_short} → ${_bc_main_short}）"
  printf 'ticket-run: 站基线快进至 main（%s → %s，仅记录面 %s 件）\n' \
    "$_bc_head_short" "$_bc_main_short" "$(printf '%s\n' "$_bc_diff" | grep -c .)"
}

# intent 操作记录：有副作用动作前先落一行 started，完成后落 done；重跑据此报告未完成
# 步骤（恢复依据）。文件在 Git 公共目录，主检与全部 worktree 共享且不进版本控制面。
intent_file=''
intent_path() {
  _common=$(cd "$repo_root" && git rev-parse --git-common-dir 2>/dev/null) || return 1
  case $_common in
    /*) ;;
    *) _common="${repo_root}/${_common}" ;;
  esac
  _common=$(CDPATH='' cd -- "$_common" && pwd -P) || return 1
  printf '%s/ticket-run/%s.intent' "$_common" "$nn"
}

intent_ensure() {
  [ -n "$intent_file" ] || intent_file=$(intent_path) || \
    die2 "intent 操作记录路径不可解析（仓库不是 Git 工作区）: ${repo_root}"
}

intent_record() {
  # $1=步骤 $2=started|done $3=可选载荷（record 记收据绝对路径，供恢复判定核对真实状态）
  # $4=可选附带载荷（record 记 receipt_kind；源收据被清理时供实态判定）
  intent_ensure
  _idir=$(dirname "$intent_file")
  [ -d "$_idir" ] || mkdir -p "$_idir" || die2 "intent 目录创建失败: ${_idir}"
  _iline="${1}${TAB}${2}${TAB}$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  if [ $# -ge 3 ] && [ -n "${3:-}" ]; then _iline="${_iline}${TAB}${3}"; fi
  if [ $# -ge 4 ] && [ -n "${4:-}" ]; then _iline="${_iline}${TAB}${4}"; fi
  printf '%s\n' "$_iline" >> "$intent_file" || die2 "intent 写入失败: ${intent_file}"
}

intent_last_field() {
  # $1=步骤 $2=列号（2=状态，4/5=载荷）$3=可选行状态过滤（如 started；缺省不过滤）
  # 打印最后一条匹配行的该列，无匹配或列值为空返回非 0。：三个 intent_last_* 收敛至此。
  intent_ensure
  [ -f "$intent_file" ] || return 1
  awk -F "$TAB" -v step="$1" -v col="$2" -v want="${3:-}" \
    '$1 == step && (want == "" || $2 == want) { v = $col } END { if (v == "") exit 1; print v }' "$intent_file"
}

record_effect_applied() {
  # 幂等实态判定：目标证据已在场，且源收据仍在场时内容逐字相同＝该步效果已落地。
  # 源收据被清理时退化为「intent 记的 kind 对应目标证据存在」——落位即效果成立；
  _rf=$(intent_last_field record 4 started 2>/dev/null) || _rf=''
  _rk=$(intent_last_field record 5 started 2>/dev/null) || _rk=''
  worktree_path_valid || return 1
  if [ -n "$_rf" ] && [ -f "$_rf" ]; then
    _rk=$(receipt_get "$_rf" receipt_kind 2>/dev/null) || return 1
  fi
  case $_rk in
    review) _rel="facts/requirements/tickets/${ticket_id}.review-evidence.json" ;;
    dispatch|implementation|commit) _rel="facts/requirements/runs/${ticket_id}.${_rk}.receipt.json" ;;
    *) return 1 ;;
  esac
  _rt="${worktree}/${_rel}"
  [ -f "$_rt" ] || return 1
  if [ -n "$_rf" ] && [ -f "$_rf" ]; then
    cmp -s "$_rf" "$_rt" || return 1
  fi
  return 0
}

pending_intent_step() {
  # 打印最后一个「已开始未完成」的步骤；无则非 0。record 步另核真实状态：
  # 目标证据已在场（源收据在场时另比内容）即视为已完成，不因日志末态误报。
  _pending=''
  for _step in worktree take record; do
    if [ "$(intent_last_field "$_step" 2 2>/dev/null)" = 'started' ]; then
      if [ "$_step" = 'record' ] && record_effect_applied; then
        continue
      fi
      _pending=$_step
    fi
  done
  [ -n "$_pending" ] || return 1
  printf '%s' "$_pending"
}

set_next '' ''
compute_next() {
  _status=$(index_status) || _status=''
  if [ -z "$_status" ]; then
    if [ -e "$worktree" ]; then
      set_next 'decision-required' "索引无该票条目但站路径已存在（状态不一致，须人工裁决）: ${worktree}"
    else
      set_next 'open' '索引无该票条目：先经 ticket-ops open 开票'
    fi
    return 0
  fi
  if [ -e "$worktree" ] && ! worktree_path_valid; then
    set_next 'decision-required' "站路径存在但不是有效 Git worktree（须人工裁决）: ${worktree}"
    return 0
  fi
  if worktree_path_valid && [ "$(worktree_branch)" != "ticket/${ticket_id}" ]; then
    set_next 'decision-required' "站分支不是 ticket/${ticket_id}（实际 $(worktree_branch)），须人工裁决"
    return 0
  fi
  case $_status in
    planned)
      # 计划态不进待办前沿——不推导 start（不建站、不领取），指路 authorize 升格
      set_next 'decision-required' '票处于 planned 计划态（先排后做、不计入待办前沿、不可被 start 领取）：须先经 ticket-ops authorize 升为 ready 才授权开工——计划卡只作文件记忆，不是开工授权'
      ;;
    ready)
      set_next 'start' '票已就绪：建站并领取（start 幂等，重跑收敛）'
      ;;
    in_progress)
      if worktree_path_valid; then
        set_next 'contract implementation' '票已领取且站就绪：渲染实现阶段合同'
      else
        set_next 'start' '票已领取但站缺失：重跑 start 补建站（幂等）'
      fi
      ;;
    review_ready)
      if worktree_path_valid; then
        set_next 'contract review' '票待审查：渲染审查阶段合同'
      else
        set_next 'decision-required' '票待审查但站缺失（审查须在站内进行），须人工裁决'
      fi
      ;;
    review_pass)
      if worktree_path_valid; then
        set_next 'commit' 'Review 结论已 pass：进入 commit 门禁（收尾四步如下，只打印不执行）'
      else
        set_next 'decision-required' '票 review_pass 但站缺失，须人工裁决'
      fi
      ;;
    review_fail)
      if worktree_path_valid; then
        set_next 'contract implementation' '审查未过：返工实现'
      else
        set_next 'decision-required' '票 review_fail 但站缺失，须人工裁决'
      fi
      ;;
    blocked)
      set_next 'decision-required' '票处于 blocked：须人工裁决解阻'
      ;;
    done|superseded)
      set_next 'done' "票处于终态 ${_status}：无下一步"
      ;;
    *)
      set_next 'decision-required' "索引状态不在状态机取值内: ${_status}"
      ;;
  esac
}


closure_next_steps() {
  # review_pass 收尾四步：只打印命令与真实路径，不执行（落收据→全量检验→合并→翻转确认）
  _cn_ev="${worktree}/facts/requirements/tickets/${ticket_id}.review-evidence.json"
  _cn_branch="ticket/${ticket_id}"
  _cn_index="${repo_root}/facts/requirements/tickets/index.json"
  if [ -f "$_cn_ev" ]; then
    printf 'ticket-run: 收尾: 1/4 落收据: 站内已在位 %s（跳过 record）\n' "$_cn_ev"
  else
    printf 'ticket-run: 收尾: 1/4 落收据: sh %s/ticket-run.sh %s record <收据文件> %s（目标 %s；收据须以审查者身份提交）\n' \
      "$script_dir" "$nn" "$repo_root" "$_cn_ev"
  fi
  printf 'ticket-run: 收尾: 2/4 全量检验: cd %s && sh %s/ticket-run.sh %s verify-full\n' \
    "$worktree" "$script_dir" "$nn"
  _cn_flip=''
  [ "${_status:-}" = 'done' ] || _cn_flip=' --flip'
  _cn_main=$(repair_main_ref 2>/dev/null) || _cn_main=''
  _cn_tip=$(git -C "$repo_root" rev-parse -q --verify "refs/heads/${_cn_branch}" 2>/dev/null) || _cn_tip=''
  if [ -n "$_cn_main" ] && [ -n "$_cn_tip" ] && \
    git -C "$repo_root" merge-base --is-ancestor "$_cn_main" "$_cn_tip" 2>/dev/null; then
    printf 'ticket-run: 收尾: 3/4 合并: sh %s/merge-ticket.sh%s %s %s %s（main 已是票分支祖先，无需 --authorize-rebind）\n' \
      "$script_dir" "$_cn_flip" "$repo_root" "$_cn_branch" "$ticket_id"
  else
    printf 'ticket-run: 收尾: 3/4 合并: sh %s/merge-ticket.sh%s --authorize-rebind <授权依据> %s %s %s（main 已前进：须显式授权 rebase 并重绑审查证据，树变后重跑 2/4）\n' \
      "$script_dir" "$_cn_flip" "$repo_root" "$_cn_branch" "$ticket_id"
  fi
  printf 'ticket-run: 收尾: 4/4 翻转确认: sh %s/ticket-run.sh %s next %s（期望「下一步: done」；索引 %s）\n' \
    "$script_dir" "$nn" "$repo_root" "$_cn_index"
}

conveyor_next() {
  compute_next
  _pending=$(pending_intent_step 2>/dev/null) || _pending=''
  _pending_nonconvergent=0
  if [ -n "$_pending" ]; then
    # 恢复提示须先对照该命令的状态前置：start 只接受 ready|in_progress。前置不满足时
    # 提示重跑会立刻被拒且 intent 永不清除（永不收敛），故归 decision-required 并给
    case $_pending in
      worktree|take)
        case ${_status:-} in
          ready|in_progress)
            if [ "$NEXT_STEP" != 'decision-required' ]; then
              set_next 'start' "上次 ${_pending} 步骤未完成：先重跑 start 收敛（幂等补齐）"
            fi
            ;;
          *)
            set_next 'decision-required' "上次 ${_pending} 步骤未完成，但索引状态 ${_status:-未知} 不满足 start 前置（只接受 ready|in_progress）——须人工裁决，清除路径见下行"
            _pending_nonconvergent=1
            ;;
        esac
        ;;
      record)
        if worktree_path_valid; then
          if [ "$NEXT_STEP" != 'decision-required' ]; then
            set_next 'record' '上次 record 步骤未完成：重跑 record 收敛（同内容不重写）'
          fi
        else
          set_next 'decision-required' "上次 record 步骤未完成但站缺失（record 要求站已存在）——须人工裁决，清除路径见下行"
          _pending_nonconvergent=1
        fi
        ;;
    esac
  fi

  if [ "$clear_intent" -eq 1 ]; then
    # 清除只对「已判不可收敛」的残留开放：仍可收敛的残留是唯一恢复信号，删掉会掩盖
    # start/record 本应做的幂等补齐（如索引已 in_progress 但账本缺 take 行）。
    intent_ensure
    if [ -z "$_pending" ]; then
      printf 'ticket-run: intent: 无残留操作记录（%s）\n' "$intent_file"
    elif [ "$_pending_nonconvergent" -eq 0 ]; then
      case $_pending in
        worktree|take) _retry='start' ;;
        record) _retry='record' ;;
        *) _retry=$_pending ;;
      esac
      die1 "残留 intent 仍可收敛，拒绝清除——请重跑 ${_retry}（intent 保留: ${intent_file}）"
    else
      printf 'ticket-run: intent: 将清除 %s，原内容：\n' "$intent_file"
      sed 's/^/ticket-run: intent:   /' "$intent_file"
      rm -f "$intent_file" || die1 "intent 清除失败: ${intent_file}"
      printf 'ticket-run: intent: 已清除残留操作记录\n'
      compute_next
      _pending=''
    fi
  fi

  printf 'ticket-run: 下一步: %s\n' "$NEXT_STEP"
  printf 'ticket-run: 原因: %s\n' "$NEXT_REASON"
  if [ "$NEXT_STEP" = 'commit' ] && [ "${_status:-}" = 'review_pass' ] && worktree_path_valid; then
    closure_next_steps
  fi
  if [ -n "$_pending" ]; then
    printf 'ticket-run: 恢复: 上次 %s 步骤未完成，重跑收敛\n' "$_pending"
    if [ "$NEXT_STEP" = 'decision-required' ]; then
      printf 'ticket-run: 清除: 核对索引后执行 sh ticket-run.sh %s next --clear-intent（登记于用法与同目录 README.md）\n' "$nn"
    fi
  fi
  if [ "$NEXT_STEP" = 'decision-required' ]; then
    exit 1
  fi
  exit 0
}


worktree_fence_intact() {
  # 站完整性核验（skip 与新建主路径共用）：两种口径按站内状态自动选取——
  # ① 有备料单：站内文件集须恰为清单——
  _fence_path=''
  _fence_gitdir=$(git -C "$worktree" rev-parse --absolute-git-dir 2>/dev/null) || return 2
  _fence_manifest="${_fence_gitdir}/info/material-manifest"
  [ "$(git -C "$worktree" config --get core.sparseCheckout 2>/dev/null)" = 'true' ] || return 4
  # 物化硬断言：--no-checkout 后 read-tree 前被杀会留下空索引（ls-files 为空），
  # 此时 sparse 配置可能看似完整，必须单独判「未物化」而不是「有删除」。
  _fence_files=$(git -C "$worktree" ls-files 2>/dev/null) || return 2
  _fence_status=$(git -C "$worktree" status --porcelain 2>/dev/null) || return 2
  # 空索引窗口（--no-checkout 后 read-tree 前被杀）单独判「未物化」；非新口径站再按
  # 删除记录判「工作树不完整」。新口径站（有备料单）的删除交由下方清单双向对账
  _fence_deleted=0
  if printf '%s\n' "$_fence_status" | grep -qE '^(D | D|DD)'; then
    [ -n "$_fence_files" ] || return 8
    _fence_deleted=1
  fi
  [ -n "$_fence_files" ] || return 8
  if [ -f "$_fence_manifest" ]; then
    while IFS= read -r _fence_path; do
      [ -n "$_fence_path" ] || continue
      git -C "$worktree" cat-file -e "HEAD:${_fence_path}" 2>/dev/null || continue
      [ -e "$worktree/$_fence_path" ] || return 5
    done < "$_fence_manifest"
    _fence_present=$(git -C "$worktree" ls-files -t 2>/dev/null \
      | LC_ALL=C awk '$1 != "S" { line = $0; sub(/^[^ ]+ /, "", line); print line }')
    while IFS= read -r _fence_path; do
      [ -n "$_fence_path" ] || continue
      if ! grep -qxF -- "$_fence_path" "$_fence_manifest"; then
        _fence_path_extra=$_fence_path
        return 9
      fi
    done <<FENCE_PRESENT
$_fence_present
FENCE_PRESENT
    return 0
  fi
  [ "$_fence_deleted" -eq 0 ] || return 6
  _parser="${script_dir}/dp-load-rules.sh"
  [ -r "$_parser" ] || return 2
  # shellcheck source=agent-up/scripts/dp-load-rules.sh  # 动态同目录加载
  # shellcheck disable=SC1091  # 共享解析器由运行时同目录定位，单文件分析无法跟随动态路径
  . "$_parser"
  [ "${DP_PARSER_VERSION:-0}" -ge 2 ] || return 2
  dp_load_rules "$repo_root" ticket-run || return 2
  [ "${DP_MAINONLY_DECLARED:-0}" -eq 1 ] || return 3
  _fence_sparse="${_fence_gitdir}/info/sparse-checkout"
  [ -r "$_fence_sparse" ] || return 7
  _fence_ifs=$IFS
  IFS=$NL
  for _fence_path in $DP_MAINONLY; do
    [ -n "$_fence_path" ] || continue
    if [ -e "$worktree/$_fence_path" ]; then
      IFS=$_fence_ifs
      return 5
    fi
    if ! grep -F -q -x -- "!${_fence_path}" "$_fence_sparse"; then
      IFS=$_fence_ifs
      return 7
    fi
  done
  IFS=$_fence_ifs
  return 0
}

worktree_fence_require() {
  # 核验并 fail-closed：任何不完整都 decision-required（die1 退出，调用方零后续写入）。
  _fence_rc=0
  worktree_fence_intact || _fence_rc=$?
  case $_fence_rc in
    0) ;;
    2) die1 "decision-required: 站无法核验 worktree 栅栏（dp-load-rules.sh 缺失/版本漂移/delivery.rules 解析破坏）——须人工裁决: ${worktree}" ;;
    3) die1 'decision-required: 存量站且 delivery.rules 未声明 main-only 节（栅栏未知，无法判定站完整性）——须人工裁决' ;;
    4) die1 "decision-required: 站栅栏未生效（core.sparseCheckout 未设）——须按 worktree-add.sh 重建站后重跑: ${worktree}" ;;
    5) die1 "decision-required: 站栅栏未生效（清单/排除路径仍在场或清单件不在场: ${_fence_path}）——须按 worktree-add.sh 重建站或经 ticket-run add-file 补料后重跑: ${worktree}" ;;
    6) die1 "decision-required: 站内工作树不完整（索引有条目但存在删除记录）——须先恢复站内文件或提交删除后重跑（勿直接重建站）: ${worktree}" ;;
    7) die1 "decision-required: 存量站 sparse 配置缺 main-only 排除规则（${_fence_path}）——须按 worktree-add.sh 重建站后重跑: ${worktree}" ;;
    8) die1 "decision-required: 站索引为空（--no-checkout 后 read-tree 未物化）——须按 worktree-add.sh 删除并重建站后重跑: ${worktree}" ;;
    9) die1 "decision-required: 站内有备料单外文件（多料: ${_fence_path_extra}）——票面 scope 外件请移出，确属漏登记则经 ticket-run add-file 补入后重跑: ${worktree}" ;;
    *) die1 "decision-required: 站栅栏核验失败（内部错误 ${_fence_rc}）——须人工裁决: ${worktree}" ;;
  esac
}

station_guard_existing() {
  # $1=场景注记（拼进 fail-closed 报文）；站已存在时的分支/形态守卫
  worktree_path_valid || \
    die1 "decision-required: 站路径存在但不是有效 Git worktree$1: ${worktree}"
  [ "$(worktree_branch)" = "ticket/${ticket_id}" ] || \
    die1 "decision-required: 站分支不是 ticket/${ticket_id}（实际 $(worktree_branch)）$1: ${worktree}"
  worktree=$(CDPATH='' cd -- "${worktree}" && pwd -P) || die2 'worktree 物理路径不可解析'
}

station_build() {
  # $1=intent 步骤名 $2=重跑子命令名（start／repair）；建站→物化→栅栏核验→intent done
  worktree_add="${script_dir}/worktree-add.sh"
  [ -r "${worktree_add}" ] || die2 "建站原子层缺失: ${worktree_add}"
  intent_record "$1" started
  mkdir -p "$(dirname "${worktree}")" || die1 "站容器目录创建失败: $(dirname "${worktree}")"
  # 备料单在场（票本体有 scope 数组）＝按清单建站并双向对账；无 scope 的存量票本体
  # （旧夹具/轻票）走整仓口径，不因此拒跑——新口径只对新票生效。
  if python3 "$_engine" json len "$ticket_file" scope >/dev/null 2>&1; then
    (cd "${repo_root}" && sh "${worktree_add}" --manifest "${ticket_file}" \
      "${worktree}" "ticket/${ticket_id}" >&2) || \
      die1 "worktree 创建失败或备料单双向对账未过（intent 已记 started）——重跑 $2 收敛: ${worktree}"
  else
    (cd "${repo_root}" && sh "${worktree_add}" "${worktree}" "ticket/${ticket_id}" >&2) || \
      die1 "worktree 创建失败（intent 已记 started）——重跑 $2 收敛: ${worktree}"
  fi
  worktree_path_valid || die1 "建站后站路径不是有效 Git worktree: ${worktree}"
  worktree=$(CDPATH='' cd -- "${worktree}" && pwd -P) || die2 'worktree 物理路径不可解析'
  worktree_fence_require
  intent_record "$1" "done"
}

conveyor_start() {
  _status=$(index_status) || _status=''
  [ -n "$_status" ] || die1 "start 前置未满足：索引无该票条目（先 open）: ${ticket_id}"
  case $_status in
    ready|in_progress) ;;
    blocked) die1 'decision-required: 票处于 blocked——须人工裁决解阻后再 start' ;;
    planned) die1 'decision-required: 票处于 planned 计划态（先排后做、不计入待办前沿）：start 不领取计划卡，须先经 ticket-ops authorize 升为 ready' ;;
    *) die1 "decision-required: start 只接受 ready|in_progress，实际 ${_status}" ;;
  esac

  # 备料单：推导唯一实现＝worktree-add.sh --print-manifest（本件不复制推导），
  # 建站按同一份清单物化并双向对账；站已在位时同样打印，供执行体核对站内文件集。
  _plan_wa="${script_dir}/worktree-add.sh"
  [ -r "$_plan_wa" ] || die2 "建站原子层缺失: ${_plan_wa}"
  if python3 "$_engine" json len "$ticket_file" scope >/dev/null 2>&1; then
    _plan=$(cd "$repo_root" && sh "$_plan_wa" --print-manifest "$ticket_file") || \
      die1 '备料单生成失败（worktree-add --print-manifest fail-closed，零写入）'
    _plan_n=$(printf '%s\n' "$_plan" | grep -c . || true)
    [ "${_plan_n:-0}" -gt 0 ] || die1 '备料单为空（票本体 scope 无可解析件）——须人工核对票面'
    printf 'ticket-run: 备料单: %s 件（票本体 %s）\n' "$_plan_n" "$ticket_file"
    printf '%s\n' "$_plan" | while IFS= read -r _plan_p; do
      [ -z "$_plan_p" ] || printf 'ticket-run:   备料: %s\n' "$_plan_p"
    done
  else
    printf 'ticket-run: 备料单: 无（票本体无 scope 数组，按存量口径整仓建站）\n'
  fi

  # 串行开工闸（先于任何建站/领取副作用）：其他在途票站存在即拒绝，--parallel-ok 显式豁免。
  serial_start_gate
  if [ -e "$worktree" ]; then
    # 站基线收敛：main 只前进记录面时自动 ff（打印记账行）；含产品文件即 fail-closed。
    station_baseline_converge
    station_guard_existing ''
    worktree_fence_require
    intent_record worktree "done"
  else
    # 新建主路径与 skip 分支同一判定：建站返回 0 不等于栅栏已生效。
    station_build worktree start
  fi

  # 领取账本行：日期与 ticket-ops 的 updated_at 同源（本地 date +%F），否则本地
  # 00:00–07:59 领取时 UTC 日期落后一天，重跑会因日期不同落第二条账本行。
  _ledger_date=$(date '+%F')
  if [ "$_status" = 'in_progress' ]; then
    _updated=$(index_updated_at) || _updated=''
    case $_updated in
      [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T*) _ledger_date=${_updated%%T*} ;;
    esac
  fi
  ledger_line=$(printf '{"date":"%s","kind":"change","scope":"%s","decision":"ticket-run start：领取 %s（in_progress）","evidence_ref":"facts/requirements/tickets/%s.json"}' \
    "$_ledger_date" "$nn" "$ticket_id" "$ticket_id")
  ticket_ops="${script_dir}/ticket-ops.sh"
  [ -r "$ticket_ops" ] || die2 "票务状态写入原子层缺失（状态写入唯一核心）: ${ticket_ops}"
  intent_record take started
  sh "$ticket_ops" "$repo_root" take --id "$ticket_id" --status in_progress \
    --ledger-line "$ledger_line" >&2 || \
    die1 "领取未完成（intent 已记 started，已写部分如实报告）——重跑 start 收敛"
  intent_record take "done"

  printf 'ticket-run: 站路径: %s\n' "$worktree"
  printf 'ticket-run: 票状态: in_progress\n'
  printf 'ticket-run: 下一步: contract implementation\n'
  exit 0
}


# 补料取件：清该件 skip-worktree 后按路径从 HEAD 取件。只碰这一条路径——整树
# `read-tree -mu HEAD` 会把站内未提交改动整体丢回 HEAD，绝不能用来补料。
add_file_materialize() {
  # $1=站绝对路径 $2=仓库根相对路径
  git -C "$1" update-index --no-skip-worktree -- "$2" 2>/dev/null || return 1
  git -C "$1" checkout -q HEAD -- "$2"
}

conveyor_add_file() {
  worktree_path_valid || die1 "站不存在或不是有效 Git worktree（先 start）: ${worktree}"
  _af_wt=$(CDPATH='' cd -- "$worktree" && pwd -P) || die2 'worktree 物理路径不可解析'
  _af_gd=$(git -C "$_af_wt" rev-parse --absolute-git-dir 2>/dev/null) || \
    die1 "站不是有效 Git worktree: ${_af_wt}"
  _af_manifest="${_af_gd}/info/material-manifest"
  case $add_path in
    ''|/*|*..*) die1 "add-file 路径须仓库根相对且禁 .. 段: ${add_path}" ;;
  esac
  [ -f "$_af_manifest" ] || \
    die1 "本站无备料单（${_af_manifest}）——补料通道只对新口径建站生效；存量站按原建站口径核对，禁止手工拖件"
  while [ "${add_path%/}" != "$add_path" ]; do add_path=${add_path%/}; done
  # 目录实参：只看 HEAD 跟踪面展开（未物化的稀疏目录同样成立），逐件写文件行，清单不写
  # 目录字面量；旧口径遗留的目录行随展开一并删掉。排序去重，重复补料幂等。
  _af_expand=$(git -C "$_af_wt" ls-files -z -- "$add_path" 2>/dev/null | tr '\0' '\n' | LC_ALL=C sort -u)
  if [ -n "$_af_expand" ] && [ "$_af_expand" != "$add_path" ]; then
    _af_list=$(mktemp "${TMPDIR:-/tmp}/ticket-run-add-file.XXXXXX") || die2 '补料清单暂存失败'
    printf '%s\n' "$_af_expand" > "$_af_list" || die2 "补料清单暂存失败: ${_af_list}"
    _af_total=0
    _af_new=''
    _af_present_all=1
    while IFS= read -r _af_f; do
      [ -n "$_af_f" ] || continue
      _af_total=$((_af_total + 1))
      grep -qxF -- "$_af_f" "$_af_manifest" || _af_new="${_af_new}${_af_f}
"
      [ -e "$_af_wt/$_af_f" ] || _af_present_all=0
    done < "$_af_list"
    _af_literal=0
    grep -qxF -- "$add_path" "$_af_manifest" && _af_literal=1
    if [ -z "$_af_new" ] && [ "$_af_present_all" -eq 1 ] && [ "$_af_literal" -eq 0 ]; then
      rm -f "$_af_list"
      printf 'ticket-run: add-file: 幂等（目录 %s 的 %s 件文件行已在备料单且已物化，零写入）: %s\n' \
        "$add_path" "$_af_total" "$add_path"
      exit 0
    fi
    if [ "$_af_literal" -eq 1 ]; then
      if ! awk -v drop="$add_path" '$0 != drop' "$_af_manifest" >"${_af_manifest}.tmp"; then
        die1 "备料单目录行清理失败: ${_af_manifest}"
      fi
      mv "${_af_manifest}.tmp" "$_af_manifest" || die1 "备料单目录行清理失败: ${_af_manifest}"
    fi
    if [ -n "$_af_new" ]; then
      printf '%s' "$_af_new" >> "$_af_manifest" || die1 "备料单追加失败: ${_af_manifest}"
      LC_ALL=C sort -u "$_af_manifest" -o "$_af_manifest" || die1 "备料单重排失败: ${_af_manifest}"
    fi
    while IFS= read -r _af_f; do
      [ -n "$_af_f" ] || continue
      grep -qxF -- "/${_af_f}" "$_af_gd/info/sparse-checkout" 2>/dev/null || \
        printf '/%s\n' "$_af_f" >> "$_af_gd/info/sparse-checkout" || \
        die1 "稀疏放行追加失败: ${_af_gd}/info/sparse-checkout"
    done < "$_af_list"
    # 物化只按被补路径逐件取件，绝不整树 reset——`read-tree -mu HEAD` 会把站内
    # 未提交改动整体丢回 HEAD。已在场的件不重取，避免覆盖该件上的在制品。
    while IFS= read -r _af_f; do
      [ -n "$_af_f" ] || continue
      [ -e "$_af_wt/$_af_f" ] || \
        add_file_materialize "$_af_wt" "$_af_f" || die1 "补料物化失败: ${_af_f}（重跑 add-file 收敛）"
      [ -e "$_af_wt/$_af_f" ] || die1 "补料后仍不在场: ${_af_f}"
    done < "$_af_list"
    rm -f "$_af_list"
    intent_record add-file "dir-expand" "$add_path" "${_af_total} 件"
    printf 'ticket-run: add-file: 已按目录展开并记账: %s（%s 件文件行；备料单 %s 件；记账＝intent 的 add-file dir-expand 行）\n' \
      "$add_path" "$_af_total" "$(grep -c . "$_af_manifest")"
    exit 0
  fi
  if [ -z "$_af_expand" ] && [ -d "$_af_wt/$add_path" ]; then
    die1 "目录内无 HEAD 跟踪文件，无法展开补料: ${add_path}（新增件请先提交进跟踪面，或逐件补料登记）"
  fi
  _af_listed=0
  if grep -qxF -- "$add_path" "$_af_manifest"; then _af_listed=1; fi
  # 幂等只在「已登记且在站内」时成立：已登记但件不在场＝漏料待恢复，仍须走物化。
  if [ "$_af_listed" -eq 1 ] && [ -e "$_af_wt/$add_path" ]; then
    printf 'ticket-run: add-file: 幂等（备料单已有该件且已物化，零写入）: %s\n' "$add_path"
    exit 0
  fi
  if git -C "$_af_wt" cat-file -e "HEAD:${add_path}" 2>/dev/null; then
    if ! grep -qxF -- "/${add_path}" "$_af_gd/info/sparse-checkout" 2>/dev/null; then
      printf '/%s\n' "$add_path" >> "$_af_gd/info/sparse-checkout" || \
        die1 "稀疏放行追加失败: ${_af_gd}/info/sparse-checkout"
    fi
    # 只按本条路径取件（整树 reset 会丢站内未提交改动）：缺失件从 HEAD 还原，
    # 已在场的件原样保留（含其上的在制品）。
    if [ ! -e "$_af_wt/$add_path" ]; then
      add_file_materialize "$_af_wt" "$add_path" || \
        die1 "补料物化失败: ${add_path}（重跑 add-file 收敛）"
    fi
    [ -e "$_af_wt/$add_path" ] || die1 "补料后仍不在场: ${add_path}"
  elif [ ! -e "$_af_wt/$add_path" ]; then
    die1 "路径既不在 HEAD 跟踪面、也不在站内: ${add_path}（新增件请先在站内创建再补料登记）"
  else
    if ! grep -qxF -- "/${add_path}" "$_af_gd/info/sparse-checkout" 2>/dev/null; then
      printf '/%s\n' "$add_path" >> "$_af_gd/info/sparse-checkout" || \
        die1 "稀疏放行追加失败: ${_af_gd}/info/sparse-checkout"
    fi
  fi
  if [ "$_af_listed" -eq 0 ]; then
    printf '%s\n' "$add_path" >> "$_af_manifest" || die1 "备料单追加失败: ${_af_manifest}"
    LC_ALL=C sort -u "$_af_manifest" -o "$_af_manifest" || die1 "备料单重排失败: ${_af_manifest}"
  fi
  intent_record add-file "done" "$add_path"
  printf 'ticket-run: add-file: 已补入并记账: %s（备料单 %s 件；记账＝intent 的 add-file 行）\n' \
    "$add_path" "$(grep -c . "$_af_manifest")"
  exit 0
}


conveyor_contract() {
  worktree_path_valid || die1 "站不存在或不是有效 Git worktree（先 start）: ${worktree}"
  contract_file=$(mktemp "${TMPDIR:-/tmp}/ticket-run-${nn}-${stage}.XXXXXX") || die2 '合同临时文件创建失败'
  if ! sh "$contract_build" "$stage" "$nn" "$repo_root" > "$contract_file"; then
    rm -f "$contract_file"
    die1 '阶段合同渲染失败（contract-build fail-closed，未产出站路径或执行提交）'
  fi
  printf 'ticket-run: 站路径: %s\n' "$(CDPATH='' cd -- "$worktree" && pwd -P)"
  printf 'ticket-run: 合同文件: %s\n' "$contract_file"
  exit 0
}

# ---- record：收据字段合同校验＋幂等落位 ----
# 字段合同只认安装闭包邻接 schema，运行时经 json-validator.py 的 schema 模式校验，

_receipt_schema_dir="${script_dir}/../references/schemas"
if _receipt_schema_phys=$(CDPATH='' cd -- "$_receipt_schema_dir" 2>/dev/null && pwd -P); then
  receipt_schema="${_receipt_schema_phys}/receipt.schema.json"
else
  receipt_schema="${_receipt_schema_dir}/receipt.schema.json"
fi

receipt_fail() { die1 "收据校验未过（receipt.schema.json 字段合同）: $1"; }

receipt_get() { python3 "$_engine" json get "$1" "$2" 2>/dev/null; }

receipt_round() {
  # $1=收据文件；打印其 round（缺省按 1 起算，存量收据零回扫）。schema 的 type: integer
  # 已由引擎拒 3.5／字符串，minimum 不在引擎子集内，故下界在此机械断言。
  _rr=$(receipt_get "$1" round) || _rr=''
  if [ -z "$_rr" ]; then
    printf '1'
    return 0
  fi
  printf '%s' "$_rr" | LC_ALL=C grep -Eq '^-?[0-9]+$' || receipt_fail "round 须为整数: ${_rr}"
  [ "$_rr" -ge 1 ] || receipt_fail "round 须 ≥ 1: ${_rr}"
  printf '%s' "$_rr"
}

receipt_validate() {
  _source=$1
  [ -f "$_source" ] || receipt_fail "收据文件不存在: ${_source}"
  [ -r "$_source" ] || receipt_fail "收据文件不可读: ${_source}"
  [ -f "$receipt_schema" ] || die1 "收据 schema 缺失（安装闭包缺失）: ${receipt_schema}——运行时依赖只认安装闭包（脚本邻接 ../references/schemas/），不回退包工作树副本；缺失即安装不到位——请按 Agent Up 包 references/upgrade.md 升级或运行 scripts/install.sh 修补安装后重跑"
  _schema_msg=$(python3 "$_engine" schema "$receipt_schema" "$_source" 2>&1) || \
    receipt_fail "${_schema_msg}"
  _tid=$(receipt_get "$_source" ticket_id) || receipt_fail "缺必备字段: ticket_id"
  [ "$_tid" = "$ticket_id" ] || receipt_fail "ticket_id 与票文件不符: ${_tid} ≠ ${ticket_id}"
}

conveyor_record() {
  worktree_path_valid || die1 "站不存在或不是有效 Git worktree（先 start）: ${worktree}"
  _worktree=$(CDPATH='' cd -- "$worktree" && pwd -P) || die2 'worktree 物理路径不可解析'
  receipt_validate "$receipt_file"
  _kind=$(receipt_get "$receipt_file" receipt_kind)
  case $_kind in
    review) _target_rel="facts/requirements/tickets/${ticket_id}.review-evidence.json" ;;
    *) _target_rel="facts/requirements/runs/${ticket_id}.${_kind}.receipt.json" ;;
  esac
  _receipt_abs=$(CDPATH='' cd -- "$(dirname -- "$receipt_file")" && pwd -P)/$(basename -- "$receipt_file") || \
    die2 "收据物理路径不可解析: ${receipt_file}"
  _target="${_worktree}/${_target_rel}"
  if [ -f "$_target" ]; then
    if cmp -s "$_receipt_abs" "$_target"; then
      intent_record record "done"
      printf 'ticket-run: 收据: %s（已收敛：内容一致，未重写）\n' "$_target"
      exit 0
    fi
    # 重审替换通路：只在显式授权下就地覆盖，且先断言 round 递增与首轮留存，
    # 任一不满足即零改写退出（fail-closed）。
    case ${replace_authorized:-} in
      *[![:space:]]*) ;;
      *)
        die1 "decision-required: 收据已在场且内容不同——证据不可静默覆盖: ${_target_rel}（重审替换须显式授权：--replace-authorized <授权依据>）"
        ;;
    esac
    _old_round=$(receipt_round "$_target")
    _new_round=$(receipt_round "$_receipt_abs")
    [ "$_new_round" -gt "$_old_round" ] || \
      die1 "decision-required: 收据替换被拒——round 未递增（新 ${_new_round} ≤ 旧 ${_old_round}）: ${_target_rel}（零改写）"
    # 首轮留存进目标同目录 rounds/ 子目录：ticket-audit 按 `tickets/<NN>-*.json` 非递归
    # glob 定位票本体，只排除 `*.review-evidence.json`，平铺 .r1.json 会被当成第二张票。
    _archive_rel=""
    case $_kind in
      review|dispatch|implementation|commit)
        _archive_rel="$(dirname -- "$_target_rel")/rounds/$(basename -- "$_target_rel" .json).r${_old_round}.json"
        ;;
    esac
    _archive_state='new'
    if [ -n "$_archive_rel" ]; then
      _archive="${_worktree}/${_archive_rel}"
      if [ -e "$_archive" ]; then
        # 中断恢复态：留存件与当前目标逐字节相等才放行（内容不等会允许篡改历史收据）。
        cmp -s "$_archive" "$_target" || \
          die1 "decision-required: 首轮留存件已存在且与当前收据不同，拒绝覆盖历史收据: ${_archive_rel}（零改写）"
        _archive_state='recovered'
      else
        mkdir -p "$(dirname "$_archive")" || die1 "首轮留存目录创建失败: $(dirname "$_archive")"
        _atmp="${_archive}.ticket-run.tmp"
        cp "$_target" "$_atmp" || { rm -f "$_atmp"; die1 "首轮留存暂存失败: ${_atmp}"; }
        mv "$_atmp" "$_archive" || { rm -f "$_atmp"; die1 "首轮留存落位失败: ${_archive}"; }
      fi
    fi
    intent_record record started "$_receipt_abs" "$_kind"
    _tmp="${_target}.ticket-run.tmp"
    cp "$_receipt_abs" "$_tmp" || { rm -f "$_tmp"; die1 "收据暂存失败: ${_tmp}"; }
    mv "$_tmp" "$_target" || { rm -f "$_tmp"; die1 "收据落位失败: ${_target}"; }
    intent_record record "done"
    if [ -n "$_archive_rel" ]; then
      if [ "$_archive_state" = 'recovered' ]; then
        printf 'ticket-run: 收据替换: round %s → %s；首轮留存沿用中断恢复态 %s（与目标逐字节相等）\n' \
          "$_old_round" "$_new_round" "$(basename -- "$_archive_rel")"
      else
        printf 'ticket-run: 收据替换: round %s → %s；首轮留存 %s\n' \
          "$_old_round" "$_new_round" "$(basename -- "$_archive_rel")"
      fi
    else
      printf 'ticket-run: 收据替换: round %s → %s（kind=%s 无首轮留存面）\n' \
        "$_old_round" "$_new_round" "$_kind"
    fi
    printf 'ticket-run: 收据: %s\n' "$_target"
    exit 0
  fi
  # 首写也须经 receipt_round 断言下界 ≥ 1（与替换分支同口径）；纯校验、无副作用，先于暂存。
  receipt_round "$_receipt_abs" > /dev/null
  intent_record record started "$_receipt_abs" "$_kind"
  mkdir -p "$(dirname "$_target")" || die1 "收据目录创建失败: $(dirname "$_target")"
  _tmp="${_target}.ticket-run.tmp"
  cp "$_receipt_abs" "$_tmp" || { rm -f "$_tmp"; die1 "收据暂存失败: ${_tmp}"; }
  mv "$_tmp" "$_target" || { rm -f "$_tmp"; die1 "收据落位失败: ${_target}"; }
  intent_record record "done"
  printf 'ticket-run: 收据校验: PASS（receipt.schema.json 字段合同：%s）\n' "$_kind"
  printf 'ticket-run: 收据: %s\n' "$_target"
  exit 0
}


repair_main_ref() {
  # 打印 main（或 master）提交 OID；两者皆无返回非 0
  _rmr=$(git -C "$repo_root" rev-parse --verify -q refs/heads/main 2>/dev/null) || _rmr=''
  [ -n "$_rmr" ] || _rmr=$(git -C "$repo_root" rev-parse --verify -q refs/heads/master 2>/dev/null) || _rmr=''
  [ -n "$_rmr" ] || return 1
  printf '%s' "$_rmr"
}

repair_divergence_base() {
  # $1=票分支 ref；打印与 main 的 merge-base，无 main 返回非 0
  _rdb_main=$(repair_main_ref 2>/dev/null) || return 1
  git -C "$repo_root" merge-base "$1" "$_rdb_main" 2>/dev/null
}

repair_main_direct() {
  # 打印 main 直提候选，一行一件：<sha> <subject>；无候选零输出。
  # 判定面：main 可达但票分支不可达的非合并提交，且改动含治理记录面之外的路径。
  _rd_branch="refs/heads/ticket/${ticket_id}"
  git -C "$repo_root" rev-parse --verify -q "$_rd_branch" >/dev/null 2>&1 || return 0
  _rd_main=$(repair_main_ref 2>/dev/null) || return 0
  _rd_base=$(repair_divergence_base "$_rd_branch" 2>/dev/null) || return 0
  _rd_baseline=''
  _rd_policy="${repo_root}/facts/requirements/audit-policy.json"
  if [ -f "$_rd_policy" ]; then
    _rd_baseline=$(python3 "$_engine" json get "$_rd_policy" baseline_sha 2>/dev/null) || _rd_baseline=''
    case $_rd_baseline in
      *[!0-9a-f]*) _rd_baseline='' ;;
    esac
    if [ -n "$_rd_baseline" ] && \
      ! git -C "$repo_root" cat-file -e "${_rd_baseline}^{commit}" 2>/dev/null; then
      _rd_baseline=''
    fi
  fi
  [ -n "$_rd_baseline" ] || _rd_baseline=$_rd_base
  for _rd_sha in $(git -C "$repo_root" rev-list --no-merges "${_rd_branch}..${_rd_main}" 2>/dev/null); do
    git -C "$repo_root" merge-base --is-ancestor "$_rd_baseline" "$_rd_sha" 2>/dev/null || continue
    _rd_product=$(git -C "$repo_root" show --name-only --format= "$_rd_sha" 2>/dev/null | LC_ALL=C awk '
      /^(facts|rules|agent-up|\.zcode|\.githooks)\// { next }
      /^(AGENTS\.md|CLAUDE\.md|README\.md|delivery\.rules|\.gitignore)$/ { next }
      NF { print "yes"; exit }
    ')
    [ "$_rd_product" = 'yes' ] || continue
    _rd_subject=$(git -C "$repo_root" log -1 --format=%s "$_rd_sha" 2>/dev/null) || _rd_subject=''
    printf '%s %s\n' "$_rd_sha" "$_rd_subject"
  done
}

conveyor_repair() {
  _rp_status=$(index_status) || _rp_status=''
  [ -n "$_rp_status" ] || die1 "repair 前置未满足：索引无该票条目（先 open）: ${ticket_id}"

  _rp_station='ok'
  _rp_projection='ok'
  _rp_main_count=0
  _rp_main_list=''
  _rp_review='present'
  _rp_outcome='converged'
  _rp_reason=''

  # ---- 动作 1：补建缺失站（站有效且分支正确即跳过；不领取、不写索引）----
  if [ -e "$worktree" ]; then
    station_guard_existing '（repair 不删除未知目录、不改分支）'
    worktree_fence_require
  else
    case $_rp_status in
      ready|in_progress|review_ready|review_pass|review_fail)
        station_build repair repair
        _rp_station='rebuilt'
        _rp_outcome='repaired'
        ;;
      *) _rp_station='skipped-terminal' ;;
    esac
  fi

  # ---- 动作 2：重建派生投影（--check 一致即零写入；不一致才再生）----
  _rp_progress_script="${script_dir}/generate-progress.sh"
  if [ ! -r "$_rp_progress_script" ]; then
    _rp_projection='unavailable'
    _rp_outcome='decision-required'
    _rp_reason="派生投影生成器缺失: ${_rp_progress_script}"
  else
    _rp_prc=0
    sh "$_rp_progress_script" --check "$repo_root" >/dev/null 2>&1 || _rp_prc=$?
    case $_rp_prc in
      0) ;;
      1)
        intent_record repair started
        if sh "$_rp_progress_script" "$repo_root" >/dev/null 2>&1; then
          intent_record repair "done"
          _rp_projection='rebuilt'
          [ "$_rp_outcome" = 'decision-required' ] || _rp_outcome='repaired'
        else
          _rp_projection='failed'
          _rp_outcome='decision-required'
          [ -n "$_rp_reason" ] || _rp_reason='派生投影重建失败（索引不可读或条目行不合预期）: progress-current.md'
        fi
        ;;
      *)
        _rp_projection='failed'
        _rp_outcome='decision-required'
        [ -n "$_rp_reason" ] || _rp_reason="派生投影无法核验（generate-progress --check exit ${_rp_prc}）"
        ;;
    esac
  fi

  # ---- 动作 3：检测 main 直提（只检测＋给工具化迁移建议，拒绝历史改写）----
  # 判定只依赖票分支 ref 与 main，不依赖站是否在位；无站也要能检出。
  _rp_main_list=$(repair_main_direct 2>/dev/null) || _rp_main_list=''
  if [ -n "$_rp_main_list" ]; then
    _rp_main_count=$(printf '%s\n' "$_rp_main_list" | grep -c .)
    _rp_outcome='decision-required'
    [ -n "$_rp_reason" ] || \
      _rp_reason='检测到 main 直提：产品提交绕过票分支，须人工迁移；repair 拒绝执行历史改写'
  fi

  # ---- 动作 4：缺 Review 只到 pending-review / decision-required（不生成审查结论）----
  # 收据判定不依赖站：站内在位优先，站缺失时看主仓 facts/requirements/tickets/。
  _rp_evidence_rel="facts/requirements/tickets/${ticket_id}.review-evidence.json"
  _rp_station_ok=0
  worktree_path_valid && _rp_station_ok=1
  _rp_evidence_path=''
  if [ "$_rp_station_ok" -eq 1 ] && [ -f "${worktree}/${_rp_evidence_rel}" ]; then
    _rp_evidence_path="${worktree}/${_rp_evidence_rel}"
  elif [ -f "${repo_root}/${_rp_evidence_rel}" ]; then
    _rp_evidence_path="${repo_root}/${_rp_evidence_rel}"
  fi
  if [ -n "$_rp_evidence_path" ]; then
    _rp_review='present'
  else
    case $_rp_status in
      done|review_pass)
        _rp_review='blocked'
        _rp_outcome='decision-required'
        [ -n "$_rp_reason" ] || \
          _rp_reason="索引状态 ${_rp_status} 但站内与主仓均无审查收据 ${_rp_evidence_rel}——repair 不生成审查结论，须人工裁决"
        ;;
      blocked|superseded)
        _rp_review='skipped'
        ;;
      *)
        _rp_impl=0
        if [ "$_rp_station_ok" -eq 1 ]; then
          _rp_branch="refs/heads/ticket/${ticket_id}"
          if _rp_base=$(repair_divergence_base "$_rp_branch" 2>/dev/null); then
            _rp_impl=$(git -C "$worktree" rev-list --count "${_rp_base}..HEAD" 2>/dev/null) || _rp_impl=0
          else
            _rp_impl=$(git -C "$worktree" rev-list --count HEAD 2>/dev/null) || _rp_impl=0
            if [ "${_rp_impl:-0}" -gt 1 ]; then _rp_impl=1; else _rp_impl=0; fi
          fi
        fi
        if [ "${_rp_impl:-0}" -gt 0 ] || [ "$_rp_status" = 'review_ready' ]; then
          _rp_review='missing'
          [ "$_rp_outcome" = 'decision-required' ] || _rp_outcome='pending-review'
        else
          _rp_review='not-required'
        fi
        ;;
    esac
  fi

  if [ "$_rp_station_ok" -eq 1 ]; then
    _rp_gd=$(git -C "$worktree" rev-parse --absolute-git-dir 2>/dev/null) || _rp_gd=''
    if [ -n "$_rp_gd" ] && [ -f "$_rp_gd/info/material-manifest" ]; then
      _rp_missing=''
      while IFS= read -r _rp_std; do
        [ -n "$_rp_std" ] || continue
        case $_rp_std in
          */)
            _rp_files=$(git -C "$worktree" ls-files -- "$_rp_std" 2>/dev/null) || _rp_files=''
            while IFS= read -r _rp_f; do
              [ -n "$_rp_f" ] || continue
              grep -qxF -- "/$_rp_f" "$_rp_gd/info/sparse-checkout" 2>/dev/null || _rp_missing="${_rp_missing}${_rp_missing:+, }${_rp_f}"
            done <<RP_FILES
$_rp_files
RP_FILES
            ;;
          *)
            grep -qxF -- "/$_rp_std" "$_rp_gd/info/sparse-checkout" 2>/dev/null || _rp_missing="${_rp_missing}${_rp_missing:+, }${_rp_std}"
            ;;
        esac
      done <<RP_STD
$(standard_sparse_paths)
RP_STD
      if [ -n "$_rp_missing" ]; then
        printf 'ticket-run: repair: 站体检: 缺标准稀疏: %s\n' "$_rp_missing"
        _rp_outcome='decision-required'
        _rp_reason="站缺标准稀疏放行: ${_rp_missing}——经 ticket-run add-file 补料或重建站后重跑"
      else
        printf 'ticket-run: repair: 站体检: 标准稀疏 ok\n'
      fi
    fi
  fi
  printf 'ticket-run: repair: 站: %s\n' "$_rp_station"
  printf 'ticket-run: repair: 派生投影: %s\n' "$_rp_projection"
  printf 'ticket-run: repair: Review: %s\n' "$_rp_review"
  if [ "$_rp_main_count" -gt 0 ]; then
    printf 'ticket-run: repair: main 直提: %s 件（main 上未经票分支的产品提交）\n' "$_rp_main_count"
    printf '%s\n' "$_rp_main_list" | while IFS= read -r _rp_line; do
      [ -n "$_rp_line" ] || continue
      printf 'ticket-run: repair: main 直提候选: %s\n' "$_rp_line"
    done
    printf 'ticket-run: repair: 迁移建议: 人工确认后在站内 git cherry-pick <sha>，再由独立 Review 覆盖；repair 拒绝执行 rebase/amend/force-push 或任何历史改写\n'
  else
    printf 'ticket-run: repair: main 直提: 0 件\n'
  fi
  printf 'ticket-run: repair: 状态载体: 索引/README/账本/票本体未改写\n'

  case $_rp_outcome in
    decision-required)
      printf 'ticket-run: repair: 结果: decision-required\n'
      printf 'ticket-run: repair: 原因: %s\n' "$_rp_reason"
      exit 1
      ;;
    pending-review)
      printf 'ticket-run: repair: 结果: pending-review\n'
      printf 'ticket-run: repair: 下一步: 走 contract review 产出独立审查收据（repair 不生成审查结论）\n'
      exit 0
      ;;
    repaired)
      printf 'ticket-run: repair: 结果: repaired\n'
      exit 0
      ;;
    *)
      printf 'ticket-run: repair: 结果: converged\n'
      exit 0
      ;;
  esac
}

# 站在工作台只跑定位；合并前真实全量证据只由本命令产出：把站工作树（HEAD＋未提交改动）
conveyor_verify_full() {
  _vf_head=$(git -C "$station_path" rev-parse HEAD 2>/dev/null) || die2 "verify-full 无法解析站 HEAD: ${station_path}"
  _vf_common_rel=$(git -C "$station_path" rev-parse --git-common-dir 2>/dev/null) || \
    die2 "verify-full 无法解析 git-common-dir: ${station_path}"
  case $_vf_common_rel in
    /*) _vf_common=$_vf_common_rel ;;
    *) _vf_common=$(CDPATH='' cd -- "$station_path/$_vf_common_rel" && pwd -P) || die2 "verify-full 无法归一 git-common-dir: ${_vf_common_rel}" ;;
  esac
  _vf_state_dir="${_vf_common}/ticket-run"
  _vf_log_dir="${_vf_state_dir}/logs"
  mkdir -p "$_vf_log_dir" || die2 "verify-full 无法创建日志目录: ${_vf_log_dir}"
  _vf_stamp=$(date -u +%Y%m%dT%H%M%SZ)
  _vf_log="${_vf_log_dir}/${nn}-${_vf_stamp}.log"
  _vf_record="${_vf_state_dir}/${nn}.verify-full.json"
  _vf_started=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  : >"$_vf_log" || die2 "verify-full 日志不可写: ${_vf_log}"

  _vf_dirty=$(git -C "$station_path" -c core.quotepath=false status --porcelain -uall | wc -l | tr -d ' ')
  # 检验台认树不认提交号：副本＝站工作树快照（HEAD＋未提交改动，含未跟踪且
  # 未被忽略的件），树指纹＝快照树。指纹用「复制站内索引 → GIT_INDEX_FILE 上 git add -A
  if [ "$_vf_dirty" -gt 0 ]; then
    _vf_snap_index="$_vf_state_dir/${nn}.verify-full.index.$$"
    rm -f "$_vf_snap_index"
    cp "$(git -C "$station_path" rev-parse --git-path index)" "$_vf_snap_index" || \
      die2 "verify-full 快照索引复制失败: ${station_path}"
    GIT_INDEX_FILE="$_vf_snap_index" git -C "$station_path" add -A >>"$_vf_log" 2>&1 || \
      die2 "verify-full 快照暂存失败: ${station_path}"
    _vf_tree=$(GIT_INDEX_FILE="$_vf_snap_index" git -C "$station_path" write-tree) || \
      die2 "verify-full 快照树写入失败: ${station_path}"
    rm -f "$_vf_snap_index"
    _vf_snap=$(git -C "$station_path" -c user.name='verify-full' -c user.email='verify-full@localhost' \
      commit-tree "$_vf_tree" -p "$_vf_head" -m "verify-full snapshot (ticket ${nn})") || \
      die2 "verify-full 快照提交构造失败: ${_vf_tree}"
  else
    _vf_snap=$_vf_head
    _vf_tree=$(git -C "$station_path" rev-parse "${_vf_head}^{tree}" 2>/dev/null) || \
      die2 "verify-full 无法解析站树指纹: ${_vf_head}"
  fi
  _vf_tmp="$(dirname -- "$repo_root")/.$(basename -- "$repo_root")-verify-full-wt${nn}-$$"
  [ ! -e "$_vf_tmp" ] || die2 "verify-full 副本路径已存在: ${_vf_tmp}"

  printf 'ticket-run: verify-full: 站 %s HEAD %s 快照树 %s 脏件 %s\n' "$station_path" "$_vf_head" "$_vf_tree" "$_vf_dirty" | tee -a "$_vf_log"
  # 副本用本地 clone（--shared 复用对象库）而非链接 worktree：install.sh 对链接
  # worktree 自拒（安装属 main-only），在 worktree 里跑会引出套件层跳过，违反零跳过。
  printf 'ticket-run: verify-full: 建完整副本 %s（detach %s；clone --shared）\n' "$_vf_tmp" "$_vf_snap" | tee -a "$_vf_log"
  _vf_add_rc=0
  git clone --shared --no-checkout "$repo_root" "$_vf_tmp" >>"$_vf_log" 2>&1 || _vf_add_rc=$?
  if [ "$_vf_add_rc" -eq 0 ]; then
    git -C "$_vf_tmp" checkout --detach "$_vf_snap" >>"$_vf_log" 2>&1 || _vf_add_rc=$?
  fi
  if [ "$_vf_add_rc" -ne 0 ]; then
    printf 'ticket-run: FAIL: verify-full 副本创建失败（exit %s）——日志: %s\n' "$_vf_add_rc" "$_vf_log" >&2
    tail -n 20 "$_vf_log" >&2
    exit 1
  fi
  # 完整文件集断言（clone 不带稀疏配置；仍复核关键件在场，缺即 fail-closed 保留副本）
  if [ ! -f "$_vf_tmp/facts/README.md" ] || [ ! -f "$_vf_tmp/dev/tests/test-runner.sh" ] \
    || [ ! -f "$_vf_tmp/rules/implementation/scripts/check-batch.sh" ]; then
    printf 'ticket-run: FAIL: verify-full 副本文件集不完整（缺 facts/README.md、dev/tests/test-runner.sh 或 rules/implementation/scripts/check-batch.sh）——副本保留: %s；日志: %s\n' "$_vf_tmp" "$_vf_log" >&2
    exit 1
  fi

  # 全量经副本内批量检查入口一次调用（规则表 verify-full 组＝runner＋check-package）；
  # 批量件的一行结论并入日志，本命令 stdout 只留进度行，两条命令的 exit 逐条从日志取回。
  _vf_batch_rc=0
  _vf_batch_out=$( (
    cd "$_vf_tmp" || exit 2
    TEST_RUNNER_MAX_WALL="${TEST_RUNNER_MAX_WALL:-7200}" \
      TEST_SUITE_TIMEOUT="${TEST_SUITE_TIMEOUT:-1800}" \
      sh rules/implementation/scripts/check-batch.sh --group verify-full --log "$_vf_log"
  ) 2>&1 ) || _vf_batch_rc=$?
  [ -z "$_vf_batch_out" ] || printf '%s\n' "$_vf_batch_out" >>"$_vf_log"
  _vf_runner_rc=$(sed -n 's/^check-batch: 结果: runner exit=\([0-9][0-9]*\)$/\1/p' "$_vf_log" | tail -n 1)
  _vf_cp_rc=$(sed -n 's/^check-batch: 结果: check-package exit=\([0-9][0-9]*\)$/\1/p' "$_vf_log" | tail -n 1)
  # 纵深防御：rc 提取不依赖批量入口「同组标签唯一」这一外部前提——每个标签的结果行须恰 1 条，
  # 缺失或多条即 fail-closed（旧实现 tail -n 1 在重复行下会静默取到后一条）。
  _vf_runner_n=$(LC_ALL=C grep -c '^check-batch: 结果: runner exit=[0-9][0-9]*$' "$_vf_log" 2>/dev/null) || true
  _vf_cp_n=$(LC_ALL=C grep -c '^check-batch: 结果: check-package exit=[0-9][0-9]*$' "$_vf_log" 2>/dev/null) || true
  case $_vf_runner_n in ''|*[!0-9]*) _vf_runner_n=0 ;; esac
  case $_vf_cp_n in ''|*[!0-9]*) _vf_cp_n=0 ;; esac
  _vf_rc_defect=''
  [ "$_vf_runner_n" -eq 1 ] || _vf_rc_defect="runner=${_vf_runner_n}"
  [ "$_vf_cp_n" -eq 1 ] || _vf_rc_defect="${_vf_rc_defect:+${_vf_rc_defect} }check-package=${_vf_cp_n}"
  if [ -n "$_vf_rc_defect" ]; then
    printf 'ticket-run: FAIL: verify-full 批量结果行计数异常（每标签须恰 1 条，缺失或多条即 fail-closed）：%s；批量入口 exit %s\n' \
      "$_vf_rc_defect" "$_vf_batch_rc" | tee -a "$_vf_log" >&2
    [ "$_vf_runner_n" -eq 1 ] || _vf_runner_rc=1
    [ "$_vf_cp_n" -eq 1 ] || _vf_cp_rc=1
  fi

  _vf_finished=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  _vf_total=$(sed -n 's/^test-runner: RESULT [a-z][a-z]* total=\([0-9][0-9]*\) skip=\([0-9][0-9]*\)$/\1/p' "$_vf_log" | tail -n 1)
  _vf_skip=$(sed -n 's/^test-runner: RESULT [a-z][a-z]* total=\([0-9][0-9]*\) skip=\([0-9][0-9]*\)$/\2/p' "$_vf_log" | tail -n 1)
  _vf_total=${_vf_total:-0}
  _vf_skip=${_vf_skip:-0}
  _vf_suites=$(LC_ALL=C grep '^FAIL  \[' "$_vf_log" 2>/dev/null \
    | sed -n 's/^FAIL  \[\([^]]*\)\].*/\1/p' | LC_ALL=C sort -u | tr '\n' ' ')
  _vf_cp_state='pass'
  [ "$_vf_cp_rc" -eq 0 ] || _vf_cp_state='fail'
  _vf_passed=false
  if [ "$_vf_runner_rc" -eq 0 ] && [ "$_vf_cp_rc" -eq 0 ] && [ "$_vf_skip" -eq 0 ]; then
    _vf_passed=true
  fi
  # passing-run 语义（同一棵树只保留一份通过记录）：计数以树指纹为键，写进同一记录文件的
  # 追加字段 passing_runs／failed_runs／first_passed_at，不新增仓内件；失败重跑不计入通过次数且不清已通过事实，树变即归零。
  _vf_prev_tree=''
  _vf_prev_passing=0
  _vf_prev_failed=0
  _vf_prev_first=''
  if [ -f "$_vf_record" ]; then
    _vf_prev=$(python3 - "$_vf_record" <<'PY'
import json
import sys


def as_int(value):
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


try:
    with open(sys.argv[1], encoding="utf-8") as handle:
        doc = json.load(handle)
except (OSError, ValueError):
    doc = {}
if not isinstance(doc, dict):
    doc = {}
print(doc.get("tree_sha") or "")
print(as_int(doc.get("passing_runs")))
print(as_int(doc.get("failed_runs")))
print(doc.get("first_passed_at") or "")
PY
    ) || _vf_prev=''
    _vf_prev_tree=$(printf '%s\n' "$_vf_prev" | sed -n '1p')
    _vf_prev_passing=$(printf '%s\n' "$_vf_prev" | sed -n '2p')
    _vf_prev_failed=$(printf '%s\n' "$_vf_prev" | sed -n '3p')
    _vf_prev_first=$(printf '%s\n' "$_vf_prev" | sed -n '4p')
  fi
  _vf_passing_runs=0
  _vf_failed_runs=0
  _vf_first_passed=''
  if [ "$_vf_prev_tree" = "$_vf_tree" ]; then
    _vf_passing_runs=$_vf_prev_passing
    _vf_failed_runs=$_vf_prev_failed
    _vf_first_passed=$_vf_prev_first
  fi
  if [ "$_vf_passed" = 'true' ]; then
    _vf_passing_runs=$((_vf_passing_runs + 1))
    [ -n "$_vf_first_passed" ] || _vf_first_passed=$_vf_finished
  else
    _vf_failed_runs=$((_vf_failed_runs + 1))
  fi
  if [ "$_vf_passed" = 'true' ] && [ "$_vf_prev_tree" = "$_vf_tree" ] && [ "$_vf_prev_passing" -ge 1 ]; then
    printf 'ticket-run: verify-full: 诊断: 同一棵树 %s 第 %s 次通过——同一棵树只保留一份 passing 记录（首个通过 %s；失败重跑不计入）\n' \
      "$_vf_tree" "$_vf_passing_runs" "$_vf_first_passed" | tee -a "$_vf_log"
  elif [ "$_vf_passed" != 'true' ] && [ "$_vf_prev_tree" = "$_vf_tree" ] && [ "$_vf_prev_passing" -ge 1 ]; then
    printf 'ticket-run: verify-full: 诊断: 同一棵树 %s 已有 passing 记录（首个通过 %s），本次失败不计入通过次数（failed_runs=%s），可再次重跑\n' \
      "$_vf_tree" "$_vf_first_passed" "$_vf_failed_runs" | tee -a "$_vf_log"
  fi
  python3 - "$_vf_record" "$ticket_id" "$_vf_head" "$_vf_tree" "$_vf_dirty" \
    "$_vf_started" "$_vf_finished" "$_vf_total" "$_vf_skip" \
    "$_vf_cp_state" "$_vf_passed" "$_vf_log" "$_vf_suites" \
    "$_vf_passing_runs" "$_vf_failed_runs" "$_vf_first_passed" <<'PY' || die2 "verify-full 记录写入失败: ${_vf_record}"
import json
import sys

(record, ticket_id, head_sha, tree_sha, dirty_count, started_at, finished_at,
 total, skip, check_package, passed, log_path, suites,
 passing_runs, failed_runs, first_passed_at) = sys.argv[1:17]
doc = {
    "schema_version": 1,
    "ticket_id": ticket_id,
    "head_sha": head_sha,
    "tree_sha": tree_sha,
    "dirty_count": int(dirty_count),
    "started_at": started_at,
    "finished_at": finished_at,
    "total_assertions": int(total),
    "skip_count": int(skip),
    "suites_failed": [s for s in suites.split() if s],
    "check_package": check_package,
    "passed": passed == "true",
    "log_path": log_path,
    "passing_runs": int(passing_runs),
    "failed_runs": int(failed_runs),
    "first_passed_at": first_passed_at,
}
with open(record, "w", encoding="utf-8") as handle:
    handle.write(json.dumps(doc, ensure_ascii=False, indent=2) + "\n")
PY

  printf 'ticket-run: verify-full: 记录 %s（passed=%s total=%s skip=%s check_package=%s）\n' \
    "$_vf_record" "$_vf_passed" "$_vf_total" "$_vf_skip" "$_vf_cp_state"
  printf 'ticket-run: verify-full: 日志 %s\n' "$_vf_log"

  if [ "$_vf_passed" = 'true' ] && [ "$keep_copy" -eq 0 ]; then
    rm -rf "$_vf_tmp" >>"$_vf_log" 2>&1 || true
    if [ -e "$_vf_tmp" ]; then
      printf 'ticket-run: FAIL: verify-full 通过但副本清理失败（副本保留: %s；日志: %s）\n' "$_vf_tmp" "$_vf_log" >&2
      exit 1
    fi
    printf 'ticket-run: verify-full: PASS（副本已删除；记录绑树 %s）\n' "$_vf_tree"
    exit 0
  fi

  if [ "$_vf_passed" = 'true' ]; then
    printf 'ticket-run: verify-full: PASS（--keep：副本保留 %s；记录绑树 %s）\n' "$_vf_tmp" "$_vf_tree"
    exit 0
  fi
  printf 'ticket-run: FAIL: verify-full 未通过（runner exit %s／check-package %s／跳过 %s 项）——副本保留: %s；日志: %s\n' \
    "$_vf_runner_rc" "$_vf_cp_state" "$_vf_skip" "$_vf_tmp" "$_vf_log" >&2
  if [ -n "$_vf_suites" ]; then
    printf 'ticket-run: FAIL: verify-full 失败套件: %s\n' "$_vf_suites" >&2
  fi
  printf '%s\n' '--- 日志末 20 行 ---' >&2
  tail -n 20 "$_vf_log" >&2
  exit 1
}


conveyor_verify_dispatch() {
  _rendered=$(mktemp "${TMPDIR:-/tmp}/ticket-run-vd-${nn}-${stage}.XXXXXX") || die2 '合同暂存文件创建失败'
  _verr="${_rendered}.err"
  if ! sh "$contract_build" "$stage" "$nn" "$repo_root" > "$_rendered" 2> "$_verr"; then
    cat "$_verr" >&2
    rm -f "$_rendered" "$_verr"
    die1 "dispatch.${stage} 校验未过（票面缺阶段对象/缺键/空白值，contract-build fail-closed）"
  fi
  rm -f "$_verr"
  if [ -n "$contract_arg" ]; then
    [ -f "$contract_arg" ] || { rm -f "$_rendered"; die1 "合同文件不存在: ${contract_arg}"; }
    [ -r "$contract_arg" ] || { rm -f "$_rendered"; die1 "合同文件不可读: ${contract_arg}"; }
    if ! cmp -s "$_rendered" "$contract_arg"; then
      rm -f "$_rendered"
      die1 "合同文件与票面 dispatch.${stage} 漂移（重渲染逐字不一致）: ${contract_arg}"
    fi
  fi
  rm -f "$_rendered"
  printf 'ticket-run: verify-dispatch: PASS %s（键集恰等＋合同自校验通过）\n' "$stage"
  exit 0
}

# ---- impact：派发前影响扫描（只读子步；路径取自票面 boundaries.must_change＋may_change）----
conveyor_impact() {
  _ci_scan="${script_dir}/impact-scan.sh"
  [ -r "$_ci_scan" ] || die2 "影响扫描原子层缺失: ${_ci_scan}"
  _ci_paths=''
  for _ci_key in boundaries.must_change boundaries.may_change; do
    _ci_json=$(python3 "$_engine" json get "$ticket_file" "$_ci_key" 2>/dev/null) || \
      die1 "票面缺字段: ${_ci_key}（派发前影响扫描只认票面 boundaries）"
    # shellcheck disable=SC2016  # awk 程序必须单引号防 shell 展开 $0，展开即破坏语义——SC2016 为形态必需非缺陷
    _ci_list=$(printf '%s' "$_ci_json" | LC_ALL=C awk '
      { s = $0
        while (match(s, /"[^"]*"/)) {
          t = substr(s, RSTART + 1, RLENGTH - 2)
          if (t != "") { print t }
          s = substr(s, RSTART + RLENGTH)
        } }')
    [ -n "$_ci_list" ] || die1 "票面 ${_ci_key} 零路径"
    _ci_paths="${_ci_paths}${_ci_list}
"
  done
  printf 'ticket-run: impact: 票 %s 派发前影响扫描（路径取自 boundaries.must_change＋may_change）\n' "$ticket_id"
  _ci_old=$IFS
  IFS=$NL
  # shellcheck disable=SC2086  # 路径列表按行切分为独立参数（set -f 已关通配），逐件传给扫描入口
  set -- $_ci_paths
  IFS=$_ci_old
  _ci_rc=0
  sh "$_ci_scan" --repo-root "$repo_root" "$@" || _ci_rc=$?
  exit "$_ci_rc"
}

case $cmd in
  next) conveyor_next ;;
  start) conveyor_start ;;
  contract) conveyor_contract ;;
  record) conveyor_record ;;
  add-file) conveyor_add_file ;;
  impact) conveyor_impact ;;
  verify-dispatch) conveyor_verify_dispatch ;;
  verify-full) conveyor_verify_full ;;
  repair) conveyor_repair ;;
esac

# ---- legacy 三阶段（行为与原实现一致）----

if [ "$stage" != commit ]; then
  contract_file=$(mktemp "${TMPDIR:-/tmp}/ticket-run-${nn}-${stage}.XXXXXX") || die2 '合同临时文件创建失败'
  if ! sh "$contract_build" "$stage" "$nn" "$repo_root" > "$contract_file"; then
    rm -f "$contract_file"
    die1 '阶段合同渲染失败（contract-build fail-closed，未产出站路径或执行提交）'
  fi
  if [ "$stage" = implementation ] && [ ! -d "$worktree" ]; then
    worktree_add="${script_dir}/worktree-add.sh"
    [ -r "$worktree_add" ] || die2 "建站原子层缺失: ${worktree_add}"
    (cd "$repo_root" && sh "$worktree_add" "$contract_file" >&2) || die1 "worktree 创建失败: ${worktree}"
  fi
  [ -d "$worktree" ] || die1 "worktree 不存在: ${worktree}"
  git -C "$worktree" rev-parse --git-dir >/dev/null 2>&1 || die1 "站路径不是有效 Git worktree: ${worktree}"
  if [ "$worker_mode" = 'process' ]; then
    _wrun="${script_dir}/worker-run.sh"
    [ -r "$_wrun" ] || { rm -f "$contract_file"; die2 "worker 进程入口缺失: ${_wrun}"; }
    # worker-run stdout 恰一行 run record 路径；本件不再打印站路径/合同，保持单行契约。
    set -- --ticket "$ticket_id" --phase "$stage" --contract "$contract_file"
    [ -z "$worker_max_rounds" ] || set -- "$@" --max-rounds "$worker_max_rounds"
    [ -z "$worker_token_budget" ] || set -- "$@" --token-budget "$worker_token_budget"
    [ -z "$worker_headless" ] || set -- "$@" --headless "$worker_headless"
    _wrc=0
    ( cd "$repo_root" && sh "$_wrun" "$@" ) || _wrc=$?
    exit "$_wrc"
  fi
  printf 'ticket-run: 站路径: %s\n' "$worktree"
  printf 'ticket-run: 合同文件: %s\n' "$contract_file"
  exit 0
fi


dispatch_get() {
  python3 "$_engine" json get "$ticket_file" "dispatch.commit.$1" || die1 "dispatch.commit 缺字段: $1"
}

review_checkpoint=$(dispatch_get REVIEW_PASS_CHECKPOINT)
file_whitelist=$(dispatch_get FILE_WHITELIST)
commit_message=$(dispatch_get COMMIT_MESSAGE)
record_authorization=$(dispatch_get RECORD_FLIP_AUTHORIZATION)
scope_check=$(dispatch_get SCOPE_CHECK_COMMAND)
dispatch_ticket_id=$(dispatch_get TICKET_ID)
[ "$dispatch_ticket_id" = "$ticket_id" ] || die1 "dispatch.commit.TICKET_ID 与票文件不符: ${dispatch_ticket_id} ≠ ${ticket_id}"

[ -d "$worktree" ] || die1 "commit 站不存在: ${worktree}"
git -C "$worktree" rev-parse --git-dir >/dev/null 2>&1 || die1 "commit 站不是有效 Git worktree: ${worktree}"
worktree=$(CDPATH='' cd -- "$worktree" && pwd -P) || die2 'worktree 物理路径不可解析'

case $review_checkpoint in
  /*) checkpoint_abs=$review_checkpoint ;;
  ..|../*|*/..|*/../*|./*|*.|*/./*) die1 "REVIEW_PASS_CHECKPOINT 含非法路径段: ${review_checkpoint}" ;;
  *) checkpoint_abs="${worktree}/${review_checkpoint}" ;;
esac
[ -f "$checkpoint_abs" ] || die1 "Review pass 文件不存在: ${review_checkpoint}"
[ ! -L "$checkpoint_abs" ] || die1 "Review pass 文件不得为 symlink: ${review_checkpoint}"
checkpoint_real=$(realpath "$checkpoint_abs" 2>/dev/null) || die1 'Review pass 文件 realpath 解析失败'
case $checkpoint_real in
  "$worktree"/*) ;;
  *) die1 "Review pass 文件越出 worktree: ${review_checkpoint}" ;;
esac
# 结论位判定：整行记号（首个非空行）或全文件唯一一行 `Verdict:` / `评审结论` 标签；
# `PASS:` 开头的证据行一律不算结论。
verdict=$(awk '
function token_whole(s) {
  if (s ~ /^pass_with_notes[[:punct:][:space:]]*$/) return "PASS_WITH_NOTES"
  if (s ~ /^pass[[:punct:][:space:]]*$/) return "PASS"
  if (s ~ /^fail[[:punct:][:space:]]*$/) return "FAIL"
  return ""
}
function token_label(s) {
  if (s ~ /^pass_with_notes([^a-z0-9_]|$)/) return "PASS_WITH_NOTES"
  if (s ~ /^pass([^a-z0-9_]|$)/) return "PASS"
  if (s ~ /^fail([^a-z0-9_]|$)/) return "FAIL"
  return ""
}
{
  line = $0
  gsub(/[*`"]/, "", line)
  gsub(/：/, ":", line)
  sub(/^[ \t]+/, "", line)
  sub(/[ \t]+$/, "", line)
  sub(/^([-+>][ \t]+)+/, "", line)
  sub(/^_+/, "", line)
  sub(/_+$/, "", line)
  low = tolower(line)
  if (!seen && line != "") { first = low; seen = 1 }
  if (low ~ /^(verdict|review verdict|评审结论)[ \t]*:/) {
    value = low
    sub(/^(verdict|review verdict|评审结论)[ \t]*:[ \t]*/, "", value)
    labels++
    mark = token_label(value)
    if (labels == 1) { label_mark = mark } else if (mark != label_mark) { conflict = 1 }
  }
}
END {
  fl = seen ? token_whole(first) : ""
  if (labels > 1 || conflict) { print "AMBIGUOUS"; exit }
  if (labels == 1) {
    if (label_mark == "" || (fl != "" && fl != label_mark)) { print "AMBIGUOUS"; exit }
    print label_mark; exit
  }
  if (fl == "") { print "UNKNOWN"; exit }
  print fl
}' "$checkpoint_abs") || die1 "Review pass 结论位解析失败: ${review_checkpoint}"
case $verdict in
  PASS|PASS_WITH_NOTES) ;;
  FAIL) die1 "最终 Review 结论不是 PASS/PASS_WITH_NOTES: FAIL（${review_checkpoint}）" ;;
  *) die1 "Review 结论位无法确定（只认首行或全文件唯一 Verdict: 行，证据行不作数）: ${review_checkpoint}" ;;
esac

# 归一化白名单：一行一文件；路径边界先于 check-gates 与 git add。
whitelist_paths=$(printf '%s\n' "$file_whitelist" | tr ',' '\n' \
  | while IFS= read -r _wl_entry; do trim "$_wl_entry"; printf '\n'; done | awk 'NF')
[ -n "$whitelist_paths" ] || die1 'FILE_WHITELIST 为空'
worktree_real=$(realpath "$worktree" 2>/dev/null) || die2 'worktree realpath 解析失败'
IFS=$NL
for path in $whitelist_paths; do
  case $path in
    /*|..|../*|*/..|*/../*|./*|*.|*/./*|*"${TAB}"*) die1 "白名单路径形态非法: ${path}" ;;
  esac
  # 三态：在场文件按本体 realpath 校验；HEAD 跟踪且工作树已删按父目录校验（产品提交
  # 收编删除）；其余缺失仍拒（未跟踪的缺失路径不在产品提交面）。
  if [ -L "${worktree}/${path}" ]; then
    die1 "白名单文件不得为 symlink: ${path}"
  elif [ -f "${worktree}/${path}" ]; then
    path_real=$(realpath "${worktree}/${path}" 2>/dev/null) || die1 "白名单文件 realpath 解析失败: ${path}"
    case $path_real in
      "$worktree_real"/*) ;;
      *) die1 "白名单文件越出 worktree: ${path}" ;;
    esac
  elif [ -e "${worktree}/${path}" ]; then
    die1 "白名单文件不存在: ${path}"
  elif git -C "${worktree}" cat-file -e "HEAD:${path}" 2>/dev/null; then
    # 父目录可能随整目录删除一并消失：向上找到最近的现存祖先做 realpath 校验，
    # 现存段若是 symlink 由其 realpath 落点决定是否越界（悬空 symlink 仍 fail-closed）。
    path_probe=${worktree}/$(dirname -- "${path}")
    while [ "${path_probe}" != "${worktree}" ] \
      && [ ! -e "${path_probe}" ] && [ ! -L "${path_probe}" ]; do
      path_probe=$(dirname -- "${path_probe}")
    done
    path_parent_real=$(realpath "${path_probe}" 2>/dev/null) \
      || die1 "白名单文件 realpath 解析失败: ${path}"
    case $path_parent_real in
      "$worktree_real"|"$worktree_real"/*) ;;
      *) die1 "白名单文件越出 worktree: ${path}" ;;
    esac
  else
    die1 "白名单文件不存在: ${path}"
  fi
done

# 记录授权预检：只接受 none 或索引专用 flips；写入一律委托 ticket-ops。
record_flips=''
case $record_authorization in
  none|N/A) record_authorization='' ;;
esac
if [ -n "$record_authorization" ]; then
  ticket_ops="${script_dir}/ticket-ops.sh"
  [ -r "$ticket_ops" ] || die2 "索引翻转原子层缺失: ${ticket_ops}"
  [ -f "${worktree}/facts/requirements/tickets/index.json" ] || die1 '记录翻转目标 index.json 不存在'
  for line in $record_authorization; do
    case $line in
      'flips: facts/requirements/tickets/index.json:index:'*) ;;
      *) die1 "RECORD_FLIP_AUTHORIZATION 只接受 none 或索引专用 flips 行: ${line}" ;;
    esac
    rest=${line#flips: facts/requirements/tickets/index.json:index:}
    flip_id=${rest%%:*}
    rest2=${rest#*:}
    case $rest2 in
      "$rest") die1 "索引翻转缺 status/updated_at: ${line}" ;;
    esac
    flip_status=${rest2%%:*}
    flip_updated=${rest2#*:}
    case $flip_updated in
      "$rest2"|*:'') die1 "索引翻转缺 updated_at: ${line}" ;;
    esac
    [ "$flip_id" = "$ticket_id" ] || die1 "索引翻转 id 与票不符: ${flip_id} ≠ ${ticket_id}"
    # 词表与 ticket-ops flip-index 同口径（九值含 planned）；回退迁入方向门
    # （目标 planned 仅接受 ready→planned）由 ticket-ops 锁内预检统一承载，本件不复制。
    is_status "$flip_status" || die1 "索引翻转 status 非法: ${flip_status}"
    printf '%s' "$flip_updated" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2})?$' || die1 "索引翻转 updated_at 非法: ${flip_updated}"
    record_flips="${record_flips}${line}${NL}"
  done
fi

check_gates="${script_dir}/check-gates.sh"
[ -r "$check_gates" ] || die2 "门禁原子层缺失: ${check_gates}"
# 记录提交实现：与 lane-commit 两段式第二段同一入口；缺失即预检停止（先于产品
# 提交，零提交零记录写入）。
record_commit_cmd="${script_dir}/record-commit.sh"
[ -r "$record_commit_cmd" ] || die2 "记录提交实现缺失（同目录定位）: ${record_commit_cmd}"
gate_file=$(mktemp "${TMPDIR:-/tmp}/ticket-run-gates.XXXXXX") || die2 '门禁临时文件创建失败'
cleanup() {
  rm -f "$gate_file"
  # 记录收口段自取的写锁按所有权释放（未取锁时幂等空操作）
  record_lock_release_owned
}
trap cleanup EXIT HUP INT TERM
{
  for path in $whitelist_paths; do
    printf 'whitelist: %s\n' "$path"
  done
  printf '%s\n' "$scope_check" | while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    printf 'verify: %s\n' "$line"
  done
} > "$gate_file"
sh "$check_gates" "$worktree" "$gate_file" || die1 'commit 范围或验证门禁未过，零提交零记录写入'

# ---- 产品提交：只暂存白名单，防御性核对暂存面不越界 ----

whitelist_commit "$worktree" "$whitelist_paths" "$commit_message"
product_commit=$(git -C "$worktree" rev-parse HEAD)
printf 'ticket-run: 产品提交: %s\n' "$product_commit"

# ---- 纯记录提交：索引与投影只经 ticket-ops 生成后收编 ----

  # 记录收口段（不以「有无授权翻转」为前提——无翻转同样写 checkpoint.commit 并
  # 创建记录提交，契约：stdout 恒有产品提交／checkpoint.commit／记录提交三行）。
  record_lock_ensure "$worktree"
  for line in $record_flips; do
    # 无授权翻转时该循环零迭代（不跳过后续 checkpoint.commit／记录提交）
    rest=${line#flips: facts/requirements/tickets/index.json:index:}
    flip_id=${rest%%:*}
    rest2=${rest#*:}
    flip_status=${rest2%%:*}
    flip_updated=${rest2#*:}
    RECORD_LOCK_INHERITED=1 RECORD_LOCK_DIR="${RECORD_LOCK_DIR}" RECORD_LOCK_TOKEN="${RECORD_LOCK_TOKEN}" \
      sh "$ticket_ops" "$worktree" flip-index --id "$flip_id" --status "$flip_status" --updated-at "$flip_updated" || \
      die1 "索引翻转代理失败——产品提交 ${product_commit} 已创建、记录提交未创建"
  done
  checkpoint_ticket="${worktree}/$(record_path "ticket:${ticket_id}")"
  [ -f "$checkpoint_ticket" ] || die1 "站内票文件不存在，无法写入 checkpoint.commit: ${checkpoint_ticket}"
  committed_at=$(date -u +%Y-%m-%d)
  # 同一锁窗口内写入 checkpoint.commit（／272：与 flip-index 同段，写点前由
  # record-store 核对令牌归属；字段级改写经唯一 JSON 引擎序列化，形态与拆出前逐字节一致）
  checkpoint_doc_set="checkpoint.commit={\"committed_at\": \"${committed_at}\", \"commit\": \"${product_commit}\"}"
  record_set_json "$worktree" "ticket:${ticket_id}" --doc-set "$checkpoint_doc_set" || \
    die1 "checkpoint.commit 写入失败——产品提交 ${product_commit} 已创建、记录提交未创建"
  printf 'ticket-run: checkpoint.commit: %s\n' "${product_commit}"
  _commit_ticket_rel=$(record_path "ticket:${ticket_id}")
  # 记录面三件（票本体／索引／README 票表生成块）＋投影，统一经记录提交入口
  # record-commit.sh（与 lane-commit 第二段同一实现；私有索引/前缀门/CAS 全仓
  record_commit_out=$(RECORD_LOCK_INHERITED=1 RECORD_LOCK_DIR="${RECORD_LOCK_DIR}" \
    RECORD_LOCK_TOKEN="${RECORD_LOCK_TOKEN}" \
    sh "$record_commit_cmd" --name ticket-run "$worktree" \
    "chore(ticket): 记录翻转 — ${commit_message}" \
    "$_commit_ticket_rel" "$(record_path index)" "$(record_path tickets-readme)" \
    facts/requirements/tickets/progress-current.md) || \
    die1 "记录提交未创建（record-commit.sh fail-closed，详见上方输出）——产品提交 ${product_commit} 已创建、记录提交未创建"
  record_commit=$(printf '%s\n' "$record_commit_out" | sed -n 's/^ticket-run: 记录提交 \(.*\)$/\1/p' | tail -n 1)
  [ -n "$record_commit" ] || die1 "记录提交入口未返回提交 ID（record-commit.sh 输出契约破坏）——产品提交 ${product_commit} 已创建、记录提交未创建"
  printf 'ticket-run: 记录提交: %s\n' "$record_commit"
  # 记录收口段结束：按所有权释放自取的写锁（EXIT 陷阱为失败路径兜底）
  record_lock_release_owned
printf 'ticket-run: PASS（commit 完成；Review pass 已核对，产品提交与记录提交分离；无授权翻转时仅写 checkpoint.commit 并创建记录提交）\n'

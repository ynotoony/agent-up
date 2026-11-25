#!/bin/sh
# Input: 合同入口（单位置参数）＝派发合同文件路径（JSON 含 "TICKET_ID" 键，或委派合同
#        模板的 {{TICKET_ID}} 节）：脚本自抽 TICKET_ID（<NN>-<slug> 形态）派生分支名
#        ticket/<TICKET_ID> 与站路径（仓库根兄弟目录 <仓库名>-wt/wt<NN>，NN 取自
#        TICKET_ID 首段、仓库名取仓根 basename；站容器缺失自动创建）；旧接口（双位置
#        参数）＝<path> <branch>（与 git worktree add 同序同义；branch 须
#        ticket/<NN>-<slug> 形态），为无合同调用方保留。可选 --force（透传 git，同时
#        放宽同名登记清理）；仓根 delivery.rules（main-only 节 dp_mainonly 排除清单，
#        缺省禁跑见 Output）。可选 --manifest <票本体>（按票备料：站内文件集＝备料单）
#        与 --print-manifest <票本体>（只打印备料单，零写入）；票本体＝
#        facts/requirements/tickets/<NN>-<slug>.json。
# Output: 一票一 worktree 的栅栏化创建单命令——按 delivery.rules main-only 节逐条排除
#         main-only 路径（目录或文件；sparse-checkout 非锥形模式，创建后该路径在工作树
#         物理不在场：目录内文件不可写、直接运行不存在），输出排除清单行与完成行。
#         delivery.rules 缺失或 main-only 锚点缺失＝拒跑 exit 2（未声明排除形态＝栅栏
#         未知，fail-closed：worktree-add 只在有栅栏配置的仓提供）；解析破坏 exit 2。
#         --manifest 模式：备料单＝票面 scope 条目＋这些文件的直接依赖＋验证命令的测试
#         与夹具＋运行依赖闭包（facts/、rules 三件、roles、references、dir-readme.rules、
#         discipline.md、AGENTS.md／README.md／CLAUDE.md／delivery.rules、.githooks/、.zcode/——站内独立
#         跑全量套件与收口的必需件，票 356；推导函数 wm_derive，单一来源见其注释），
#         站内 sparse 改为正向 allow-list
#         （逐件 '/<路径>'），read-tree 后双向对账——清单有站无、站有清单无各指名差异项
#         并 exit 1；对账通过才把清单落 <worktree-git-dir>/info/material-manifest。
#         --print-manifest 模式只打印清单（每行一件，已排序去重）零写入；
#         --verify-manifest <票本体> <站路径> 对既有站重跑同一双向对账，零写入。
# Pos: 公开包 worktree 创建单命令（交付面规则：main-only 脚本禁止在链接 worktree 运行，
#      与 export-payload.sh 真跑门禁、install.sh worktree 自拒互为三闸——创建面排除＋
#      运行面自拒＋规则面成文 R-DP-036；票 349 起两件脚本的自拒按脚本自身位置判定，
#      本仓 main-only 清单为零条目）；main-only 解析引擎＝同目录 dp-load-rules.sh
#      （fail-closed 六规则同族；引擎零项目约定硬编码；版本注记见下行 dp-parser）；
#      POSIX sh；不执行 git push / 不删除既有 worktree（同名目录已存在即停，--force 只
#      放宽 git 层）；.sparse-checkout 排除清单持久在该 worktree 的
#      $GIT_DIR/info/sparse-checkout（随 worktree 删除一并消失）。
# dp-parser: 2
#      （本件要求解析器最低版注记；解析唯一实现＝同目录 dp-load-rules.sh，版本唯一
#      来源＝其 DP_PARSER_VERSION。落地拷贝遇未知锚点/指令、解析器缺件或版本漂移即
#      报错指名——同步方式见 references/old-project.md §3 dp-load-rules.sh 引擎件行，
#      文法与版本详见 references/delivery-rules.md。四件同族脚本注记须一致。）

set -eu
set -f  # 关闭文件名展开：脚本不依赖 glob

# Source common helper functions（票 227 F5：die 兜底副本清零，统一 source common-helpers.sh）
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  printf 'worktree-add: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

prog=worktree-add

usage() {
  cat <<'USAGE'
用法: sh worktree-add.sh [--force] [--manifest <票本体>] <合同文件>
      sh worktree-add.sh [--force] [--manifest <票本体>] <path> <branch>
      sh worktree-add.sh --print-manifest <票本体>
参数:
  --force          透传 git worktree add --force（目标已存在等场景）；不改变本脚本其余门禁。
  --manifest <票本体>     按票备料：站内稀疏面＝备料单（票面范围＋直接依赖＋验证夹具＋运行
                   依赖闭包；正向 allow-list），read-tree 后双向对账（清单有站无／站有清单无
                   各指名并 exit 1），通过才落清单。
  --print-manifest <票本体>  只打印备料单（每行一件，排序去重），零写入、零建站。
  --verify-manifest <票本体> <站路径>  对既有站重跑双向对账（与建站同一实现），零写入；
                   差异逐项指名并 exit 1。
  <合同文件>        合同入口（单参数）：派发合同文件路径（JSON 含 "TICKET_ID" 键，或委派合同
                   模板的 {{TICKET_ID}} 节）；脚本自抽 TICKET_ID 派生分支与站路径，调用方
                   不传路径与分支名。
  <path> <branch>  旧接口（双参数）：worktree 路径（git worktree add 同义：仓库根相对或
                   绝对路径）与新分支名（须匹配 ticket/<NN>-<slug>，NN 为数字；slug 为非空段）。
行为:
  1. 主检出自拒：本脚本只在仓库主检出（git-dir ＝ git-common-dir）运行，链接 worktree
     内运行即拒（exit 1）。
  2. 读仓根 delivery.rules main-only 节（dp_mainonly 逐行一条排除路径；锚点缺失或文件
     缺失＝拒跑 exit 2，栅栏未知 fail-closed；锚点在场即已声明，空清单＝裸锚点＋注释
     条目（分发模板预期形态）；解析破坏 exit 2）。
  3. 合同入口派生：自合同抽 TICKET_ID（<NN>-<slug> 形态），分支名 ticket/<TICKET_ID>、
     站路径 仓库根/../<仓库名>-wt/wt<NN>（NN 自 TICKET_ID 首段、仓库名取仓根 basename）
     均自其派生；站容器目录在防撞闸过后按需自动创建。
  4. git worktree add（--no-checkout）创建；对新区设 sparse-checkout 非锥形模式：
     '/*' 放行全部，再按 dp_mainonly 清单逐条 '!<路径>' 排除，reapply 生效；输出排除
     清单与完成行。带 --manifest 时不走 '/*' 全放行：只逐件放行备料单路径（票面范围＋
     直接依赖＋验证测试与夹具＋运行依赖闭包），随后双向对账并把清单落
     <worktree-git-dir>/info/material-manifest，供 ticket-run 的站完整性核验与补料记账
     共用。开启后清单外文件物理不在场，漏料须经 ticket-run add-file 补入（禁止手工拖件）。
  5. 完成行后提示依赖准备入口（同目录 worktree-deps.sh <站路径>）：本命令只创建
     worktree、不安装依赖；非 npm 仓库由该命令自行 skip。本安装未随附该入口
     （worktree-deps.sh 不在场）时改提示在站内自行准备依赖。
退出码:
  0  创建并排除完成。
  1  fail-closed（链接 worktree 内运行、分支名不合 ticket 形态、worktree add 失败、
     sparse-checkout 设置失败、备料单双向对账未过（差异项逐条指名）、备料单与
     main-only 清单冲突等）。
  2  用法或配置错误（参数不合、非 Git 工作区、delivery.rules 缺失或未声明 main-only
     节或解析破坏、合同文件缺失/不可解析或 TICKET_ID 缺失/形态不合、票本体不可解析或
     缺 scope 数组）。
USAGE
}

# ---- 参数解析 ----

force=''
path=''
branch=''
contract_file=''
contract_mode=''
manifest_ticket=''
print_manifest=''
verify_manifest=''
verify_station=''
while [ $# -gt 0 ]; do
  case $1 in
    --force) force=1 ;;
    -h|--help) usage; exit 0 ;;
    --manifest)
      [ $# -ge 2 ] || die2 '--manifest 缺少 <票本体> 参数（用法见 --help）'
      manifest_ticket=$2
      shift
      ;;
    --print-manifest)
      [ $# -ge 2 ] || die2 '--print-manifest 缺少 <票本体> 参数（用法见 --help）'
      print_manifest=$2
      shift
      ;;
    --verify-manifest)
      [ $# -ge 3 ] || die2 '--verify-manifest 需要 <票本体> <站路径>（用法见 --help）'
      verify_manifest=$2
      verify_station=$3
      shift 2
      ;;
    -*) die2 "未知参数: ${_arg:-$1}（用法见 --help）" ;;
    *)
      if [ -z "$path" ]; then
        path=$1
      elif [ -z "$branch" ]; then
        branch=$1
      else
        die2 '至多接受 <合同文件> 或 <path> <branch>（用法见 --help）'
      fi
      ;;
  esac
  shift
done

if [ -n "$print_manifest" ]; then
  [ -z "$path" ] || die2 '--print-manifest 只接受 <票本体>（不与其他位置参数同用；用法见 --help）'
  [ -z "$manifest_ticket" ] || die2 '--print-manifest 与 --manifest 至多给一个（用法见 --help）'
fi
if [ -n "$verify_manifest" ]; then
  [ -z "$path" ] && [ -z "$print_manifest" ] && [ -z "$manifest_ticket" ] || \
    die2 '--verify-manifest 不与其他位置参数或清单开关同用（用法见 --help）'
fi
if [ -n "$manifest_ticket" ] && [ -z "$path" ]; then
  { usage >&2; die2 '--manifest 须与 <合同文件> 或 <path> <branch> 同用（用法见 --help）'; }
fi

# ---- 接口模式判别（单位置参数＝合同入口；双位置参数＝旧接口）----

if [ -z "$path" ] && [ -z "$print_manifest" ] && [ -z "$verify_manifest" ]; then
  usage >&2; die2 '缺少参数（<合同文件> 或 <path> <branch>）'
fi
if [ -n "$path" ] && [ -z "$branch" ]; then
  contract_file=$path
  path=''
  contract_mode=1
fi

# ---- 主检出自拒（第一道闸：链接 worktree 内禁止运行）----

_gd=$(git rev-parse --absolute-git-dir 2>/dev/null) || die2 '目标不是 Git 工作区（须在主检出运行）'
_gcd=$(git rev-parse --git-common-dir 2>/dev/null) || die2 '目标不是 Git 工作区（须在主检出运行）'
case $_gcd in
  /*) ;;
  *) _gcd=$(CDPATH='' cd "$(git rev-parse --show-toplevel)/$_gcd" && pwd) ;;
esac
if [ "$_gd" != "$_gcd" ]; then
  die1 "主检出自拒：当前在链接 worktree（git-dir ${_gd} ≠ common-dir ${_gcd}）。worktree 创建属协调层职责，请在主检出运行本脚本。"
fi

# 仓库根推导统一经 resolve_repo_root（票 227 F4：--git 口径＝当前目录所在仓库顶层——
# 本命令操作用户所在仓库，语义保持 cwd 基准）
repo_root=$(resolve_repo_root --git) || die2 '目标不是 Git 工作区（须在主检出运行）'

# ---- 备料单推导（--manifest／--print-manifest；票 349）----
# 单一推导来源＝票本体两字段（scope、verification）＋被验证命令自身落位的目录，不读
# 第二登记、不做跨目录传递闭包：
#   ① scope 条目（剥尾部括注与尾斜杠）：目录＝该目录下受 Git 跟踪的全部文件；文件＝该件
#      本身（可含尚未存在的待新增件——对账只对 HEAD 已跟踪件要求在场）。
#   ② 直接依赖：scope 含 agent-up/scripts/ 件时按同目录安装闭包登记
#      install-policy.rules 的 ip_file／ip_data 行逐件入单（该表登记件即「同目录定位、
#      安装闭包」语义；表不在场时退化为该目录整支并打 NOTE，闸不静默放松）；scope 含
#      dev/ 件时 dev/ 整支入单（开发工具与其共享库同支运行）。不滚这些件的再下游。
#   ③ 验证面：verification[].check 命中 test-runner.sh 时入 dev/tests 与 tests/fixtures
#      整支（套件与其夹具）；命中 check-package.sh 时入 dev 整支、包本体 agent-up 整支
#      与镜像目录（包检的输入面）；其余命令取其中 <脚本>.sh/.py 所在目录整支。
# 入单路径排序去重后逐行输出，全部仓库根相对。
wm_tmp=''
wm_sort=''
# shellcheck disable=SC2329  # cleanup 经 trap 引用真实生效（shellcheck 单文件视野误报，install.sh 同款先例）
wm_cleanup() {
  [ -z "${wm_tmp:-}" ] || rm -f "$wm_tmp"
  [ -z "${wm_sort:-}" ] || rm -f "$wm_sort"
}
trap wm_cleanup EXIT

wm_derive() {
  # $1=票本体，$2=输出文件（排序去重写入）
  _wm_t=$1
  _wm_out=$2
  [ -f "$_wm_t" ] || die2 "票本体不存在: ${_wm_t}"
  _wm_engine=$(dirname "$0")/json-validator.py
  [ -f "$_wm_engine" ] || \
    die2 "唯一 JSON 引擎缺失: ${_wm_engine}（json-validator.py 与本件同目录分发）"
  [ -z "$wm_tmp" ] || rm -f "$wm_tmp"
  wm_tmp=$(mktemp "${TMPDIR:-/tmp}/wtmanifest.XXXXXX") || die2 '备料单暂存文件创建失败'
  _wm_n=$(python3 "$_wm_engine" json len "$_wm_t" scope 2>/dev/null) || \
    die2 "票本体缺 scope 数组: ${_wm_t}"
  _wm_i=0
  while [ "$_wm_i" -lt "$_wm_n" ]; do
    _wm_e=$(python3 "$_wm_engine" json get "$_wm_t" "scope.$_wm_i") || \
      die2 "票本体 scope 第 $((_wm_i + 1)) 项不可读: ${_wm_t}"
    _wm_e=$(printf '%s' "$_wm_e" \
      | sed 's/[[:space:]]*[（(][^）)]*[）)][[:space:]]*$//; s/[[:space:]]*$//; s|/*$||')
    case $_wm_e in
      '') ;;
      /*|*..*) die2 "scope 条目形态不合（须仓库根相对、禁 .. 段）: ${_wm_e}" ;;
      *)
        if [ -d "$repo_root/$_wm_e" ]; then
          git -C "$repo_root" ls-files -- "$_wm_e" >> "$wm_tmp" || \
            die2 "scope 目录展开失败: ${_wm_e}"
        else
          printf '%s\n' "$_wm_e" >> "$wm_tmp"
        fi
        ;;
    esac
    _wm_i=$((_wm_i + 1))
  done

  _wm_closure=0
  _wm_dev=0
  while IFS= read -r _wm_p; do
    case $_wm_p in
      agent-up/scripts/*) _wm_closure=1 ;;
      dev/*) _wm_dev=1 ;;
    esac
  done < "$wm_tmp"

  _wm_vn=$(python3 "$_wm_engine" json len "$_wm_t" verification 2>/dev/null) || _wm_vn=0
  _wm_j=0
  while [ "$_wm_j" -lt "$_wm_vn" ]; do
    _wm_c=$(python3 "$_wm_engine" json get "$_wm_t" "verification.$_wm_j.check") || \
      die2 "票本体 verification 第 $((_wm_j + 1)) 项不可读: ${_wm_t}"
    case $_wm_c in
      *dev/tests/test-runner.sh*)
        git -C "$repo_root" ls-files -- dev/tests tests/fixtures >> "$wm_tmp" || \
          die2 '验证面展开失败: dev/tests tests/fixtures'
        _wm_closure=1
        ;;
    esac
    case $_wm_c in
      *dev/check-package.sh*)
        git -C "$repo_root" ls-files -- dev agent-up rules/implementation/scripts >> "$wm_tmp" || \
          die2 '验证面展开失败: dev agent-up rules/implementation/scripts'
        ;;
    esac
    for _wm_s in $(printf '%s\n' "$_wm_c" \
      | tr -s ' 	"()&|;!' '\n' \
      | sed -n 's|^\([A-Za-z0-9_.][A-Za-z0-9_./-]*\.\(sh\|py\)\)$|\1|p'); do
      _wm_d=$(dirname "$_wm_s")
      [ "$_wm_d" = '.' ] && continue
      git -C "$repo_root" ls-files -- "$_wm_d" >> "$wm_tmp" 2>/dev/null || :
    done
    _wm_j=$((_wm_j + 1))
  done

  if [ "$_wm_closure" -eq 1 ]; then
    _wm_policy=$(dirname "$0")/install-policy.rules
    if [ -r "$_wm_policy" ]; then
      sed -n 's/^ip_file[[:space:]]\{1,\}\([^[:space:]]*\).*/\1/p; s/^ip_data[[:space:]]\{1,\}\([^[:space:]]*\).*/\1/p' \
        "$_wm_policy" >> "$wm_tmp"
    else
      printf '%s: NOTE: 安装政策表不在场（%s），同目录直接依赖退化为 agent-up/scripts 整支\n' \
        "$prog" "$_wm_policy" >&2
      git -C "$repo_root" ls-files -- agent-up/scripts >> "$wm_tmp"
    fi
  fi
  if [ "$_wm_dev" -eq 1 ]; then
    git -C "$repo_root" ls-files -- dev >> "$wm_tmp"
  fi

  # 运行依赖闭包（票 356）：让站内能独立跑全量套件、独立完成记录提交与收口。
  # 每条都是「跑 test-runner.sh --suite all / check-package.sh / record-commit.sh /
  # ticket-ops close 预检」的必需件；闭包外的件仍只按票面 scope 与 verification 推，
  # 多料判定不放宽。逐条取 HEAD 跟踪面（ls-files），未跟踪或不在场的件自然零行。
  # 逐条必需理由：
  #   AGENTS.md／CLAUDE.md／README.md＝路由入口与仓级说明（checks 的治理面扫描输入）；
  #   delivery.rules＝dp_load_rules 的配置源（worktree-add／ticket-ops 等消费）；
  #   facts/＝记录面：票卡夹具、账本、产物索引、审计策略（record-commit 与各套件的票面输入）；
  #   rules/core.md／assessment.md／project.md／README.md＝核心规则与流程三件（权威引用面）；
  #   rules/implementation/roles/＝岗位合同与 role-permissions.json（authority-matrix／
  #     role-permissions 套件与 ticket-ops close 预检）；
  #   rules/implementation/references/＝派发模板、schema、提示词（合同渲染与 record 校验）；
  #   rules/implementation/dir-readme.rules／.githooks/／.zcode/＝目录登记、钩子与编排件；
  #   rules/implementation/discipline.md＝upgrade-check 的现代布局信号（check-package 检查 38
  #     缺此件即 exit 2「治理布局不明确」，站内 check-package 直接红）。
  for _wm_req in \
    AGENTS.md README.md CLAUDE.md delivery.rules \
    facts rules/core.md rules/assessment.md rules/project.md rules/README.md \
    rules/implementation/roles rules/implementation/references \
    rules/implementation/dir-readme.rules rules/implementation/discipline.md \
    .githooks .zcode
  do
    git -C "$repo_root" ls-files -- "$_wm_req" >> "$wm_tmp" 2>/dev/null || :
  done

  [ -s "$wm_tmp" ] || die2 "备料单为空（票本体 scope 无可解析件）: ${_wm_t}"
  LC_ALL=C sort -u "$wm_tmp" > "$_wm_out" || die2 '备料单排序失败'
}

wm_reconcile() {
  # $1=站绝对路径 $2=排序后清单文件：双向对账（清单有站无／站有清单无），零返回=过。
  # 「清单有站无」只对 HEAD 已跟踪件要求在场——scope 里尚未创建的待新增件不属漏料。
  # 「站有清单无」只看受 Git 跟踪且非 skip-worktree 的物化件：开工后新建的未跟踪件
  # 归票面范围与收尾对账管，不在建站那一刻判。
  _wm_wt=$1
  _wm_list=$2
  _wm_missing=''
  _wm_extra=''
  while IFS= read -r _wm_p; do
    [ -n "$_wm_p" ] || continue
    git -C "$_wm_wt" cat-file -e "HEAD:${_wm_p}" 2>/dev/null || continue
    if [ ! -e "$_wm_wt/$_wm_p" ] && [ ! -L "$_wm_wt/$_wm_p" ]; then
      _wm_missing="$_wm_missing${_wm_missing:+
}  - $_wm_p"
    fi
  done < "$_wm_list"
  _wm_present=$(git -C "$_wm_wt" ls-files -t 2>/dev/null \
    | LC_ALL=C awk '$1 != "S" { line = $0; sub(/^[^ ]+ /, "", line); print line }')
  while IFS= read -r _wm_p; do
    [ -n "$_wm_p" ] || continue
    if ! grep -qxF -- "$_wm_p" "$_wm_list"; then
      _wm_extra="$_wm_extra${_wm_extra:+
}  - $_wm_p"
    fi
  done <<WM_PRESENT
$_wm_present
WM_PRESENT
  if [ -n "$_wm_missing" ]; then
    printf '%s: 对账: 清单有站无 %s 件:\n%s\n' "$prog" \
      "$(printf '%s\n' "$_wm_missing" | grep -c '^  - ')" "$_wm_missing" >&2
  fi
  if [ -n "$_wm_extra" ]; then
    printf '%s: 对账: 站有清单无 %s 件:\n%s\n' "$prog" \
      "$(printf '%s\n' "$_wm_extra" | grep -c '^  - ')" "$_wm_extra" >&2
  fi
  if [ -n "$_wm_missing" ] || [ -n "$_wm_extra" ]; then
    return 1
  fi
  return 0
}

# ---- 既有站按票对账（--verify-manifest；与建站同一实现，零写入）----

if [ -n "$verify_manifest" ]; then
  [ -d "$verify_station" ] || die2 "站路径不存在: ${verify_station}"
  _vm_wt=$(CDPATH='' cd -- "$verify_station" && pwd -P) || die2 '站路径不可进入'
  git -C "$_vm_wt" rev-parse --git-dir >/dev/null 2>&1 || die2 "站路径不是 Git worktree: ${_vm_wt}"
  wm_sort=$(mktemp "${TMPDIR:-/tmp}/wtmanifest.sorted.XXXXXX") || die2 '备料单暂存文件创建失败'
  wm_derive "$verify_manifest" "$wm_sort"
  if ! wm_reconcile "$_vm_wt" "$wm_sort"; then
    die1 "备料单双向对账未过（差异项见上；漏料经 ticket-run add-file 补入，勿手工拖件）: ${_vm_wt}"
  fi
  printf '%s: 对账通过——站内文件集恰为清单 %s 件: %s\n' "$prog" "$(grep -c . "$wm_sort")" "$_vm_wt"
  exit 0
fi

# ---- 只打印备料单（零写入、零建站；不需要 delivery.rules）----

if [ -n "$print_manifest" ]; then
  wm_sort=$(mktemp "${TMPDIR:-/tmp}/wtmanifest.sorted.XXXXXX") || die2 '备料单暂存文件创建失败'
  wm_derive "$print_manifest" "$wm_sort"
  LC_ALL=C cat "$wm_sort"
  exit 0
fi

# ---- 配置加载（未声明 main-only 节＝栅栏未知，拒跑 exit 2 fail-closed）----
# 共享解析器加载（dp_load_rules 唯一实现＝同目录 dp-load-rules.sh；缺件或版本漂移
# fail-closed exit 2 指名，不内嵌副本）
_dp_parser_file=$(dirname "$0")/dp-load-rules.sh
if [ -f "$_dp_parser_file" ]; then
  # shellcheck source=agent-up/scripts/dp-load-rules.sh  # 路径动态计算，显式声明基线位置
  . "$_dp_parser_file"
else
  die2 "共享解析器缺失: ${_dp_parser_file}（dp_load_rules 唯一实现＝同目录 dp-load-rules.sh，与消费件同目录分发）"
fi
if [ "${DP_PARSER_VERSION:-0}" -lt 2 ]; then
  die2 "共享解析器版本漂移: $_dp_parser_file 版本 ${DP_PARSER_VERSION:-（未声明）} 低于本件最低要求 2（请与包内同件同步）"
fi

dp_load_rules "$repo_root" "$prog" || exit 2
# 已声明＝main-only 锚点在场（含空清单——注释形态示例条目即空清单，模板分发语境）；
# 未声明（锚点缺失或文件缺失）＝栅栏未知，拒跑 fail-closed 不变。
if [ "${DP_MAINONLY_DECLARED:-0}" -ne 1 ]; then
  printf '%s: 拒跑：delivery.rules 未声明 main-only 节（栅栏未知 fail-closed；如本仓无 main-only 脚本，登记空节或径用 git worktree add）\n' "$prog" >&2
  printf '%s: 最小示例（分发模板 references/templates/delivery-rules.tmpl；条目行取消注释即生效，无 main-only 脚本保留空节即可）:\n' "$prog" >&2
  printf '%s:   # ==== main-only：worktree 排除清单（worktree-add.sh 读）====\n' "$prog" >&2
  printf '%s:   # dp_mainonly dev/tools/export-payload.sh\n' "$prog" >&2
  exit 2
fi

# ---- 合同入口派生（TICKET_ID → 分支名与站路径；旧接口跳过本节）----

if [ -n "$contract_mode" ]; then
  [ -f "$contract_file" ] || die2 "合同文件不存在: ${contract_file}"
  # 抽 TICKET_ID：JSON（"TICKET_ID" 键）或委派合同模板（{{TICKET_ID}} 节取次行）；解析由
  # 唯一 JSON 引擎承载（票 227 F3：原内嵌 python heredoc 收敛改调 contract ticket-id；
  # 引擎按需惰性定位——旧接口路径不依赖 python），不可解析即拒跑不产生部分结论。
  _engine_file=$(dirname "$0")/json-validator.py
  [ -f "$_engine_file" ] || \
    die2 "唯一 JSON 引擎缺失: ${_engine_file}（json-validator.py 与本件同目录分发）"
  ticket_id=$(python3 "$_engine_file" contract ticket-id "$contract_file") || \
    die2 "合同文件不可解析（须 UTF-8 文本）: ${contract_file}"
  [ -n "$ticket_id" ] || die2 "合同缺 TICKET_ID（JSON \"TICKET_ID\" 键或 {{TICKET_ID}} 节）: ${contract_file}"
  case $ticket_id in
    [0-9][0-9]*-*) ;;
    *) die2 "TICKET_ID 不合 <NN>-<slug> 形态: ${ticket_id}（合同: ${contract_file}）" ;;
  esac
  branch="ticket/${ticket_id}"
  _nn=$(printf '%s' "$ticket_id" | sed 's/^\([0-9][0-9]*\)-.*/\1/')
  _repo_name=$(basename "$repo_root")
  _wt_parent=$(CDPATH='' cd "$repo_root/.." && pwd) || die2 "仓库根父目录不可进入: ${repo_root}/.."
  path="${_wt_parent}/${_repo_name}-wt/wt${_nn}"
fi

# ---- 按票备料（--manifest）：先出单与冲突核验，fail-closed 先于任何文件系统副作用 ----

wm_list=''
if [ -n "$manifest_ticket" ]; then
  wm_sort=$(mktemp "${TMPDIR:-/tmp}/wtmanifest.sorted.XXXXXX") || die2 '备料单暂存文件创建失败'
  wm_derive "$manifest_ticket" "$wm_sort"
  wm_list=$wm_sort
  printf '%s: 备料单（票本体 %s，%s 件）:\n' "$prog" "$manifest_ticket" \
    "$(grep -c . "$wm_list")"
  while IFS= read -r _wm_p; do
    [ -n "$_wm_p" ] || continue
    printf '%s:   %s\n' "$prog" "$_wm_p"
  done < "$wm_list"
  while IFS= read -r _wm_mo; do
    [ -n "$_wm_mo" ] || continue
    if grep -qxF -- "$_wm_mo" "$wm_list"; then
      die1 "备料单与 main-only 清单冲突: ${_wm_mo}（票面需要该件，建站却排除它；须先裁决其一）"
    fi
  done <<WM_MAINONLY
$DP_MAINONLY
WM_MAINONLY
fi

# ---- 分支名形态断言（ticket/<NN>-<slug>；git 分支名允许更宽，本命令收窄；合同入口校验派生分支）----

case $branch in
  ticket/[0-9][0-9]*-*) ;;
  *) die1 "分支名不合 ticket/<NN>-<slug> 形态: ${branch}（一票一 worktree 纪律，路径与分支共用票号）" ;;
esac

# ---- 目标防撞（同名目录已存在即停；--force 只透传 git 层）----

if [ -e "$path" ] && [ -z "${force:-}" ]; then
  die1 "目标路径已存在: ${path}（先核对是否遗留 worktree：git worktree list；确认可弃再 --force）"
fi

# 站容器缺失自动创建（合同入口派生站；置于全部门禁之后——文件系统副作用不先于任何闸）

if [ -n "$contract_mode" ] && [ ! -e "$(dirname "$path")" ]; then
  mkdir -p "$(dirname "$path")" || die1 "站容器目录创建失败: $(dirname "$path")"
fi

# ---- 创建（--no-checkout）与栅栏设置（sparse-checkout 非锥形：放行全部＋逐条排除）----

add_args=''
[ -n "${force:-}" ] && add_args='--force'
# 分支不存在＝创建（git worktree add -b <branch> <path>）；存在＝git worktree add
# <branch> <path>。-b 须与分支名相邻（git 把 -b 后第一个参数当作新分支名）。
if git show-ref --verify --quiet "refs/heads/$branch"; then
  if ! git worktree add $add_args --no-checkout -- "$path" "$branch"; then
    die1 "git worktree add 失败: ${path}（分支被占用或目标不可创建）"
  fi
else
  if ! git worktree add $add_args -b "$branch" --no-checkout -- "$path"; then
    die1 "git worktree add -b 失败: $path ${branch}（目标不可创建或分支名被拒）"
  fi
fi
wt_abs=$(CDPATH='' cd "$path" && pwd) || die1 "新建 worktree 不可进入: $path"
wt_gd=$(git -C "$wt_abs" rev-parse --absolute-git-dir)

if ! git -C "$wt_abs" sparse-checkout init --no-cone; then
  die1 "sparse-checkout init 失败: $wt_abs"
fi
# 排除清单落文件再一次 set（模式含 '!' 前缀，逐行喂入；不带尾斜杠——同一条路径形态
# 同时覆盖文件与目录）。--no-checkout 空树上 reapply 不物化（夹具实证），落盘后以
# read-tree -mu HEAD 按 sparse 模式物化。
_sv=$(mktemp "${TMPDIR:-/tmp}/wtfence.XXXXXX")
# 无备料单＝旧形态：'/*' 放行全部再逐条排除 main-only。有备料单＝正向 allow-list：
# 只逐件放行清单路径（'/<路径>'，sparse 语义下即恰好这些文件物化），清单外一件不落。
# DP_MAINONLY 为换行分隔的纯路径清单（解析引擎已剥指令名），逐行转 '!<路径>' 排除模式。
# 循环体不用 && 短路：空行使短路式返回 1，set -e 杀掉管道子壳，后续步骤被跳过（夹具实证）。
if [ -n "$wm_list" ]; then
  {
    while IFS= read -r _v; do
      if [ -n "$_v" ]; then printf '/%s\n' "$_v"; fi
    done < "$wm_list"
  } > "$_sv"
else
  {
    printf '/*\n'
    printf '%s\n' "$DP_MAINONLY" | while IFS= read -r _v; do
      if [ -n "$_v" ]; then printf '!%s\n' "$_v"; fi
    done
  } > "$_sv"
fi
if ! git -C "$wt_abs" sparse-checkout set --stdin < "$_sv"; then
  rm -f "$_sv"
  die1 "sparse-checkout set 失败: ${wt_abs}（栅栏未生效，请删除该 worktree 后重试）"
fi
rm -f "$_sv"
if ! git -C "$wt_abs" read-tree -mu HEAD; then
  die1 "read-tree 物化失败: ${wt_abs}（栅栏未生效，请删除该 worktree 后重试）"
fi
# 生效断言：main-only 首条路径在 worktree 内必须不在场（目录或文件皆然）。
_first=$(printf '%s' "$DP_MAINONLY" | sed -n '1p')
if [ -n "$_first" ] && [ -e "$wt_abs/$_first" ]; then
  die1 "栅栏未生效断言失败: $wt_abs/$_first 仍存在（排除模式未生效；请删除该 worktree 后重试）"
fi
# 备料单双向对账（清单有站无＝漏料、站有清单无＝多料，逐项指名并拒；建站那一刻判定）。
# 通过后把清单落该 worktree 私有 git-dir：ticket-run 的站完整性核验与 add-file 记账共用
# 同一份，不另生成第二份清单。
if [ -n "$wm_list" ]; then
  if ! wm_reconcile "$wt_abs" "$wm_list"; then
    die1 "备料单双向对账未过（差异项见上；漏料经 ticket-run add-file 补入，勿手工拖件；多余件请核对票面 scope）: ${wt_abs}（请删除该 worktree 后重试）"
  fi
  mkdir -p "$wt_gd/info" || die1 "清单落位目录创建失败: $wt_gd/info"
  cp "$wm_list" "$wt_gd/info/material-manifest" || \
    die1 "备料单落位失败: $wt_gd/info/material-manifest"
fi

printf '%s: 完成: %s（分支 %s）\n' "$prog" "$wt_abs" "$branch"
if [ -n "$wm_list" ]; then
  printf '%s: 备料单已生效——站内文件集恰为清单 %s 件（双向对账通过，清单外一件不落）：\n' \
    "$prog" "$(grep -c . "$wm_list")"
  printf '%s: 备料单持久于 %s/info/material-manifest；漏料经 ticket-run add-file 补入并记账\n' \
    "$prog" "$wt_gd"
else
  printf '%s: 栅栏已生效——以下 main-only 路径已从该 worktree 排除（物理不在场）：\n' "$prog"
  printf '%s\n' "$DP_MAINONLY" | while IFS= read -r _v; do
    if [ -n "$_v" ]; then printf '%s:   !%s\n' "$prog" "$_v"; fi
  done
fi
printf '%s: 排除清单持久于 %s/info/sparse-checkout（随 worktree 删除一并消失）\n' "$prog" "$wt_gd"
printf '%s: 依赖未准备（本命令只创建 worktree，不安装依赖；禁符号链接共享）:\n' "$prog"
_deps_script=$(CDPATH='' cd "$(dirname "$0")" && pwd)/worktree-deps.sh
if [ -f "$_deps_script" ]; then
  printf '%s:   npm 仓库请在该站独立准备: sh %s %s\n' "$prog" "$_deps_script" "$wt_abs"
else
  printf '%s:   本安装未随附依赖准备入口（worktree-deps.sh 不在场），请在站内自行准备依赖\n' "$prog"
fi
exit 0

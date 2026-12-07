#!/bin/sh
# Input: 子命令与参数（open/take/flip/close/authorize/ledger/flip-index）与三个票务面载体（index.json 真相源、README 票表生成块、changes.jsonl 账本）。
# Output: 票务面写入——index.json 唯一写入方（写索引→投影再生→--check 收尾链全仓仅本件）；open 两档门（planned/ready）、take/flip 领取与收口门（证据门＋谓词复跑）、close/flip-index 收口；changes.jsonl 行型参照 references/schemas/ledger-row.schema.json。
# Pos: 协调层票务运维单入口（行为基线＝discipline §6 零写入三段式与 project §12.5 承载注记）；fail-closed 校验先于写入；运行时依赖只认安装闭包。

# 用法、数据契约与退出码见同目录 README.md；索引为唯一可变状态真相源，状态写入只经本件。

# ---- 路径常量区（值翻 rules/facts 新形态；记录路径不再手写字面量，
#      索引／issues-README／账本三类统一经 record-store 路径表解析——字面量只在该 module）----
progress_current_rel='facts/requirements/tickets/progress-current.md'
scripts_dir_rel='rules/implementation/scripts'

set -eu
set -f  # 关闭文件名展开：脚本不依赖 glob

# Source common helper functions（die 兜底副本清零，统一 source common-helpers.sh）
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  printf 'ticket-ops: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

# 记录写入 module：记录路径表与三个写动词的唯一来源；缺失即 fail-closed
load_module "$(dirname "$0")/record-store.sh" '记录写入 module 缺失'

# 同进程函数体：保住记录锁窗口与锁令牌继承语义（锁区间仍覆盖预检读取到投影收尾），


actual_time_check() {
  # flip 收口硬拦：task 票 flip 至 done 时点，JSON 本体
  # 须含 actual_time 字段且非空（净工时口径，strip 后非空；schema 同款非空口径），缺项
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——flip actual_time 收口校验无法执行（fail-closed；票 100 起为 flip 校验依赖）'
  [ -r "${ticket_file}" ] || \
    die1 "票 ${id} 收口缺 actual_time：票本体不可读: ${ticket_file}（flip 校验须先读本票本体核 actual_time——票 100）"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  # 收口硬拦判据由唯一 JSON 引擎承载
  python3 "${_engine}" ticket-check close "${ticket_file}" "${id}"
}


audit_gate() {
  # $1=入口名（close|flip|flip-index）：done 收口前调同目录 ticket-audit.sh
  # --operation merge，只认 conformant（exit 0）；nonconformant/unknown（exit 1）即
  _ag_entry=$1
  _ag_kind='task'
  if [ -r "${ticket_file}" ] && [ -f "${_engine}" ]; then
    _ag_kind=$(python3 "${_engine}" json get "${ticket_file}" kind 2>/dev/null) || _ag_kind='task'
  fi
  if [ "${_ag_kind}" = 'request' ]; then
    printf 'ticket-ops: 证据门: %s request 票沿用豁免（kind=request；不要求审查证据）\n' "${_ag_entry}"
    return 0
  fi
  [ -n "${audit_cmd}" ] || die1 "证据审计引擎 ticket-audit.sh 不可用（同目录与 PATH 均未找到）——${_ag_entry} 至 done 预检停止：done 只认 ticket-audit --operation merge 的 conformant 判定（票 237），将 ticket-audit.sh 落位后重跑；未产生任何写入"
  # 显式允许集：done 面的合法后置写面＝记录载体（索引与投影＋本票票体
  # 的 checkpoint.commit）＋票面声明的 Review Checkpoint；仅逐条显式传入，默认仍只认
  _ag_cp=$(review_checkpoint_allow_after "${id}" "${_engine}" "${ticket_file}")
  _ag_ticket_rel="${issues_dir_rel}/${id}.json"
  _ag_rc=0
  _ag_out=''
  if [ -n "${_ag_cp}" ]; then
    _ag_out=$(sh "${audit_cmd}" "${nn}" --repo "${repo_root}" --operation merge \
      --allow-after "${issues_index_rel}" \
      --allow-after "${progress_current_rel}" \
      --allow-after 'facts/project/changes.jsonl' \
      --allow-after 'facts/requirements/tickets/README.md' \
      --allow-after "${_ag_ticket_rel}" \
      --allow-after "${_ag_cp}") || _ag_rc=$?
  else
    _ag_out=$(sh "${audit_cmd}" "${nn}" --repo "${repo_root}" --operation merge \
      --allow-after "${issues_index_rel}" \
      --allow-after "${progress_current_rel}" \
      --allow-after 'facts/project/changes.jsonl' \
      --allow-after 'facts/requirements/tickets/README.md' \
      --allow-after "${_ag_ticket_rel}") || _ag_rc=$?
  fi
  [ -z "${_ag_out}" ] || printf '%s\n' "${_ag_out}"
  # 四条收口路径同口径：审计输出须带残余门判定行，否则定位到的引擎版本缺 findings 残余硬出口门。
  _ag_residual=0
  case ${_ag_out} in
    *'ticket-audit: 残余门: 放行'*|*'ticket-audit: 残余门: 祖父放行'*) _ag_residual=1 ;;
  esac
  case ${_ag_rc} in
    0)
      [ "${_ag_residual}" -eq 1 ] || \
        die1 "decision-required: ${_ag_entry} 至 done 拒绝——定位到的 ticket-audit.sh 未输出残余门判定行（引擎版本不含 findings 残余硬出口门；close／flip／flip-index／ticket-audit 四条收口路径不得只改其一）；零写入，换用同版本引擎后重跑"
      printf 'ticket-ops: 证据门: %s 放行（ticket-audit --operation merge conformant）\n' "${_ag_entry}"
      ;;
    2)
      die2 "证据审计引擎用法/环境错误（exit 2）——${_ag_entry} 至 done 预检停止，未产生任何写入"
      ;;
    *)
      die1 "decision-required: ${_ag_entry} 至 done 要求票 ${id} 的审查证据判 conformant（ticket-audit --operation merge exit ${_ag_rc}）——证据缺失/未提交/提交后改动/diff 失配/身份或策略不可核验一律拒绝；零写入，补齐已提交证据与审计策略后重跑"
      ;;
  esac
  return 0
}


blocked_by_check() {
  # take 领取预检（fail-closed 零写入）：task 票本体 blocked_by 数组逐项核对索引——每个
  # 被依赖票 id 须在索引中登记（存在性）且 status=done（完成性，索引为状态真相源）；
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——take blocked_by 完整性预检无法执行（fail-closed）'
  [ -r "${ticket_file}" ] || \
    die1 "票 ${id} 领取预检失败：票本体不可读: ${ticket_file}（blocked_by 完整性门须读本票声明的被依赖票清单）"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  # 领取完整性门判据由唯一 JSON 引擎承载
  python3 "${_engine}" ticket-check deps "${ticket_file}" "${index_file}" "${id}"
}

issues_index_rel=$(record_path index)
issues_readme_rel=$(record_path tickets-readme)
issues_dir_rel=$(dirname -- "$(record_path index)")

NL='
'
TAB=$(printf '\t')

usage() {
  cat <<'USAGE'
用法: sh rules/implementation/scripts/ticket-ops.sh [repo-root] <command> [options]
参数:
  repo-root      仓库根目录；缺省取脚本所在目录的上一级。
  --break-stale-lock  仅在遇到陈旧锁时显式夺锁（等价 RECORD_LOCK_BREAK_STALE=1）；
                      缺省只诊断不夺锁，等待超时即 exit 1。可出现在任意选项位置。
命令:
  open           开票（票 328 起分两档，缺省计划路径）：先过新票本体分档校验
                 （facts/requirements/tickets/<id>.json 须已落位），再写索引条目＋账本
                 追加行；README 票表生成块与现役投影由生成器从索引重算（本件不追加行，
                 票 277），收尾投影再生＋--check＋票表生成块 --check-readme。
                   ①计划路径 --status planned（缺省）：planned 档轻门——只断言五面在场
                     非空（目标 goal／缘由 priority_reason／范围提示 scope／完成口径
                     acceptance 或 verification／依据 context 或 origin），零门禁：不跑
                     schema 全量必填、不查七维 profile reason／user_stories／dispatch／
                     verification 形态——先把事排成卡，只作文件记忆、不计入待办前沿；
                     索引新条目 status=planned。
                   ②授权路径 --status ready：ready 档重门——ticket-record.schema.json
                     全量校验（type/pattern/enum/oneOf/additionalProperties 与条件
                     required 依 schema 执行，票 152，非空断言同前，票 79）＋新 task 七维
                     profile reason（恰七键 D/B/I/U/S/M/O 逐键非空，见 schema 与
                     complexity-profile.md §2.2）＋user_stories＋结构化 verification 约等
                     （与原 open 逐字同口径）；索引新条目 status=ready。
                  缺本体或分档校验不过即 fail-closed 零写入；空索引 {"issues": []} 可就地
                  展开落首条目。
                   幂等：同一 id 已在索引且状态＝本次目标状态（planned/ready）时走幂等重放
                   ——只补齐账本行、投影与票表生成块后 exit 0，不重写索引、不重复落账本行；
                  索引已是其他状态即 exit 1 冲突（planned→ready 走 authorize，其余改状态
                  走 flip），零写入。
                 选项（前四必选，另有可选 --status）:
                   --id <NN-slug>            票 id（^[0-9]{2,}-[a-z0-9-]+$；须不在索引中且 NN 段未被
                             占用——同 NN 异 slug 撞号拒开，票 77）
                   --complexity <C0-C3>      复杂度档位
                    --title <text>            票标题（开票契约字段；票表功能列改由票本体
                                              title 派生，票 277；不得含竖线/反引号/
                                              换行/制表符）
                   --ledger-line <json>      完整 JSONL 账本行（键序 date,kind,scope,
                                             decision,evidence_ref 五键必备＋按 kind 条件
                                             键，票 81：lesson 必带第六键 promoted_to（枚
                                             举 新票/rules/sop/validator/test/none），replan
                                             必带 replan_original/replan_replacement/
                                             replan_undone（布尔）；行型键集/键序/值域适
                                             用表文档参照＝agent-up 公开包 references/
                                             schemas/ledger-row.schema.json；紧凑或带空
                                             格 JSONL 均可；脚本只校验后追加，不代生成
                                             散文；字符串值不得内嵌引号或反斜杠）
                   [--blocked-by <id,id>]    逗号分隔 blocker id（缺省空数组）
                   [--status planned|ready]  open 目标档（缺省 planned＝计划路径；ready＝
                              授权路径，重门口径同 authorize 的 ready 档）
                   [--fill-standard-boundaries]  ready 路径专用：票本体已有 boundaries 对象时
                              核标准边界，缺项默认 exit 1 零写入并逐项指名；带本开关则把
                              缺失项并入 boundaries.may_change（去重保序）后继续
  authorize      授权开工（票 328）：--id --status ready --ledger-line 三项必选，--status
                 须为 ready；索引现状态须为 planned（否则 exit 1 冲突，零写入）。planned
                 档五面为就地门槛（缺项或全空即 exit 1 并保持 planned），ready 档重门与
                 open 授权路径同口径（schema 全量＋七维 profile reason＋user_stories＋
                 verification 约等），任一不过即 exit 1 且索引保持 planned、零写入；带
                 boundaries 对象的两段式票另核标准边界（缺项逐项指名并零写入；可加
                 --fill-standard-boundaries 并入 may_change 后继续）；通过即索引
                 planned→ready＋账本追加行＋投影再生＋--check＋--check-readme。
  patch          就地补齐/修订票本体字段（升格前重档字段的唯一写入入口，也是计划记忆面修订入口）：
                 --id <NN-slug> --field <dotted.path>=<json-value>（可重复，至少一项）。
                 前置：索引条目须为 planned（ready 及以上已授权，码面修改归开票前审阅）。
                 值＝合法 JSON（字符串带引号原样传入，如 --field 'complexity="C1"'）；
                 键路径点分（如 'profile_reason.D="why"'）。
                 合同字段白名单（唯一放行面，与 ticket-record.schema.json 对齐）：
                   需求面 goal / scope / out_of_scope / forbidden / acceptance / verification /
                   context / origin / risks / constraints / priority_reason / category /
                   estimated_time / user_stories / title / decision / depends_on /
                   dispatch_mode / output_contract；
                   重档面 complexity / profile / complexity_reason / blocked_by /
                   dispatch[.<stage>[.<KEY>]] / profile_reason.<D|B|I|U|S|M|O>。
                 显式禁列（任何深度）：id / kind / created_at / status / actual_time / checkpoint /
                   checkpoint_ref / record_only / lane / updated_at / x-sample / x-tier-contract
                   ——身份与阶段记录字段归各阶段执行体（C8），patch 不服务阶段记录。
                 路径段禁数字下标（数组不可伪造成对象）；写入后复核顶层 id 未变、且仍过读取面
                 schema 校验；任一不过即 exit 1 decision-required、锁内零写入（索引/账本零改动）。
                 不落账本行、不要求 --ledger-line；收尾投影再生＋--check（幂等核对）。
                 三步串行：open（缺省 planned）落最小五面卡 → patch 补齐重档字段 → authorize
                 升为 ready；回退同理：flip ready|in_progress → planned 后再 patch、再 authorize。
                 选项：--id（必选）、--field（必选，可重复）；不得携带 --status/--complexity/
                 --title/--blocked-by/--updated-at（状态迁移走 flip/authorize）。
  take           领取：--id --status --ledger-line 三项必选；--status 须为 in_progress。
                 领取预检（blocked_by 完整性门）：task 票本体 blocked_by 逐项须在索引
                 登记且 status=done，缺失（索引零命中）或未完成即 exit 1 指名 blocker
                 id 与其状态（fail-closed 零写入）；request 票无 blocked_by 不校验。
  flip           收口/状态翻转：--id --status --ledger-line 三项必选；--status 为状态机
                 任意合法值（planned|ready|in_progress|blocked|review_ready|review_pass|
                  review_fail|done|superseded）。目标 planned 只接受两条合法来源：
                  ready（重规划退回）与 in_progress（开工后回退重排，且本轮须未进入过审查面）；
                  审查面来源链按三源合一核对（历史×工作区现态×账本，任一出现
                  review_ready|review_pass|review_fail 即拒收，报文指出命中源；索引未跟踪且非 Git、
                  三源均不可判才 fail-closed）；blocked 须先解阻、review_* 须先收口、
                  done|superseded 属终态历史（走 superseded 后开新卡）；非 planned 目标不涉此门，
                  既有八值语义逐字不变。task 票 flip 至 done 的收口硬拦（票 100）：
                 本票 JSON 本体（facts/requirements/tickets/<id>.json）须含 actual_time
                 字段且非空（净工时口径，会话段累计减中断段），缺项或空白即 exit 1 指名
                 票 id 与缺项（fail-closed 零写入）；非 done 翻转不要求 actual_time；
                 request 票不校验。done 另过证据门（票 237）：调同目录 ticket-audit.sh
                 --operation merge，只认 conformant；未提交、提交后改动、diff 失配、
                 unknown 一律 exit 1 报 decision-required 并零写入（不采信自报 PASS）。
                 done 另过谓词复跑门（票 319，双证之后）：票面 verification 为对象数组
                 时机械复跑同目录 verify-contract.sh，全部 PASS 才放行；失败 exit 1 报
                 decision-required 并零写入（逐条 FAIL 明细随输出）；字符串/散文存量
                 形态与无 verification 字段的票跳过复跑并输出可见跳过登记行（不静默）；
                 其余形态（schema oneOf 零命中）fail-closed 拒收。
                  take/flip 语义: 索引 id 锚点整行替换（仅改 status/updated_at 两值）→
                  账本追加行 → 投影再生＋--check＋README 票表生成块 --check-readme（票 277：
                  README 不再手工替换状态 token，由生成器派生）；仅 flip 至 done 另在取锁
                  与写入前做目录 README 两检——结构 --check（仅含生成块的 README）＋
                  生成块 --freshness，失败即 exit 1 指名 path:line 与断言且本次零写入
                  （旧格式无生成块不阻断；收口链不调 --sync）。索引排版破坏、账本行非法
                  即停止（fail-closed，写入前预检）。
  close          done 收口入口（票 237）：--id --ledger-line 两项必选，status 固定 done
                 （不得携带 --status）；写入链与证据判定与 flip 至 done 完全一致
                 （actual_time + ticket-audit --operation merge conformant 双证＋谓词
                 复跑门三证），只多
                 一个入口别名，不留自报旁路；收尾另含目录 README 两检（同 flip 至 done
                 口径：结构 --check ＋生成块 --freshness，取锁前预检、失败即 exit 1 且
                 本次零写入）；request 票沿用
                 actual_time 与证据门豁免（kind=request 不要求审查证据）。
  ledger         无票账本行入口（票 100）：--ledger-line 必选；不依赖 facts/requirements/tickets/index.json
                 条目 id，账本行形状校验与落行由唯一写入方 ledger-append.sh 承载（票 228
                 F7），通过后向 facts/project/changes.jsonl 追加该行；不触索引/README/票文件/投影
                 （C0 修正类免建票收口经此落账本行，决策 4）。
  flip-index     索引单写代理（票 228 F1/F2，快道收尾 lane-commit 专用）：--id --status
                 --updated-at 三项必选（--status 为状态机裸值，词表含 planned，回退迁入
                 方向门与 flip 同口径——只放行 ready→planned；--updated-at 为 ISO 8601
                 YYYY-MM-DDTHH:MM[:SS]）；索引 id 锚点整行替换（仅改 status/updated_at
                  两值）→ 投影再生＋--check＋README 票表生成块 --check-readme（票 277：
                  状态列由索引派生，本件不手写）；不触账本/票本体，不得携带 --ledger-line。目标
                 task 票 done 同过 actual_time＋证据门双证＋谓词复跑门三证（票 237/319）；
                 收尾另经目录
                 README 结构 --check／生成块 --freshness 两检（取锁前预检，同 close
                 口径；票 266）；request
                 票沿用两项豁免（kind=request 不要求审查证据）。
  -h / --help    打印本用法。
退出码: 0 全部完成；1 fail-closed（校验/锚点/收尾核对不过，已写部分如实报告；并发写锁
        等待超时＝并发冲突，零写入，重跑同一命令即收敛；open 目标状态与索引现状不符即
        冲突拒绝（票 328：planned/ready 分档，planned→ready 走 authorize）；authorize
        前置不满足或 ready 档拒收亦 exit 1 且索引保持 planned；done 缺证据即
        decision-required）；2 用法或环境错误（含未知
        TICKET_OPS_FAULT 注入点）；
        70 故障注入点命中（TICKET_OPS_FAULT，崩溃恢复测试用；该写点已完整落盘）。
环境变量: TICKET_OPS_LOCK_TIMEOUT  写锁等待上限秒数（缺省 20）
          TICKET_OPS_LOCK_STALE    写锁陈旧判据秒数（缺省 600；仅用于 pid 缺失时的锁龄判定，
                                   不单独授权夺锁）
          RECORD_LOCK_BREAK_STALE  设为 1 时对陈旧锁显式夺锁（等价 --break-stale-lock；
                                   未设＝只诊断不夺锁）
          RECORD_LOCK_TEST_HOLD_MS 仅测试用：持锁后延迟返回的毫秒数（未设或 0＝零开销）
          RECORD_LOCK_INHERITED／RECORD_LOCK_DIR／RECORD_LOCK_TOKEN 嵌套继承入口：由持锁
                                    父进程传入时本脚本接管同一把锁（跳过取锁与释放，锁生命
                                    周期归父进程）；标记残缺即 exit 2 fail-closed
          TICKET_OPS_FAULT         崩溃注入点 after-index-write|after-ledger-write|
                                   after-projection-write（未设＝正常路径）
互斥边界: 写锁目录由仓库根的 Git 公共目录推导（经 rev-parse 取公共目录并归一为绝对物理
          路径），主检与全部 worktree 争用同一把锁；非 Git 语境回退 $TMPDIR 并按仓库根
          物理路径派生。跨主机/跨用户不互斥。锁目录不进入版本控制跟踪面。
USAGE
}

tmp_idx=''
# patch 写点的票本体临时件也登记在此，由退出兜底统一清理——任何失败路径
# （含未来新增分支）都不会把 .tix-tmp.patch.* 留在票目录。
tmp_patch=''
cleanup() {
  if [ -n "${tmp_idx}" ]; then rm -f "${tmp_idx}"; tmp_idx=''; fi
  if [ -n "${tmp_patch}" ]; then rm -f "${tmp_patch}"; tmp_patch=''; fi
  # 按所有权释放——继承父进程锁时只清本地标记，绝不删除父锁
  record_lock_release_owned
}
trap cleanup EXIT HUP INT TERM

[ $# -ge 1 ] || { usage >&2; exit 2; }
case $1 in
  -h|--help) usage; exit 0 ;;
  open|authorize|patch|take|flip|close|ledger|flip-index)
    cmd=$1
    shift
    repo_root=''
    ;;
  *)
    repo_root=$1
    shift
    [ $# -ge 1 ] || { usage >&2; exit 2; }
    case $1 in
      open|authorize|patch|take|flip|close|ledger|flip-index) cmd=$1; shift ;;
      *) usage >&2; exit 2 ;;
    esac
    ;;
esac

# 仓库根推导统一经 resolve_repo_root（显式参数 > 落位分派两布局）
if [ -n "${repo_root}" ]; then
  _rr=$(resolve_repo_root "${repo_root}") || _rr=''
else
  _rr=$(resolve_repo_root) || _rr=''
fi
[ -n "$_rr" ] || die2 "仓库根不可用: ${repo_root:-（未传参且脚本落位非两布局，无法缺省推导）}"
repo_root=$_rr
[ -d "${repo_root}" ] || die2 "仓库根不存在: ${repo_root}"

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
# 锁初始化/继承判定后移到取锁点（record_lock_ensure），先执行只读预检——
# 早初始化会在继承形态下重置父进程传入的锁目录与令牌。

# ---- 选项解析 ----

id=''
complexity=''
title=''
ledger_line=''
blocked_by=''
status=''
updated_at=''
field_specs=''
fill_standard_boundaries=0

while [ $# -gt 0 ]; do
  case $1 in
    --id) [ $# -ge 2 ] || die2 '--id 缺值'; id=$2; shift 2 ;;
    --complexity) [ $# -ge 2 ] || die2 '--complexity 缺值'; complexity=$2; shift 2 ;;
    --title) [ $# -ge 2 ] || die2 '--title 缺值'; title=$2; shift 2 ;;
    --ledger-line) [ $# -ge 2 ] || die2 '--ledger-line 缺值'; ledger_line=$2; shift 2 ;;
    --blocked-by) [ $# -ge 2 ] || die2 '--blocked-by 缺值'; blocked_by=$2; shift 2 ;;
    --field)
      [ $# -ge 2 ] || die2 '--field 缺值'
      if [ -n "${field_specs}" ]; then field_specs="${field_specs}${NL}$2"; else field_specs=$2; fi
      shift 2 ;;
    --status) [ $# -ge 2 ] || die2 '--status 缺值'; status=$2; shift 2 ;;
    --updated-at) [ $# -ge 2 ] || die2 '--updated-at 缺值'; updated_at=$2; shift 2 ;;
    --fill-standard-boundaries) fill_standard_boundaries=1; shift ;;
    --break-stale-lock)
      RECORD_LOCK_BREAK_STALE=1
      export RECORD_LOCK_BREAK_STALE
      shift
      ;;
    *) die2 "未知参数: $1" ;;
  esac
done

# ---- 公共校验（fail-closed，先于任何写入） ----

# 票锚定命令（open/take/flip/close/flip-index）才要求 --id；ledger 无票面不依赖 id
case ${cmd} in
  open|authorize|take|flip|close|flip-index)
    case ${id} in
      '') die1 "缺少 --id" ;;
    esac
    # open 命令禁 REQ-* id 格式（2026-10-23 退役：新需求走任务票，不创建 request；
    # 存量 REQ 冻结只读，读取校验不经本门——json-validator ticket 不传 --new-ticket）
    case ${cmd}-${id} in
      open-REQ-*) die1 "REQ-* 格式 id 已退役（2026-10-23）：新需求一律走任务票 <NN>-<slug> 格式；存量 REQ 冻结只读" ;;
    esac
    printf '%s' "${id}" | LC_ALL=C grep -Eq '^[0-9]{2,}-[a-z0-9-]+$' || \
      die1 "id 不合口径（^[0-9]{2,}-[a-z0-9-]+\$）: ${id}"
    ;;
esac
# flip-index＝索引单写代理，不落账本行，不要求 --ledger-line
# patch＝票本体字段补齐，不触索引与账本，同样不要求 --ledger-line
if [ "${cmd}" != 'flip-index' ] && [ "${cmd}" != 'patch' ]; then
  case ${ledger_line} in
    '') die1 "缺少 --ledger-line" ;;
  esac
  # 账本行形状校验与落行统一由唯一写入方 ledger-append.sh 承载（
  # changes.jsonl 写入单点；此处写前预检经其 --check 零写入模式承载——校验先于票务面
  ledger_cmd=''
  if ledger_cmd=$(lc_locate ledger-append.sh); then
    case ${ledger_cmd} in
      "${script_dir}/"*) printf 'ticket-ops: 账本写入方定位: 同目录 %s\n' "${ledger_cmd}" ;;
      *) printf 'ticket-ops: 账本写入方定位: PATH %s\n' "${ledger_cmd}" ;;
    esac
  else
    die1 "账本写入方 ledger-append.sh 不可用（同目录与 PATH 均未找到）——预检停止：changes.jsonl 唯一写入方＝本脚本同目录 ledger-append.sh（票 228 F7 单写方承载），将其落位后重跑"
  fi
  sh "${ledger_cmd}" "${repo_root}" --check --ledger-line "${ledger_line}" || \
    die1 "账本行校验未过（唯一写入方 ledger-append.sh --check fail-closed，详见上方 stderr）——未产生任何写入"
fi

case ${cmd} in
  open)
    case ${complexity} in
      '') die1 "缺少 --complexity" ;;
    esac
    printf '%s' "${complexity}" | LC_ALL=C grep -Eq '^C[0-3]$' || \
      die1 "complexity 不合口径（C0-C3）: ${complexity}"
    case ${title} in
      '') die1 "缺少 --title" ;;
    esac
    case ${title} in
      *"|"*|*"\`"*|*"${NL}"*|*"${TAB}"*) die1 'title 不得含竖线、反引号、换行或制表符（README 表格单元安全）' ;;
    esac
    blocked_json=''
    if [ -n "${blocked_by}" ]; then
      rest=${blocked_by}
      while [ -n "${rest}" ]; do
        entry=${rest%%,*}
        case ${rest} in
          *,*) rest=${rest#*,} ;;
          *) rest='' ;;
        esac
        entry=$(trim "${entry}")
        printf '%s' "${entry}" | LC_ALL=C grep -Eq '^[0-9]{2,}-[a-z0-9-]+$' || \
          die1 "blocked_by 条目不合 id 口径: ${entry}"
        if [ -z "${blocked_json}" ]; then
          blocked_json="\"${entry}\""
        else
          blocked_json="${blocked_json}, \"${entry}\""
        fi
      done
    fi
    # open 按 --status 分两档，缺省 planned（计划路径/零门禁）；ready＝授权路径
    case ${status} in
      '') status='planned' ;;
      planned|ready) ;;
      *) die1 "open 的 --status 只接受 planned|ready（其余状态不可经开票设置）: ${status}" ;;
    esac
    if [ "${fill_standard_boundaries}" -eq 1 ] && [ "${status}" != 'ready' ]; then
      die2 '--fill-standard-boundaries 只在 open --status ready / authorize 上生效（planned 档零门禁不补边界）'
    fi
    [ -z "${updated_at}" ] || die2 'open 不得携带 --updated-at（开票 updated_at 由本件生成）'
    ;;
  authorize)
    # authorize＝planned→ready 唯一升格入口；复杂度/标题/blocker 开票时已定，不重录
    case ${status} in
      '') die1 'authorize 缺少 --status' ;;
      ready) ;;
      *) die1 "authorize 的 --status 须为 ready（planned→ready 升格语义；其他翻转用 flip）: ${status}" ;;
    esac
    [ -z "${complexity}" ] || die2 'authorize 不得携带 --complexity（开票时已定）'
    [ -z "${title}" ] || die2 'authorize 不得携带 --title（开票时已定）'
    [ -z "${blocked_by}" ] || die2 'authorize 不得携带 --blocked-by（开票时已定）'
    [ -z "${updated_at}" ] || die2 'authorize 不得携带 --updated-at（updated_at 由本件生成）'
    ;;
  patch)
    # 就地补齐票本体字段的唯一写入入口（升格前重档字段只能经本子命令落盘）。
    case ${field_specs} in
      '') die1 'patch 缺少 --field <dotted.path>=<json-value>（补齐从本子命令走，禁手改本体 JSON）' ;;
    esac
    [ -z "${status}" ] || die2 'patch 不得携带 --status（本子命令只改票本体字段，状态迁移走 flip/authorize）'
    [ -z "${complexity}" ] || die2 'patch 不得携带 --complexity'
    [ -z "${title}" ] || die2 'patch 不得携带 --title'
    [ -z "${blocked_by}" ] || die2 'patch 不得携带 --blocked-by'
    [ -z "${updated_at}" ] || die2 'patch 不得携带 --updated-at'
    ;;
  take|flip)
    case ${status} in
      '') die1 "缺少 --status" ;;
    esac
    # 回退通道：状态机九值含 planned（重规划退回的唯一合法迁入＝ready→planned，
    # 预检见下方「回退迁入方向门」；其余八值语义逐字不变）。
    is_status "${status}" || \
      die1 "status 不合状态机取值（裸值）: ${status}"
    if [ "${cmd}" = 'take' ] && [ "${status}" != 'in_progress' ]; then
      die1 "take 的 --status 须为 in_progress（领取语义；其他翻转用 flip）: ${status}"
    fi
    [ -z "${complexity}" ] || die2 'take/flip 不得携带 --complexity'
    [ -z "${title}" ] || die2 'take/flip 不得携带 --title'
    [ -z "${blocked_by}" ] || die2 'take/flip 不得携带 --blocked-by'
    [ -z "${updated_at}" ] || die2 'take/flip 不得携带 --updated-at（updated_at 由本件生成）'
    ;;
  close)
    [ -z "${status}" ] || die2 'close 不得携带 --status（收口状态固定 done）'
    [ -z "${complexity}" ] || die2 'close 不得携带 --complexity'
    [ -z "${title}" ] || die2 'close 不得携带 --title'
    [ -z "${blocked_by}" ] || die2 'close 不得携带 --blocked-by'
    [ -z "${updated_at}" ] || die2 'close 不得携带 --updated-at（updated_at 由本件生成）'
    status='done'
    ;;
  flip-index)
    [ -z "${ledger_line}" ] || die2 'flip-index 不得携带 --ledger-line（索引单写代理不落账本行——票 228 F1/F2）'
    [ -z "${complexity}" ] || die2 'flip-index 不得携带 --complexity'
    [ -z "${title}" ] || die2 'flip-index 不得携带 --title'
    [ -z "${blocked_by}" ] || die2 'flip-index 不得携带 --blocked-by'
    case ${status} in
      '') die1 'flip-index 缺少 --status' ;;
    esac
    # 与 flip 同词表（含 planned），回退迁入方向门在锁内预检统一执行。
    is_status "${status}" || \
      die1 "flip-index 的 --status 不合状态机取值（裸值）: ${status}"
    case ${updated_at} in
      '') die1 'flip-index 缺少 --updated-at' ;;
    esac
    printf '%s' "${updated_at}" | LC_ALL=C grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2})?$' || \
      die1 "updated_at 不合 ISO 8601 口径（YYYY-MM-DDTHH:MM[:SS]）: ${updated_at}"
    ;;
  ledger)
    [ -z "${id}" ] || die2 'ledger 不得携带 --id（无票账本行入口不依赖票 id，票 100）'
    [ -z "${status}" ] || die2 'ledger 不得携带 --status（无票面状态可翻，票 100）'
    [ -z "${complexity}" ] || die2 'ledger 不得携带 --complexity'
    [ -z "${title}" ] || die2 'ledger 不得携带 --title'
    [ -z "${blocked_by}" ] || die2 'ledger 不得携带 --blocked-by'
    ;;
esac
case ${cmd} in
  open|authorize) ;;
  *) [ "${fill_standard_boundaries}" -eq 0 ] || \
       die2 '--fill-standard-boundaries 只在 open --status ready / authorize 上生效' ;;
esac

index_file="${repo_root}/${issues_index_rel}"
readme_file="${repo_root}/${issues_readme_rel}"
# 本脚本所在目录与安装闭包根（运行时依赖只认安装闭包——脚本同目录
# json-validator.py 与 ../references/ 下的 schema/规则数据件；不读包工作树副本）。
_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
_closure_root=$(CDPATH='' cd -- "${_self_dir}/.." && pwd -P) || _closure_root="${_self_dir}/.."
_closure_hint="运行时依赖只认安装闭包（脚本同目录与 ../references/），不回退包工作树副本；缺失即安装不到位——请按 Agent Up 包 references/upgrade.md 升级或运行 scripts/install.sh 修补安装后重跑"
# 唯一 JSON 引擎定位
_engine="${_self_dir}/json-validator.py"
# 证据审计引擎定位（done 证据门；同目录优先，PATH 回退——经 lc_locate，
# 与 ledger-append 同款定位口径，落位不要求可执行位，恒经 sh 调用）
audit_cmd=''
audit_cmd=$(lc_locate ticket-audit.sh) || audit_cmd=''
# 谓词执行器定位（done 收口门机械复跑；同目录优先，PATH 回退——经 lc_locate，
# 与 ticket-audit 同款定位口径，落位不要求可执行位，恒经 sh 调用）
verify_cmd=''
verify_cmd=$(lc_locate verify-contract.sh) || verify_cmd=''
# open 本体落盘位与 schema 权威（rules/project.md §5.2 开票形态注记）。
# schema 权威只认安装闭包（本脚本邻接 references/schemas/…），不读包工作树
ticket_file="${repo_root}/${issues_dir_rel}/${id}.json"
ticket_dir="${repo_root}/${issues_dir_rel}"
schema_file="${_closure_root}/references/schemas/ticket-record.schema.json"
# dispatch 节键集权威（dispatch-contract.schema.json）自不在本件读取：开票不再
# 校验派发合同数据节（AC6），键集核对移至派发阶段消费面（contract-build.sh 渲染前自校验）。

# flip 收口硬拦载体定位（actual_time 校验用）；ledger 无票面，不要求票本体。
case ${cmd} in
  ledger) ;;
  flip-index)
    # 索引单写代理：只触索引（README 票表生成块由生成器派生），不要求票本体在位
    [ -f "${index_file}" ] || die1 "索引文件不存在: ${index_file}（票状态真相源缺失，fail-closed）"
    [ -r "${index_file}" ] || die1 "索引文件不可读: ${index_file}"
    ;;
  *)
    [ -f "${index_file}" ] || die1 "索引文件不存在: ${index_file}（票状态真相源缺失，fail-closed）"
    [ -r "${index_file}" ] || die1 "索引文件不可读: ${index_file}"
    [ -f "${readme_file}" ] || die1 "issues-README 不存在: ${readme_file}"
    [ -r "${readme_file}" ] || die1 "issues-README 不可读: ${readme_file}"
    ;;
esac

nn=${id%%-*}

# TICKET_OPS_FAULT=<point>，point ∈ after-index-write|after-ledger-write|
case ${TICKET_OPS_FAULT:-} in
  '') ;;
  after-index-write|after-ledger-write|after-projection-write) ;;
  *) die2 "未知 TICKET_OPS_FAULT 注入点: ${TICKET_OPS_FAULT}（合法值 after-index-write|after-ledger-write|after-projection-write）——未产生任何写入" ;;
esac

fault_point() {
  # $1=写点名：命中注入点即完整落盘后终止（exit 70），供崩溃恢复测试与幂等重跑验证
  [ "${TICKET_OPS_FAULT:-}" = "$1" ] || return 0
  printf 'ticket-ops: FAULT injected: %s\n' "$1" >&2
  exit 70
}

# 锁目录由仓库根的 Git 公共目录推导（跨主检与 worktree 共享），陈旧锁只诊断、显式参数


ledger_rel='facts/project/changes.jsonl'
ledger_file="${repo_root}/${ledger_rel}"

index_entry_state() {
  # 打印: absent | present <status>；排版破坏或锚点多行 exit 2（fail-closed，零写入）
  record_store_index_scan 'ticket-ops' state "${id}" "${index_file}"
}

ledger_row_exists() {
  # 账本幂等判定（仅状态操作 open/take/flip 使用；`ledger` 无票入口保持只追加）：
  # 与既有行「逐字相同」或「解析后 JSON 对象相等」即视为同一操作已落账——后者吸收
  [ -f "${ledger_file}" ] || return 1
  grep -Fqx -- "${ledger_line}" "${ledger_file}" && return 0
  command -v python3 >/dev/null 2>&1 || return 1
  python3 - "${ledger_file}" "${ledger_line}" <<'PY'
import json
import sys

path, line = sys.argv[1], sys.argv[2]
try:
    target = json.loads(line)
except ValueError:
    sys.exit(1)
with open(path, encoding='utf-8') as fh:
    for raw in fh:
        raw = raw.strip()
        if not raw:
            continue
        try:
            if json.loads(raw) == target:
                sys.exit(0)
        except ValueError:
            continue
sys.exit(1)
PY
}

# ---- done 收口谓词复跑门（第三证；函数落本件本体——单缝接线锚定 ticket-ops.sh
#      承载接线引用，三套门禁收口函数同在本件本体，抽取基线不动） ----

verify_contract_gate() {
  # $1=入口名（close|flip|flip-index）：双证（actual_time＋audit_gate）通过后、
  # 任何写入之前执行——票面 verification 为对象数组的票机械复跑同目录 verify-contract.sh，
  _vc_entry=$1
  command -v python3 >/dev/null 2>&1 || \
    die1 "python3 不可用——${_vc_entry} 至 done 谓词复跑门无法判型（fail-closed；票 319 起为 done 收口校验依赖）"
  [ -r "${ticket_file}" ] || \
    die1 "票 ${id} 谓词复跑门：票本体不可读: ${ticket_file}（复跑门须读本票 verification 形态——口径同 actual_time 收口硬拦；零写入）"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  _vc_rc=0
  _vc_verdict=$(python3 "${_engine}" ticket-check verification "${ticket_file}") || _vc_rc=$?
  if [ "${_vc_rc}" -ne 0 ]; then
    die1 "decision-required: ${_vc_entry} 至 done 谓词复跑门无法判读票 ${id} 的 verification 形态（引擎 exit ${_vc_rc}；票本体不可读或非合法 JSON）——零写入"
  fi
  case ${_vc_verdict} in
    objects-ok|objects-bad)
      [ -n "${verify_cmd}" ] || \
        die1 "谓词执行器 verify-contract.sh 不可用（同目录与 PATH 均未找到）——${_vc_entry} 至 done 预检停止：对象数组谓词须机械复跑（票 319），将 verify-contract.sh 落位后重跑；未产生任何写入"
      printf 'ticket-ops: 谓词复跑门: %s 票 %s verification 为对象数组——机械复跑 verify-contract（逐条明细见下方执行器输出）\n' "${_vc_entry}" "${id}"
      _vc_run_rc=0
      sh "${verify_cmd}" "${ticket_file}" || _vc_run_rc=$?
      if [ "${_vc_run_rc}" -ne 0 ]; then
        die1 "decision-required: ${_vc_entry} 至 done 被谓词复跑门拒收——票 ${id} 票面 verification 机械复跑未全 PASS（verify-contract exit ${_vc_run_rc}，逐条 FAIL 明细见上方执行器输出）；未产生任何写入，修复票面谓词或补齐对应证据后重跑同一命令"
      fi
      printf 'ticket-ops: 谓词复跑门: %s 放行（verify-contract 全部 PASS）\n' "${_vc_entry}"
      ;;
    string-na|string-legacy|array-strings-legacy)
      printf 'ticket-ops: 谓词复跑门: %s 票 %s verification 为字符串/散文存量形态（%s）——跳过机械复跑（存量票不卡收口门；跳过事实如实登记，不静默）\n' "${_vc_entry}" "${id}" "${_vc_verdict}"
      ;;
    missing)
      printf 'ticket-ops: 谓词复跑门: %s 票 %s 无 verification 字段（schema 不强制在场）——无对象数组谓词可复跑，跳过（如实登记）\n' "${_vc_entry}" "${id}"
      ;;
    *)
      die1 "decision-required: ${_vc_entry} 至 done 谓词复跑门拒收——票 ${id} verification 形态裁决 ${_vc_verdict} 非 schema oneOf 合法形态（null/空数组/空白串数组/混合数组/标量/对象零命中），判型按 schema 为准不自造规则；未产生任何写入"
      ;;
  esac
  return 0
}

# 适用面＝新形态票（badeclares 两段式）：防线在「票面是否带 evidence 节」——带 evidence
coverage_scope_ticket() {
  # $1=票本体：0＝新形态（须对账）；1＝存量形态（跳过并如实登记）；2＝判读失败（不可读）
  [ -r "$1" ] || return 2
  _cs_kind_rc=0
  _cs_kind=$(python3 "${_engine}" json type "$1" 'evidence' 2>/dev/null) || _cs_kind_rc=$?
  _cs_bd_rc=0
  _cs_bd=$(python3 "${_engine}" json type "$1" 'boundaries' 2>/dev/null) || _cs_bd_rc=$?
  # 引擎读失败不得落成「存量形态」静默跳过（fail-closed）：rc 3＝路径不存在（两面皆缺＝
  # 存量形态，合法跳过）；其余非零＝票本体不可读/解析失败，返回 2。
  case ${_cs_kind_rc} in 0|3) ;; *) return 2 ;; esac
  case ${_cs_bd_rc} in 0|3) ;; *) return 2 ;; esac
  # 任一面在场（object）即新形态；两面皆缺（引擎对缺失路径报 none/SM）即存量形态
  case ${_cs_kind} in
    object) return 0 ;;
  esac
  case ${_cs_bd} in
    object) return 0 ;;
  esac
  return 1
}

coverage_gate() {
  # $1=入口名（close|flip|flip-index）：done 三证之后、任何写入之前执行。
  # 改动清单＝git diff --name-only <基线> -- . ＋ git ls-files --others --exclude-standard
  _cv_entry=$1
  coverage_scope_ticket "${ticket_file}" || _cv_scope_rc=$?
  _cv_scope_rc=${_cv_scope_rc:-0}
  case ${_cv_scope_rc} in
    0) ;;
    1)
      printf 'ticket-ops: 覆盖对账门: %s 票 %s 为存量形态（无 evidence/boundaries 两节）——跳过覆盖对账（存量票零回扫，跳过事实如实登记）\n' "${_cv_entry}" "${id}"
      return 0
      ;;
    *)
      die1 "decision-required: 票 ${id} 覆盖对账门：票本体不可读、非合法 JSON 或缺引擎（ticket file=${ticket_file}）——未产生任何写入"
      ;;
  esac
  [ -n "${verify_cmd}" ] || \
    die1 "覆盖对账执行器 verify-contract.sh 不可用（同目录与 PATH 均未找到）——${_cv_entry} 预检停止：收口须按真实改动对账（票 329），落位后重跑；未产生任何写入"
  if ! command -v git >/dev/null 2>&1 || ! git -C "${repo_root}" rev-parse --git-dir >/dev/null 2>&1; then
    die1 "decision-required: ${_cv_entry} 至 done 覆盖对账不可核——当前不是 Git 仓库，拿不到真实改动清单（票 329 不允许无 diff 收口）；未产生任何写入"
  fi
  # 基线＝当前分支与主分支（main/master）的合并基。不用 HEAD：收口在 lane-commit 里发生在
  # 产品提交之后，「相对 HEAD 的 diff」恒为空，会把真实改动误判为零改动。仓内没有主分支
  _cv_top=''
  _cv_top=$(git -C "${repo_root}" rev-parse --show-toplevel 2>/dev/null) || _cv_top=''
  [ -n "${_cv_top}" ] || _cv_top=${repo_root}
  _cv_base=''
  for _cv_main in main master; do
    if (cd "${_cv_top}" && git rev-parse --verify --quiet "${_cv_main}^{commit}") >/dev/null 2>&1; then
      _cv_base=$(cd "${_cv_top}" && git merge-base HEAD "${_cv_main}" 2>/dev/null) || _cv_base=''
      break
    fi
  done
  if [ -z "${_cv_base}" ]; then
    _cv_base=$(cd "${_cv_top}" && git rev-list --max-parents=0 HEAD 2>/dev/null | tail -n 1) || _cv_base=''
  fi
  [ -n "${_cv_base}" ] || \
    die1 "decision-required: ${_cv_entry} 至 done 覆盖对账不可核（拿不到基线提交）——未产生任何写入"
  _cv_changed=$(mktemp "${TMPDIR:-/tmp}/tix-coverage.XXXXXX") || die1 '覆盖对账临时文件创建失败'
  if [ -n "${TICKET_OPS_COVERAGE_FILES:-}" ] && [ -f "${TICKET_OPS_COVERAGE_FILES}" ]; then
    # 合并后翻转语境：真实 diff 已随 merge 落进 main，HEAD 对基线不再是零改动来源；
    # 由 merge-ticket 在合并前捕获「票分支相对基线」的改动清单经本变量传入。
    cp "${TICKET_OPS_COVERAGE_FILES}" "${_cv_changed}" || { rm -f "${_cv_changed}"; die1 "${_cv_entry} 覆盖对账：继承改动清单复制失败——未产生任何写入"; }
  else
    # 改动清单＝已提交/未提交的 diff＋未跟踪新文件：新增件同属「改过的文件」，只取 diff
    # 会让新文件同时逃过覆盖门与越界门（fail-open），故一并列出。
    (cd "${_cv_top}" && { git diff --name-only "${_cv_base}" -- .; git ls-files --others --exclude-standard -- .; }) > "${_cv_changed}" 2>/dev/null || { rm -f "${_cv_changed}"; die1 "${_cv_entry} 覆盖对账：取改动清单失败（git diff/ls-files exit 非 0）——未产生任何写入"; }
  fi
  if [ ! -s "${_cv_changed}" ]; then
    # 零改动不构成「通过」：AC2 要求按真实 diff 对账，没有 diff 说明没交付或基线取错，
    # 一律 fail-closed 指名，不给出静默放行分支。
    rm -f "${_cv_changed}"
    die1 "decision-required: ${_cv_entry} 至 done 覆盖对账门：票 ${id} 相对基线 ${_cv_base} 零改动——无可对账的真实 diff（AC2 要求改过的每个文件被真实跑过的检查覆盖）；若确属纯记录收口请走 record_only 归档面，未产生任何写入"
  fi
  _cv_rc=0
  sh "${verify_cmd}" --coverage "${ticket_file}" "${_cv_changed}" || _cv_rc=$?
  rm -f "${_cv_changed}"
  if [ "${_cv_rc}" -eq 2 ]; then
    die2 "覆盖对账执行器用法/环境错误（exit 2）——${_cv_entry} 预检停止，未产生任何写入"
  fi
  if [ "${_cv_rc}" -ne 0 ]; then
    die1 "decision-required: ${_cv_entry} 至 done 被覆盖对账门拒收——票 ${id} 的真实改动未全部覆盖或越出边界（verify-contract --coverage exit ${_cv_rc}，逐条明细见上方输出；缺覆盖请补 evidence.covers，确实无法覆盖的走 uncovered_justified 并把文件路径原样写进 covers 指向的检查正文（理由须可查，票 352），越界须改回或按流程扩边界）——未产生任何写入"
  fi
  printf 'ticket-ops: 覆盖对账门: %s 放行（每个改动路径均被真实跑过的检查覆盖且不越界）\n' "${_cv_entry}"
  return 0
}

# 写法：逐条调 json-validator.py json set 得到全文临时件，全部成功后经 record_write
patch_field_allow='goal
scope
out_of_scope
forbidden
acceptance
verification
context
origin
risks
constraints
priority_reason
category
estimated_time
user_stories
title
decision
depends_on
dispatch_mode
output_contract
complexity
profile
complexity_reason
blocked_by
dispatch
dispatch=
dispatch.implementation
dispatch.review
dispatch.commit
profile_reason
profile_reason.D
profile_reason.B
profile_reason.I
profile_reason.U
profile_reason.S
profile_reason.M
profile_reason.O
intent
intent=
intent.goal
intent.why
intent.design
intent.decisions
boundaries
boundaries=
boundaries.must_change
boundaries.may_change
boundaries.wont_do
boundaries.forbidden
boundaries.budget
evidence
evidence=
evidence.covers
evidence.uncovered_justified'
patch_field_deny='id
kind
created_at
status
actual_time
checkpoint
checkpoint_ref
record_only
x-sample
x-tier-contract
lane
updated_at'

patch_field_check() {
  # $1=--field 规格；按合同字段白名单校验（唯一放行面），不合即 die1（锁内零写入）。
  # 规则：顶层键 ∈ 白名单；禁列按前缀拦截（任何深度）；路径段禁纯数字（数组伪造为对象）；
  _pc_spec=$1
  case ${_pc_spec} in
    *=*) ;;
    *) die1 "patch --field 须为 <dotted.path>=<json-value>: ${_pc_spec}" ;;
  esac
  _pc_path=${_pc_spec%%=*}
  case ${_pc_path} in
    ''|.*|*.) die1 "decision-required: patch 键路径不合口径（空段/首尾点）: ${_pc_path}——未产生任何写入" ;;
  esac
  _pc_top=${_pc_path%%.*}
  _pc_deny=0
  _pc_rest_d=${patch_field_deny}
  while [ -n "${_pc_rest_d}" ]; do
    _pc_dent=${_pc_rest_d%%"${NL}"*}
    case ${_pc_rest_d} in *"${NL}"*) _pc_rest_d=${_pc_rest_d#*"${NL}"} ;; *) _pc_rest_d='' ;; esac
    [ -n "${_pc_dent}" ] || continue
    case ${_pc_path} in
      "${_pc_dent}"|"${_pc_dent}".*) _pc_deny=1 ;;
    esac
  done
  if [ "${_pc_deny}" -eq 1 ]; then
    die1 "decision-required: patch 拒收键 ${_pc_path}——该字段属禁列（id/kind/created_at/status/actual_time/checkpoint*/record_only/x-*/lane/updated_at 等身份或阶段记录字段）；patch 只服务计划记忆与需求面字段的就地修订，阶段字段归各阶段执行体（C8），未产生任何写入"
  fi
  # 路径段禁纯数字（防 scope.0 把数组伪造成对象）
  _pc_rest_p=${_pc_path}
  _pc_oldifs=$IFS
  IFS='.'
  for _pc_seg in ${_pc_path}; do
    case ${_pc_seg} in
      ''|*[!0-9]*) ;;
      *) IFS=$_pc_oldifs; die1 "decision-required: patch 键路径禁数字下标（数组不可伪造成对象）: ${_pc_path}——未产生任何写入" ;;
    esac
  done
  IFS=$_pc_oldifs
  _pc_ok=0
  _pc_rest_a=${patch_field_allow}
  while [ -n "${_pc_rest_a}" ]; do
    _pc_ent=${_pc_rest_a%%"${NL}"*}
    case ${_pc_rest_a} in *"${NL}"*) _pc_rest_a=${_pc_rest_a#*"${NL}"} ;; *) _pc_rest_a='' ;; esac
    [ -n "${_pc_ent}" ] || continue
    case ${_pc_path} in
      "${_pc_ent}") _pc_ok=1 ;;
      dispatch.*) _pc_ok=1 ;;
    esac
  done
  if [ "${_pc_ok}" -eq 0 ]; then
    die1 "decision-required: patch 拒收键 ${_pc_path}——不在合同字段白名单" \
         "（按读取面 schema 字段：需求面 goal/scope/acceptance/verification/context/origin 等，重档面 complexity/profile/profile_reason 七维/user_stories/dispatch 等）" \
         "；见 usage 的 patch 白名单节，未产生任何写入"
  fi
}

patch_id_guard() {
  # 写入后复核：顶层 id 未变（防路径穿越改身份）。$1=写后临时件 $2=写前 id
  _pg_after=$(python3 "${_engine}" json get "$1" id 2>/dev/null) || _pg_after=''
  [ "${_pg_after}" = "$2" ] || die1 "decision-required: patch 写后复核失败——顶层 id 由 ${2} 变为 ${_pg_after:-<缺失>}，拒绝落盘（未产生任何写入）"
}

transition_guard() {
  # $1=入口 $2=当前状态（present <s> 或空） $3=目标状态
  _tg_entry=$1
  _tg_state=${2#present }
  _tg_to=$3
  [ -n "$_tg_state" ] || return 0
  case ${_tg_state} in
    done|superseded)
      [ "$_tg_to" = "$_tg_state" ] && return 0
      die1 "decision-required: ${_tg_entry} 拒收 ${_tg_state} → ${_tg_to}——done/superseded 属终态历史，无出边（走 superseded 后开新卡）；本次未产生任何写入"
      ;;
  esac
  return 0
}

index_review_chain_check() {
  # 审查面来源链核验。
  # 只看「该票是否曾进入审查面（review_ready|review_pass|review_fail）」，任一命中即拒收。
  _ir_git=0
  _ir_untracked=0
  _ir_src=''
  if command -v git >/dev/null 2>&1 && git -C "${repo_root}" rev-parse --git-dir >/dev/null 2>&1; then
    _ir_git=1
    if ! git -C "${repo_root}" ls-files --error-unmatch -- "${issues_index_rel}" >/dev/null 2>&1; then
      _ir_untracked=1
    fi

    _ir_uniq=''
    for _ir_c in $(git -C "${repo_root}" log --format=%H -- "${issues_index_rel}" 2>/dev/null); do
      _h=$(git -C "${repo_root}" rev-parse "${_ir_c}:${issues_index_rel}" 2>/dev/null) || continue
      # 按 blob 去重（POSIX：换行分隔清单 + grep -Fxq 整行精确匹配；case 通配在引号内
      # 的 * 是字面量，旧写法永不匹配＝去重从未生效，SC2195）
      if [ -n "${_ir_uniq}" ] && printf '%s\n' "${_ir_uniq}" | grep -Fxq -- "${_h}"; then
        continue
      fi
      if [ -n "${_ir_uniq}" ]; then
        _ir_uniq="${_ir_uniq}
${_h}"
      else
        _ir_uniq="${_h}"
      fi
      git -C "${repo_root}" show "${_ir_c}:${issues_index_rel}" 2>/dev/null \
        | IR_ID=${id} awk 'index($0, "\"id\": \"" ENVIRON["IR_ID"] "\"") > 0 { print }' \
        | grep -Eq 'review_ready|review_pass|review_fail' && { _ir_src='历史'; return 1; }
    done
  fi
  _ir_state=$(index_entry_state) || _ir_state=''
  case ${_ir_state} in
    'present review_ready'|'present review_pass'|'present review_fail')
      _ir_src='工作区现态'
      return 1
      ;;
  esac
  _ir_ledger="${repo_root}/$(record_path changes)"
  _ir_row_seen=0
  if [ -f "${_ir_ledger}" ]; then
    _ir_rows=$(IR_ID=${id} IR_SELF=${ledger_line} awk '
      BEGIN { self = ENVIRON["IR_SELF"]; id = ENVIRON["IR_ID"] }
      function id_hit(line,    off, rest, p, i, pre, post) {
        rest = line; off = 0
        while ((i = index(rest, id)) > 0) {
          p = off + i
          pre = (p == 1) ? "" : substr(line, p - 1, 1)
          post = substr(line, p + length(id))
          # 边界按 id 组成字符判定：冒号/括号/全角标点等分隔符合法，紧跟 id 组成
          # 字符（如 12-trap2、12-trapX）仍是别的 id，不得误命中。
          if (pre !~ /[0-9A-Za-z-]/ && (post == "" || post !~ /^[0-9A-Za-z_-]/)) return 1
          rest = substr(rest, i + 1); off = p
        }
        return 0
      }
      { if (self != "" && $0 == self) next; if (id_hit($0)) print }
    ' "${_ir_ledger}" 2>/dev/null) || _ir_rows=''
    [ -n "${_ir_rows}" ] && _ir_row_seen=1
    printf '%s\n' "${_ir_rows}" | grep -Eq 'review_ready|review_pass|review_fail' && { _ir_src='账本'; return 1; }
  fi
  # 未跟踪索引：若账本里连该票的行都没有（现态/账本均不可判）即 fail-closed；
  # 否则账本信号已核（命中即拒收），按 R6 不变式放行正常路径。
  if [ "${_ir_untracked}" -eq 1 ] && [ "${_ir_row_seen}" -eq 0 ]; then return 2; fi
  return 0
}

patch_write_fields() {
  # 合同字段白名单校验 + 票本体同目录临时件 + record_write 原子替换。
  # 逐条 spec 先过 patch_field_check（白名单/禁列/禁数字下标），再过 json set（唯一 JSON 引擎
  _pw_rest=${field_specs}
  while [ -n "${_pw_rest}" ]; do
    case ${_pw_rest} in
      *"${NL}"*) _pw_spec=${_pw_rest%%"${NL}"*}; _pw_rest=${_pw_rest#*"${NL}"} ;;
      *) _pw_spec=${_pw_rest}; _pw_rest='' ;;
    esac
    [ -n "${_pw_spec}" ] || continue
    patch_field_check "${_pw_spec}"
  done
  _pw_tmp=$(mktemp "${ticket_dir}/.tix-tmp.patch.XXXXXX") || die1 'patch 临时件创建失败'
  tmp_patch=${_pw_tmp}
  cp "${ticket_file}" "${_pw_tmp}" || die1 'patch 临时件初始化失败'
  _pw_before_id=$(python3 "${_engine}" json get "${ticket_file}" id 2>/dev/null) || _pw_before_id=''
  _pw_rest=${field_specs}
  while [ -n "${_pw_rest}" ]; do
    case ${_pw_rest} in
      *"${NL}"*) _pw_spec=${_pw_rest%%"${NL}"*}; _pw_rest=${_pw_rest#*"${NL}"} ;;
      *) _pw_spec=${_pw_rest}; _pw_rest='' ;;
    esac
    [ -n "${_pw_spec}" ] || continue
    _pw_path=${_pw_spec%%=*}
    _pw_val=${_pw_spec#*=}
    _pw_next=$(python3 "${_engine}" json set "${_pw_tmp}" "${_pw_path}" "${_pw_val}") || {
      rm -f "${_pw_tmp}"
      die1 "patch 字段写入未过：${_pw_spec}（键路径或 JSON 值不合法）——未产生任何写入"
    }
    printf '%s\n' "${_pw_next}" > "${_pw_tmp}" || { rm -f "${_pw_tmp}"; die1 'patch 临时件写入失败'; }
  done
  patch_id_guard "${_pw_tmp}" "${_pw_before_id}" || { rm -f "${_pw_tmp}"; exit 1; }
  [ -f "${schema_file}" ] || { rm -f "${_pw_tmp}"; die1 "ticket-record.schema.json 不存在（安装闭包缺失）: ${schema_file}"; }
  # 复核闸门按写前票面档位选：写前已过 ready 档（--new-ticket）的票写后仍按 ready 档核；
  # 五面计划卡（写前只过 planned 档）写后按 planned 轻门核——不因补丁把计划卡误判为「破坏卡面」。
  _pw_check_gate=--plan-ticket
  python3 "${_engine}" ticket "${schema_file}" "${ticket_file}" --new-ticket >/dev/null 2>&1 && _pw_check_gate=--new-ticket
  python3 "${_engine}" ticket "${schema_file}" "${_pw_tmp}" "${_pw_check_gate}" >/dev/null 2>&1 || {
    rm -f "${_pw_tmp}"
    die1 'decision-required: patch 写后复核未过——票本体未通过读取面 schema 校验（补丁值破坏卡面结构），未产生任何写入'
  }
  record_write "${repo_root}" "ticket:${id}" "${_pw_tmp}"
  rm -f "${_pw_tmp}"
}


index_check() {
  # $1=open|flip；open 要求 id 零命中（可新增），其余要求恰 1 命中（可替换）
  record_store_index_scan 'ticket-ops' "$1" "${id}" "${index_file}"
}

index_nn_check() {
  # open 预检：NN 段唯一性查重——账本 renumber-70-72 实录缺口：open 只查全 id
  # （slug 查重），同 NN 异 slug 撞号漏拦，到 take 的 README 锚点预检才兜底。此处开票即拒：
  IDX_NN=${nn} IDX_ID=${id} awk '
    BEGIN {
      target = ENVIRON["IDX_NN"]
      tid = ENVIRON["IDX_ID"]
      head = "\"id\": \""
      hlen = length(head)
      m = 0
    }
    index($0, head) > 0 {
      p = index($0, head) + hlen
      rest = substr($0, p)
      q = index(rest, "\"")
      if (q <= 1) next
      eid = substr(rest, 1, q - 1)
      if (eid == tid) next
      if (eid !~ /^[0-9][0-9]+-/) next
      enn = substr(eid, 1, index(eid, "-") - 1)
      if (enn == target) { m++; occ[m] = eid }
    }
    END {
      if (m > 0) {
        list = occ[1]
        for (i = 2; i <= m; i++) list = list ", " occ[i]
        printf "ticket-ops: FAIL: 票号段已被占用（同 NN 异 slug 撞号，open 拒开；先改号或按让号流程处理）: NN %s 已占 id → %s\n", target, list > "/dev/stderr"
        exit 1
      }
      exit 0
    }
  ' "${index_file}"
}

planned_tier_check() {
  # planned 档轻门：计划路径 open（--status planned）专属预检——只断言五面在
  # 场非空（目标 goal／缘由 priority_reason／范围提示 scope／完成口径 acceptance 或
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——planned 档校验无法执行（fail-closed；票 328 起为本体校验依赖）'
  [ -f "${schema_file}" ] || \
    die1 "ticket-record.schema.json 不存在（安装闭包缺失）: ${schema_file}——${_closure_hint}（planned 档校验 fail-closed）"
  [ -r "${schema_file}" ] || die1 "schema 文件不可读: ${schema_file}"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  python3 "${_engine}" ticket "${schema_file}" "${ticket_file}" "${1:-}" || \
    die1 "票本体 planned 档校验未过（五面：目标/缘由/范围提示/完成口径/依据，详见上方 stderr）"
  # planned 档同拒 --suite all（成本门从计划卡源头生效；ready/authorize 拦截语义不变）；
  # 只扫在场 verification 的整串文本，所有合法形态一致拦截，缺省仍放行（零门禁不变）。
  _pt_v_rc=0
  _pt_v=$(python3 "${_engine}" json get "${ticket_file}" verification 2>/dev/null) || \
    _pt_v_rc=$?
  if [ "${_pt_v_rc}" -eq 0 ] && \
    printf '%s\n' "${_pt_v}" | grep -qF -- '--suite all'; then
    die1 "票本体 planned 档校验未过：verification 含 --suite all（全量只在收口 verify-full 跑一次；改用 --suite verify 或点名套件）"
  fi
}

ticket_body_check() {
  # open 授权路径（--status ready）与 authorize 共用的 ready 档预检：新票 JSON
  # 本体过 ticket-record.schema.json 校验＋理由非空断言——全量执行 schema 约束
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——open 本体 schema 校验无法执行（fail-closed；票 79 起为本体校验依赖）'
  [ -f "${ticket_file}" ] || \
    die1 "新票本体不存在: ${issues_dir_rel}/${id}.json——票 79 起 open 须先落位过 schema 的票 JSON 本体再开票"
  [ -r "${ticket_file}" ] || die1 "新票本体不可读: ${ticket_file}"
  [ -f "${schema_file}" ] || \
    die1 "ticket-record.schema.json 不存在（安装闭包缺失）: ${schema_file}——${_closure_hint}（open 本体校验 fail-closed；schema 权威＝Agent Up 包内 references/schemas/ticket-record.schema.json，rules/project.md §5.2 条件产物触发矩阵）"
  [ -r "${schema_file}" ] || die1 "schema 文件不可读: ${schema_file}"

  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"

  # schema 校验由唯一 JSON 引擎 json-validator.py 承载（原内嵌
  # python heredoc 收敛改调 ticket-check open-body；207 交付的 --new-ticket 门语义保留）。
  python3 "${_engine}" ticket "${schema_file}" "${ticket_file}" --new-ticket || \
    die1 "票本体 schema 校验未过（详见上方 stderr）"

  # id 一致性与理由非空断言
  python3 "${_engine}" ticket-check open-body "${ticket_file}" "${id}"
}


_boundary_norm_list() {
  # $1=JSON 数组紧凑串 → 逐行字符串（边界清单元素均为路径字符串；空数组零行）
  printf '%s\n' "$1" | sed -e 's/^[[:space:]]*\[[[:space:]]*//' \
    -e 's/[[:space:]]*\][[:space:]]*$//' -e 's/",[[:space:]]*"/\n/g' \
    -e 's/^"//' -e 's/"$//' | sed '/^$/d'
}

_boundary_covered() {
  # $1=标准项；stdin＝boundaries.may_change（逐行）。0＝精确命中（标准项按 id 已展开）。
  _bc_item=$1
  while IFS= read -r _bc_have; do
    [ -n "${_bc_have}" ] || continue
    [ "${_bc_have}" = "${_bc_item}" ] && return 0
  done
  return 1
}

standard_boundary_gate() {
  # ready 路径标准边界门：仅票本体已有 boundaries 对象时执行（存量无对象跳过核对，不回扫；
  # 核对面＝may_change；缺项逐项指名 exit 1 零写入，--fill-standard-boundaries 补齐后继续)。
  [ -r "${ticket_file}" ] || return 0
  _sb_kind=$(python3 "${_engine}" json type "${ticket_file}" boundaries 2>/dev/null) || _sb_kind=''
  if [ "${_sb_kind}" != 'object' ]; then
    printf 'ticket-ops: 标准边界核对: 票 %s 无 boundaries 对象（存量/夹具形态）——跳过（未写入边界），不回扫\n' "${id}"
    return 0
  fi
  _sb_may=$(python3 "${_engine}" json get "${ticket_file}" boundaries.may_change '[]' 2>/dev/null) || _sb_may='[]'
  _sb_have=$(_boundary_norm_list "${_sb_may}")
  _sb_std_all=$(standard_boundary_paths "${id}")
  _sb_missing=''
  while IFS= read -r _sb_std; do
    [ -n "${_sb_std}" ] || continue
    if ! printf '%s\n' "${_sb_have}" | _boundary_covered "${_sb_std}"; then
      _sb_missing="${_sb_missing}${_sb_std}${NL}"
    fi
  done <<EOF
${_sb_std_all}
EOF
  if [ -z "${_sb_missing}" ]; then
    printf 'ticket-ops: 标准边界核对: 票 %s 标准边界齐备\n' "${id}"
    return 0
  fi
  if [ "${fill_standard_boundaries}" -ne 1 ]; then
    printf 'ticket-ops: FAIL: 票 %s 缺标准边界（逐项，路径已按 id 展开）:\n' "${id}" >&2
    while IFS= read -r _sb_miss; do
      [ -n "${_sb_miss}" ] || continue
      printf '  缺: %s\n' "${_sb_miss}" >&2
    done <<EOF
${_sb_missing}
EOF
    printf 'ticket-ops: 补齐提示: 加 --fill-standard-boundaries 把上述缺失项并入 boundaries.may_change 后重跑（只并 may_change，不改 must_change/wont_do/forbidden）——本次未产生任何写入\n' >&2
    return 1
  fi
  # 合并：may_change 原序去重在前，缺失项按标准清单顺序追加，逐项去重（精确值，保首次）。
  _sb_merged=''
  while IFS= read -r _sb_keep; do
    [ -n "${_sb_keep}" ] || continue
    case "${NL}${_sb_merged}${NL}" in
      *"${NL}${_sb_keep}${NL}"*) ;;
      *) if [ -n "${_sb_merged}" ]; then _sb_merged="${_sb_merged}${NL}${_sb_keep}"; else _sb_merged=${_sb_keep}; fi ;;
    esac
  done <<EOF
$(_boundary_norm_list "${_sb_may}")
EOF
  while IFS= read -r _sb_miss; do
    [ -n "${_sb_miss}" ] || continue
    case "${NL}${_sb_merged}${NL}" in
      *"${NL}${_sb_miss}${NL}"*) ;;
      *) if [ -n "${_sb_merged}" ]; then _sb_merged="${_sb_merged}${NL}${_sb_miss}"; else _sb_merged=${_sb_miss}; fi ;;
    esac
  done <<EOF
${_sb_missing}
EOF
  _sb_json=''
  while IFS= read -r _sb_item; do
    [ -n "${_sb_item}" ] || continue
    if [ -n "${_sb_json}" ]; then _sb_json="${_sb_json}, "; fi
    _sb_json="${_sb_json}\"${_sb_item}\""
  done <<EOF
${_sb_merged}
EOF
  _sb_json="[${_sb_json}]"
  _sb_tmp=$(mktemp "${ticket_dir}/.tix-tmp.boundary.XXXXXX") || \
    die1 '标准边界补齐临时件创建失败——未产生任何写入'
  _sb_next=$(python3 "${_engine}" json set "${ticket_file}" boundaries.may_change "${_sb_json}") || {
    rm -f "${_sb_tmp}"
    die1 '标准边界补齐写入未过（JSON 引擎拒绝）——未产生任何写入'
  }
  printf '%s\n' "${_sb_next}" > "${_sb_tmp}" || {
    rm -f "${_sb_tmp}"
    die1 '标准边界补齐临时件写入失败——未产生任何写入'
  }
  record_write "${repo_root}" "ticket:${id}" "${_sb_tmp}"
  rm -f "${_sb_tmp}"
  printf 'ticket-ops: 标准边界已补齐: %s（缺失项并入 boundaries.may_change，去重保序）\n' "${id}"
}


# 生成器定位（收尾投影再生必需；同目录优先，PATH 回退（lc_locate）；缺失即预检停止）
# ledger不触投影面，不要求生成器在位。
gen_cmd=''
if [ "${cmd}" = 'ledger' ]; then
  :
elif gen_cmd=$(lc_locate generate-progress.sh); then
  case ${gen_cmd} in
    "${script_dir}/"*) printf 'ticket-ops: 生成器定位: 同目录 %s\n' "${gen_cmd}" ;;
    *) printf 'ticket-ops: 生成器定位: PATH %s\n' "${gen_cmd}" ;;
  esac
else
  die1 "投影生成器 generate-progress.sh 不可用（同目录与 PATH 均未找到）——预检停止：按 rules/project.md §12.5 派生载体独占写，票务面写入必须伴随投影再生；将生成器落位到本脚本同目录（${scripts_dir_rel}/）或 PATH 后重跑"
fi

# 目录 README 收口门禁定位（close 与 flip/flip-index 至 done；同目录优先，
# PATH 回退；生成器或范围规则缺失即预检停止——fail-closed，不按空范围放行）
dir_readme_gate=0
case ${cmd} in
  close) dir_readme_gate=1 ;;
  flip|flip-index)
    if [ "${status}" = 'done' ]; then dir_readme_gate=1; fi
    ;;
esac
dirmap_cmd=''
dirmap_rules=''
if [ "${dir_readme_gate}" -eq 1 ]; then
  if dirmap_cmd=$(lc_locate generate-dir-readmes.sh); then
    case ${dirmap_cmd} in
      "${script_dir}/"*) printf 'ticket-ops: 目录 README 生成器定位: 同目录 %s\n' "${dirmap_cmd}" ;;
      *) printf 'ticket-ops: 目录 README 生成器定位: PATH %s\n' "${dirmap_cmd}" ;;
    esac
  fi
  [ -n "${dirmap_cmd}" ] || \
    die1 "目录 README 生成器 generate-dir-readmes.sh 不可用（同目录与 PATH 均未找到）——预检停止：close 与 flip/flip-index 至 done 的收口前须用生成器做结构 --check 与生成块 --freshness 两检（本次零写入）；将生成器与 dir-readme.rules 落位到本脚本同目录（${scripts_dir_rel}/）或 PATH 后重跑（升级流程见 agent-up/references/upgrade.md）"
  _dmdir=$(CDPATH='' cd -- "$(dirname -- "${dirmap_cmd}")" && pwd)
  for _drc in "${_dmdir}/dir-readme.rules" \
              "${_dmdir}/../references/dir-readme.rules"; do
    if [ -f "${_drc}" ] && [ -r "${_drc}" ]; then
      dirmap_rules=${_drc}
      break
    fi
  done
  [ -n "${dirmap_rules}" ] || \
    die1 "目录 README 范围规则 dir-readme.rules 不可用（安装闭包缺失）: ${_dmdir}/dir-readme.rules 与 ${_dmdir}/../references/dir-readme.rules——${_closure_hint}；预检停止：fail-closed，不按空范围放行"
  printf 'ticket-ops: 目录 README 范围规则: %s\n' "${dirmap_rules}"
  # 项目级叠加由生成器按 --target 解析（只追加 exclude，缺省不阻断）；此处只报在场与否。
  _dr_overlay="${repo_root}/project/dir-readme.rules"
  if [ -d "${_dr_overlay}" ]; then
    die1 "目录 README 项目级叠加规则路径是目录而非文件: ${_dr_overlay}——收口停止：预检在取锁与写入前完成，本次零写入；改成只含 exclude 行的规则文件后重跑同一命令"
  fi
  if [ -f "${_dr_overlay}" ]; then
    printf 'ticket-ops: 目录 README 项目级叠加规则: %s（只追加 exclude，不覆盖包默认）\n' "${_dr_overlay}"
  else
    printf 'ticket-ops: 目录 README 项目级叠加规则: 缺省（仅包默认范围）\n'
  fi
  # 两检都在取锁与任何写入之前完成，全程只读：结构 --check（仅含生成块的 README）与
  # 生成块 --freshness。任一失败即 exit 1 且本次 close／flip 零写入；收口链不调用
  _dr_rc=0
  _dr_out=$(sh "${dirmap_cmd}" --target "${repo_root}" --rules "${dirmap_rules}" --check --blocks-only 2>&1) || _dr_rc=$?
  if [ "${_dr_rc}" -ne 0 ]; then
    printf '%s\n' "${_dr_out}" >&2
    _dr_first=$(printf '%s\n' "${_dr_out}" | sed -n '1p')
    [ -n "${_dr_first}" ] || _dr_first="--check exit ${_dr_rc}（无 stderr）"
    die1 "目录 README 结构校验未过: ${_dr_first}——收口停止：预检在取锁与写入前完成，本次零写入；按上方 file:line 修好 README 后重跑同一命令；旧格式/缺块迁移预演：sh ${dirmap_cmd} --target ${repo_root} --migrate-dry-run"
  fi
  _dr_rc=0
  _dr_out=$(sh "${dirmap_cmd}" --target "${repo_root}" --rules "${dirmap_rules}" --freshness 2>&1) || _dr_rc=$?
  if [ "${_dr_rc}" -ne 0 ]; then
    printf '%s\n' "${_dr_out}" >&2
    _dr_first=$(printf '%s\n' "${_dr_out}" | sed -n '1p')
    [ -n "${_dr_first}" ] || _dr_first="--freshness exit ${_dr_rc}（无 stderr）"
    if [ "${_dr_rc}" -eq 1 ]; then
      _dr_kind='生成块漂移'
      _dr_hint="生成块子目录表已过期（新增/删除子目录未入表）；先显式运行 sh ${dirmap_cmd} --target ${repo_root} --rules ${dirmap_rules} --sync 重建生成块、按迁移清单人工确认后提交，再重跑同一命令"
    else
      _dr_kind='生成块结构异常'
      _dr_hint='生成块未闭合／重复起始／dir 值与目录不符；按上方 file:line 修正标记后重跑同一命令'
    fi
    die1 "目录 README ${_dr_kind}: ${_dr_first}——收口停止：预检在取锁与写入前完成，本次零写入；${_dr_hint}；旧格式/缺块迁移预演：sh ${dirmap_cmd} --target ${repo_root} --migrate-dry-run"
  fi
  printf 'ticket-ops: 目录 README 收口预检通过: 结构 --check（仅含生成块）与生成块 --freshness 均只读通过；旧格式无生成块不阻断（迁移预演见 --migrate-dry-run）\n'
fi

# 继承入口：RECORD_LOCK_INHERITED=1（＋锁目录＋令牌）时接管父进程的锁，跳过
record_lock_ensure "${repo_root}"

replay=0
if [ "${cmd}" = 'open' ]; then
  # open 分两档——目标状态 ${status} 缺省 planned（计划路径/轻门）或 ready（授权
  # 路径/重门）；分档校验按目标档选，幂等重放按目标档判（只有「当前状态＝目标状态」可重放）。
  open_state=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  case ${open_state} in
    absent)
      if [ "${status}" = 'planned' ]; then
        planned_tier_check --plan-ticket || die1 "新票本体 planned 档校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入"
      else
        ticket_body_check || die1 "新票本体校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入"
        standard_boundary_gate || exit 1
      fi
      index_nn_check || die1 "NN 段预检未通过: ${issues_index_rel}——未产生任何写入"
      ;;
    'present ready')
      # 幂等：崩溃后重跑同一 open 命令即走此路径——索引已在目标状态，只补齐
      # 账本行、投影与 README 票表生成块，不重写索引、不重复落行（AC3 收敛的实现基础）。
      [ "${status}" = 'ready' ] ||
        die1 "索引条目 id 已存在且状态为 ready（open --status planned 幂等仅限目标状态 planned；计划态不得覆盖已授权票）: ${id}——未产生任何写入"
      replay=1
      printf 'ticket-ops: 幂等重放: 索引已是目标状态 ready（%s）——补齐记录面与投影，不重写索引\n' "${id}"
      ;;
    'present planned')
      # 同日重开同一张计划卡＝幂等重放；--status ready 不静默升级（升格走 authorize，
      # 免得「开票命令」变成状态迁移旁路）。
      [ "${status}" = 'planned' ] ||
        die1 "索引条目 id 已存在且状态为 planned（open --status ready 不静默升级，授权开工走 authorize）: ${id}——未产生任何写入"
      replay=1
      printf 'ticket-ops: 幂等重放: 索引已是目标状态 planned（%s）——补齐记录面与投影，不重写索引\n' "${id}"
      ;;
    'present '*)
      die1 "索引条目 id 已存在且状态为 ${open_state#present }（open 幂等仅限目标状态 planned/ready；planned→ready 走 authorize，其余改状态须走 flip）: ${id}——未产生任何写入"
      ;;
    *)
      die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
      ;;
  esac
elif [ "${cmd}" = 'patch' ]; then
  # 就地补齐票本体字段（升格前唯一写入入口）。前置：索引条目须为
  # planned（计划态才需补齐；ready 及以上已授权，码面修改归开票前审阅）。写点＝
  index_check flip || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  patch_state=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  case ${patch_state} in
    'present planned') ;;
    'present '*)
      die1 "decision-required: patch 只承接 planned 计划卡的字段补齐，票 ${id} 现状态为 ${patch_state#present }——ready 及以上的码面修改归开票前审阅或改票重开，未产生任何写入"
      ;;
    *)
      die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
      ;;
  esac
  [ -f "${ticket_file}" ] || \
    die1 "票本体不存在: ${issues_dir_rel}/${id}.json——patch 须有本体文件（零写入）"
elif [ "${cmd}" = 'ledger' ]; then
  : # 无票面：账本行形状校验已于公共段完成（票 100），无索引预检
elif [ "${cmd}" = 'authorize' ]; then
  # authorize＝planned→ready 唯一升格入口。前置：索引恰 1 行且现状态 planned；
  # 门槛两段——planned 档五面（升格前卡本身仍须承载计划记忆）＋ready 档重门（与 open
  index_check flip || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  auth_state=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  case ${auth_state} in
    'present planned') ;;
    'present ready')
      # 幂等：崩溃后重跑同一 authorize 即走此路径（只补齐记录面与投影）
      replay=1
      printf 'ticket-ops: 幂等重放: 索引已是目标状态 ready（%s）——补齐记录面与投影，不重写索引\n' "${id}"
      ;;
    'present '*)
      die1 "authorize 前置未满足：票 ${id} 现状态为 ${auth_state#present }（authorize 只升格 planned→ready；其他迁移须走 flip）——未产生任何写入"
      ;;
    *)
      die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
      ;;
  esac
  if [ "${replay}" -eq 0 ]; then
    planned_tier_check --five-face || die1 "authorize 前置未满足：票 ${id} planned 档五面不全——未产生任何写入（索引保持 planned）"
    ticket_body_check || die1 "authorize 拒收：票 ${id} ready 档校验未通过（详见上方 stderr）——未产生任何写入，索引保持 planned"
    standard_boundary_gate || exit 1
  fi
else
  index_check flip || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  _fg_state=$(index_entry_state 2>/dev/null) || _fg_state=''
  transition_guard "${cmd}" "${_fg_state}" "${status}"
  # 回退迁入方向门（flip／flip-index 共用，锁内预检、任何写入之前）。
  # 目标 planned 的合法来源（按来源链判定，而非只看当前状态）：
  if [ "${status}" = 'planned' ]; then
    _bk_state=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
    case ${_bk_state} in
      'present planned')
        # 幂等：已在 planned 视同重放（记录面与投影补齐由后续写链承担）
        ;;
      'present ready')
        printf 'ticket-ops: 回退迁入: %s 票 %s ready → planned（重规划退回）\n' "${cmd}" "${id}"
        ;;
      'present in_progress')
        _bk_rc=0
        index_review_chain_check || _bk_rc=$?
        case ${_bk_rc} in
          1)
            die1 "decision-required: ${cmd} 拒收 in_progress → planned——该票曾进入 review_ready/review_pass/review_fail（命中源：${_ir_src}；三源＝历史∪工作区现态∪账本），经 in_progress 中转回 planned 会绕过审查收据与审计窗口语义；须先显式收口（review_pass→commit→done，或 review_fail 返工重走），或标注重规划理由按弃案（superseded）开新卡——本次未产生任何写入"
            ;;
          2)
            # 按命令分派报文：flip 报「索引未被跟踪」（P3-a 文案保留）；flip-index 报三源均不可判
            if [ "${cmd}" = 'flip' ]; then
              die1 "decision-required: ${cmd} 拒收 in_progress → planned——索引 ${issues_index_rel} 未被 Git 跟踪，审查来源链无法核验（不以「无历史」当免检，fail-closed）；先把记录面纳入版本控制，或走弃案/新卡路径——本次未产生任何写入"
            else
              die1 "decision-required: ${cmd} 拒收 in_progress → planned——审查来源链无法核验（历史/现态/账本三源均不可判；不以「无历史」当免检，fail-closed）——本次未产生任何写入"
            fi
            ;;
          *)
            printf 'ticket-ops: 回退迁入: %s 票 %s in_progress → planned（来源链核验：历史∪工作区现态∪账本三源均未命中审查面；站保留不动、checkpoint.implementation 保留作记忆，next 将指路 authorize）\n' "${cmd}" "${id}"
            ;;
        esac
        ;;
      'present '*)
        die1 "decision-required: ${cmd} 拒收 ${_bk_state#present } → planned——回退通道只接受 ready 与 in_progress（且后者须本轮未进入审查面）；blocked 须先解阻、review_* 须先收口、done／superseded 属终态历史改写（走 flip superseded 后开新卡）；本次未产生任何写入"
        ;;
      *)
        die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
        ;;
    esac
  fi

  if [ "${cmd}" = 'take' ]; then
    _tk_state=$(index_entry_state 2>/dev/null) || _tk_state=''
    _tk_from=${_tk_state#present }
    case ${_tk_from} in
      ready|in_progress) ;;
      '') die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入" ;;
      *) die1 "decision-required: take 拒收 ${_tk_from} → in_progress——take 仅允许 ready|in_progress 来源；本次未产生任何写入" ;;
    esac
    blocked_by_check || die1 "blocked_by 领取预检未通过: ${issues_dir_rel}/${id}.json——未产生任何写入（blocked_by 完整性门 fail-closed）"
  fi
  # close/flip/flip-index 至 done 同一双证门；已 done 重跑＝幂等重放，跳过三证门
  # （覆盖门会因 main 已含改动判零 diff），索引/账本/投影仍由写链补齐。
  _done_replay=0
  if [ "${status}" = 'done' ]; then
    _dr_state=$(index_entry_state 2>/dev/null) || _dr_state=''
    [ "${_dr_state}" = 'present done' ] && _done_replay=1
  fi
  case ${cmd} in
    flip|close)
      if [ "${status}" = 'done' ]; then
        actual_time_check || die1 "actual_time 收口校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入（票 100 fail-closed）"
        audit_gate "${cmd}"
        verify_contract_gate "${cmd}"
        [ "${_done_replay}" -eq 1 ] || coverage_gate "${cmd}"
      fi
      ;;
    flip-index)
      if [ "${status}" = 'done' ]; then
        actual_time_check || die1 "actual_time 收口校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入（票 100 fail-closed）"
        audit_gate 'flip-index'
        verify_contract_gate 'flip-index'
        [ "${_done_replay}" -eq 1 ] || coverage_gate 'flip-index'
      fi
      ;;
  esac
  # 幂等：索引已是目标状态即跳过索引写（flip-index 由显式 --updated-at 承载，
  # 重放写同值属无害幂等，不另判）
  if [ "${cmd}" != 'flip-index' ]; then
    cur_entry=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
    if [ "${cur_entry}" = "present ${status}" ]; then
      replay=1
      printf 'ticket-ops: 幂等重放: 索引已是目标状态 %s（%s）——补齐记录面与投影，不重写索引\n' "${status}" "${id}"
    fi
  fi
fi
# 写序固定；每个写点先在同目录临时件上生成全文再 mv 原子替换（同文件系统 rename 原子：

now_ua=$(date +%Y-%m-%dT%H:%M)
index_dir=$(dirname -- "${index_file}")

if [ "${cmd}" = 'patch' ]; then
  record_lock_assert
  patch_write_fields
  record_lock_assert
  printf 'ticket-ops: 票本体字段补齐: %s/%s.json\n' "${issues_dir_rel}" "${id}"
fi
if [ "${cmd}" = 'open' ] && [ "${replay}" -eq 0 ]; then
  # 开票条目状态＝open 目标档（--status planned|ready，缺省 planned；planned 卡
  # 零门禁、不计入待办前沿），此后只经 authorize／flip 迁移。
  new_entry="    {\"id\": \"${id}\", \"status\": \"${status}\", \"complexity\": \"${complexity}\", \"blocked_by\": [${blocked_json}], \"updated_at\": \"${now_ua}\"}"
  tmp_idx=$(mktemp "${index_dir}/.tix-tmp.idx.XXXXXX")
  if grep -qF '"id": "' "${index_file}"; then
    # 常规模态：有条目行，新条目插在末条目之后（末行补逗号）
    IDX_NEW=${new_entry} awk '
      BEGIN { new = ENVIRON["IDX_NEW"] }
      {
        lines[++n] = $0
        if (index($0, "\"id\": \"") > 0) last_entry = n
        if ($0 ~ /^[[:space:]]*\][[:space:]]*$/) close_line = n
      }
      END {
        if (last_entry == 0 || close_line == 0) {
          printf "ticket-ops: FAIL: 索引条目区收口行缺失（^ ] 零命中）——拒绝插入\n" > "/dev/stderr"
          exit 1
        }
        for (i = 1; i <= n; i++) {
          if (i == last_entry) {
            line = lines[i]
            if (line !~ /,[[:space:]]*$/) sub(/$/, ",", line)
            print line
            print new
          } else {
            print lines[i]
          }
        }
        exit 0
      }
    ' "${index_file}" > "${tmp_idx}" || {
      rm -f "${tmp_idx}"; tmp_idx=''
      die1 "索引插入未通过校验: ${issues_index_rel}——未产生任何写入"
    }
  else
    # 空索引首开：{\n "issues":[]\n} 就地展开为多行数组并落首条目，
    # 不预置占位条目。
    IDX_NEW=${new_entry} awk '
      BEGIN { new = ENVIRON["IDX_NEW"] }
      {
        if (!expanded && $0 ~ /"issues"[[:space:]]*:[[:space:]]*\[[[:space:]]*\][[:space:]]*,?[[:space:]]*$/) {
          line = $0
          comma = (line ~ /,[[:space:]]*$/) ? "," : ""
          sub(/\[[[:space:]]*\][[:space:]]*,?[[:space:]]*$/, "[", line)
          print line
          print new
          print "  ]" comma
          expanded = 1
          next
        }
        print
      }
      END {
        if (!expanded) {
          printf "ticket-ops: FAIL: 空索引未找到可展开的 issues 数组（\"issues\": [] 零命中）——拒绝插入\n" > "/dev/stderr"
          exit 1
        }
        exit 0
      }
    ' "${index_file}" > "${tmp_idx}" || {
      rm -f "${tmp_idx}"; tmp_idx=''
      die1 "空索引首开插入未通过校验: ${issues_index_rel}——未产生任何写入"
    }
  fi
  record_write "${repo_root}" index "${tmp_idx}"
  rm -f "${tmp_idx}"
  tmp_idx=''
  printf "ticket-ops: 索引新增条目: ${issues_index_rel}（%s → %s，updated_at %s）\n" "${id}" "${status}" "${now_ua}"
  fault_point after-index-write
elif [ "${cmd}" != 'open' ] && [ "${cmd}" != 'ledger' ] && [ "${cmd}" != 'patch' ] && [ "${replay}" -eq 0 ]; then
  # take/flip/flip-index 共用索引单写（全仓 index.json 写入仅本件承载；
  # flip-index 的 updated_at 用显式 --updated-at 值，take/flip 由本件生成 now_ua）
  idx_ua=${now_ua}
  if [ "${cmd}" = 'flip-index' ]; then
    idx_ua=${updated_at}
  fi
  tmp_idx=$(mktemp "${index_dir}/.tix-tmp.idx.XXXXXX")
  IDX_ID=${id} IDX_STATUS=${status} IDX_UA=${idx_ua} awk '
    BEGIN {
      id = ENVIRON["IDX_ID"]; nstatus = ENVIRON["IDX_STATUS"]; nua = ENVIRON["IDX_UA"]
      anchor = "\"id\": \"" id "\""
    }
    index($0, "\"id\": \"") > 0 {
      n++
      if ($0 !~ /"status": "/ || $0 !~ /"updated_at": "/) {
        printf "ticket-ops: FAIL: 索引第 %d 行条目行缺同行的 status/updated_at 字段——拒绝单写\n", FNR > "/dev/stderr"
        bad = 1
        print
        next
      }
      if (index($0, anchor) > 0) {
        hits++
        line = $0
        sub(/"status": "[^"]*"/, "\"status\": \"" nstatus "\"", line)
        sub(/"updated_at": "[^"]*"/, "\"updated_at\": \"" nua "\"", line)
        print line
        next
      }
      print
      next
    }
    { print }
    END {
      rc = 0
      if (n == 0) { printf "ticket-ops: FAIL: 索引中未找到条目行\n" > "/dev/stderr"; rc = 1 }
      if (hits != 1) { printf "ticket-ops: FAIL: 索引条目锚点命中 %d 行（须恰 1 行）: %s\n", hits, id > "/dev/stderr"; rc = 1 }
      if (bad) rc = 1
      exit rc
    }
  ' "${index_file}" > "${tmp_idx}" || {
    rm -f "${tmp_idx}"; tmp_idx=''
    die1 "索引单写未通过校验: ${issues_index_rel}（${id}）——未产生任何写入"
  }
  record_write "${repo_root}" index "${tmp_idx}"
  rm -f "${tmp_idx}"
  tmp_idx=''
  printf "ticket-ops: 索引单写: ${issues_index_rel}（%s → %s，updated_at %s）\n" "${id}" "${status}" "${idx_ua}"
  fault_point after-index-write
fi

# 索引单写后统一经同目录 generate-progress.sh 从索引重算票表生成块（块外逐字节不动）；
if [ "${cmd}" = 'open' ] || [ "${cmd}" = 'authorize' ] || [ "${cmd}" = 'take' ] || [ "${cmd}" = 'flip' ] || [ "${cmd}" = 'close' ]; then
  if ledger_row_exists; then
    printf 'ticket-ops: 账本行已在场（幂等跳过追加）: %s\n' "${ledger_rel}"
  else
    record_lock_assert
    RECORD_LOCK_INHERITED=1 RECORD_LOCK_DIR="${RECORD_LOCK_DIR}" RECORD_LOCK_TOKEN="${RECORD_LOCK_TOKEN}" \
      sh "${ledger_cmd}" "${repo_root}" --ledger-line "${ledger_line}" || \
      die1 "账本落行未过（唯一写入方 ledger-append.sh fail-closed，详见上方输出）——已写部分如实报告；重跑同一命令即收敛"
  fi
  fault_point after-ledger-write
elif [ "${cmd}" = 'ledger' ]; then
  record_lock_assert
  RECORD_LOCK_INHERITED=1 RECORD_LOCK_DIR="${RECORD_LOCK_DIR}" RECORD_LOCK_TOKEN="${RECORD_LOCK_TOKEN}" \
    sh "${ledger_cmd}" "${repo_root}" --ledger-line "${ledger_line}" || \
    die1 "账本落行未过（唯一写入方 ledger-append.sh fail-closed，详见上方输出）——未产生任何写入"
  fault_point after-ledger-write
fi

if [ "${cmd}" = 'ledger' ]; then
  : # 无票面写入收口（票 100）：不触索引/README/投影，仅账本落行（经唯一写入方承载）
  printf 'ticket-ops: PASS（ledger 完成：账本落行经 ledger-append.sh 承载，无票面写入——票 100 无票账本行入口）\n'
  exit 0
fi


record_lock_assert
sh "${gen_cmd}" "${repo_root}" || die1 "投影再生失败（生成器 exit 非 0）——已写部分如实报告：索引、账本已写入；投影与票表生成块未刷新；按生成器报因处理后重跑同一命令即收敛"
fault_point after-projection-write
sh "${gen_cmd}" --check "${repo_root}" || die1 "投影一致性核对未过（--check exit 非 0）——已写部分如实报告：索引、账本与投影均已写入；投影与索引不一致，重跑同一命令即收敛"
sh "${gen_cmd}" --check-readme "${repo_root}" || die1 "票表生成块核对未过（--check-readme exit 非 0）——已写部分如实报告：索引、账本与投影已写入，README 票表生成块未对齐；按生成器报因处理后重跑同一命令即收敛"
printf 'ticket-ops: 投影已再生并核对: %s；票表生成块已核对: %s\n' "$progress_current_rel" "$issues_readme_rel"

replay_note=''
if [ "${replay}" -eq 1 ]; then
  replay_note='（幂等重放）'
fi
_dr_pass_note=''
if [ "${dir_readme_gate}" -eq 1 ]; then
  _dr_pass_note='＋目录 README --check/--freshness 预检'
fi
if [ "${cmd}" = 'flip-index' ]; then
  printf 'ticket-ops: PASS（flip-index 完成：索引单写＋投影 --check＋README 票表生成块 --check-readme%s 落地；不触账本/票本体——票 228 F1/F2 索引单写代理）\n' "${_dr_pass_note}"
else
  printf 'ticket-ops: PASS（%s 完成%s：索引、账本、投影 --check、README 票表生成块 --check-readme%s 全部落地）\n' "${cmd}" "${replay_note}" "${_dr_pass_note}"
fi

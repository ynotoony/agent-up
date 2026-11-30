#!/bin/sh
# Input: 子命令与参数（[repo-root] open/take/flip/close + 选项）与三个票务面数据载体：
#        facts/requirements/tickets/index.json（票状态真相源，单文件一条目一行，票 33 终裁 T2）、
#        facts/requirements/tickets/README.md 目录清单票表（票表生成块由 generate-progress
#        从索引派生，本件不手写——票 277）、facts/project/changes.jsonl 记录账本（键序
#        date,kind,scope,decision,evidence_ref，五键必备＋按 kind 条件键：lesson 必带
#        第六键 promoted_to、replan 必带 replan_original/replan_replacement/replan_undone
#        ——票 81，一行一事实，禁裸换行）。
# Output: 协调层票务面写入——index.json 票状态唯一写入方（写入方收敛票 228 F1/F2：
#         全仓 index.json 写入仅本件承载；lane-commit 快道索引翻转改调本件 flip-index
#         子命令代理，写索引→generate-progress 再生→--check 收尾链全仓仅本件一处）；
#         changes.jsonl 账本落行经同目录唯一写入方 ledger-append.sh 承载（票 228 F7：
#         行族形状校验与追加单点移出本件，写前预检经其 --check 零写入模式保持
#         fail-closed 时序）——open＝新票本体 ticket-record.schema.json 全量校验
#         （type/pattern/enum/oneOf/additionalProperties/条件 required 依 schema 文件
#         执行，票 152）＋理由非空断言（票 79，只 open 时点生效，存量零回扫）＋七维
#         profile reason 开票门（新 task 必备 profile_reason 对象且逐键非空，缺项/越键/
#         空白值即 fail-closed 零写入；存储合同单源＝schema profile_reason 属性与
#         references/protocol/complexity-profile.md §2.2，与 verification 的
#         record_only.reason 语义分立；读取面不要求本字段，存量零回扫）＋校验＋
#         索引新增条目＋账本追加行。票 328 起 open 按 --status 分两档（缺省 planned）：
#         ①计划路径（--status planned，缺省）＝planned 档轻门（json-validator
#         --plan-ticket：目标/缘由/范围提示/完成口径/依据五面在场非空，零门禁——不跑
#         schema 全量必填、不查七维 profile reason/user_stories/dispatch），索引新条目
#         status=planned 且与当前状态相同即幂等重放；②授权路径（--status ready）＝ready
#         档重门（--new-ticket 完整校验，与原 open 逐字同口径），索引新条目 status=ready；
#         同日已有 planned 条目时--status planned 走幂等重放、--status ready 不静默升级
#         （改用 authorize），杜绝用开票命令做状态迁移。authorize＝planned→ready 唯一升格
#         入口（--id --status ready --ledger-line）：planned 档五面为就地门槛、ready 档重门
#         拒收缺项票，任一不过即 exit 1 且索引保持 planned。空索引 {"issues": []} 就地展开
#         落首条目；README 票表生成块与现役投影由 generate-progress 从索引重算
#         （本件不追加行，票 277）；dispatch 派发合同数据节不在开票门内（开票不预填未来证据，
#         派发阶段由 contract-build.sh 做完整性门）；
#         回退通道（票 328）：flip／flip-index 的 --status 词表纳 planned，但目标是 planned
#         时锁内预检只放行 ready→planned（重规划退回）与已在 planned 的幂等重放；
#         in_progress／blocked／review_*／done／superseded 回 planned 一律 exit 1 并给理由，
#         任何写入之前停（done 三证门与终态保护不变——done→planned 先被本门拒收）。
#         take/flip＝索引 id 锚点整行替换（status+updated_at）＋账本追加行；README 票表
#         生成块与现役投影随索引重算（本件不替换状态 token，票 277）；
#         take 另做 blocked_by 领取完整性门（task 票本体
#         blocked_by 逐项须在索引登记且 status=done，缺失或未完成即 exit 1 指名 blocker
#         id 与其状态，零写入；request 无 blocked_by 不校验）；flip 至 done 另做 task 票
#         actual_time 收口硬拦（票 100：票 JSON 本体 actual_time 须已填且非空，缺项即
#         exit 1 指名票 id 与缺项；非 done 翻转不要求，request 不校验）＋ done 证据门
#         （票 237：调同目录 ticket-audit.sh --operation merge，只认 conformant；非
#         conformant/unknown 即 exit 1 报 decision-required 并零写入）＋ done 谓词复跑门
#         （票 319：票面 verification 为对象数组时机械复跑同目录 verify-contract.sh，
#         全部 PASS 才放行；失败 exit 1 报 decision-required 并零写入；字符串/散文存量
#         形态跳过复跑并输出可见跳过登记行，不把存量票卡死在收口门）＋账本追加行；
#         close＝done 收口入口（票 237，--id/--ledger-line 必选，status 固定 done）：
#         与 flip 至 done 同一条写入链与同一证据判定（actual_time＋审计双证＋谓词复跑
#         三证），不留自报旁路；
#         ledger＝无票账本行入口（票 100：不依赖 facts/requirements/tickets/index.json
#         条目 id，账本行形状校验先于写入，仅账本落行，不触索引/README/投影）；
#         flip-index＝索引单写代理（票 228：快道收尾 lane-commit 的索引条目翻转经此
#         承载——--id/--status/--updated-at 三项必选，锚点整行替换仅改 status/updated_at
#         两值＋投影再生＋--check 收尾；不触账本/票本体，不落账本行（README 票表生成块与
#         现役投影经生成器派生，票 277）；票 237
#         起目标 task 票 done 同口径要求 actual_time＋审计 conformant 双证；票 319 起
#         done 收口门三入口同过谓词复跑门（对象数组机械复跑 verify-contract）。
#         open/take/flip/close/flip-index 收尾调 rules/implementation/scripts/generate-progress.sh 再生 facts/requirements/tickets/progress-current.md
#         现役状态投影并 --check 核对（再生调用全仓仅本件承载；ledger 无索引面改动，
#         不做投影再生）；close 与 flip/flip-index 至 done 另接目录 README 收口门禁：
#         取锁与任何写入之前做两检——结构 --check（仅含生成块的 README）＋生成块
#         --freshness（内存重算 --sync 应产出块逐行比对），任一失败即 exit 1 且本次零
#         写入并指名 path:line 与断言；收口链不调用 --sync（漂移由操作者显式修复后
#         提交），旧格式无生成块不阻断，仅提示 --migrate-dry-run（票 266）。
# Pos: 协调层票务运维单入口脚本（票 41，用户 2026-09-20 裁决 2.1）；行为基线＝
#      rules/implementation/discipline.md §6 零写入三段式第二段与 rules/project.md §12.5 票务脚本承载注记。POSIX sh、
#      零外部依赖（仅 POSIX 标准工具与内建，无 jq；票 79 起 open 本体 schema 校验另用
#      python3 标准库）；fail-closed：校验先于写入，
#      索引排版破坏、账本行不合键序、同 NN 异 slug 撞号
#      （票 77）即停止不写；收尾生成器
#      （投影再生与目录 README）缺失或 --check／--freshness 不过即整体失败退出非零，
#      已写部分如实报告。运行时依赖定位（安装闭包，票 269）：open 的 schema 权威与
#      json-validator.py 校验器只认安装闭包——脚本同目录 json-validator.py 与
#      ../references/ 下的 schema/规则数据件（安装器把脚本件落位
#      rules/implementation/scripts/、数据件落位 rules/implementation/references/），
#      不读包工作树副本；闭包缺失即 fail-closed 零写入，报缺失绝对路径并指向
#      升级/修补入口（Agent Up 包 references/upgrade.md 与 scripts/install.sh）。
#      职责边界：只做票务面
#      写入，不执行门禁核对与 Git 提交，不调用 check-gates.sh 与 lane-commit.sh（投影
#      再生调用 generate-progress.sh 不在此限）。
#      三套收口门禁（票 289 曾分出为同目录门禁函数库，票 323 单调用者回并回本件
#      本体函数）：actual_time 收口／done 证据门／blocked_by 领取完整性门同进程执行，
#      记录锁窗口与锁令牌继承语义不变，调用点与输出文案不变。

# 用法、数据契约与退出码见同目录 README.md。
# 单写路径（票 246 承接票 243；票 271 补继承入口）：索引为唯一可变状态真相源；状态写入
# 先经共享库 record_lock_ensure 取记录层写锁（继承标记在场即接管父进程锁，否则按仓库根
# 自取；mkdir 原子语义，锁目录由仓库根的 Git 公共目录推导，主检与全部 worktree 共享；
# 陈旧锁只诊断，显式 --break-stale-lock 才夺；等待超时即 exit 1 并发冲突），锁区间覆盖
# 预检读取到投影收尾；四个写点前经 record_lock_assert 核对令牌归属（被夺锁即拒绝写入）；
# 释放按所有权判定（继承时不动父锁）；每个写点的路径解析、锁断言与同目录 mktemp＋mv
# 原子替换统一经记录写入 module record-store.sh 的 record_write 落地（票 272：索引新增／
# 索引更新／README 行／README token 四个写点零锁代码与零记录路径字面量副本，崩溃只留
# 完整旧版或完整新版）；嵌套调用 ledger-append.sh 时传继承标记，不重复取锁；索引已达
# 目标状态时走幂等重放（补齐 README/账本/投影后 exit 0，不重复落账本行），故崩溃后
# 重跑同一命令即可收敛，无需手工编辑任何状态文件。
# 故障注入契约（崩溃恢复测试）：TICKET_OPS_FAULT=<after-index-write|
# after-ledger-write|after-projection-write>，该写点完整落盘后 exit 70 并打印
# 「ticket-ops: FAULT injected: <point>」；未知值 exit 2 零写入。
#         patch（票 328 第四轮 P1/P2）：计划卡的票本体字段就地补齐/修订入口，只服务「计划记忆与
#         需求面」，不服务阶段记录：按合同字段白名单放行（与 ticket-record.schema.json 字段对齐），
#         id/kind/created_at/status/actual_time/checkpoint*/record_only/lane/updated_at 等身份与阶段
#         字段显式禁列（C8 阶段字段权归各阶段执行体）；路径段禁数字下标，写后复核顶层 id 与读取面
#         schema；白名单与禁列唯一事实源＝脚本变量 patch_field_allow/patch_field_deny，usage 同步。
# ledger-rowtype-version: 3（五键/lesson 六键九键/replan 八键；机制版本注记，票 133 行型）
# 行型文档参照：账本行键集/键序/值域适用表＝agent-up 公开包
# references/schemas/ledger-row.schema.json（本脚本行校验为内联实现，与该件
# rows[].keys/值域逐条对齐；文档参照件：无运行时读者；安装闭包仅作落位与
# 升级对账（ip_data，gate=ticket-ops））。

# ---- 路径常量区（票 113 波④：值翻 rules/facts 新形态；票 272 起记录路径不再手写字面量，
#      索引／issues-README／账本三类统一经 record-store 路径表解析——字面量只在该 module）----
# shellcheck disable=SC2034  # 收口门禁函数（本件本体）消费 audit_cmd 等上下文，单文件视野误报
progress_current_rel='facts/requirements/tickets/progress-current.md'
scripts_dir_rel='rules/implementation/scripts'

set -eu
set -f  # 关闭文件名展开：脚本不依赖 glob

# Source common helper functions（票 227 F5：die 兜底副本清零，统一 source common-helpers.sh）
_helper_script=$(dirname "$0")/common-helpers.sh
if [ -f "$_helper_script" ]; then
  # shellcheck source=agent-up/scripts/common-helpers.sh  # 路径动态计算，显式声明基线位置
  . "$_helper_script"
else
  printf 'ticket-ops: FAIL: 共享库缺失: %s\n' "$_helper_script" >&2
  exit 2
fi

# 记录写入 module（票 272）：记录路径表与三个写动词的唯一来源；缺失即 fail-closed
load_module "$(dirname "$0")/record-store.sh" '记录写入 module 缺失'

# ---- 三套收口门禁（票 289 分出为门禁函数库，票 323 单调用者回并回本件）----
# 同进程函数体：保住记录锁窗口与锁令牌继承语义（锁区间仍覆盖预检读取到投影收尾），
# 调用点与输出文案保持抽取前形态。函数依赖本入口已计算的上下文变量（ticket_file／id／
# nn／repo_root／_engine／_closure_hint／audit_cmd／issues_dir_rel／issues_index_rel／
# progress_current_rel）与共享库 die1/die2、review_checkpoint_allow_after。

# ---- actual_time 收口硬拦（票 100，flip 至 done 专属） ----

actual_time_check() {
  # flip 收口硬拦（票 100，决策 2 fail-closed）：task 票 flip 至 done 时点，JSON 本体
  # 须含 actual_time 字段且非空（净工时口径，strip 后非空；schema 同款非空口径），缺项
  # 或空白即 exit 1 指名票 id 与缺项，零写入。调用点已条件化——仅 flip 目标 status=done
  # 时执行，非 done 翻转不要求 actual_time（收口语义只属终态 done）。request 票不校验
  # （open 时点已过 schema 校验的 kind 为准；本体缺失不属本断言语义——由 open 时点
  # 保证存在，此处缺本体即报缺项指名票 id）。
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——flip actual_time 收口校验无法执行（fail-closed；票 100 起为 flip 校验依赖）'
  [ -r "${ticket_file}" ] || \
    die1 "票 ${id} 收口缺 actual_time：票本体不可读: ${ticket_file}（flip 校验须先读本票本体核 actual_time——票 100）"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  # 收口硬拦判据由唯一 JSON 引擎承载（票 227 F3；报文为 ticket-ops 合同输出）
  python3 "${_engine}" ticket-check close "${ticket_file}" "${id}"
}

# ---- done 证据门（票 237：只认 234 审计引擎的 conformant 判定） ----

audit_gate() {
  # $1=入口名（close|flip|flip-index）：done 收口前调同目录 ticket-audit.sh
  # --operation merge，只认 conformant（exit 0）；nonconformant/unknown（exit 1）即
  # 报 decision-required 并零写入；用法/环境错误（exit 2）按环境错误停。request 票
  # 沿用既有豁免（与 actual_time 同口径，不要求审查证据）。不采信自报 PASS：
  # 证据未提交、提交后改动、diff 失配、身份/策略不可核验一律拒绝。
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
  # 显式允许集（票 237 裁决）：done 面的合法后置写面＝记录载体（索引与投影＋本票票体
  # 的 checkpoint.commit）＋票面声明的 Review Checkpoint；仅逐条显式传入，默认仍只认
  # 证据文件，不整体放开 facts 面。
  # 形态约束（不得放宽）由 common-helpers 的 review_checkpoint_allow_after 唯一承载：
  # 只认本票规范路径 facts/requirements/tickets/<票 id>-review-checkpoint.md。
  _ag_cp=$(review_checkpoint_allow_after "${id}" "${_engine}" "${ticket_file}")
  _ag_ticket_rel="${issues_dir_rel}/${id}.json"
  _ag_rc=0
  if [ -n "${_ag_cp}" ]; then
    sh "${audit_cmd}" "${nn}" --repo "${repo_root}" --operation merge \
      --allow-after "${issues_index_rel}" \
      --allow-after "${progress_current_rel}" \
      --allow-after 'facts/project/changes.jsonl' \
      --allow-after 'facts/requirements/tickets/README.md' \
      --allow-after "${_ag_ticket_rel}" \
      --allow-after "${_ag_cp}" || _ag_rc=$?
  else
    sh "${audit_cmd}" "${nn}" --repo "${repo_root}" --operation merge \
      --allow-after "${issues_index_rel}" \
      --allow-after "${progress_current_rel}" \
      --allow-after 'facts/project/changes.jsonl' \
      --allow-after 'facts/requirements/tickets/README.md' \
      --allow-after "${_ag_ticket_rel}" || _ag_rc=$?
  fi
  case ${_ag_rc} in
    0)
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

# ---- blocked_by 领取完整性门（take 专属） ----

blocked_by_check() {
  # take 领取预检（fail-closed 零写入）：task 票本体 blocked_by 数组逐项核对索引——每个
  # 被依赖票 id 须在索引中登记（存在性）且 status=done（完成性，索引为状态真相源）；
  # 缺失（索引零命中）或未完成（status 非 done）即 exit 1，逐项指名 blocker id 与其索引
  # 状态，任何写入之前停止。request 票无 blocked_by（schema request 分支省略），不校验；
  # 本体缺失不属本断言语义——由 open 时点保证存在，此处缺本体即报缺项指名票 id
  # （口径同 actual_time 收口硬拦的本体缺失先例）。门仅限 take——flip 不做 blocked_by
  # 核对。依赖 python3（JSON 解析，fail-closed）。
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——take blocked_by 完整性预检无法执行（fail-closed）'
  [ -r "${ticket_file}" ] || \
    die1 "票 ${id} 领取预检失败：票本体不可读: ${ticket_file}（blocked_by 完整性门须读本票声明的被依赖票清单）"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  # 领取完整性门判据由唯一 JSON 引擎承载（票 227 F3；报文为 ticket-ops 合同输出）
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
  authorize      授权开工（票 328）：--id --status ready --ledger-line 三项必选，--status
                 须为 ready；索引现状态须为 planned（否则 exit 1 冲突，零写入）。planned
                 档五面为就地门槛（缺项或全空即 exit 1 并保持 planned），ready 档重门与
                 open 授权路径同口径（schema 全量＋七维 profile reason＋user_stories＋
                 verification 约等），任一不过即 exit 1 且索引保持 planned、零写入；通过
                 即索引 planned→ready＋账本追加行＋投影再生＋--check＋--check-readme。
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
# 票 359：patch 写点的票本体临时件也登记在此，由退出兜底统一清理——任何失败路径
# （含未来新增分支）都不会把 .tix-tmp.patch.* 留在票目录。
tmp_patch=''
cleanup() {
  if [ -n "${tmp_idx}" ]; then rm -f "${tmp_idx}"; tmp_idx=''; fi
  if [ -n "${tmp_patch}" ]; then rm -f "${tmp_patch}"; tmp_patch=''; fi
  # 票 271：按所有权释放——继承父进程锁时只清本地标记，绝不删除父锁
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

# 仓库根推导统一经 resolve_repo_root（票 227 F4：显式参数 > 落位分派两布局）
if [ -n "${repo_root}" ]; then
  _rr=$(resolve_repo_root "${repo_root}") || _rr=''
else
  _rr=$(resolve_repo_root) || _rr=''
fi
[ -n "$_rr" ] || die2 "仓库根不可用: ${repo_root:-（未传参且脚本落位非两布局，无法缺省推导）}"
repo_root=$_rr
[ -d "${repo_root}" ] || die2 "仓库根不存在: ${repo_root}"

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
# 票 271：锁初始化/继承判定后移到取锁点（record_lock_ensure），先执行只读预检——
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
    --break-stale-lock)
      RECORD_LOCK_BREAK_STALE=1
      export RECORD_LOCK_BREAK_STALE
      shift
      ;;
    *) die2 "未知参数: $1" ;;
  esac
done

# ---- 公共校验（fail-closed，先于任何写入） ----

# 票锚定命令（open/take/flip/close/flip-index）才要求 --id；ledger 无票面不依赖 id（票 100）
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
# flip-index＝索引单写代理，不落账本行，不要求 --ledger-line（票 228 F1/F2）
# patch＝票本体字段补齐，不触索引与账本，同样不要求 --ledger-line（票 328 第三轮 F1）
if [ "${cmd}" != 'flip-index' ] && [ "${cmd}" != 'patch' ]; then
  case ${ledger_line} in
    '') die1 "缺少 --ledger-line" ;;
  esac
  # 账本行形状校验与落行统一由唯一写入方 ledger-append.sh 承载（票 228 F7：
  # changes.jsonl 写入单点；此处写前预检经其 --check 零写入模式承载——校验先于票务面
  # 任何写入的 fail-closed 时序保持；报文为 ledger-append 合同输出，逐条行型报因与
  # 退出码同原内嵌链字面迁移）。写入方定位：同目录优先，PATH 回退（lc_locate）；
  # 缺失即预检停止。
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
    # 票 328：open 按 --status 分两档，缺省 planned（计划路径/零门禁）；ready＝授权路径
    case ${status} in
      '') status='planned' ;;
      planned|ready) ;;
      *) die1 "open 的 --status 只接受 planned|ready（其余状态不可经开票设置）: ${status}" ;;
    esac
    [ -z "${updated_at}" ] || die2 'open 不得携带 --updated-at（开票 updated_at 由本件生成）'
    ;;
  authorize)
    # 票 328：authorize＝planned→ready 唯一升格入口；复杂度/标题/blocker 开票时已定，不重录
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
    # 票 328 第三轮 F1：就地补齐票本体字段的唯一写入入口（升格前重档字段只能经本子命令落盘）。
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
    # 票 328 回退通道：状态机九值含 planned（重规划退回的唯一合法迁入＝ready→planned，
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
    # 票 328：与 flip 同词表（含 planned），回退迁入方向门在锁内预检统一执行。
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

index_file="${repo_root}/${issues_index_rel}"
readme_file="${repo_root}/${issues_readme_rel}"
# 本脚本所在目录与安装闭包根（票 269：运行时依赖只认安装闭包——脚本同目录
# json-validator.py 与 ../references/ 下的 schema/规则数据件；不读包工作树副本）。
_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
_closure_root=$(CDPATH='' cd -- "${_self_dir}/.." && pwd -P) || _closure_root="${_self_dir}/.."
_closure_hint="运行时依赖只认安装闭包（脚本同目录与 ../references/），不回退包工作树副本；缺失即安装不到位——请按 Agent Up 包 references/upgrade.md 升级或运行 scripts/install.sh 修补安装后重跑"
# 唯一 JSON 引擎定位（票 227 F3；票 269 起只认安装闭包同目录，缺失 fail-closed）
_engine="${_self_dir}/json-validator.py"
# 证据审计引擎定位（票 237：done 证据门；同目录优先，PATH 回退——经 lc_locate，
# 与 ledger-append 同款定位口径，落位不要求可执行位，恒经 sh 调用）
audit_cmd=''
audit_cmd=$(lc_locate ticket-audit.sh) || audit_cmd=''
# 谓词执行器定位（票 319：done 收口门机械复跑；同目录优先，PATH 回退——经 lc_locate，
# 与 ticket-audit 同款定位口径，落位不要求可执行位，恒经 sh 调用）
verify_cmd=''
verify_cmd=$(lc_locate verify-contract.sh) || verify_cmd=''
# 票 79：open 本体落盘位与 schema 权威（rules/project.md §5.2 开票形态注记）。
# 票 269：schema 权威只认安装闭包（本脚本邻接 references/schemas/…），不读包工作树
# 副本；缺失由 open 预检 fail-closed 指名缺失绝对路径与升级/修补入口。
ticket_file="${repo_root}/${issues_dir_rel}/${id}.json"
ticket_dir="${repo_root}/${issues_dir_rel}"
schema_file="${_closure_root}/references/schemas/ticket-record.schema.json"
# dispatch 节键集权威（dispatch-contract.schema.json）自票 243 起不在本件读取：开票不再
# 校验派发合同数据节（AC6），键集核对移至派发阶段消费面（contract-build.sh 渲染前自校验）。

# 票 100：flip 收口硬拦载体定位（actual_time 校验用）；ledger 无票面，不要求票本体。
case ${cmd} in
  ledger) ;;
  flip-index)
    # 索引单写代理（票 228 F1/F2）：只触索引（README 票表生成块由生成器派生），不要求票本体在位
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

# ---- 故障注入契约（票 243：崩溃恢复测试用，未设或空串＝正常路径零差异）----
# TICKET_OPS_FAULT=<point>，point ∈ after-index-write|after-ledger-write|
# after-projection-write：该写点完整落盘后立即 exit 70 并打印 FAULT 报文，其后写点不执行；
# 未知值＝exit 2 零写入（用法/环境错误口径）。重跑同一命令由幂等路径收敛。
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

# ---- 状态写锁（票 246：原语下沉 common-helpers.sh，本脚本只调用不复制；票 271 继承入口）----
# 锁目录由仓库根的 Git 公共目录推导（跨主检与 worktree 共享），陈旧锁只诊断、显式参数
# 才夺；取锁唯一入口＝record_lock_ensure（继承标记在场即继承，否则自取），释放经
# record_lock_release_owned 按所有权判定；令牌校验/陈旧判定细节见共享库 record_lock_*
# 与同目录 README.md。

# ---- 状态读取辅助（票 243：幂等判定共用；只读，写入前判定） ----

ledger_rel='facts/project/changes.jsonl'
ledger_file="${repo_root}/${ledger_rel}"

index_entry_state() {
  # 打印: absent | present <status>；排版破坏或锚点多行 exit 2（fail-closed，零写入）
  record_store_index_scan 'ticket-ops' state "${id}" "${index_file}"
}

ledger_row_exists() {
  # 账本幂等判定（仅状态操作 open/take/flip 使用；`ledger` 无票入口保持只追加）：
  # 与既有行「逐字相同」或「解析后 JSON 对象相等」即视为同一操作已落账——后者吸收
  # 键序与 JSON 内部空白差异，但不做「删掉全部空白」的宽松匹配（否则
  # "decision":"a b" 与 "a  b" 会被误判为同一行）。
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

# ---- done 收口谓词复跑门（票 319：第三证；函数落本件本体——单缝接线锚定 ticket-ops.sh
#      承载接线引用，三套门禁收口函数同在本件本体，抽取基线不动） ----

verify_contract_gate() {
  # $1=入口名（close|flip|flip-index）：票 237 双证（actual_time＋audit_gate）通过后、
  # 任何写入之前执行——票面 verification 为对象数组的票机械复跑同目录 verify-contract.sh，
  # 全部 PASS 才放行 done；任一 FAIL 即 fail-closed 拒收（decision-required 口径，零写入，
  # 逐条 PASS/FAIL 明细已由执行器输出）。判型以 schema oneOf 三形态为准，形态裁决由唯一
  # JSON 引擎承载（ticket-check verification，票 318）：
  #   objects-*（对象数组形态，含 items 不合规的 objects-bad——交执行器自判 fail-closed）
  #     → 机械复跑；string-na/string-legacy/array-strings-legacy（字符串与散文存量形态）
  #     → 跳过复跑，输出可见跳过登记行（不静默、不卡死存量票）；missing（schema 不强制
  #     verification 在场）→ 跳过复跑并如实登记；其余裁决（null/空数组/空白串数组/混合
  #     数组/标量/对象——schema oneOf 零命中形态）→ fail-closed 拒收，不自造判型规则。
  # 信任边界（票 213 判例口径）：谓词来自已过审计的票面（审查证据 diff 绑定票本体），
  # 复跑经 sh 执行、与既有门禁同权限面不放大（不提权、不改暂存、cwd 沿用调用方仓库根），
  # 执行窗口在既有记录锁内且本门只读票数据（写面仍归既有写入链）。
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

# ---- 收口覆盖/越界对账门（票 329 AC2/AC3：按真实 diff 对账，fail-closed）----
# 适用面＝新形态票（badeclares 两段式）：防线在「票面是否带 evidence 节」——带 evidence
# （或 intent/boundaries）的票走本门；不带三节的存量票形态零回扫、零差异（与 ticket-ops
# 既有「开票校验与读取校验分层」同口径：向前生效，旧票可读可走）。带 evidence 却过不了
# 对账＝fail-closed 拒收并指名文件，绝无默认放行分支。
coverage_scope_ticket() {
  # $1=票本体：0＝新形态（须对账）；1＝存量形态（跳过并如实登记）；2＝判读失败（不可读）
  [ -r "$1" ] || return 2
  _cs_kind=$(python3 "${_engine}" json type "$1" 'evidence' 2>/dev/null) || _cs_kind=''
  _cs_bd=$(python3 "${_engine}" json type "$1" 'boundaries' 2>/dev/null) || _cs_bd=''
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
  # 的未跟踪新件，其中基线取当前分支与本仓主分支
  # （main 优先、master 次之）的合并基；取不到主分支时代替为 HEAD。合并基口径覆盖
  # 「本票的已提交改动＋尚未提交的工作区改动」，不把此前已收口的改动算进本票（与
  # lane-commit 白名单门、ticket-audit 审查窗口的合并基口径同源）。
  # 逐路径判：①越界（须命中 boundaries.must_change/may_change）；②缺覆盖（须命中
  # evidence.covers[].paths，或已在 uncovered_justified 写明理由与兜底覆盖）；③未跑不算数
  # （covers 缺 check/ran_at/output 即拒）。任一不过即 decision-required 拒收并指名文件，零写入。
  # 票 352 起豁免理由可查：uncovered_justified 的 covers 指向的检查正文须出现被豁免文件的
  # 路径字面量（假理由即红，由 verify-contract --coverage 承载实查）。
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
      die1 "票 ${id} 覆盖对账门：票本体不可读、非合法 JSON 或缺引擎（ticket file=${ticket_file}）——未产生任何写入"
      ;;
  esac
  [ -n "${verify_cmd}" ] || \
    die1 "覆盖对账执行器 verify-contract.sh 不可用（同目录与 PATH 均未找到）——${_cv_entry} 预检停止：收口须按真实改动对账（票 329），落位后重跑；未产生任何写入"
  if ! command -v git >/dev/null 2>&1 || ! git -C "${repo_root}" rev-parse --git-dir >/dev/null 2>&1; then
    die1 "decision-required: ${_cv_entry} 至 done 覆盖对账不可核——当前不是 Git 仓库，拿不到真实改动清单（票 329 不允许无 diff 收口）；未产生任何写入"
  fi
  # 基线＝当前分支与主分支（main/master）的合并基。不用 HEAD：收口在 lane-commit 里发生在
  # 产品提交之后，「相对 HEAD 的 diff」恒为空，会把真实改动误判为零改动。仓内没有主分支
  # （纯记录仓/夹具）时才退到根提交，再由下方零改动分支如实登记。
  #
  # 落点不定（$repo_root 可以落在仓库子目录；ticket-ops 也支持 repo-root 参数与子目录语境），
  # 所以先求 Git 顶再跑 git：同一仓库里的同一批改动必须给出同一份清单，与调用方 cwd 无关。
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
  # 改动清单＝已提交/未提交的 diff＋未跟踪新文件：新增件同属「改过的文件」，只取 diff
  # 会让新文件同时逃过覆盖门与越界门（fail-open），故一并列出。
  (cd "${_cv_top}" && { git diff --name-only "${_cv_base}" -- .; git ls-files --others --exclude-standard -- .; }) > "${_cv_changed}" 2>/dev/null || { rm -f "${_cv_changed}"; die1 "${_cv_entry} 覆盖对账：取改动清单失败（git diff/ls-files exit 非 0）——未产生任何写入"; }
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

# ---- patch 写点（票 328 第三轮 F1：票本体字段级补齐，同进程调唯一 JSON 引擎）----
# 写法：逐条调 json-validator.py json set 得到全文临时件，全部成功后经 record_write
# 单点原子替换；任一不合法即 fail-closed、零写入。本写点不触索引。
# ---- patch 合同字段白名单（唯一事实源；票 328 第四轮 P1/P2）----
# patch 只服务「计划记忆 / 需求面字段的就地修订」，不服务阶段记录与身份字段。
# 每行＝一条规则：<顶层键>[.<子键>...]；子键段可用 '=' 分列多个合法值。
# 放行面（与 ticket-record.schema.json 的 properties 对齐）：
#   需求面：goal / scope / out_of_scope / forbidden / acceptance / verification /
#           context / origin / risks / constraints / priority_reason / category /
#           estimated_time / user_stories / title / decision / depends_on /
#           dispatch_mode / output_contract
#   重档面：complexity / profile / complexity_reason / blocked_by / dispatch.<stage>.<KEY> /
#           profile_reason.<D|B|I|U|S|M|O>
#   两段式面（票 329）：intent / boundaries / evidence——开工写意图与边界、收口按真实 diff
#           填证据覆盖，是计划卡就地补齐与重规划修订的正规面。
# 显式禁列（任何深度）：id / kind / created_at / status / actual_time / checkpoint /
#           checkpoint_ref / record_only / x-sample / x-tier-contract / lane / updated_at。
# 路径段禁数字下标（禁数组伪造为对象）；已存在的非对象段不得穿越；写入后复核顶层 id
# 未变且仍过 reading 面 schema 校验（ticket 读取校验，不带闸门参数）。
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
  # 子键段须 ∈ 该顶层键的放行清单。dispatch.<stage> 允许第二段为任意大写下划线键（派发合同
  # 字段名），profile_reason 只允许七维键。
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

index_review_chain_check() {
  # 审查面来源链核验（票 328 第五轮 P3-a/P3-b 实现 + 第六轮 P3-c 裁定后的登记口径）。
  # 只看「该票是否曾进入审查面（review_ready|review_pass|review_fail）」，任一命中即拒收。
  # 源①历史：索引 Git 提交历史，按 blob 去重后逐提交 git show <c>:<index> 自行解析
  #        （不读 diff 文本 → -diff 属性免疫，P3-b）。
  # 源②工作区现态：索引当前条目状态 ∈ review_*（覆盖「手改未提交」最常撞到的一类）。
  # 源③账本：changes.jsonl 中该票 id 的行文本含 review_*（只追加账本，第二信号；
  #        排除本次操作自身要落的 ledger_line）。
  # 返回码：0 ＝未命中（放行）；1 ＝命中（拒收，_ir_src 指名命中源）；2 ＝不可核（fail-closed：
  # 索引未被 Git 跟踪——不以「无历史」当免检；或整仓非 Git 且现态/账本均不可判）。
  # 已知残余（票 328 R6 裁定，登记可见）：本判据只核已提交历史、工作区现态与账本行；
  # 工作区未提交窗口（三步 flip 均不提交）不可核，属已登记残余，不以收窄正常路径为代价堆堵。
  # 不变式：正常路径零新增拒绝——干净仓（含未提交改动）ready→planned 与「未进过审查面」
  # 的 in_progress→planned 必须照常放行。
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
    _ir_rows=$(IR_ID=${id} IR_SELF=${ledger_line} awk 'BEGIN { self = ENVIRON["IR_SELF"] } { if (self != "" && $0 == self) next } index($0, ENVIRON["IR_ID"]) > 0 { print }' "${_ir_ledger}" 2>/dev/null) || _ir_rows=''
    [ -n "${_ir_rows}" ] && _ir_row_seen=1
    printf '%s\n' "${_ir_rows}" | grep -Eq 'review_ready|review_pass|review_fail' && { _ir_src='账本'; return 1; }
  fi
  # 未跟踪索引：若账本里连该票的行都没有（现态/账本均不可判）即 fail-closed；
  # 否则账本信号已核（命中即拒收），按 R6 不变式放行正常路径。
  if [ "${_ir_untracked}" -eq 1 ] && [ "${_ir_row_seen}" -eq 0 ]; then return 2; fi
  return 0
}

patch_write_fields() {
  # 票 328 第四轮 P1/P2/P6：合同字段白名单校验 + 票本体同目录临时件 + record_write 原子替换。
  # 逐条 spec 先过 patch_field_check（白名单/禁列/禁数字下标），再过 json set（唯一 JSON 引擎
  # 序列化）；写入后复核顶层 id 未变且仍过读取面 schema 校验；全部通过才落盘，任一不过即
  # fail-closed 零写入（索引/账本零改动）。
  # 票 359：字段校验整体前移到临时件创建之前——非法字段根本不会产生文件（AC1）。
  # 校验只看 spec 文本、不碰票本体，故前移零副作用；循环内不再重复校验。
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

# ---- 索引与 README 锚点预检（只扫描不写入；任何不合规在写入前停止） ----

index_check() {
  # $1=open|flip；open 要求 id 零命中（可新增），其余要求恰 1 命中（可替换）
  record_store_index_scan 'ticket-ops' "$1" "${id}" "${index_file}"
}

index_nn_check() {
  # open 预检：NN 段唯一性查重（票 77）——账本 renumber-70-72 实录缺口：open 只查全 id
  # （slug 查重），同 NN 异 slug 撞号漏拦，到 take 的 README 锚点预检才兜底。此处开票即拒：
  # 号段被占报明已占完整 id，零写入。NN 提取与 id 口径一致（^[0-9]{2,}-）：仅对合口径的
  # 既有 id 取段比对；畸形既有 id 不产 NN 段、不参与撞号（其本身非法，由 id 口径门与
  # 索引排版门兜底）；来件 id 已过 ^[0-9]{2,}-[a-z0-9-]+$ 门，nn 取值即前导数字段。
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
  # planned 档轻门（票 328）：计划路径 open（--status planned）专属预检——只断言五面在
  # 场非空（目标 goal／缘由 priority_reason／范围提示 scope／完成口径 acceptance 或
  # verification／依据 context 或 origin），零门禁：不跑 schema 全量必填、不查七维
  # profile reason／user_stories／dispatch／verification 形态——先把事排成卡，卡只作文件
  # 记忆；授权时（authorize／open --status ready）再收紧为重档。判据由唯一 JSON 引擎承载
  # （ticket --plan-ticket；五面清单单源＝schema x-tier-contract.planned）。只读零写入；
  # 任何不过即 exit 1（报文指名缺失面）。
  command -v python3 >/dev/null 2>&1 || \
    die1 'python3 不可用——planned 档校验无法执行（fail-closed；票 328 起为本体校验依赖）'
  [ -f "${schema_file}" ] || \
    die1 "ticket-record.schema.json 不存在（安装闭包缺失）: ${schema_file}——${_closure_hint}（planned 档校验 fail-closed）"
  [ -r "${schema_file}" ] || die1 "schema 文件不可读: ${schema_file}"
  [ -f "${_engine}" ] || \
    die1 "json-validator.py 不存在（安装闭包缺失）: ${_engine}——${_closure_hint}"
  python3 "${_engine}" ticket "${schema_file}" "${ticket_file}" "${1:-}" || \
    die1 "票本体 planned 档校验未过（五面：目标/缘由/范围提示/完成口径/依据，详见上方 stderr）"
}

ticket_body_check() {
  # open 授权路径（--status ready）与 authorize 共用的 ready 档预检（票 79 起）：新票 JSON
  # 本体过 ticket-record.schema.json 校验＋理由非空断言——票 152 起全量执行 schema 约束
  # （不再只提取 required）：type/pattern/enum/oneOf/additionalProperties 与 allOf 条件
  # required 均自 schema 文件现场执行（校验器＝在用约束词的机械执行子集，schema 为唯一
  # 权威）；非空＝字符串 strip 后非空（blocked_by 须数组，空数组合法＝无依赖）；另断言
  # 本体 id 与 --id 一致（防校验错文件）。新 task 七维 profile reason 门（--new-ticket
  # 路径）：profile_reason 必备且恰七键逐键非空，缺项/越键/空白值即拒（存储合同单源＝
  # schema profile_reason 属性与 complexity-profile.md §2.2；读取面不要求本字段，存量零
  # 回扫——开票校验与读取校验分层）。只读零写入；任何不过即 exit 1（报文指名缺失项）。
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

  # 票 160：schema 校验由唯一 JSON 引擎 json-validator.py 承载（票 227 F3：原内嵌
  # python heredoc 收敛改调 ticket-check open-body；207 交付的 --new-ticket 门语义保留）。
  # 票 328：本函数只服务 ready 档（open --status ready 与 authorize），planned 档走
  # planned_tier_check 轻门——两档互不混用。
  python3 "${_engine}" ticket "${schema_file}" "${ticket_file}" --new-ticket || \
    die1 "票本体 schema 校验未过（详见上方 stderr）"

  # id 一致性与理由非空断言（票 79；引擎承载，报文为 ticket-ops 合同输出）
  python3 "${_engine}" ticket-check open-body "${ticket_file}" "${id}"
}


# 生成器定位（收尾投影再生必需；同目录优先，PATH 回退（lc_locate）；缺失即预检停止）
# ledger（票 100 无票账本行入口）不触投影面，不要求生成器在位。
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

# 目录 README 收口门禁定位（票 266：close 与 flip/flip-index 至 done；同目录优先，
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
  # 两检都在取锁与任何写入之前完成，全程只读：结构 --check（仅含生成块的 README）与
  # 生成块 --freshness。任一失败即 exit 1 且本次 close／flip 零写入；收口链不调用
  # --sync——漂移由操作者显式修复（--sync 改后自行提交）再重跑。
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

# ---- 状态预检（锁内：票 246 单写路径——预检读取与写入同锁区间，防读-改-写丢更新）----
# 票 271 继承入口：RECORD_LOCK_INHERITED=1（＋锁目录＋令牌）时接管父进程的锁，跳过
# 取锁与释放（锁生命周期归父进程）；否则按仓库根自取。所有权经 RECORD_LOCK_OWNED 回读。
record_lock_ensure "${repo_root}"

replay=0
if [ "${cmd}" = 'open' ]; then
  # 票 328：open 分两档——目标状态 ${status} 缺省 planned（计划路径/轻门）或 ready（授权
  # 路径/重门）；分档校验按目标档选，幂等重放按目标档判（只有「当前状态＝目标状态」可重放）。
  open_state=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  case ${open_state} in
    absent)
      if [ "${status}" = 'planned' ]; then
        planned_tier_check --plan-ticket || die1 "新票本体 planned 档校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入"
      else
        ticket_body_check || die1 "新票本体校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入"
      fi
      index_nn_check || die1 "NN 段预检未通过: ${issues_index_rel}——未产生任何写入"
      ;;
    'present ready')
      # 票 243 幂等：崩溃后重跑同一 open 命令即走此路径——索引已在目标状态，只补齐
      # 账本行、投影与 README 票表生成块，不重写索引、不重复落行（AC3 收敛的实现基础）。
      [ "${status}" = 'ready' ] ||
        die1 "索引条目 id 已存在且状态为 ready（open --status planned 幂等仅限目标状态 planned；计划态不得覆盖已授权票）: ${id}——未产生任何写入"
      replay=1
      printf 'ticket-ops: 幂等重放: 索引已是目标状态 ready（%s）——补齐记录面与投影，不重写索引\n' "${id}"
      ;;
    'present planned')
      # 票 328：同日重开同一张计划卡＝幂等重放；--status ready 不静默升级（升格走 authorize，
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
  # 票 328 第三轮 F1：就地补齐票本体字段（升格前唯一写入入口）。前置：索引条目须为
  # planned（计划态才需补齐；ready 及以上已授权，码面修改归开票前审阅）。写点＝
  # patch_write_fields（唯一 JSON 引擎 json set 序列化＋record_write 原子替换），不触索引；
  # 收尾走投影再生＋--check（索引未变，属幂等核对）。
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
  # 票 328：authorize＝planned→ready 唯一升格入口。前置：索引恰 1 行且现状态 planned；
  # 门槛两段——planned 档五面（升格前卡本身仍须承载计划记忆）＋ready 档重门（与 open
  # 授权路径同口径）。任一不过即 exit 1 且索引保持 planned、零写入；本命令不走 flip 的
  # done 三证门（目标状态 ready 非收口）。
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
  fi
else
  index_check flip || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
  # 票 328 第四轮 P3：回退迁入方向门（flip／flip-index 共用，锁内预检、任何写入之前）。
  # 目标 planned 的合法来源（按来源链判定，而非只看当前状态）：
  #   ready           —— 重规划退回；
  #   in_progress     —— 开工后回退重排，但该票本轮不得已进入过审查面（见下）；
  #   planned         —— 幂等重放。
  # 审查面来源链校验（第五轮 P3-a/P3-b）：索引条目无历史字段，只能从 Git 取；
  # ① 历史：按提交取索引 blob（git show <commit>:<index>）去重后自行解析，不读 diff 文本
  #   ——-diff 属性把 diff 压成 Binary files 也不影响判定（P3-b）；判据是「全历史出现
  #   review_ready|review_pass|review_fail 即拒」。
  # ② 工作区现态×账本：索引当前条目状态∈ review_* 或账本中该票行文本含 review_* 即拒收
  #   （账本排除本次 --ledger-line 自身）。
  # ③ 索引未被 Git 跟踪且账本无该票行 → fail-closed（不以「无历史」当免检）；
  #   整仓非 Git 且现态/账本均不可判 → 同样 fail-closed。
  # 已知残余（R6 裁定）：工作区未提交窗口不可核，已登记在 index_review_chain_check 头注与
  # issue-index.schema.json 描述；不为此收窄正常路径。
  # in_progress→planned 的处置契约（主 agent 裁定）：①站保留不动（不删不重建，再 start 复用）；
  # ②checkpoint.implementation 保留作记忆；③索引变 planned 后 next 指路 authorize。
  # blocked／review_*／done／superseded 直接作为当前状态回 planned 仍一律拒收。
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
    blocked_by_check || die1 "blocked_by 领取预检未通过: ${issues_dir_rel}/${id}.json——未产生任何写入（blocked_by 完整性门 fail-closed）"
  fi
  # 票 237：close/flip/flip-index 三入口至 task 票 done 同一双证门——actual_time 先于
  # 证据门（既有票 100 报文不变），证据门只认 ticket-audit --operation merge conformant。
  # 票 319：双证之后、任何写入之前追加谓词复跑门（三证制；门序不重排，只追加在双证后）。
  # 票 329：覆盖对账门排在最后，且对 request 票与 task 票一视同仁——AC2 要求「改过的每个
  # 文件都被真实跑过的检查覆盖」，request 票同样会改产品面；actual_time/证据门/谓词门对
  # request 的既有豁免不变，覆盖门不继承该豁免（带 evidence 的新形态票一律对账）。
  case ${cmd} in
    flip|close)
      if [ "${status}" = 'done' ]; then
        actual_time_check || die1 "actual_time 收口校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入（票 100 fail-closed）"
        audit_gate "${cmd}"
        verify_contract_gate "${cmd}"
        coverage_gate "${cmd}"
      fi
      ;;
    flip-index)
      if [ "${status}" = 'done' ]; then
        actual_time_check || die1 "actual_time 收口校验未通过: ${issues_dir_rel}/${id}.json——未产生任何写入（票 100 fail-closed）"
        audit_gate 'flip-index'
        verify_contract_gate 'flip-index'
        coverage_gate 'flip-index'
      fi
      ;;
  esac
  # 票 243 幂等：索引已是目标状态即跳过索引写（flip-index 由显式 --updated-at 承载，
  # 重放写同值属无害幂等，不另判）
  if [ "${cmd}" != 'flip-index' ]; then
    cur_entry=$(index_entry_state) || die1 "索引预检未通过: ${issues_index_rel}（${id}）——未产生任何写入"
    if [ "${cur_entry}" = "present ${status}" ]; then
      replay=1
      printf 'ticket-ops: 幂等重放: 索引已是目标状态 %s（%s）——补齐记录面与投影，不重写索引\n' "${status}" "${id}"
    fi
  fi
fi
# ---- 写入（锁内单写路径：索引 → 账本 → 派生投影；README 票表生成块与 progress 由生成器重算；票 243/277） ----
# 写序固定；每个写点先在同目录临时件上生成全文再 mv 原子替换（同文件系统 rename 原子：
# 崩溃只留完整旧版或完整新版，不留半行/半文件）；写点后设故障注入检查点
# （TICKET_OPS_FAULT，票 243 AC3）；索引已处目标状态时走幂等重放——只补齐派生面与
# 记录面，不重写索引、不重复落账本行，故崩溃后重跑同一命令无需编辑任何文件。

now_ua=$(date +%Y-%m-%dT%H:%M)
index_dir=$(dirname -- "${index_file}")

if [ "${cmd}" = 'patch' ]; then
  record_lock_assert
  patch_write_fields
  record_lock_assert
  printf 'ticket-ops: 票本体字段补齐: %s/%s.json\n' "${issues_dir_rel}" "${id}"
fi
if [ "${cmd}" = 'open' ] && [ "${replay}" -eq 0 ]; then
  # 票 328：开票条目状态＝open 目标档（--status planned|ready，缺省 planned；planned 卡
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
    # 空索引首开（票 243 AC1）：{\n  "issues": []\n} 就地展开为多行数组并落首条目，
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
  # take/flip/flip-index 共用索引单写（票 228 F1/F2：全仓 index.json 写入仅本件承载；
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

# ---- 票表生成块：README 状态列不再由本脚本手写（票 277）----
# 索引单写后统一经同目录 generate-progress.sh 从索引重算票表生成块（块外逐字节不动）；
# 开票不再追加行、take/flip/close 不再替换状态 token，两条人工写路径退役。
# ---- 账本落行（票 228 F7 唯一写入方＝同目录 ledger-append.sh；票 243 状态操作幂等） ----
# 行形校验已于公共段经其 --check 零写入模式预检（fail-closed 时序：校验先于票务面任何
# 写入）。去重边界：只对状态操作（open/take/flip）判重——同一操作重跑不重复落行；
# `ledger` 无票入口保持只追加不判重（无「同一操作」概念，静默跳过会吞掉事实）。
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

# ---- 投影再生＋核对（唯一派生面；票 246 失败即非零退出，重跑幂等收敛） ----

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

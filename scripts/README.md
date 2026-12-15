<!-- Input: 公开包 agent-up/scripts/ 载荷运行时件（脚本/规则表/数据件）与安装政策 install-policy.rules；包检引擎、检查件、package-manifest.rules、生成器、测量件与 export-payload 已迁源仓仓根 dev/（非载荷，消费项目无此件）。 -->
<!-- Output: 公开包 scripts/ 目录索引：载荷运行时件的成员表、安装政策与用例指针（逐脚本专节见源仓 `reference/scripts-manual.md`，非载荷）；开发侧工具的整章说明只留指针，不复述；源仓 dev/ 目录下 README 为开发件的用法与格式权威。 -->
<!-- Pos: 公开包载荷脚本目录索引（载荷边界重构后只登记载荷成员）；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# 脚本

本目录承载公开包的运行时脚本与安装政策。成员清单与本目录实际文件一致，增删成员必须在此登记，不静默增删。本目录同时是道脚本与票务运维脚本的安装源：安装政策（哪些脚本在什么门控下落位、每件复制基线路径与登记 lifecycle 值）以数据文件 `install-policy.rules` 为唯一承载点（外置数据、引擎零专名，先例 `module-map.rules`），复制动作经 `install.sh` 执行——安装器默认全装（不带门控开关即装票务、交付道、模块地图与升级对账能力）；门控开关只用于只要一部分：`--fast-lane`／`--ticket-ops`／`--module-map`（三套独立门控，启用判定是用户决策，脚本只承接已确认的复制动作），落位与登记口径见 `../SKILL.md` 主流程步骤 5 与 `../references/templates/project.md.tmpl` §12.5，脚本用法/退出码/数据格式见源仓 `reference/scripts-manual.md` 逐脚本专节。复制不改变参数语义——`[repo-root]` 缺省仍取当前目录所在 Git 仓库顶层（`generate-progress.sh` 缺省按脚本落位推导仓库根），与落位后用法一致。包内件与本仓根同名件的镜像关系以 `dev/package-manifest.rules` mirrors 节登记行为准，同源演化互为镜像并登记差异——镜像一致性由 `dev/check-package.sh` 检查 13 常驻机械核对（比对对＝mirrors 节登记的包侧/仓根同名件；仓根无 `scripts/` 或无同名件静默跳过，消费项目语义）；历次入包采纳核对记录（各件先包后仓 cmp 零差异）见包根 `../CHANGELOG.md`「2026-10-26（文档分层波）」迁移节。镜像对数以 `dev/package-manifest.rules` mirrors 节登记行为准，同源演化互为镜像并登记差异——镜像一致性由 `dev/check-package.sh` 检查 13 常驻机械核对（比对对＝mirrors 节登记的包侧/仓根同名件，选定 manifest 新节承载而非引擎内注记；仓根无 `scripts/` 或无同名件静默跳过，消费项目语义）。包内落位基线脚本不运行：`ticket-ops.sh` 缺省 repo-root 取脚本所在目录的上一级，包内位置（`agent-up/scripts/`）误运行会错根，落位到目标项目后按落位形态取根——旧布局 `scripts/` 落位缺省即仓库根，新布局 `rules/implementation/scripts/` 落位须显式传 repo-root；`install.sh` 为包侧安装器、只在包内语境运行（不落本仓 `scripts/` 镜像），自带包内误运行守卫（精确化：拦自写自毁三场景——目标含裸 `SKILL.md`（即包根本体）、目标＝本脚本所在目录、目标落位目录＝本脚本所在目录（`cd -P` 物理解析，symlink 绕不过）；仓根含包副本但落位目的地与基线不同目录＝合法源仓落位，不拦）即拒绝（exit 1）；`check-append-only.sh` 为包侧分发工具，落位消费项目后对其记录层文件运行（本仓 worktree 实跑亦合法，见 scripts-manual.md）。

| 名字 | 地位 | 功能 |
| --- | --- | --- |
| `README.md` | 目录索引 | 见源仓 reference/scripts-manual.md。 |
| `absorption-trigger.sh` | 脚本 | 吸收触发器（R-DP-041 吸收面：分数聚合出固化/禁区候选提示，提示不裁决；行型地基＝教训账本分数键） |
| `artifacts-fix.sh` | 脚本 | 见源仓 reference/scripts-manual.md。 |
| `artifacts-index.sh` | 脚本 | 共享 artifacts 索引解析器：generate-dir-readmes --brief 素材证据解析运行依赖（同目录定位，安装闭包；与 check-artifacts 严格对账解析同源） |
| `audit-p01-receipt-parseable.sh` | 脚本 | 证据审计谓词分片 P01（收据可解析；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p02-evidence-committed.sh` | 脚本 | 证据审计谓词分片 P02（证据已提交；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p03-base-sha-present.sh` | 脚本 | 证据审计谓词分片 P03（base 可溯；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p04-review-boundary-clean.sh` | 脚本 | 证据审计谓词分片 P04（审阅边界干净；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p05-diff-sha-bound.sh` | 脚本 | 证据审计谓词分片 P05（diff 指纹绑定；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p06-reviewer-identity-present.sh` | 脚本 | 证据审计谓词分片 P06（审查者字段在场；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p07-reviewer-identity-corroborated.sh` | 脚本 | 证据审计谓词分片 P07（审查者身份可佐证；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p08-reviewer-distinct-from-implementer.sh` | 脚本 | 证据审计谓词分片 P08（审查者非实现者；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p09-reviewed-at-valid.sh` | 脚本 | 证据审计谓词分片 P09（审查时间有效；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p10-acceptance-results-present.sh` | 脚本 | 证据审计谓词分片 P10（验收结果完备；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-p11-policy-applicable.sh` | 脚本 | 证据审计谓词分片 P11（策略适用；ticket-audit 同目录 source，缺件即 exit 2 fail-closed） |
| `audit-predicates.rules` | 数据表 | 证据审计引擎谓词注册表（谓词分片定位与执行顺序单源；缺件即 ticket-audit exit 2 fail-closed） |
| `check-append-only.sh` | 脚本 | 只追加守卫：记录层账本与索引的字节前缀核对（common-helpers 的 RECORD_APPEND_ONLY_PATHS／record_prefix_ok 运行入口；lane-commit 记录提交门同门控闭包；同目录定位） |
| `check-artifacts.sh` | 脚本 | 见源仓 reference/scripts-manual.md。 |
| `check-batch.rules` | 数据表 | 批量检查默认规则表：check-batch.sh 同目录非执行式解析（缺件即 exit 2 fail-closed；项目级叠加表 check-batch.project.rules 由消费项目自备，不随包分发；同目录定位，安装闭包） |
| `check-batch.sh` | 脚本 | 批量检查单入口：ticket-run verify-full 在副本内经其一次调用跑全量（--group verify-full；stdout 恰一行结论＋日志绝对路径，完整输出落仓外日志；同目录定位 check-batch.rules 安装闭包） |
| `check-dispatch-contract.sh` | 脚本 | 派发合同校验器：contract-build 输出前自校验依赖（同目录定位，安装闭包） |
| `check-gates.sh` | 脚本 | 道脚本：快道门禁核对器（白名单＋验证前后工作区快照，越界写一律失败） |
| `check-stale-claims.sh` | 脚本 | 易腐断言扫描器引擎本体：票收口 gate 与会话启动 session 两模式（S1-S8 登记表驱动）；health-summary 报警区运行依赖（同目录定位，安装闭包） |
| `checkpoint-write.sh` | 脚本 | 回退依赖：lane-commit user-review 道 User Review Checkpoint 写入代理（唯一写入方，同目录定位，安装闭包） |
| `common-helpers.sh` | 脚本 | 共享错误处理库：道脚本运行依赖（同目录定位，安装闭包） |
| `contract-build.sh` | 脚本 | 派发合同渲染器：票 dispatch 节→stdout 派发合同（ticket-run 编排入口消费；同目录定位，安装闭包） |
| `cost-report.sh` | 脚本 | 见源仓 reference/scripts-manual.md。 |
| `dir-readme.rules` | 数据表 | 范围规则数据件：generate-dir-readmes.sh 缺省同目录查找的 include/exclude 行表（收口门禁范围唯一承载点，含嵌套 node_modules／.next／.next-gate 默认排除；同目录定位，安装闭包） |
| `dir_readmes_brief.py` | Python 模块 | 目录 README 生成器 brief 模块：generate-dir-readmes.sh 同目录 import（多模式生成器拆分，安装闭包） |
| `dir_readmes_check.py` | Python 模块 | 目录 README 生成器 check／freshness 模块：generate-dir-readmes.sh 同目录 import（多模式生成器拆分，安装闭包） |
| `dir_readmes_migrate.py` | Python 模块 | 目录 README 生成器 migrate 模块：generate-dir-readmes.sh 同目录 import（多模式生成器拆分，安装闭包） |
| `dir_readmes_model.py` | Python 模块 | 目录 README 生成器公共 markdown 模型模块：generate-dir-readmes.sh 同目录 import（多模式生成器拆分，安装闭包；范围解析含项目级 exclude 叠加与 Git 感知清单、无 Git 回退 os.walk） |
| `dir_readmes_sync.py` | Python 模块 | 目录 README 生成器 sync／init 模块：generate-dir-readmes.sh 同目录 import（多模式生成器拆分，安装闭包） |
| `dispatch-contract-modes.sh` | 脚本 | 派发合同四模式实现模块：check-dispatch-contract 运行依赖（同目录定位，安装闭包） |
| `dp-load-rules.sh` | 脚本 | delivery.rules 共享解析库：worktree-add 运行依赖（同目录定位，安装闭包；解析版本唯一来源 DP_PARSER_VERSION） |
| `enum-parity.rules` | 数据表 | 受控词表对照数据表：upgrade-check.sh 同目录非执行式解析（四组词表权威源抽取＋载体全集双向比对，抽取失败 fail-closed exit 2；缺件词表比对 N/A 退化、结构坏即 fail-closed；同目录定位，安装闭包） |
| `evidence-gate.sh` | 脚本 | 证据门策略模块：common-helpers 转发依赖（同目录定位，安装闭包） |
| `evidence-rebind.sh` | 脚本 | 回退依赖：merge-ticket main 已前进时 rebase 后审查证据重绑（显式授权＋账本留痕；同目录定位，安装闭包） |
| `generate-dir-readmes.sh` | 脚本 | 回退依赖：lane-commit 索引翻转至 done 的目录 README 收口预检运行依赖同目录生成器（经 ticket-ops flip-index 代理调用：结构 --check 与生成块 --freshness 两检；扫描清单 Git 感知＋目标根 project/dir-readme.rules 追加 exclude 叠加；同目录定位，安装闭包） |
| `generate-governance-gates.sh` | 脚本 | 治理门禁清单生成器（upgrade-check 同目录重算比对 .githooks/pre-commit 生成块；模板与实例共用；同目录定位，安装闭包） |
| `generate-module-map.sh` | 脚本 | 模块地图生成器：静态导入行提取生成 facts/project/architecture/module-map.json（templates/scripts-README.md.tmpl 落位承诺的兑现件；同目录定位，安装闭包） |
| `generate-progress.sh` | 脚本 | 现役状态投影生成器（收尾链由 ticket-ops 独占调用，快道随 lane-commit 翻转代理链一并依赖；--brief 只读输出 ≤10 行票务进展摘要） |
| `governance-guard.sh` | 脚本 | 治理层写前守卫：按同目录治理路径清单判定待写路径（拦截面 exit 3／放行面 exit 0，消费者与源仓两套话术，知情覆盖双证核对；同目录定位，安装闭包） |
| `governance-paths.rules` | 数据表 | 治理层拦截路径清单单源：governance-guard.sh 同目录非执行式解析（缺件即 exit 2 fail-closed，安装闭包） |
| `health-summary.sh` | 脚本 | 体系仪表盘（四分区只读汇总，打分/候选/报警/对账一屏看；视图非门禁） |
| `host-config.sh` | 脚本 | 见源仓 reference/scripts-manual.md。 |
| `impact-scan.sh` | 脚本 | 派发前影响扫描只读入口（编排入口 impact 子步委派；同目录定位，安装闭包） |
| `install-policy.rules` | 数据表 | 见源仓 reference/scripts-manual.md。 |
| `install.sh` | 脚本 | 见源仓 reference/scripts-manual.md。 |
| `json-line.sh` | 脚本 | 共享内联 JSON 行解析库：absorption-trigger 与 health-summary 运行依赖（同目录定位，安装闭包） |
| `json-validator.py` | Python 模块 | 唯一 JSON 引擎：generate-progress 投影再生与 worktree-add 合同入口运行依赖（同目录定位，安装闭包） |
| `jv_contract.py` | Python 模块 | 唯一 JSON 引擎 contract 族模块：json-validator.py 同目录 import 的七族之一（多模式生成器拆分，安装闭包） |
| `jv_grade.py` | Python 模块 | 唯一 JSON 引擎 grade 族模块：json-validator.py 同目录 import 的七族之一（多模式生成器拆分，安装闭包） |
| `jv_json_ops.py` | Python 模块 | 唯一 JSON 引擎 json 族模块：json-validator.py 同目录 import 的七族之一（多模式生成器拆分，安装闭包） |
| `jv_run.py` | Python 模块 | 唯一 JSON 引擎 run 族模块：json-validator.py 同目录 import 的七族之一（多模式生成器拆分，安装闭包） |
| `jv_ticket.py` | Python 模块 | 唯一 JSON 引擎 ticket 族模块：json-validator.py 同目录 import 的七族之一（多模式生成器拆分，安装闭包） |
| `jv_ticket_check.py` | Python 模块 | 唯一 JSON 引擎 ticket-check 族模块：json-validator.py 同目录 import 的七族之一（多模式生成器拆分，安装闭包） |
| `lane-commit.sh` | 脚本 | 道脚本：快道合同驱动收尾（索引翻转经 ticket-ops flip-index、Review Checkpoint 经 checkpoint-write、微账本经 ledger-append 三代理承载＋两段式提交；--record-commit 委托同目录 record-commit.sh） |
| `ledger-append.sh` | 脚本 | 回退依赖：lane-commit micro 道微账本落行唯一写入方（同目录定位，安装闭包） |
| `merge-ticket.sh` | 脚本 | 合并站脚本：票分支→main（ff→--no-ff→冲突 abort 停等，成功清 worktree/分支）；合并前证据门调同目录 ticket-audit --operation merge，缺 conformant 即拒绝（done/merge 证据门）；main 已前进的重绑须 --authorize-rebind 显式授权并由 evidence-rebind.sh 落账留痕 |
| `module-map-fingerprint.sh` | 脚本 | 指纹算法模块：generate-module-map.sh 同目录 source 的 fp-v1 工作区指纹实现（输入集取调用方唯一文件清单；安装闭包） |
| `module-map.rules` | 数据表 | 语言提取与默认排除规则数据件：generate-module-map.sh 缺省同目录查找的规则表（mm_rule 语言行＋mm_exclude 排除行；缺件即引擎 exit 2 fail-closed，安装闭包） |
| `progress-readme.sh` | 脚本 | README 票表生成块模块：generate-progress.sh 同目录 source（多模式生成器拆分，安装闭包） |
| `project-dashboard.html` | 仪表盘 | 本地项目仪表盘（单文件只读 HTML：用户点击选择项目根后读 module-map.json、票索引与全部卡片并轮询刷新；零网络零写入） |
| `record-commit.sh` | 脚本 | 回退依赖：lane-commit --record-commit 兼容入口与两段式第二段提交实现（同目录定位，安装闭包；全仓唯一提交 plumbing；记录路径白名单，失败零提交并报首个违规行号，终段 update-ref CAS） |
| `record-lock.sh` | 脚本 | 记录层写锁原语：ticket-ops/lane-commit/ledger-append/checkpoint-write 经 common-helpers 转发依赖（同目录定位，安装闭包） |
| `record-store.sh` | 脚本 | 记录层写面 module：道脚本侧 checkpoint-write（User Review Checkpoint 记录块）与 ledger-append（微账本落行）运行依赖（同目录定位，安装闭包；锁/路径表/原子替换/前缀断言唯一实现） |
| `retired-files.rules` | 数据表 | 退役件墓碑数据表：upgrade-check.sh 同目录非执行式解析（遗孤件查表单源，提示非动作；缺件查表面 N/A 退化、结构坏即 fail-closed；同目录定位，安装闭包） |
| `rules-lexer.sh` | 脚本 | 规则表共享词法器：generate-module-map.sh 同目录 source 的非执行式规则表词法唯一实现（安装闭包） |
| `run-record-cmds.sh` | 脚本 | run record 子命令模块：run-record 运行依赖（同目录定位，安装闭包） |
| `run-record.sh` | 脚本 | run record 生成器（new/seal/stats，记录层标配；本仓交付后存量清算入包采纳） |
| `stale-claims-checks.rules` | 数据表 | 断言组注册表：易腐断言组执行顺序与分片定位单源（check-stale-claims 同目录非执行式解析，缺件即 exit 2 fail-closed） |
| `stale-s1-git-status.sh` | 脚本 | 断言组分片 S1（Git 状态句；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s2-release-status.sh` | 脚本 | 断言组分片 S2（发布状态句；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s3-frontier-projection.sh` | 脚本 | 断言组分片 S3（frontier 投影 vs 索引；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s4-count-drift.sh` | 脚本 | 断言组分片 S4（计数漂移哨兵；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s5-conclusion-annotation.sh` | 脚本 | 断言组分片 S5（方案结论标注句；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s6-terminal-state.sh` | 脚本 | 断言组分片 S6（终态哨兵；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s7-superseded-marker.sh` | 脚本 | 断言组分片 S7（替代标记存在性；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `stale-s8-lesson-pointer.sh` | 脚本 | 断言组分片 S8（复盘沉淀指针；check-stale-claims 同目录 source，缺件即 exit 2 fail-closed） |
| `ticket-audit.sh` | 脚本 | 证据审计引擎：<NN> 票审查收据＋十一谓词只读审计（操作面 analyze/read 放行未知，merge/push 以 conformant 为门，P04 允许集显式传入；同目录定位 common-helpers.sh 与 json-validator.py 安装闭包） |
| `ticket-grade.sh` | 脚本 | 票定级建议器（建议不裁决，记录层标配；本仓交付后存量清算入包采纳） |
| `ticket-ops.sh` | 脚本 | 回退依赖：lane-commit 索引翻转代理 flip-index 运行依赖同目录 ticket-ops（index.json 唯一写入方，目标项目未落位时一并复制） |
| `ticket-run.sh` | 脚本 | 主 agent 编排入口（可恢复协调器）：next/start/contract/record/verify-dispatch 五子命令＋legacy implementation/review/commit；next 只读且 decision-required 时 exit 1（--clear-intent 为残留 intent 登记清除路径）、start 建站＋领取幂等收敛、contract 产出站路径＋合同文件、record 幂等落位收据、verify-dispatch 三类拒绝；commit 自动两段提交（同目录原子层闭包；纯记录提交经 record-commit.sh 统一入口）；--worker process 经同目录 worker-run.sh 执行 implementation/review 阶段 |
| `ticket-split.sh` | 脚本 | 拆票批量入口：批量 open＋一次性记录提交（fail-closed／幂等；同目录定位安装闭包，依赖 ticket-ops／record-commit／record-store／common-helpers／json-validator／ledger-append／generate-progress） |
| `upgrade-check.sh` | 脚本 | 落地面升级对账器（已治理仓对包新基线逐件三态 cmp，全程只读；--brief 输出 ≤5 行结论/风险/下一步摘要且退出码不变；升级流程入口 references/upgrade.md） |
| `usage-report.sh` | 脚本 | 多宿主用量计量器：成本治理「预算到线」计量口（dsh／opencode／claude／codex 四宿主只读读取与去重；源不可用 status=unavailable 且 exit 0 不伪造数字，参数错误 exit 2；无同目录依赖） |
| `verify-contract.sh` | 脚本 | 结构化验收谓词执行器：ticket-ops done 收口谓词复跑门机械复跑运行依赖（票面 verification 对象数组逐条执行并断言 expect／expect_exit；同目录定位 json-validator.py 安装闭包，引擎缺失即执行器自身 fail-closed 非零退出） |
| `worker-config` | 目录 | 见源仓 reference/scripts-manual.md。 |
| `worker-run.sh` | 脚本 | 阶段执行进程隔离入口：ticket-run --worker process 运行依赖（轮次/token 预算监督、run record 与 budget checkpoint 落盘、headless 回退留痕；同目录定位 run-record/usage-report/check-dispatch-contract/record-store 安装闭包） |
| `worktree-add.sh` | 脚本 | worktree 栅栏化创建单命令（R-DP-036 创建面栅栏；无栅栏配置的仓不强制使用） |
| `worktree-deps.sh` | 脚本 | 快道准备依赖：discipline §9 的 worktree 依赖准备入口（创建后准备该站真实 node_modules；同目录定位 common-helpers.sh 安装闭包） |
| `worktree-prune.sh` | 脚本 | 见源仓 reference/scripts-manual.md。 |

旧项目已有 `<target>/scripts/` 副本属于兼容布局，安装器不搬迁、覆盖或删除。

> 白名单路径含空格时用换行分隔（`whitelist_commit` 按行迭代）；`check-gates` 的 verify 行仍按单行命令解析，不支持含空格路径（设计限制）。

成员表第三列「见 scripts-manual.md」指向源仓参考件 `reference/scripts-manual.md`（非载荷），包内 README 不再复述逐脚本专节。

## 用途与用法

> 能力基元唯一声明处＝`../references/adapters/capability-contract.md`「能力基元清单」节（本 README 不复写该表）。

本目录承载公开包载荷的运行时脚本与安装政策。包完整性检查引擎（`check-package.sh`、`checks/` 注册表与检查件、`package-manifest.rules`）、生成器（`generate-docs-index.sh`／`generate-mirrors.sh`）、测量件（`measure-context-*.sh`）与 `export-payload.sh` 已迁出载荷，落位源仓 `dev/`（非载荷，消费项目无此件）：这些开发件不随包分发，用法、检查项与数据表格式见源仓 `dev/README.md`；本 README 只登记载荷成员，不复述开发工具。

成员表、本目录实际文件与仓根 `dev/package-manifest.rules` scripts 节同步；改成员先改数据表再改本表，一致性由检查 9 机械核对。

## ticket-run.sh（主 agent 编排入口：可恢复协调器）

`ticket-run.sh <NN> <command> [args] [repo-root]` 是可恢复协调器：每个子命令只做一步，副作用只经已登记幂等原子层（`contract-build.sh`／`worktree-add.sh`／`ticket-ops.sh`），不直接写索引、README、账本或投影。有副作用的动作前先向 `<git-common-dir>/ticket-run/<NN>.intent` 追加 `<step> TAB <started|done> TAB <UTC> [TAB <载荷>]`（`record` 的 `started` 行第 4 列记收据绝对路径、第 5 列记 `receipt_kind`，供恢复判定核对实态）；同一命令失败后重跑即收敛，无法判定的状态返回 `decision-required`。

| 子命令 | 行为 | 退出码 |
| --- | --- | --- |
| `impact [repo-root]` | 派发前影响扫描（只读零写入）：取票面 `boundaries.must_change` 与 `boundaries.may_change` 逐路径委派同目录 `impact-scan.sh`，输出受影响套件、登记文档与既有夹具；映射未命中写「未识别」并指名映射源回落分支。 | `0` 全部路径映射命中；`1` 存在未识别路径；`2` 用法或环境错误 |
| `next [--clear-intent]` | 只读推导下一步，打印 `ticket-run: 下一步: <token>` 与 `ticket-run: 原因: …`；token 取值 `open`、`start`、`contract implementation`、`contract review`、`commit`、`record`、`done`、`decision-required`。有未完成 intent 时另打印 `ticket-run: 恢复: …`；给出「重跑 X」前先对照该命令的索引前置（`worktree`／`take` 残留要求 `start` 前置 `ready|in_progress`，`record` 残留要求站有效），前置不满足即 `decision-required` 并打印登记清除路径，不提示一条会被前置拒绝的假下一步（`review_ready`／`review_pass`／`blocked` 等非可领取状态同口径）。零写入、不落 intent。`--clear-intent` 只对**已判不可收敛**的残留开放：清除前先打印将被删除的 intent 原内容再删日志并重算下一步；残留仍可收敛（如索引 `in_progress`／`ready` 时 `take` 残留尚可由 `start` 幂等补齐、站有效时 `record` 残留尚可重跑）即拒绝清除、`exit 1` 并指名须重跑的子命令——避免删掉唯一恢复信号、掩盖 `start` 本应做的账本／投影补齐。 | `0` 有下一步（含清除成功）；`1` `decision-required` 或拒绝清除；`2` 用法或环境错误 |
| `start` | 索引须为 `ready` 或 `in_progress`；先打印备料单（件数＋逐件 `备料:` 行；票本体有 `scope` 数组时按票面范围＋直接依赖＋验证夹具＋运行依赖闭包推导，无 `scope` 打印「无」并按存量口径整仓建站）；站缺失时经 `worktree-add.sh` 建站（有 `scope` 走 `--manifest` 备料单并对账，无 `scope` 走整仓旧接口），随后经 `ticket-ops.sh take` 领取。站已在位且分支为 `ticket/<id>` 时跳过建站，但须先核验栅栏（`core.sparseCheckout=true`、`git status --porcelain` 无删除记录（`D `／` D`／`DD`；空索引窗口即 `D `）、`git ls-files` 非空（空索引单独判「未物化」））：站内有 `info/material-manifest` 的新口径站在此基础上按清单双向对账（清单件不在场、站内清单外物化件均 `decision-required` 并指名差异项）；存量站（无清单）按 `delivery.rules` main-only 清单逐项物理不在场＋站内 `info/sparse-checkout` 逐条含 `!<路径>` 排除规则（本仓 main-only 零条目）。核验不通过一律 `decision-required` 并停止写入（不写 intent、不碰索引/README/账本/投影），漏料经 `add-file` 补入或按 `worktree-add.sh` 重建站后重跑；核验通过补记 `worktree done`。新建站主路径在 `worktree-add.sh` 返回 0 后走同一核验，失败同样不领取。索引已 `in_progress` 时走 `ticket-ops` 幂等重放补齐 README／账本／投影；账本行日期取本地 `date +%F`（与 `ticket-ops` 的 `updated_at` 同源），索引已 `in_progress` 时取索引 `updated_at` 的日期，避免本地/UTC 跨日或跨午夜重跑重复落行。站路径存在但不是有效 Git worktree、或分支不符即 `decision-required`。 | `0` 收敛；`1` `decision-required`；`2` 用法或环境错误 |
| `add-file <path>` | 补料：把仓库根相对 `<path>` 补进本站备料单（追加 `info/material-manifest` 一行＋`sort -u`）。已登记且件已在站内＝幂等零写入；已登记但件不在场＝漏料待恢复，仍走物化（`sparse-checkout` 放行＋`read-tree`，已物化又被删的件用 `checkout HEAD --` 还原）；未登记、HEAD 已跟踪或站内已建＝物化后登记；路径形态违（绝对路径／含 `..`）、站内无备料单（存量站）、既不在 HEAD 跟踪面也不在站内即拒。每次补料（含幂等以外的动作）记 intent `add-file done <path>`；禁止手工往站里拖件。 | `0` 补入或幂等；`1` 拒绝（形态／无备料单／不可物化）；`2` 用法或环境错误 |
| `contract <stage>` | stage 为 `implementation` 或 `review`；站须有效，合同渲染到 `$TMPDIR`，stdout 恰两行（站路径＋合同文件），不写任何状态载体。 | `0` 两行输出；`1` 站缺失或渲染失败；`2` 用法或环境错误 |
| `record <receipt-file>` | 按 `receipt.schema.json` 字段合同校验收据（draft-07 语义：type/const/enum/pattern/minLength/minItems/required/properties/additionalProperties/items/allOf-if-then，逐条打印字段路径）；`review` 落位 `<站>/facts/requirements/tickets/<id>.review-evidence.json`，其余落位 `<站>/facts/requirements/runs/<id>.<kind>.receipt.json`。同内容重跑收敛（补记 intent `record done`）；不同内容返回 `decision-required`，不覆盖既有证据。源收据被清理时，恢复判定按 intent 第 5 列 `receipt_kind` 对应的目标证据存在即视为已完成（内容无法再比对，属已知限制；证据不可覆盖语义保证目标不被后续改写）。字段合同运行时经同目录 `json-validator.py schema` 模式读取安装闭包邻接 `../references/schemas/receipt.schema.json`（随 ticket-ops 门控落位；脚本零字段常量，缺失即 fail-closed 指名缺失绝对路径与升级/修补入口）；`ticket_id` 与票文件的一致性由脚本另行交叉核对（schema 不承载跨文档约束）。 | `0` 落位或同内容收敛；`1` 校验未过／证据冲突／站缺失；`2` 用法或环境错误 |
| `verify-dispatch <stage> [合同文件]` | stage 为 `implementation` 或 `review`（`commit` 无 dispatch 合同面，不在枚举内）；重渲染票面 `dispatch.<stage>` 并与合同文件逐字比对，拒绝三类：票面缺阶段对象／缺键／空白值（`contract-build.sh` fail-closed）、合同文件缺失、合同漂移。 | `0` PASS；`1` 三类拒绝；`2` 用法或环境错误 |
| `repair` | 安全、幂等、追加式纠偏，四类动作：①**补站**——站缺失且索引状态为 `ready`／`in_progress`／`review_ready`／`review_pass`／`review_fail` 时经 `worktree-add.sh` 补建（与 `start` 同一建站实现：有 `scope` 走 `--manifest`）并写 intent `repair started`／`done`，站已在位则只核栅栏（同 `start` 口径，含分支须为 `ticket/<id>`），终态票跳过；②**重建派生投影**——先跑 `generate-progress.sh --check`，仅 exit 1（漂移）时再生 `progress-current.md`，其余非 0 判投影无法核验；③**检测 main 直提**——按票分支 ref 与 main 比对（不依赖站是否在位）：`git rev-list --no-merges ticket/<id>..main` 后按 `audit-policy.json` 的 `baseline_sha` 限定范围，过滤治理面路径（`facts/`、`rules/`、`agent-up/`、`.zcode/`、`.githooks/` 与根治理文件），命中即 `decision-required` 并打印逐条候选与 `git cherry-pick <sha>` 迁移建议；④**Review 在场判定**——站内 `<id>.review-evidence.json` 在位，或站缺失时主仓同名路径在位，即 `present`；两处皆无时索引 `done`／`review_pass` → `decision-required`，有实现提交或 `review_ready` → `pending-review`，其余 `not-required`。只写站与 `progress-current.md`，索引／README／账本／票本体零改写；不生成收据或审查结论，不执行 rebase／amend／force-push 或任何历史改写。输出行：`站:`、`派生投影:`、`Review:`、`main 直提:`、`迁移建议:`、`状态载体:`、`结果:`。 | `0` `converged`／`repaired`／`pending-review`；`1` `decision-required`；`2` 用法或环境错误 |

`next` 的 `decision-required` 以退出码 `1` 表达（与「有下一步」的 `0` 区分），自动化消费可凭退出码分流；该退出码不写任何载体，与其余子命令的 fail-closed 口径一致。

站完整性是 `start` 的收敛前提：站路径存在不等于建站完成。`start` 在跳过建站前核验 worktree 栅栏，按站内有无 `info/material-manifest` 分两口径：新口径站（按票备料建站）以清单双向对账为准——清单件不在场、站内出现清单外物化件均指名差异并 `decision-required`；存量站（无清单）沿用旧口径——`core.sparseCheckout` 未设、`git status --porcelain` 有删除记录（`D `／` D`／`DD`）、`git ls-files` 为空（`--no-checkout` 后 read-tree 前崩溃的空索引）、main-only 路径仍在场、站内 `info/sparse-checkout` 缺任一条 `!<路径>` 排除规则、解析器缺失/漂移或 main-only 节未声明，均 `decision-required`（本仓 `delivery.rules` main-only 零条目，边界由 `install.sh`／`export-payload.sh` 按脚本自身位置自拒）。核验不通过一律零写入（不写 intent、不碰索引/README/账本/投影），漏料经 `ticket-run.sh <NN> add-file <path>` 补入（追加清单＋intent 记账；实参是目录时按 HEAD 跟踪面递归展开为逐件文件行、清单不写目录字面量，intent 记 `dir-expand` 与件数；禁止手工拖件），或删除站后按 `worktree-add.sh` 重建再重跑。新建站主路径在 `worktree-add.sh` 返回 0 后执行同一核验，不因原子层返回成功就假设栅栏已生效。

legacy 三阶段 `ticket-run.sh <NN> <implementation|review|commit> [repo-root]` 行为保持不变，以任务票 `dispatch` 节为唯一合同来源。implementation/review 的 stdout 恰为 `ticket-run: 站路径: <abs>` 与 `ticket-run: 合同文件: <abs>` 两行；合同文件保留在 `$TMPDIR` 供主 agent 派发，脚本不启动子 agent。implementation 缺站时经 `worktree-add.sh` 创建，review 要求站已存在。

commit 从 `dispatch.commit` 读取六字段：`REVIEW_PASS_CHECKPOINT` 指向站内 Review 文件；`FILE_WHITELIST` 为逗号或换行分隔的仓内文件；`COMMIT_MESSAGE` 为产品提交信息；`SCOPE_CHECK_COMMAND` 一行一条经 `check-gates.sh` 重跑；`TICKET_ID` 须与票文件一致；`RECORD_FLIP_AUTHORIZATION` 为 `none`，或逐行 `flips: facts/requirements/tickets/index.json:index:<id>:<status>:<updated_at>`。脚本先完成全部预检，再创建白名单产品提交；随后进入记录收口段（经共享库 `record_lock_ensure` 自取记录层写锁，覆盖「flip-index → `checkpoint.commit` → 记录提交」全段；`flip-index` 以 `RECORD_LOCK_INHERITED=1`＋锁目录＋令牌接管同一把锁、不自行取锁，段末按所有权释放，失败路径由 EXIT 陷阱兜底）——在站内票本体原子写入 `checkpoint.commit`（`committed_at`＋产品提交 ID），经 `ticket-ops.sh flip-index` 执行明列索引翻转，最后把票文件（及翻转时的索引/投影）统一并入纯记录提交——**无翻转（`RECORD_FLIP_AUTHORIZATION: none`）同样写 `checkpoint.commit` 并创建记录提交**（无翻转时收口段不以翻转存在为前提，stdout 恒三行）；stdout 依次打产品提交、`checkpoint.commit` 与记录提交行。不生成 User Review Checkpoint，不伪造用户裁决。commit 阶段不渲染阶段合同文件，`$TMPDIR` 不留提交侧产物。任何合同缺失、Review 非 PASS、路径越界、白名单越界或验证失败均 fail-closed。

### Review 结论的唯一判定格式

commit 只认「结论位」，取值仅三种：`PASS`、`PASS_WITH_NOTES`、`FAIL`（大小写不敏感）。结论位只有两种合法形态：

- **整行记号**：首个非空行恰为结论词本身，可带尾随 ASCII 标点、空白或 Markdown 强调修饰（`*`、`_`、反引号、双引号），如 `fail`、`**PASS**`、`FAIL.`。行内再有任何其他文字（如 `PASS: AC1 通过`、`FAIL — 原因`）都不算整行记号。
- **显式标签行**：全文件**唯一一行** `Verdict: <结论>`、`Review Verdict: <结论>` 或 `评审结论：<结论>`（半角/全角冒号均可，`- `、`+ `、`> ` 列表记号可选）；标签值须以结论词开头，其后可跟标点或注记，如 `- 评审结论：**pass**（2026-10-29，说明）`。

其余行一律不参与判定，尤其是 `PASS:`、`pass` 这类证据行——它们既不能推翻首行 `fail`，也不能补出缺失的结论。以下情形 fail-closed、exit 1 零提交：无合法结论、标签行多于一条、标签值不可识别、首行与标签结论冲突。审查文件因此须在报告开头单列一行整行结论，或全文件只留一行标签行。

- 存量格式 `评审结论：**pass**` 及其带注记写法（`- 评审结论：**pass**（…）`）经归一化后等价于标签行，兼容读取；新增审查文件仍建议用 `Verdict: PASS` 单行。

## 维护联动

- 自命中规避：检查 3/4 的扫描范围包含本目录文件，脚本内的敏感模式以字符串拼接或正则转义构造，运行时才拼成完整字面量；因此本目录任何文件不得直接写出检查 3/4 的敏感字面量（旧标识字面量、带尾斜杠的主目录绝对路径前缀、根治理相对引用字面量）。检查 12 同理零词面自命中面：词表唯一承载点为 `dev/package-manifest.rules` vague-words 节（`.rules` 不在 md/tmpl 扫描文件面），引擎与本 README 不写词面字面量，harness 夹具注入词自夹具包 manifest 提取。
- 包结构变化（入口文件增删、模板增删、检查项调整）须同步本脚本对应检查与各层 README 登记；不允许为通过检查临时篡改包内容（R-06-004 Forbidden）。
- 扫描器登记条目（断言模式/权威位置/校验方式）增删或权威位置迁移须同步脚本内登记表与本 README 登记；权威位置失效时扫描器输出 STALE 提示重新核对登记，处置方式是修正登记或修正现实，不得为通过检查改写权威位置的真实内容（R-06-004 同源纪律）；新条目按登记流程扩充（Checkpoint 记录在案）；S5 扫描面 glob 清单扩面须 R-DP-033 条文与脚本数据节两处同步（禁静默扩面）。

逐脚本专节（其余各脚本的用法、退出码与数据格式，以及构建规约）见源仓参考件 `../../reference/scripts-manual.md`（非载荷；可能与实现不同步，以代码为准）。

<!-- Input: 公开包 agent-up/scripts/ 载荷运行时件（脚本/规则表/数据件）与安装政策 install-policy.rules；包检引擎、检查件、package-manifest.rules、生成器、测量件与 export-payload 已迁源仓仓根 dev/（非载荷，消费项目无此件）。 -->
<!-- Output: 公开包 scripts/ 目录索引：载荷运行时件的成员表、安装政策与用例指针（逐脚本专节见源仓 `reference/scripts-manual.md`，非载荷）；开发侧工具的整章说明只留指针，不复述；源仓 dev/ 目录下 README 为开发件的用法与格式权威。 -->
<!-- Pos: 公开包载荷脚本目录索引（载荷边界重构后只登记载荷成员）；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# 脚本

本目录承载公开包的运行时脚本与安装政策。成员清单与本目录实际文件一致，增删成员必须在此登记，不静默增删。本目录同时是道脚本与票务运维脚本的安装源：安装政策（哪些脚本在什么门控下落位、每件复制基线路径与登记 lifecycle 值）以数据文件 `install-policy.rules` 为唯一承载点（外置数据、引擎零专名，先例 `module-map.rules`），复制动作经 `install.sh` 执行——安装器默认全装（不带门控开关即装票务、交付道、模块地图与升级对账能力）；门控开关只用于只要一部分：`--fast-lane`／`--ticket-ops`／`--module-map`（三套独立门控，启用判定是用户决策，脚本只承接已确认的复制动作），落位与登记口径见 `../SKILL.md` 主流程步骤 5 与 `../references/templates/project.md.tmpl` §12.5，脚本用法/退出码/数据格式见源仓 `reference/scripts-manual.md` 逐脚本专节。复制不改变参数语义——`[repo-root]` 缺省仍取当前目录所在 Git 仓库顶层（`generate-progress.sh` 缺省按脚本落位推导仓库根），与落位后用法一致。包内件与本仓根同名件的镜像关系以 `dev/package-manifest.rules` mirrors 节登记行为准，同源演化互为镜像并登记差异——镜像一致性由 `dev/check-package.sh` 检查 13 常驻机械核对（比对对＝mirrors 节登记的包侧/仓根同名件；仓根无 `scripts/` 或无同名件静默跳过，消费项目语义）；历次入包采纳核对记录（各件先包后仓 cmp 零差异）见包根 `../CHANGELOG.md`「2026-10-26（文档分层波）」迁移节。镜像对数以 `dev/package-manifest.rules` mirrors 节登记行为准，同源演化互为镜像并登记差异——镜像一致性由 `dev/check-package.sh` 检查 13 常驻机械核对（比对对＝mirrors 节登记的包侧/仓根同名件，选定 manifest 新节承载而非引擎内注记；仓根无 `scripts/` 或无同名件静默跳过，消费项目语义）。包内落位基线脚本不运行：`ticket-ops.sh` 缺省 repo-root 取脚本所在目录的上一级，包内位置（`agent-up/scripts/`）误运行会错根，落位到目标项目后按落位形态取根——旧布局 `scripts/` 落位缺省即仓库根，新布局 `rules/implementation/scripts/` 落位须显式传 repo-root；`install.sh` 为包侧安装器、只在包内语境运行（不落本仓 `scripts/` 镜像），自带包内误运行守卫（精确化：拦自写自毁三场景——目标含裸 `SKILL.md`（即包根本体）、目标＝本脚本所在目录、目标落位目录＝本脚本所在目录（`cd -P` 物理解析，symlink 绕不过）；仓根含包副本但落位目的地与基线不同目录＝合法源仓落位，不拦）即拒绝（exit 1）；`check-append-only.sh` 为包侧分发工具，落位消费项目后对其记录层文件运行（本仓 worktree 实跑亦合法，见 scripts-manual.md）。

| 名字 | 地位 | 功能 |
| --- | --- | --- |
| `README.md` | 目录索引 | 载荷脚本索引：成员表、安装政策与 scripts-manual.md 指针。 |
| `common-helpers.sh` | 共享错误处理库 | die1/die2/warn、resolve_repo_root、记录锁与只追加前缀原语；被 22 脚本 source。 | |
| `usage-report.sh` | 多宿主用量计量器 | 四宿主（dsh zstd jsonl／opencode SQLite `message.data.tokens`／claude jsonl 含 sidechain／codex 累计快照）会话 token 用量只读计量：`--sessions`／`--session-id`／`--host`／`--sessions-dir`／`--store`／`--json`；源不可用 `status=unavailable` 且 exit 0 不伪造数字，参数错误 exit 2；`--json` 保持 `schema_version=1` 只增字段（逐条峰值 `peak_*`）；仓侧同名件为 `generate-mirrors.sh` 生成的镜像。 |
| `rules-lexer.sh` | 规则表共享词法器 | 规则表词法器唯一实现；package-only，不落仓侧镜像。 |
| `dp-load-rules.sh` | delivery.rules 共享解析库 | delivery.rules 唯一解析实现＋版本单源；缺件或漂移 fail-closed。 |
| `json-validator.py` | 唯一 JSON 引擎 | 脚本层唯一 JSON 引擎：ticket/grade/run/json/ticket-check/schema 模式。 |
| `jv_ticket.py` | JSON 引擎族模块（ticket） | ticket 族模块：票 schema 校验与开票门；薄 CLI 同目录导入。 |
| `jv_grade.py` | JSON 引擎族模块（grade） | grade 族模块：票复杂度定级建议；薄 CLI 同目录导入。 |
| `jv_run.py` | JSON 引擎族模块（run） | run 族模块：run record seal 与 stats（按截止日只统计新卡并列出历史卡排除清单）；薄 CLI 同目录导入。 |
| `jv_json_ops.py` | JSON 引擎族模块（json） | json 族模块：get/type/fields/len/pick/count-key/rows/set。 |
| `jv_ticket_check.py` | JSON 引擎族模块（ticket-check） | ticket-check 族模块：收口/领取/开票门与 verify-contract 谓词门。 |
| `jv_contract.py` | JSON 引擎族模块（contract） | contract 族模块：派发合同 TICKET_ID 提取（JSON 键或模板节）。 |
| `governance-guard.sh` | 治理层写前守卫 | 读同目录清单判待写路径：命中 exit 3 并给合法路径，放行 exit 0；--ack 双证核对。 |
| `governance-paths.rules` | 治理层拦截路径清单 | 拦截路径单源（gp_path 行表）；guard 同目录解析，缺件 fail-closed。 |
| `check-append-only.sh` | Record 只追加守卫 | 账本只追加（前缀门＋首违规行号）与冻结档案零 diff 守卫；「工作树缺失」判定前置 skip-worktree 检查——带该位的稀疏未物化路径按本次未改动处理，不带该位时行为不变（真删除仍必红）；见 scripts-manual.md |
| `check-artifacts.sh` | 治理产物对账器 | artifacts.yaml 登记↔实物双向对账（缺失/未登记逐条指名）；见 scripts-manual.md |
| `host-config.sh` | 宿主配置对账器 | 宿主用户级配置对账：dry-run 缺省，--write --confirm 才写并备份；见 scripts-manual.md |
| `check-stale-claims.sh` | 易腐断言扫描器 | 登记表驱动 S1–S8 易腐状态句扫描（STALE/WARN，只读）；见 scripts-manual.md |
| `check-gates.sh` | 快道门禁核对器 | 快道门禁：改动 ⊆ 白名单＋verify 前后完整快照零容忍；见 scripts-manual.md |
| `lane-commit.sh` | 快道收尾脚本 | 快道合同收尾：门禁→产品提交→索引翻转→记录提交两段式；见 scripts-manual.md |
| `record-commit.sh` | 记录提交单点实现（全仓唯一提交 plumbing） | --record-commit 兼容入口：白名单、零提交、首个违规行号、CAS；见 scripts-manual.md |
| `ticket-split.sh` | 拆票批量入口 | 批量开票＋一次性记录提交；任一失败零提交并指名票；见 scripts-manual.md | |
| `generate-progress.sh` | 现役状态投影生成器 | 由索引生成 progress-current 与 README 票表块，--check 核对；见 scripts-manual.md |
| `progress-readme.sh` | README 票表生成块模块 | generate-progress 票表块模块：生成、替换范围、写入与核对。 |
| `generate-module-map.sh` | 模块地图生成器 | 生成 module-map.json（导入行提取、fp-v1 指纹），规则表驱动；唯一文件清单实现（git ls-files --cached --others --exclude-standard，非 Git 目录回退 find），nodes 与指纹共用；见 scripts-manual.md |
| `generate-dir-readmes.sh` | 目录 README 校验／同步／骨架生成、迁移预演与素材包 | 目录 README 四段校验/同步/骨架/迁移预演/素材包（只读优先）；扫描清单 Git 感知（跟踪件＋未忽略未跟踪件，无 Git 回退 os.walk）；目标根 project/dir-readme.rules 只追加 exclude 叠加；见 scripts-manual.md |
| `dir_readmes_model.py` | 目录 README 公共 markdown 模型模块 | 目录 README 公共模型：范围解析（含项目级 exclude 叠加）、Git 感知清单与 os.walk 回退、表格原语、生成块与问题输出。 |
| `dir_readmes_check.py` | 目录 README check／freshness 模块 | --check 与 --freshness 模块：共用应产出块生成函数。 |
| `dir_readmes_sync.py` | 目录 README sync／init 模块 | --sync/--init 写面：只重建生成块内表，块外逐字节不动。 |
| `dir_readmes_migrate.py` | 目录 README 迁移预演模块 | --migrate-dry-run：旧格式判定与迁移预演，零写入。 |
| `dir_readmes_brief.py` | 目录 README 素材包模块 | --brief：四节素材只读输出；复用 artifacts-index 解析。 |
| `artifacts-index.sh` | artifacts 索引共享解析器 | artifacts.yaml 解析唯一实现（strict 对账／brief 素材投影）。 |
| `dir-readme.rules` | 目录 README 范围规则表 | 目录 README 范围规则：include/exclude 模式（含嵌套 node_modules／.next／.next-gate 默认排除），fail-closed。 |
| `module-map.rules` | 模块地图语言规则表 | 模块地图语言提取与默认排除规则表：mm_rule 每语言一行、mm_exclude 每排除一行，表驱动。 |
| `install-policy.rules` | 安装政策数据表 | 安装政策唯一承载：ip_gate/ip_file/ip_data/ip_scaffold 门控与落位、ip_ignore 目标忽略项补缺；脚手架件缺失才补位、存在即跳过。 |
| `retired-files.rules` | 退役件墓碑数据表 | 退役分发件唯一登记面：rf_file 行表（件名＋退役波次＋去向）；upgrade-check 查表，缺件 N/A、坏行 fail-closed。 |
| `enum-parity.rules` | 受控词表对照数据表 | 四组受控词表（票状态/提交类型/车道/定级）权威源与载体登记：ep_group/ep_source/ep_carrier 行表；upgrade-check 抽取后双向比对，抽取失败 fail-closed。 |
| `project-dashboard.html` | 本地项目仪表盘 | 单文件只读仪表盘：零网络零依赖，读模块图、索引与卡片。 |
| `ticket-ops.sh` | 票务运维脚本 | 票务单入口：open/authorize/take/flip-index 等，索引单写；见 scripts-manual.md |
| `ledger-append.sh` | 记录层账本写入方 | changes.jsonl 唯一写入方：行型校验＋持锁追加单点。 |
| `checkpoint-write.sh` | Checkpoint 写入方 | User Review Checkpoint 唯一写入方（md 追加／json 独立件）；见 scripts-manual.md |
| `record-store.sh` | 记录层写入 module | 记录层写面唯一实现：六类路径＋write/append/set 三动词。 |
| `run-record.sh` | run record 生成器 | run record 生成与封存：new/seal/stats（stats 按截止日只统计新卡）。 |
| `ticket-grade.sh` | 定级建议器 | 票复杂度定级建议（C0–C3＋车道候选）：只读不裁决。 |
| `absorption-trigger.sh` | 吸收触发器 | 读 lesson 账本按 scope 出吸收候选，只读提示不裁决；见 scripts-manual.md |
| `health-summary.sh` | 体系仪表盘 | 四分区只读汇总：打分趋势／吸收候选／扫描报警／对账；见 scripts-manual.md |
| `json-line.sh` | 内联 JSON 行共享解析库 | 扁平 JSON 行取值原语（jval/jnum），两消费件共用。 |
| `install.sh` | 安装脚本（包侧安装器） | 包侧安装器：缺省全装（零门控开关＝票务＋交付道＋模块地图＋升级对账），门控开关只用于只要一部分；按 install-policy 复制并逐件 cmp，写装机指纹锁；已有且与基线不同的件＝保留（逐条点名、原文件进备份目录、不覆盖）；`--follow-lag` 滞后跟新通道；脚手架件存在即跳过；首装打印固定七行提示，零变化重装只打一行；自拒按脚本自身位置判定；见 scripts-manual.md |
| `worktree-add.sh` | worktree 栅栏化创建单命令 | 建站栅栏：主检出自拒、按票备料单建站＋双向对账（--manifest／--print-manifest／--verify-manifest）、合同取票。备料单＝票面范围＋直接依赖＋验证夹具＋运行依赖闭包（facts/、rules 三件、roles、references、dir-readme.rules、discipline.md、AGENTS.md／README.md／CLAUDE.md／delivery.rules、.githooks/、.zcode/）；闭包外仍按 scope 推，多料判定不放宽。 |
| `worktree-prune.sh` | 工作树清理独立命令 | worktree 清理：干净且已并入 main 或 done 才删，--apply 才写。 |
| `worktree-deps.sh` | worktree 依赖准备单命令 | worktree 依赖准备：拒 symlink node_modules，逐 workspace 安装。 |
| `verify-contract.sh` | 结构化验收谓词执行器 | 验收谓词执行器＋--coverage 覆盖/越界对账（fail-closed）。 |
| `check-dispatch-contract.sh` | 派发合同校验器 | 派发合同五模式校验：模板/自查/前置/预算/派生；见 scripts-manual.md |
| `impact-scan.sh` | 派发前影响扫描入口 | 只读扫描：解析提交门禁映射源的路径分支块（不另存映射表），输出受影响套件／登记文档／既有夹具；映射未命中写「未识别」；零写入。 |
| `contract-build.sh` | 派发合同渲染器 | 按票面 dispatch 渲染派发合同；--derive 两段式派生。 |
| `ticket-run.sh` | 主 agent 编排入口（可恢复协调器） | 可恢复协调器：含 next、verify-dispatch 与 verify-full（完整副本全量检验台，全量经同目录 check-batch.sh 一次调用）；`--worker process` 把 implementation/review 交给 worker-run 并只输出一行 run record 路径；见 scripts-manual.md |
| `worker-run.sh` | 阶段执行进程隔离入口 | 按票与阶段监督 headless 执行器：轮次（缺省 60，上限 60）与 token 预算（只认 usage-report `totals.total`，源不可用 N/A+reason）到线即终止并落 `checkpoint.<phase>`（verdict=PARTIAL）；stdout 恰一行 run record 路径；headless 不可用按 auto/off 回退对话派发并留痕，required 则 exit 4；不改票状态/索引/投影/账本、不执行 Git 写、不嵌套 worker。 |
| `check-batch.sh` | 批量检查单入口 | `--group` 按规则表行序把一组检查收进一次调用：stdout 恰一行结论＋日志绝对路径，完整输出落仓外日志；任一命令非零即非零退出并指名首条失败；未知组/空组 exit 2；零网络、仓内零写入。 |
| `check-batch.rules` | 批量检查默认规则表 | `cb_group` 组声明＋`cb_cmd` 组名/标签/单引号命令文本；check-batch.sh 同目录缺省查找（缺件 exit 2），项目级叠加表 `check-batch.project.rules` 接在其后。 |
| `ticket-audit.sh` | 证据审计引擎 | 审查收据只读审计：P01–P11 逐谓词判定＋操作面裁决；见 scripts-manual.md |
| `merge-ticket.sh` | 合并站脚本（合并与收尾原子化） | 站分支→main 合并与收尾原子化：持合并锁，ff-only。 |
| `evidence-rebind.sh` | 审查证据重绑单点实现 | 审查证据复绑：--authorize 必填，锁内改写三 sha 并留痕；见 scripts-manual.md |
| `upgrade-check.sh` | 落地面升级对账器 | 升级对账：modern/legacy/mixed 识别、门控落位比对与装机指纹滞后分类；见 scripts-manual.md |
| `generate-governance-gates.sh` | 治理门禁清单生成器 | 由 `.githooks/pre-commit` 的「门禁 N/M」横幅行生成 project.md 块；--write 只改块内、--check 漂移即红。 |
| `artifacts-fix.sh` | 包检 --fix 写面模块 | check-artifacts --fix：未登记条目骨架生成，--apply 才写。 |
| `dispatch-contract-modes.sh` | 派发合同四模式实现模块 | 派发合同四模式实现（模板/自查/前置/预算）；CLI 不变。 |
| `evidence-gate.sh` | 证据门策略模块 | 证据门策略：Review Checkpoint 允许集判定唯一实现。 |
| `record-lock.sh` | 记录层写锁原语模块 | 记录层写锁原语：取锁/等待/夺锁/归属/释放唯一实现。 |
| `module-map-fingerprint.sh` | 模块地图指纹算法模块 | module-map fp-v1 指纹算法：输入集取调用方唯一文件清单，字节+mtime，SHA-256 前 16 位。 |
| `run-record-cmds.sh` | run record 子命令模块 | run record 三子命令实现：stats/new/seal 分层模块。 |
| `audit-predicates.rules` | 证据审计谓词注册表 | 审计谓词注册表：pr 行定执行顺序与分片，fail-closed。 |
| `audit-p01-receipt-parseable.sh` | 证据审计谓词分片 P01 | 收据可解析（halt 门）；check_p01 只报判定与行号，不出汇总。 |
| `audit-p02-evidence-committed.sh` | 证据审计谓词分片 P02 | 证据已提交；check_p02 只报判定与行号，不出汇总。 |
| `audit-p03-base-sha-present.sh` | 证据审计谓词分片 P03 | base 可溯；check_p03 只报判定与行号，不出汇总。 |
| `audit-p04-review-boundary-clean.sh` | 证据审计谓词分片 P04 | 审阅边界干净；check_p04 只报判定与行号，不出汇总。 |
| `audit-p05-diff-sha-bound.sh` | 证据审计谓词分片 P05 | diff 指纹绑定；check_p05 只报判定与行号，不出汇总。 |
| `audit-p06-reviewer-identity-present.sh` | 证据审计谓词分片 P06 | 审查者字段在场；check_p06 只报判定与行号，不出汇总。 |
| `audit-p07-reviewer-identity-corroborated.sh` | 证据审计谓词分片 P07 | 审查者身份可佐证；check_p07 只报判定与行号，不出汇总。 |
| `audit-p08-reviewer-distinct-from-implementer.sh` | 证据审计谓词分片 P08 | 审查者非实现者；check_p08 只报判定与行号，不出汇总。 |
| `audit-p09-reviewed-at-valid.sh` | 证据审计谓词分片 P09 | 审查时间有效；check_p09 只报判定与行号，不出汇总。 |
| `audit-p10-acceptance-results-present.sh` | 证据审计谓词分片 P10 | 验收结果完备；check_p10 只报判定与行号，不出汇总。 |
| `audit-p11-policy-applicable.sh` | 证据审计谓词分片 P11 | 策略适用；check_p11 只报判定与行号，不出汇总。 |
| `stale-claims-checks.rules` | 易腐断言组注册表 | 易腐断言组注册表：sc 行定顺序与点亮位；随 ticket-ops 落位。 |
| `stale-s1-git-status.sh` | 易腐断言组分片 S1 | Git 状态句；check_s1 只报 STALE/WARN 与计数。 |
| `stale-s2-release-status.sh` | 易腐断言组分片 S2 | 发布状态句；check_s2 只报 STALE/WARN 与计数。 |
| `stale-s3-frontier-projection.sh` | 易腐断言组分片 S3 | frontier 句（投影 vs 索引）；check_s3 只报 STALE/WARN 与计数。 |
| `stale-s4-count-drift.sh` | 易腐断言组分片 S4 | 计数漂移哨兵；check_s4 只报 STALE/WARN 与计数。 |
| `stale-s5-conclusion-annotation.sh` | 易腐断言组分片 S5 | 方案结论标注句；check_s5 只报 STALE/WARN 与计数。 |
| `stale-s6-terminal-state.sh` | 易腐断言组分片 S6 | 终态哨兵；check_s6 只报 STALE/WARN 与计数。 |
| `stale-s7-superseded-marker.sh` | 易腐断言组分片 S7 | 替代标记存在性；check_s7 只报 STALE/WARN 与计数。 |
| `stale-s8-lesson-pointer.sh` | 易腐断言组分片 S8 | 复盘沉淀指针；check_s8 只报 STALE/WARN 与计数。 |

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

## check-batch.sh（批量检查单入口）

`sh check-batch.sh --group <组名> [--rules <规则表>] [--log <日志文件>] [--repo-root <目录>]` 把一组检查收进一次调用：命令按规则表行序逐条执行（全部跑完，不因首条失败中断），每条的完整输出与 `check-batch: 结果: <标签> exit=<码>` 机器行落日志；stdout 恰一行——通过为 `check-batch: PASS: 组 <组名>：<n> 条命令全过；日志 <绝对路径>`，失败为 `check-batch: FAIL: 组 <组名>：首条失败 <标签>（exit <码>）；日志 <绝对路径>`。退出码：0 全部命令 exit 0；1 至少一条命令非零；2 用法或环境错误（未知组、空组、规则表缺件或坏行、日志落点违规，此时 stdout 零输出）。

规则表查找顺序（写定）：① 基础表＝`--rules` 显式路径，缺省为脚本同目录 `check-batch.rules`（包侧默认表，必需，缺件 exit 2）；② 项目级叠加表＝`<repo-root>/rules/implementation/scripts/check-batch.project.rules`（可选，存在即逐行叠加）；③ 组内命令执行顺序＝基础表行序接叠加表行序。文法：每行一指令（`cb_group <组名>`／`cb_cmd <组名> <标签> '<命令文本>'`），字段以单空格分隔、禁行内制表符与行首尾空白，命令文本须为单引号段且内部不含单引号（运行时经 `sh -c` 执行、stdin 接 `/dev/null`），`cb_cmd` 的组须在同一张表内已声明、同组标签须唯一——任一不合即 exit 2 并指名 `文件:行号`。

日志落点与零写入：缺省落 `$TMPDIR`（按组名与 UTC 戳新建），`--log` 追加写且所在目录须已在位；日志路径位于仓内工作树且不在 `.git/` 下即 exit 2（仓内零写入）。全程零网络。包侧默认表的 `verify-full` 组两条命令（`sh dev/tests/test-runner.sh --suite all --require-full` 与 `sh dev/check-package.sh`）属源仓语境件（`dev/` 非载荷），消费项目按需自备规则表。

## 维护联动

- 自命中规避：检查 3/4 的扫描范围包含本目录文件，脚本内的敏感模式以字符串拼接或正则转义构造，运行时才拼成完整字面量；因此本目录任何文件不得直接写出检查 3/4 的敏感字面量（旧标识字面量、带尾斜杠的主目录绝对路径前缀、根治理相对引用字面量）。检查 12 同理零词面自命中面：词表唯一承载点为 `dev/package-manifest.rules` vague-words 节（`.rules` 不在 md/tmpl 扫描文件面），引擎与本 README 不写词面字面量，harness 夹具注入词自夹具包 manifest 提取。
- 包结构变化（入口文件增删、模板增删、检查项调整）须同步本脚本对应检查与各层 README 登记；不允许为通过检查临时篡改包内容（R-06-004 Forbidden）。
- 扫描器登记条目（断言模式/权威位置/校验方式）增删或权威位置迁移须同步脚本内登记表与本 README 登记；权威位置失效时扫描器输出 STALE 提示重新核对登记，处置方式是修正登记或修正现实，不得为通过检查改写权威位置的真实内容（R-06-004 同源纪律）；新条目按登记流程扩充（Checkpoint 记录在案）；S5 扫描面 glob 清单扩面须 R-DP-033 条文与脚本数据节两处同步（禁静默扩面）。

逐脚本专节（其余各脚本的用法、退出码与数据格式，以及构建规约）见源仓参考件 `../../reference/scripts-manual.md`（非载荷；可能与实现不同步，以代码为准）。

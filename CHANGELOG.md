<!-- Input: 每次导出波的实际变更面（源仓收口提交与账本）；波级粒度，一次导出推送一条记录。 -->
<!-- Output: 消费者视角的更新说明：新增了什么、行为怎么变、老仓要不要跟；最新条目在最上，溯源细节不在此展开。 -->
<!-- Pos: 包根更新说明（波级 CHANGELOG）；升级流程配套——消费者 git pull 后读本件判断要不要跟，落地面差距核对跑 scripts/upgrade-check.sh，升级主链在 references/upgrade.md。 -->

# 更新说明

本包的更新以**波**为单位发布：每次导出推送一条记录，最新条目在最上。每条只写消费者视角的变更面（新增了什么、行为怎么变、老仓要不要跟），溯源细节不在此展开。

已按本体系初始化的项目要跟上新版：跑 `sh <包目录>/scripts/upgrade-check.sh <包目录> <你的项目根>` 看你仓里已装部分与包新版的差距，按 `references/upgrade.md` 走升级流程。

## 2026-12-16（治理自动化与瘦身盲测波：434、441-445）

- **规则机制登记与索引改写**（434／436-438）：`references/protocol/governance-format.md` 约定行须带非空 Reason 并在 `references/rules-index.md` 渲染为 `约定（理由：…）`，机械行出处支持已登记的 `.sh`／`.py` 脚本；R-CP-003、R-GF-005、R-CO-010、R-GF-003、R-GF-008、R-CC-003、R-RP-003、R-CC-004、R-GF-011 共 9 条规则转入机械机制并重生成索引。
- **静态检查扩充**（434／437-440）：源仓检查 22 补规则块条件表达（IF/THEN/ELSE）配对校验；新增检查 44（治理文件 frontmatter 九字段固定序）、45（capability profile 档位闭包）、46（包内文档与模板未测量收益声明）、47（规则负例覆盖台账与机制预算：机械+门禁 ≥26、约定 ≤10 且带 Reason、机械/门禁规则至少 1 条负例夹具覆盖率 ≥80%）。
- **提交门禁**（434／439）：源仓新增 `commit-msg` 钩子校验 `<type>(<scope>): <结果>` 提交格式，`references/templates/discipline.md.tmpl` §13 提交格式 type 增 `review`；脚本改动提交接入 shellcheck 套件门禁。
- **模板与角色合同瘦身**（441-442）：9 件安装模板压缩，阶段读取集 triage 15664→10984、implementation 15597→10985、review 15605→10979、commit 11734→8502 字符；保留十条核心规则七字段、角色合同能力声明/收据残余门与契约头/manifest 双向一致；模板 manifest 同步精简。
- **SKILL 与按需文档瘦身**（441-443）：`SKILL.md` 6967→3484 字符；按需文档（`references/` 除 9 件安装模板外）381492→215943 字节（减少 165,549 字节）；保留触发条件、核心规则、按需指引与适配器/协议注册信息。
- **schema 描述瘦身**（441-444）：`references/schemas/` 各 JSON 的 description 字符合计 16379→7332；结构字段、`$id`、required/enum/oneOf/additionalProperties 与镜像一致性不变；JSON 改为压缩格式。
- **瘦身度量与盲测结论**（441-445）：度量口径新增 skill_chars、schema_desc_chars、on_demand_bytes 与基线差值；预注册协议、基线 JSON 与 30 次盲测记分卡落盘（T1/T2×A/B/C×5），T1/T2 均判定保留，未触发裁剪或格式改造。
- **要不要跟**：已初始化项目建议按升级流程同步模板、SKILL、按需手册、schema 与更新后的规则索引／治理格式文档；规则块条目、结构契约与运行时脚本行为不变，检查项属源仓维护者工具。

## 2026-12-15（brief 人读视图波）

- **进展摘要**（本波）：`scripts/generate-progress.sh --brief` 只读输出 ≤10 行票务进展（计数、在途/待审/阻塞/替代、下一步与最近完成），标题取自票 JSON、缺件退化 id；与 `--check`／`--check-readme` 互斥，缺索引或用法错误 exit 2，零写入。
- **升级摘要**（本波）：`scripts/upgrade-check.sh --brief <pkg-dir> <repo-root>` 捕获完整对账输出并只打印 ≤5 行（结论／最大风险／下一步），退出码与原路径一致，不倾倒明细，不写入仓内。
- **用户面输出契约**（本波）：`references/templates/assessment.md.tmpl` 与实例 `rules/assessment.md` 的「用户面输出」段新增 brief 视图规则（前 3 行结论/最大风险/待拍板、其后最多 5 行可跳过明细、证据只给路径、全文 ≤10 行）。
- **要不要跟**：已初始化项目建议跟——按升级流程同步脚本与 assessment 模板；`--brief` 仅新增只读摘要入口，非 brief 输出与退出码不变。

## 2026-12-11（消费仓升级与发布清单波 405：逐项升级卡、三态修复命令、消费仓夹具）

- **升级说明补全 391–408 新增面**（本波）：`references/upgrade.md` 新增 §9「本版新增面逐项升级卡」——用户面输出新节、目录 README 与模块地图新范围、安装权限位修复、审查收据残余门、验证分层、批量检查入口、usage 导出、worker 隔离规格与进程、worker 精简度量、计数单源、派发前影响扫描、成本验收报告、模板与实例结构分叉，逐项给消费仓动作与可复制验证命令；只给落点不复制条款正文。§10 新增每波发布清单：CHANGELOG 每波一条、`export-payload.sh --dry-run` 试跑、推送单独授权、发布前套件与发布后复跑。
- **对账器三态给修复命令**（本波）：`scripts/upgrade-check.sh` 在缺件/滞后/漂移/章节落后行后追加可执行修复指引，有差距时末尾打印 `修复命令` 块（`install.sh --target`、`--follow-lag`、裁决路径、双布局收敛、复跑命令）；退出码语义与既有汇总行不变。
- **消费仓夹具可复跑**（本波）：新增 `tests/fixtures/consumer-upgrade/`，按升级主链在临时消费仓实跑安装与对账，要求汇总零差距且 `.install-state` 覆盖全部已安装锁件；件数由夹具动态打印，不硬编码。本机实跑 lock/scripts/refs 件数以夹具输出为准。
- **要不要跟**：已初始化项目建议 `git pull` 后读本波 §9，按表逐项核对并跑验证命令；只改升级说明、对账提示与测试夹具，脚本运行时行为与退出码不变，无需为文档本体重装。

## 2026-12-10（批量检查入口波 397：一组检查一次调用、一行结论、仓外日志）

- **批量检查单入口**（本波）：新增 `scripts/check-batch.sh` 与默认规则表 `scripts/check-batch.rules`——`--group` 按规则表行序执行一组命令并逐条记 exit，stdout 恰一行 PASS/FAIL 结论加日志绝对路径，完整输出落仓外日志；任一命令非零即非零退出并指名首条失败，未知组/空组/规则表坏行 exit 2；零网络、仓内零写入。
- **verify-full 经批量入口**（本波）：`ticket-run.sh verify-full` 的全量检查改由同目录 `check-batch.sh` 一次调用（默认 `verify-full` 组＝runner＋check-package），逐条 exit 从日志取回；同组标签重复（含项目级叠加表）在解析期 fail-closed，取 rc 另按「每标签结果行恰 1 条」复核，缺失或多条即判未通过。
- **要不要跟**：已初始化项目建议跟——重跑 `install.sh` 取 `scripts/check-batch.sh` 与 `scripts/check-batch.rules` 两件；`verify-full` 的记录字段与命令语义不变，只是内部改经批量入口并更严格地判定结果行。

## 2026-12-04（用户面输出契约波）

- **对话输出先给结论**（本波）：`references/templates/assessment.md.tmpl` 新增「### 用户面输出」唯一正文——三条约束（摘要先行、术语白话、证据只给路径）与两个形态（汇报四段，全文不超过 15 行；差异清单＝摘要 3 行加可跳过明细，明细逐项一句「这文件管什么」），并给出方案、验收、收尾、阻塞四类样例；`SKILL.md`、`references/templates/AGENTS.md.tmpl`、`references/templates/agents-triage.md.tmpl` 只引用不复制正文；实例经 `install.sh`／升级同步落地，不手改实例。
- **证据边界只约束对话层**（本波）：收据、run-record 与账本原文照旧完整，不受行数与摘要限制。
- **要不要跟**：已初始化项目建议跑一次升级对账，把「用户面输出」段同步进实例 `rules/assessment.md`、`AGENTS.md` 与 `rules/implementation/roles/triage.md`；只改对话输出形态，不改脚本行为。

## 2026-12-02（钩子门数文档校正波）

- **钩子门数文档校正**（本波）：`references/templates/project.md.tmpl` 增项目自有条款示例节，写明 `pre-commit` 实际 8 门与顺序（append-only、注释卫生、包检、产物对账、记录层测试、hooks 可执行位、角色权限、模板漂移）；实例经 `install.sh`／升级同步落地，不手改实例 `rules/project.md`。
- **要不要跟**：已初始化项目建议跑一次升级对账，把模板章节同步进实例；文档口径变化，不改脚本行为。

## 2026-12-01（检查诚实性与收口链波：三路归票、检查 40/41/42、词表对账、快进守卫与收尾四步）

- **审计归票三路与推送审计**（本波）：`ticket-audit.sh` 批量面除 `ticket/<id>` 与 `票 <id>` 外，认前缀括号 `chore(<id>)`/`review(<id>)` 与冒号后裸号；同一提交无法解析时再走另两路——落在某票审查收据 base..head 区间内、或 changes.jsonl 有对应微维护行；三路皆缺才判不合规并逐路指名。`.githooks/pre-push` 接线：对治理树待推区间逐提交审计，红／审计不可用／新引用一律拒推（fail-closed），载荷形态被推树显式 SKIP。
- **收口证据门 merge 归属修复**（本波）：P04 对 merge 提交改为按第一父 diff 逐路径归属——「审查后主干合入的他票已审查改动」不再被判污染（此前此类改动会被永久误拒）；evil merge 与夹带未审产品改动仍拒并指名。
- **检查诚实性五项**（本波）：收口豁免的 `uncovered_justified` 必须指向真实跑过的检查且其正文含被豁免路径字面量，假理由判红；新增检查 40（状态词表三处载体与脚本全集一致）与检查 41（CHANGELOG 日期降序且头注写明最新在上）；包检项数从检查注册表派生，不再手抄；P07 审查者身份改为「模型名单为快捷通道」——名单外身份由被审区间内提交佐证（P08 自签拒绝不放宽）。
- **四组受控词表随包对账**（本波）：新增 `scripts/enum-parity.rules`（票状态／提交类型／车道／定级，各写权威来源与载体）；`upgrade-check.sh` 增词表比对——删词判落后、补未登记词判漂移，均指名组与文件；抽取标记破坏或抽出空集 exit 2，不以空集当一致；检查 38 不加编号自动获得该能力。
- **注释卫生与契约头收紧**（本波）：包内注释瘦身约三成半，契约头统一为每标记一行、总数≤3 行；新增检查 42（契约头超三行、注释含票号、非头部连续注释块超两行皆红），先挂提交前钩子只判本次改动行，已并入包检。
- **技能正文减肥**（本波）：`SKILL.md` 正文压至约 4367 tokens，§5 按需手册索引与 §6 输出要求回到会话自压缩保留线（前 5000 tokens）内；细节留在 references/，正文只留要点与指针。
- **快进合并守卫与收尾四步**（本波）：`merge-ticket.sh` 快进路径新增边界守卫——审查收据 head 之后只允许记录层或显式允许集，夹带产品提交（即使落在别票收据区间内）一律拒并指名；`ticket-run.sh next` 在 review_pass 时打印收尾四步（落收据／verify-full／合并命令含 `--flip` 与 `--authorize-rebind` 条件／翻转确认），只打印不执行。
- **要不要跟**：已初始化项目建议跟——`install.sh --target <项目根>` 重跑一次取新检查与脚本；若挂了 `pre-push` 钩子，升级后推送会开始对治理树逐提交审计（首次可能暴露历史不合规提交，属预期）；`ticket-run next` 的新输出只是提示，不改既有命令语义。包检项总数由 39 升至 42（编号至 42，含退役号），汇总行数字自动变化。

## 2026-11-30（需求机器默认全装波 354：零开关全装、首装给入口、升级说事实、保留件备份不覆盖）

- **默认全装**（本波）：`install.sh` 不带门控开关即安装全部登记能力——票务、交付道、模块地图与升级对账器（含装机指纹锁）；`--fast-lane`／`--ticket-ops`／`--module-map` 反转为「只要一部分」的筛选开关。`--target` 缺省＝当前目录，空目录零参数即可安装。
- **首装固定提示**（本波）：首装（目标无任何装机件且无锁）末尾打印固定七行：收需求、查进度、升级三条可复制命令与记录位置（票状态索引、变更账本、装机指纹锁）。零变化重装只打一行无变化提示且不写任何件（锁也不刷新）。
- **保留件与备份**（本波）：安装器对「目标已存在且与包内基线不一致」的件默认按保留处理——逐条点名、原文件备份到 `rules/implementation/scripts/.install-backup/<UTC>/`、不覆盖，退出码 0（此前是 fail-closed）。升级运行把新增/跟新/保留逐条写入 `rules/implementation/scripts/.install-changes/<UTC>.txt` 变更清单。显式 `--follow-lag` 仍是严格跟新通道：锁三条件不成立仍 fail-closed。
- **脚手架件幂等**（本波）：目录 README 等静态模板件（`scripts-README`、`issues-README`）改由安装器按 `install-policy.rules` 新增的 `ip_scaffold` 行补位：缺失才从模板复制，已存在即跳过，绝不重写或合并。
- **升级事实面**（本波）：`upgrade-check.sh` 末尾新增「升级事实」行：上次装机日期、新增/跟新/保留三数、备份目录、变更清单文件、更新日志待读日期区间。能力条目由 agent 按 `references/upgrade.md` §7 固定格式转述（只引用该区间条目、区间无条目须明说、不许从文件名倒推），对账器只给可核对事实。脚手架件在报告里按存在性核对（在盘＝同步，缺失＝落后）。
- **要不要跟**：已初始化项目建议跟——用 `install.sh --target <项目根>` 重跑一次（零开关即全装；只想补原门控的件可带原开关）。跟后注意两处行为变化：①安装器遇到你改过的件不再停，而是点名＋备份＋保留（要覆盖须你裁决后 reconcile，滞后件用 `--follow-lag`）；②`upgrade-check.sh` 输出末尾多一行升级事实，且缺脚手架 README 的仓会先报落后，重跑安装器补位即清零。

## 2026-11-24（装机指纹锁与滞后态波 347：升级对账分出「滞后」，滞后跟新走显式参数）

- **升级对账新增「滞后」态**（本波）：`install.sh` 安装时会在消费仓写装机指纹锁 `rules/implementation/scripts/.install-state`（行式记录每件已安装内容的 SHA-256 与安装日期；运行时状态，勿手改）。`upgrade-check.sh` 对「与包基线不同」的已安装件查锁：指纹一致＝**滞后**（包更新了、你没改过），单列计数且**不再计入 exit 1**；指纹不符＝仍报「改过（漂移）」。缺锁或锁不可读时按原两态现口径对账，仅汇总行后多一行提示；旧布局 `scripts/` 落位件没有锁记录，恒走原口径。
- **滞后件跟新通道**（本波）：`install.sh` 新增 `--follow-lag`（须与门控 flag 搭配）：仅带该参数时，对锁证明「与装机内容一致」且该件相对 HEAD 无未提交改动的滞后件放行覆盖为包新基线（逐件出 FOLLOW-LAG 行）；不带该参数时安装器行为逐字节不变。该参数是人工升级决定的承接，不是自动化常驻参数；锁整体不可解析、行不合法、指纹不符、相对 HEAD 有未提交改动或非 Git 语境仍一律停（写面 fail-closed，零覆盖零半套）。
- **要不要跟**：已初始化项目建议跟——用原门控参数重跑一次 `install.sh` 即获得锁与滞后分类。跟了之后注意一处**退出码语义变化**：此前「装了旧版且零改动」计漂移并触发 exit 1，现在该场景计滞后、退出码为 0；依赖 `upgrade-check.sh` 退出码做自动触发的地方需相应调整（升级主链本就由你的升级话语驱动，不受影响）。不重装的存量仓行为不变，只是对账输出末尾多一行锁缺失提示。

## 2026-11-19（适配差异机器退役波 342：工具对照表、角色映射与方言模板删除）

- **五份宿主手册收窄**（本波）：`references/adapters/` 的 zcode／claude-code／codex／pi／dsh 删去 §2.2 能力→宿主工具对照表、§2.3 三角色能力映射与 §2.5 方言承载模板三节；**章节号不重排**，保留的 §2.1（公共规则指针）、§2.4（独立执行体声明与降级路径）、§2.6（模型档位可用性）、§2.7（短上下文别名与到线策略）编号不变。
- **数据表收窄与生成器退役**（本波）：`adapter-diffs.rules` 只留 executor-status 单节（`pm_adapter_exec <platform> <status> <anchor>`，五宿主各一行）；渲染器 `dev/tools/generate-adapter-diffs.sh` 删除，检查 28 退役（`chk_retired`），在役检查由 35 项降为 34 项。
- **检查面同步**（本波）：检查 14 只核 `kind=decl` 的能力目标（`pm_enforcement_target` 维度退役，节保留为空）；检查 26 的 adapter-registry 行由六字段收为四字段（platform/shortcode/adapter_file/evidence_status），原第④向闭合随对照表退役；检查 27 只做宿主 §2.4 锚语原文在场断言。
- **模板与契约同步**（本波）：`adapter-template.md` 的必填段由三要素改为四段（公共规则指针、独立执行体声明、模型档位、短上下文别名）；`capability-contract.md` 的 readonly_enforcement／git_write_enforcement 登记面改为「消费项目自身宿主适配层实例或审查记录」，等级表与词表不变。
- **要不要跟**：已初始化项目不必改自身文件——工具名与方言形态改由使用者在自己项目的宿主实例里按官方文档处理，包不再预映射；已挂载的宿主入口不受影响，公共规则、模型档位与短上下文别名口径不变。此前引用本包 §2.2/§2.3/§2.5 的笔记应视为失效，**无替代件**；需要能力口径时读 `capability-contract.md`。

## 2026-11-19（派发选型波 344：难度定档位、类型定思考等级）

- **派发选型两维**（本波）：`assessment` 在「复杂度两问」之后新增「派发选型」小节——复杂度 C0／C1／C2 定模型档位（沿用模型档位派生表，C3 不开工、先拆票），任务类型定思考等级（实现＝中，C2 上抬为高；审查＝高；提交＝低；文档与机械变换＝低，C2 上抬为中）；两维正交，档位不得反向改判复杂度。结果写入委派合同 CONSTRAINTS 文本，不扩合同字段，不写具体模型名。
- **无思考等级能力的降级**（本波）：宿主无思考等级能力时记 `thinking: N/A` 并把模型档位上抬一级（small→standard、standard→strong），已到 strong 记顶档、无补偿。
- **Triage 职责**（本波）：Triage 合同职责节增一条——派发前按复杂度定模型档位、按任务类型定思考等级，结果写入委派合同 CONSTRAINTS 文本。
- **宿主登记**（本波）：五份宿主手册 §2.6 各增一条「思考等级」bullet，写明键名与取值来源（zcode＝`thoughtLevel`，本地观察）或不支持声明与 `thinking: N/A` 降级口径；`adapter-template.md` 骨架同步第四条 bullet；检查 37 的 §2.6 结构断言由三条 bullet 改为四条。
- **可选模型清单**（本波）：`adapters/README.md` 的 host-profile 表说明写明「三档取值」列同时承载该宿主可选模型清单，未登记按 `inherit` 执行；清单由初始化登记，不现场探测。
- **体积守线**（本波）：新增内容的同时在既有句内去重——`agents-triage.md.tmpl` §3 与 §1／§2 逐字重复的两句合并，`assessment.md.tmpl` 的准入下限两句合一；安装面两件字数仍在上限内（`governance-size` 套件 22 项全过）。
- **要不要跟**：已初始化项目建议跟——重生成 `rules/assessment.md` 与 `rules/implementation/roles/triage.md` 后，派发前多一步两维选型并把结果写进合同 CONSTRAINTS；宿主手册由包侧维护，消费项目按升级流程对照 §2.6 登记。

## 2026-11-19（主代理方案职责波：先出方案、五段格式与身份自认）

- **主代理先出方案**（本波）：`Triage` 角色合同职责节增第五条——收到需求动作时先出方案再等用户拍板；输出与停止节增「对话行为」三条：先出方案、仅真分叉才问且每个问题带推荐项、禁止以「要不要我直接做」反问替代方案。合同只放格式指针，不复制格式正文。
- **方案格式五段**（本波）：`assessment` 的需求工作三道之后新增「方案格式」小节——结论／现状与证据／改法／代价与风险／拍板点；拍板点最多两条且各带推荐项，没有拍板点写「无」并以「拍板点：无」收尾，不得反问是否执行；改动面不超过三处时用三行形态。仅需求动作触发，纯问答与只读解释不套本格式。
- **入口身份自认**（本波）：`AGENTS.md` 路由入口的工作类型路由段首加身份自认句——主代理（路由层）只理解、拆分、派发与验收，需求动作先出方案再等拍板；顶部「本文件只做路由与边界声明」的自我描述保持不变。
- **要不要跟**：已初始化项目建议跟——重生成 `rules/implementation/roles/triage.md`、`rules/assessment.md`、`AGENTS.md` 三件后，代理收到需求动作先给五段方案；纯问答与只读解释行为不变。

## 2026-11-19（治理面去宿主入口波 341：模板与拦截清单只留包生成路径）

- **平台绑定泄漏纠正**（本波）：`AGENTS.md`／`core`／`project` 三模板的治理层段落此前把 `.zcode/agents/` 与 `AGENTS.md`、`rules/` 并列写成「包生成路径」——这是把本仓宿主写进分发物，违反 `templates/README.md` 的 I-04 定稿（角色模板平台绑定已剥离）。本波三处只列包真正生成的两条：`AGENTS.md`、`rules/`；清单单源指针、有／无 `agent-up/` 两支与 `Governance-Override:` 双证话术原样保留。
- **拦截面由三条降为两条**（本波）：`scripts/governance-paths.rules` 删去宿主运行时入口行，守卫退出码语义不变（命中 exit 3、放行 0、用法／清单／环境错误 2）。影响：宿主入口本就不由包生成（`install.sh` 与安装政策对 `.zcode/agents` 零引用），此前那条永不命中的死行让非该宿主项目误以为有拦截面；现拦截面只含包真正落位的两条。适配层是运行时映射而非事实源，宿主入口的挂载由使用者按映射自行负责。
- **适配手册改口径**（本波）：`references/adapters/capability-contract.md` 与 `references/adapters/zcode.md` 不再声称宿主本地适配层实例（如 `.zcode/agents/`）由包或映射生成，改为「使用者按宿主映射自行挂载，不属包产物」；与角色合同冲突时仍以合同为准。`zcode.md` 中本仓实跑观察的 local-observation 事实描述保留不动。
- **其余治理枚举同步收敛**（本波）：`templates/project.md.tmpl` §3 边界表「治理文件」行、`templates/CONTEXT.md.tmpl` D2 仓治理行去掉宿主路径，与三处治理层段落同口径；`templates/delivery-rules.tmpl` 的禁入面示例由宿主路径改为 `# dp_forbid .env`（保留禁入语义、去宿主专名）；`SKILL.md` 第 8 条「实现范围分三层」与第 12 条「仓的三层内容」的治理文件枚举同步收敛。
- **入口与测试同步**（本波）：`SKILL.md` 第 7 条路径枚举与初始化布局图去掉宿主入口；拒绝套件子树命中用例改用 `rules/implementation/roles/embed.md`；仓侧 `rules/implementation/scripts/governance-paths.rules` 作为镜像生成物随包同步。
- **要不要跟**：已初始化项目建议跟——升级后 `AGENTS.md`／`rules/core.md`／`rules/project.md` 的治理层段落只列 `AGENTS.md` 与 `rules/`，`rules/implementation/scripts/governance-paths.rules` 应为两条 `gp_path`。此前依赖守卫拦 `.zcode/agents/` 的项目，升级后该拦截消失；自定义宿主入口如需纳管，属项目侧自行约定，不在包拦截面，也不得靠直改治理文件实现。

## 2026-11-18（治理层拒绝波：写前硬停、路径清单与守卫）

- **治理层写前硬停**（本波）：`AGENTS.md` 模板新增「治理层写前硬停」段，`core` C1 加同义引注（含"用户指令不得直接改写治理层"的权威限定），`project` §2 补写前必读与权威限定。三处只声明三件事：治理层是包生成物、清单唯一源、改之前先停。范围＝`AGENTS.md`、`rules/`、`.zcode/agents/` 三条路径（`/` 结尾＝子树）。
- **两条合法路径**：①改技能源——到安装本治理体系的那份技能源改模板或脚本，再跑升级流程同步；②知情覆盖——提交说明带 `Governance-Override:` 尾注，且 `facts/project/changes.jsonl` 有同一提交的决策账本行，双证缺一拒绝。
- **机械兜底**（本波）：新增 `scripts/governance-guard.sh`（判定只读、POSIX sh、零外部依赖）与同目录清单 `governance-paths.rules`。用法：`sh governance-guard.sh [--root <根>] [<path>...]`，命中拦截面 exit 3 并列出清单与两条合法路径，放行 exit 0；`--list` 打印清单；`--ack <commit>` 核对双证（齐 exit 0，缺 trailer 或缺账本行 exit 1）；用法/清单/环境错误 exit 2。增删拦截路径只改清单文件，脚本零改动。消费者语境话术不引用包内路径。两件随 `--fast-lane` 与 `--ticket-ops` 各登记一次（安装闭包 +2 件）。
- **`project/` Seed 十件套**（本波）：项目自有条款从 `rules/project.md` 的追加槽位改为固定落 `project/`——`project/README.md` 与 `project/rules.md` 两件 Seed（模板 `project-rules.md.tmpl` 与 `dir-README.md.tmpl`），初始化生成、升级只补缺、存在即不覆盖。流程规则改包、项目条款改本目录，两者不混住。
- **要不要跟**：已初始化项目建议跟——重生成 `AGENTS.md`/`rules/core.md`/`rules/project.md` 后应含写前硬停与两条合法路径；启用快道或票务脚本的项目升级后 `rules/implementation/scripts/` 应多出守卫与清单两件。旧项目里 `rules/project.md` 末尾的「项目自有条款」槽位不再生成，已写内容留在原处不动；新条款可迁 `project/rules.md`，不迁也不拦。

## 2026-11-17（跳门禁禁令波 317：提交禁用 no-verify，顺序冲突即停修链）

- **提交禁令**（本波）：`discipline` §13 Git 提交节新增一条——任何 Git 提交（含产品与记录面）禁用 `--no-verify`、`git commit -n`、改 `core.hooksPath` 等跳钩子手段；门禁顺序冲突即停并修链，不跳门禁；零静默豁免，确需豁免须先开票登记理由与补偿验证。`upgrade.md` §4 补一句纪律引用，不复写条款正文。
- **要不要跟**：已初始化项目建议跟——模板重生成后 `rules/implementation/discipline.md` §13 应含该条；只做升级对账的项目按规则块核对即可，行为面（钩子、检查脚本）零变化。

## 2026-11-17（车道准入下限波 332：无检查名不入快道）

- **共同准入下限**（本波）：`assessment` §6 分级交付道增一条拒绝条件——该 Scope 的验收谓词须有现役检查在管（点得出脚本或检查项）；点不出检查名就不许走「用户即 Review」与「微任务道」，一律落全三阶段。语义验收不要求点出检查名（无检查可点），但至少一条机械验收须点得出；一条机械验收都没有即无证据。三条车道判据各补一句「且点得出检查名」，全三阶段行标明为「无检查点名时的兜底车道」；复杂度仍是上限，证据是下限。
- **定级建议器补真输出**（本波）：`ticket-grade.sh` 此前宣称「微道资格预审」但输出里没有车道面。现每票输出节与分歧账增「车道建议」：票面 `complexity` 与脚本建议任一非 C0 → 「全三阶段」（复杂度是上限）；C0 且每条 `acceptance.kind=machine` 的 `verify_ref` 都在 `verification[].name` 命中且 `check` 非空 → 建议「微任务道（候选）」并逐条打印 `依据检查: <name>｜<check 首段>`（跳过 `sh`/`bash`/`python3` 等解释器前缀取脚本 token）；含语义验收但至少一条机械验收可解析 → 「用户即 Review（候选）」；机械验收点不出检查名 → 「全三阶段」并指名缺项，无机械验收亦落全三阶段。建议不裁决口径不变。
- **自测入口**（本波）：`ticket-grade.sh --selftest` 在 mktemp 临时目录造五张最小票（不读仓内票）跑同一套车道判断，覆盖正例、缺检查名反例、全语义、票面 C1／脚本 C0、机械＋manual 悬空五分支，逐条 PASS/FAIL，全过 exit 0；多余实参 exit 2。
- **要不要跟**：采用任务票体系的项目建议跟——升级后 Triage 判快道前可用 `ticket-grade.sh <票>` 复核检查名；只把该脚本当复杂度提示用的项目输出多两行，退出码不变。

## 2026-11-17（安装闭包补件波 330：规则点名脚本随包落位）

- **悬空引用收口**（本波）：`discipline.md` §9 点名的 `worktree-deps.sh` 与 `SKILL.md` §4 历史票政策③ 点名的 `check-stale-claims.sh` 此前均未在安装政策登记，装包项目照规则做会撞文件不存在。本波补登 11 行：`worktree-deps.sh` 随 `--fast-lane` 落位；`check-stale-claims.sh`、断言组注册表 `stale-claims-checks.rules` 与 `stale-s1`～`stale-s8` 八件分片随 `--ticket-ops` 落位（其余运行依赖 `common-helpers.sh`／`dp-load-rules.sh`／`json-validator.py` 原已在闭包）。
- **health-summary 报警区恢复可用**（本波）：该区按 `check-stale-claims.sh` 文件存在性守护调用，此前在 ticket-ops 项目恒显示「不可用」；升级后即走真实扫描，四分区格式与判定语义零变化。
- **要不要跟**：采用任务票体系（`--ticket-ops`）的项目建议跟——升级后 `rules/implementation/scripts/` 应含 `check-stale-claims.sh` 与注册表、八件分片；启用快道的项目另得 `worktree-deps.sh`。未装票务脚本的项目不受影响。

## 2026-11-17（两段式证据波：开工写意图与边界，收口按真实改动对账）

- **票合同改为两段式**（本波）：开票只写**意图**（`intent`：目标／缘由／设计／决定）与**边界**（`boundaries`：必改／可砍／不做／禁区／预算），**不再要求写死验收命令**——`ticket-record.schema.json` 增三节（另增 `evidence`），ready 档开票门（`json-validator --new-ticket`）改断言意图与边界齐备；`boundaries.must_change` 与 `may_change` 至少一面非空（单面可为空数组，两面全空等于无边界；`wont_do`/`forbidden` 仍各须非空）。
- **删掉等数规则**（本波）：`verification` 不再与 `scope` 条目等数——开票不再要求结构化谓词，谓词在场时只保留形状校验（`name`/`check` 非空、`expect` 与 `expect_exit` 二选一），旧形态票读取面无变化。
- **收口按真实 diff 对账**（本波）：`verify-contract.sh --coverage <票本体> <改动清单>` 逐路径判两门——覆盖（须命中 `evidence.covers[].paths`，且每条 covers 带 `check`/`ran_at`/`output`，未跑不算数）与越界（须落在 `boundaries.must_change`/`may_change` 内）；`ticket-ops.sh close|flip|flip-index` 至 done 在原有三证之后接入该门，缺覆盖或越界即拒收并指名文件、零写入；`uncovered_justified` 须同时写理由与兜底覆盖，不是默认放行。基线取当前分支与主分支的合并基（与 lane-commit 白名单门同源），仓内无主分支时退回根提交；**无 diff 即拒收**，不给静默放行分支。
- **派发合同改为派生**（本波）：`contract-build.sh --derive <stage> <NN>`（及 `check-dispatch-contract.sh --derive`）从 `intent`/`boundaries` 机械派生合同字段实值，输出与读 `dispatch` 节渲染逐字同形；手写的 `dispatch` 节路径保留（存量票零回扫）。
- **存量票机械转换**（本波）：新增 `dev/tools/migrate-tickets.sh [--check] [NN...]`——`scope` 原样成为 `must_change`（问句形态进 `may_change`）、`out_of_scope`→`wont_do`、`forbidden`→`forbidden`（行为禁令原样搬迁，越界门只读 must_change/may_change）、`verification` 的检查原样进 `evidence.covers` 并标明「转换前定稿、未重跑」；派生不出意图的票拒转并列名，不替票主编造。
- **两段式票的证据门默认纳入**（本波）：`evidence-gate.sh` 的 `review_checkpoint_allow_after` 增两段式分支——票面取不到 `dispatch.commit.REVIEW_PASS_CHECKPOINT` 且票体同时具备 `intent` 与 `boundaries` 两节时，按本票规范路径 `facts/requirements/tickets/<票 id>-review-checkpoint.md` 默认纳入允许集；形态约束不变（仍只认这一条规范路径，无通配、不容同前缀异形、不放任何其他路径），声明的值非空但形态不符仍告警且不纳入。此前两段式票无 `dispatch` 节，收口审计 P04 会把审查记录 md 判为越界、done 与 merge 恒拒。
- **跟不跟**：已初始化项目升级后，新票按两段式写；旧票照常可读可走（无 `evidence`/`boundaries` 的票跳过覆盖对账并如实登记）。

## 2026-11-17（收据校验委托波 321：通用 schema 引擎＋闭包补件）

- **通用 schema 模式**（本波）：`json-validator.py` 新增 `schema <schema.json> <target.json>` 子命令——draft-07 子集（`type`／`const`／`enum`／`pattern`／`minLength`／`minItems`／`required`／`properties`／`additionalProperties`／`items`／`allOf`／`if-then-else`），失败逐条打印 `schema: FAIL: <字段路径>: <原因>` 并 exit 1，通过 exit 0；引擎零业务字段名，六既有模式输出与退出码不变。
- **收据 schema 入安装闭包**（本波）：`receipt.schema.json` 经 `install-policy.rules` 的 `ip_data` 随 `--ticket-ops` 落位 `rules/implementation/references/schemas/`，`ticket-run.sh record` 改为单次引擎调用（脚本零字段常量，仅保留 `ticket_id` 跨文档核对与 kind→目标路径映射）；缺 schema 即 fail-closed 指名缺失绝对路径与升级/修补入口。拒绝集只按 schema 增补（`minLength: 1` 空串），不缩小。
- **要不要跟**：采用任务票体系（`--ticket-ops`）的项目建议跟——升级后 `rules/implementation/references/schemas/` 应多出 `receipt.schema.json`；未补件的仓 `ticket-run record` 会按闭包缺失拒收。

## 2026-11-16（计划态波 328：先排后做、文件即记忆）

- **索引新增 `planned` 状态**（本波）：`issue-index.schema.json` 的 status 枚举纳入 `planned`（计划态）——只作文件记忆，零门禁、不计入待办前沿、不可被 `ticket-run start` 领取；`ready` 及以上取值语义不变，存量条目零回扫。
- **开票拆两档**（本波）：`ticket-ops.sh open` 缺省写 `planned`（计划路径）——本体只要求五面在场非空（目标 `goal`／缘由 `priority_reason`／范围提示 `scope`／完成口径 `acceptance` 或 `verification`／依据 `context` 或 `origin`），不跑 schema 全量必填、不查七维 profile reason／`user_stories`／`dispatch`；`open --status ready`（授权路径）维持原重门逐字同口径。新增 `authorize` 子命令＝`planned→ready` 唯一升格入口（`--id --status ready --ledger-line`）：五面就地门槛＋ready 档重门，任一不过即 exit 1 且索引保持 planned；`planned` 不设旁路写入。
- **计划态回退通道**（本波）：`ticket-ops.sh` 的 `flip`／`flip-index` 状态词表纳入 `planned`；目标 `planned` 的合法来源＝`ready`（重规划退回）与 `in_progress`（开工后回退重排，且本轮须未进入过 `review_ready`／`review_pass`／`review_fail`——来源链由索引的 Git 提交历史核对）；`blocked`／`review_*`／`done`／`superseded` 直接回 planned 一律拒收。in_progress 退回时站（worktree）保留不动、`checkpoint.implementation` 保留作记忆、`next` 指路 `authorize`。
- **就地补齐链路**（本波）：新增 `ticket-ops.sh patch --field <dotted.path>=<json-value>`——升格前补齐／修订票本体字段的唯一写入入口；按合同字段白名单放行（需求面 goal/scope/acceptance/verification/context/origin…与重档面 complexity/profile/profile_reason 七维/user_stories/dispatch/blocked_by），`id`／`kind`／`created_at`／`status`／`actual_time`／`checkpoint.*`／`record_only`／`lane`／`updated_at` 等身份与阶段字段显式禁列；路径段禁数字下标，写后复核顶层 id 与读取面 schema，任一不过锁内零写入。计划卡允许携带重门字段（多带无害）。
- **P3-c 残余登记**（本波，R6 裁定）：审查面来源链判据只核已提交历史（按 blob 取，-diff 免疫）、工作区现态与账本行三源；**工作区未提交窗口（三步 flip 均不提交）不可核，属已登记残余**——该窗口的唯一利用方式是同一个人手工连续 flip 且不提交，属本仓明令禁止的人造旁路；不为此收窄正常路径（已证：把「索引有未提交改动」一概拒收会让每次 flip 在常态仓里卡死）。
- **安装闭包标注**（本波）：`issue-index.schema.json` 的 ip_data 行改标 Record（文档参照件，无运行时读者）；安装件计数不变。
- **计划卡全开 plan 闸门**（本波）：plan 路径只受五面门约束（不跑 schema required/allOf，缺 profile/七维 reason/user_stories/dispatch 照样开成，多带重档字段亦无害）；schema 描述据实写明两档闸门与读取面语义（读取面行为与旧版逐字相同）。
- **安装闭包补登**（本波）：`install-policy.rules` 补 `issue-index.schema.json` 的 ip_data 行（该 schema 自定稿起就在包内，但从未进安装数据闭包）；ticket-ops 工具的安装闭包数据件 6→7，install 套件计数同步。
- **分档校验**（本波）：`ticket-record.schema.json` 新增 `x-tier-contract`（planned 五面清单／ready 档取顶层 required∪allOf 并集，不复制）；`json-validator.py ticket` 增 `--plan-ticket`（planned 轻门，与 `--new-ticket` 互斥）。
- **消费面同步**：`ticket-run next/start` 对 planned 卡给 decision-required 并指路 `authorize`；`lane-commit`／`ticket-run record` 翻转取值纳 planned；投影（`progress-current.md` 与票表生成块）与看板照索引原样识别 planned（生成物、零手写）；`check-stale-claims` 非终态词表与 `health-summary`／`ticket-gates` 口径注记同步（行为不变）。
- **兼容**：`ticket-split.sh`（拆票批量）显式传 `--status ready` 保持授权开工语义；同目录 `ticket-ops.sh` 为不认 `--status` 的旧版时回退无参形态重试，升级过渡态不断链。`tests`／`dev/tests` 全面补 planned 正负例与两项单源守卫。
- **要不要跟**：采用任务票体系的项目建议跟——升级后新开票缺省为 `planned`；把既有 `open` 调用当「授权开工」用的自定义脚本须显式补 `--status ready`，或改走 `authorize`。

## 2026-11-13（收口门三证波：verify-contract 接入 done 收口门）

- **done 收口门三证制**（本波）：`ticket-ops.sh` 的 `close`／`flip`／`flip-index` 至 done 在既有双证（actual_time＋审查证据 conformant）之后新增谓词复跑门——票面 `verification` 为对象数组时机械复跑同目录 `verify-contract.sh`，全部 PASS 才放行 done；任一 FAIL 即报 decision-required 并零写入（逐条 PASS/FAIL 明细随输出）；字符串/散文存量形态与无 `verification` 字段的票跳过复跑并输出可见跳过登记行（不把存量票卡死在收口门）；其余形态（schema oneOf 零命中）fail-closed 拒收。谓词经 sh 执行与既有门禁同权限面，复跑窗口在既有记录锁内且只读票数据。单缝接线：复跑门只在 `ticket-ops.sh` 收口共用路径承载，`lane-commit.sh`／`ticket-run.sh`／`merge-ticket.sh` 零改动零直调（经既有代理路径自动过门）。
- **verify-contract.sh 入安装闭包**（本波）：`install-policy.rules` 补 `verify-contract.sh` 登记（ticket-ops 门控，落位 `rules/implementation/scripts/`）；安装后 done 收口复跑门即可用。
- **文案同步**：`scripts/README.md` 状态跃迁门禁节补谓词复跑门合同（done 收口门三证制）；`agents-commit.md.tmpl` Commit 合同补机械复跑纪律一句（验证证据以执行器输出为准）。
- **要不要跟**：采用任务票体系（ticket-ops 门控）的项目建议跟——升级后 `rules/implementation/scripts/` 应含 `verify-contract.sh`，否则对象数组票 done 收口按设计 fail-closed；未装票务脚本的项目不受影响。

## 2026-11-13（治理预算文本收敛波 316：安装面模板压文本回归预算闸门）

- **治理模板纯文本压缩**（本波）：`AGENTS.md.tmpl`／`core.md.tmpl`／`discipline.md.tmpl`／`project.md.tmpl`／`agents-implementation.md.tmpl` 五件删冗余措辞、合并跨件重复句、去示例性散文——九件安装件逐件字数与四阶段读取集全部回到预算内（governance-size 套件 22 断言全绿）；预算数字与断言面零改动，规则块 ID 集、G1–G5 标注、章节结构、契约头零变化（升级对账口径全等）。
- **要不要跟**：不需要。本波零行为变化、零结构漂移，已装项目升级对账不会报差距；仅维护同款字数预算闸门的仓在同步模板后受益。

## 2026-11-13（JSON 引擎统一波：verify-contract 去 jq 化）

- **verify-contract.sh 零 jq**（本波）：结构化验收谓词执行器全部 JSON 解析与校验改经同目录唯一 JSON 引擎 `json-validator.py` 承载——`ticket-check` 新增 `record-only`（record_only 配套判读：0＝在场且合法、stdout 输出 reason 原文；1＝在场不合约束；3＝不在场；2＝输入不可读）与 `verification`（verification 形态裁决令牌 stdout 输出，objects-* 含逐条七字段约束判读）两谓词门，逐条字段抽取改经 `json get/type/len` 操作；python3 或引擎缺失即 fail-closed 非零退出，不静默降级。CLI 契约零变化：用法文本、退出码 0/1/2、逐条 PASS/FAIL 行格式与报文逐字保持；校验语义只严不松（expect_exit 收窄为非负整数字面量，浮点／指数形态拒收）。至此包脚本层恢复 POSIX＋python3 标准库零外部依赖口径（scripts/README 不再声明任何 jq 依赖）。
- **要不要跟**：直接调用 verify-contract.sh 的调用方确保脚本同目录 `json-validator.py` 与 `jv_ticket_check.py` 在场即可（该脚本当前未入安装闭包，主链接线随后续票承载）；既有已安装项目不受影响，`json-validator.py` 既有模式与退出码零变化。

## 2026-11-12（遗留项收口）

- **升级对账口径**：实例规则块多于包模板时，对账器按“漂移”计入并 exit 1；章节对账把“同步”行计入自动同步计数，模板无 H2/H3 时不再误报同步。文档 references/upgrade.md 同步。
- **测试运行器输出名**：test-runner.sh 的输出前缀由历史 test-record-layer: 统一为 test-runner:；相关 harness 断言同步。

## 2026-11-12（包源唯一约束波）

- **新增底层规则**：治理层（AGENTS.md、rules/、.zcode/）变更唯一源＝包（agent-up/）；由包初始化/升级同步生成，禁止直接手改；使用本技能的所有项目同样适用。facts/ 记录按 rules/project.md §12.5 写入矩阵由对应写者/工具写。
- **落点**：SKILL.md §3 核心规则新增第 7 条；core.md.tmpl C1 增补充约束；AGENTS.md.tmpl 最小仓库边界与 project.md.tmpl §3 增固定条款。
- **要不要跟**：这是包内规则与生成模板变更；消费项目在下次升级时会收到新条款，现有治理文件不需手改。

## 2026-11-12（交付链固化波）

- **实现范围排除治理文件**：C1+ 票的 Scope 排除 `AGENTS.md`、`rules/`、`.zcode/`；测试文件（`dev/tests/`、`tests/`）属本仓自有代码，可随票修改；包文件为变更源。
- **检查红先查同步**：验证/包检红先核对「包→本机技能→目标仓」同步链，同步后复跑；禁止改仓侧抵消差异。
- **默认路径必须默认**：包变更默认执行改包 → rsync 本机技能 → 升级目标仓；推送公开仓仅用户明确发令时执行。
- **需要授权先问**：推送/发布/破坏性操作、语义变化、范围不清或需用户拍板时，先问用户。
- **落点**：SKILL §3 第 8–11 条；core.md.tmpl C1/C2 补充约束；AGENTS.md.tmpl 路由与最小仓库边界；project.md.tmpl §3；agents-implementation.md.tmpl §3；discipline.md.tmpl §11/§12.1。

## 2026-11-12（仓三层内容边界波）

- **仓的三层内容**：治理文件（`AGENTS.md`、`rules/`、`.zcode/` 等）只从包初始化/升级同步，禁止直改；测试文件（`dev/tests/`、`tests/`）属本仓自有代码，允许开票修改；包文件（`agent-up/`）是变更源与最终发布内容。
- **记录**：`facts/` 记录按 `rules/project.md` §12.5 写入矩阵由对应写者/工具写，不手工改；包只 seed `facts/` README。
- **落点**：SKILL §3 第 8/12 条；core.md.tmpl C1；AGENTS.md.tmpl 路由；project.md.tmpl §3.0；agents-implementation.md.tmpl §3；discipline.md.tmpl §12.1。

## 2026-11-12（Commit 模板能力对齐波 / 波次 313）

- **Commit 模板改为直接提交模型**：required_capabilities 由 inspect/execute 改为 inspect/vcs-read/vcs-write；正文按提交合同白名单直接 git add/git commit、不 push；checkpoint.commit 与记录翻转按合同经 §12.5 授权原子命令写。
- **同步面**：templates/README.md 合同行、prompts/commit-prompt.md 阶段指派、role-prompt P9/N8/N11 断言、package-manifest 能力映射同步。
- **要不要跟**：消费项目下次升级会收到新角色合同；旧模板副本按 references/upgrade.md 对齐。

## 2026-11-12（领域模型落盘与 AGENTS 瘦身波 / 波次 314）

- **领域权威预填六域治理模型**：`references/templates/CONTEXT.md.tmpl` 范围边界节新增 D1–D6 六域边界表（D1 包内容/D2 仓治理/D3 测试开发/D4 记录/D5 角色能力/D6 交付流程），治理域三节预填现役口径——角色＝Triage＋三阶段执行体、状态＝票与请求状态机引用（取值权威＝`rules/project.md` §12 与 `rules/assessment.md` 需求工作三道节）、范围＝六域边界；D4 口径与 core C1 引注一致（`facts/` 按 §12.5 写入矩阵由对应写者写）；业务域（核心对象、流程、业务角色）仍按项目填写。
- **AGENTS.md.tmpl 回归纯路由**：最小仓库边界节删除与 `rules/core.md` C1/C2 引注、`rules/project.md` §3 双头的实体条款正文（包源唯一、三层内容、默认交付链、同步红线、授权先问、不删不盖、产物登记推送），改为指向流程权威的引用；工作类型路由节三层内容句同口径收敛。目录 README 登记与契约头要求无双头（AGENTS 原生边界声明），原位保留。
- **要不要跟**：生成件条文变化，已初始化项目升级后对 `AGENTS.md` 与 `facts/project/CONTEXT.md` 逐件确认，对账器把这两件标"落后"属预期；实例侧三处【待定】收敛随交付链升级落地，本波只改包模板。

## 2026-11-11（载荷边界重构波：开发件出载荷、工作流族退役、测试不随包分发）

- **载荷与开发件分家**：包自检引擎（`check-package.sh`、`checks/`、`package-manifest.rules`）、生成器（`generate-docs-index.sh`／`generate-adapter-diffs.sh`／`generate-mirrors.sh`）、测量件（`measure-context-*`）与 `export-payload.sh` 迁至仓根 `dev/`；公开包 `agent-up/` 只保留运行时脚本与文档（84 件脚本），`rules-lexer.sh` 按设计留存供 `install.sh` 自包含。
- **测试不再随包分发**：53 个套件迁仓根 `dev/tests/`；消费者项目不会再收到维护者自测件（旧版曾因整包刷新把 tests 带进项目并大量误红）。`test-record-layer.sh` 保留为仓根开发语境的兼容入口。
- **工作流族退役**：`workflow-executor.sh`、`jv_workflow.py`、`workflow.schema.json`、`references/workflows/` 样例与检查 30/31/36、三套 workflow 套件删除；安装闭包随之 67 → 66 件。
- **引擎参数化**：`check-package.sh` 支持 `--engine-dir`／`AGENT_UP_ENGINE_DIR` 与 `AGENT_UP_LIB_DIR`，引擎与脚本位置解耦且缺件 fail-closed；生成器支持显式库目录与仓根布局默认值。
- **边界与门禁适配**：`pre-commit` 改调 `dev/check-package.sh`；`pre-push` 边界按新载荷形态断言（引擎/清单/生成器不得入载荷）；`export-payload.sh` 改用 `dev/` 引擎校验导出树，`--dry-run` 不再被工作区脏检查卡死。
- **要不要跟**：消费项目**无需改自己的治理文件**；已装项目升级时安装闭包少一件（`jv_workflow.py` 不再复制，旧副本可保留不影响运行）。CI/本地验证命令若写死 `agent-up/scripts/check-package.sh`，请注意该件已不在载荷——包检属维护者开发工具。

## 2026-11-06（架构深化与交付链硬化波：记录写面收敛、包检拆分与定向运行、镜像生成、合并原子化；覆盖 2026-11-05 起 271–285 十五张已收口票）

- **包检引擎拆分与定向运行**：`check-package.sh` 4,169 → 1,632 行，36 项检查拆为 `scripts/checks/` 检查件 ＋ `registry.rules` 注册表（加载期三向完整性断言，删检查件/漏登记即 exit 2）；新增 `--only N[,N]` 定向运行（单检查 6.5s → 0.3s；未设时输出与退出码逐字节不变）；输出缓冲＋在役集合守卫，关闭「检查件崩溃仍 exit 0」的 fail-open。
- **提交门禁按影响面选跑**：`pre-commit` 门禁 4 按 staged 路径映射套件（规则文件按映射、纯 `*.md`/`*.tmpl` 只跑冒烟、记录面只跑 `progress`、映射未命中回落 `--suite all`）；单套件超时缺省 300 → 900 秒。
- **记录层写面收敛**：新增 `scripts/record-store.sh`（记录路径表 ＋ `record_write`/`record_append`/`record_set_json`，内部取锁、追加前缀断言、原子替换）；`ticket-ops`／`ledger-append`／`ticket-run`／`checkpoint-write` 九处写点改经该 module；`ticket-ops` 与 `ticket-run` 收口段纳入同一把记录层锁。
- **票状态投影生成块**：issues-README 票表改由 `generate-progress.sh` 从 `index.json` 派生（`--check-readme` 只读核对），`ticket-ops` 的四个 readme 校验与两处预检退役。
- **镜像生成化**：新增 `scripts/generate-mirrors.sh`——包侧 `scripts/` 为唯一手写源，仓侧 `rules/implementation/scripts/` 同名件为其生成物；检查 13 改「生成物与源一致（含执行位）」核对，`--check` 逐件比对。
- **合并与收尾原子化**：`merge-ticket.sh` 新增 `--flip`（合并成功后同锁内翻转 done 并落账本）；合并锁串行化；合并前自动 rebase 到最新 main，必要时自动重绑审查证据。
- **测试面**：包检套件金样串改清单派生断言（清单增长不再假红）；回归 harness 增世界构建四动词与统一收据写入器；`check-stale-claims` 关闭 `changes.jsonl` 缺失时静默放行的 fail-open；`lane-commit` 白名单计数改按条目（含空格路径不再误拒）、通用 flip 落盘值不再被清空。
- **要不要跟**：本波以包内自检工具与交付链为主，**消费项目无需改自己的治理文件**；已装脚本件的项目按 `references/upgrade.md` 常规升级（新增安装件仅 `record-store.sh`，随 `ticket-ops`／`fast-lane` 门控）。用 `--suite all` 跑 CI 的项目建议同步超时缺省变化（300 → 900 秒）。

## 2026-11-04（治理运行时与证据链硬化波：安装闭包、用户故事契约、可恢复编排；覆盖 2026-10-28 以来累计 44 张已收口票）

- **运行时依赖只认安装闭包**（本波）：`ticket-ops.sh`／`contract-build.sh`／`ledger-append.sh`／`ticket-run.sh`／`run-record.sh`／`test-checkpoint-recovery.sh` 删除全部 `repo_root/agent-up` 工作树回退，唯一 JSON 引擎与 schema／规则／prompt 数据件只认脚本同目录与邻接 `../references/`；闭包缺失即 fail-closed 零写入，报文指名缺失绝对路径与升级／修补入口（`references/upgrade.md`、`scripts/install.sh`）。本地闭包与包工作树副本内容不同时以本地为准；新增 runtime-closure 套件（13 条定位正负例与零写入指纹）。**升级后 `rules/implementation/references/` 数据闭包必须在场，否则运行入口按设计 fail-closed。**
- **新开 task 卡必填用户故事**（本波）：`ticket-record.schema.json` 新增 `user_stories`（数组、至少一条、条目格式 `US<n>: 作为…，我要…，以便…`）；`ticket-ops open` 经 `json-validator --new-ticket` 对缺项／空数组／非数组／格式不符机械拒收且四载体零写入；向前生效、存量读取零回扫；示例、票模板、assessment 与 AGENTS 路由句同口径。
- **票务编排与恢复**：`ticket-run.sh` 可恢复协调器（next／start／contract／record／verify-dispatch）与 repair 纠偏；派发合同四模式校验（模板零差集／执行体自查／派发前置／步数预算）；步数预算与到线收尾、短上下文别名与模型档位登记；记录层互斥锁、记录提交前缀门、索引单写与崩溃恢复收敛。
- **证据与门禁**：`ticket-audit.sh` 十一谓词审计引擎（merge／push 证据门）；done／merge 收口双证（actual_time＋合并证据）；push 面批量审计兜底；门禁执行隔离、角色权限守卫、包级语义一致性门禁；对抗金丝雀 G1–G5 与 10 条核心规则负例。
- **目录 README 契约**：四段式结构（`--check`）＋生成块同步（`--sync`）＋新鲜度（`--freshness`）＋迁移预演（`--migrate-dry-run`）；收口前结构／新鲜度两检，生成器与范围规则随安装闭包落位。
- **适配器与宿主配置**：能力差异数据表与宿主差异段生成器；公共规则去重与结构基线；角色与包入口术语统一；宿主配置对账（`host-config.sh`）。
- **测试面**：harness 硬化与快慢分层、静态检查与空转加固、包内计数去漂移、`--suite all` 断言数不再硬编码。
- **要不要跟**：已初始化项目建议按 `references/upgrade.md` 升级（运行入口现为 fail-closed，升级后 `rules/implementation/scripts/` 应含 `ticket-audit.sh`／`generate-dir-readmes.sh`／`dir-readme.rules` 等安装件，`rules/implementation/references/` 应有 schema／protocol／prompt 数据闭包）；新开 kind=task 卡须带 `user_stories`。仅使用规则文档、未安装票务脚本的项目不受影响。

## 2026-10-28（脚本事职责拆分波：快道收尾的记录写入外移，单件单责）

- **快道收尾拆分**：`lane-commit.sh` 只保留合同预检与白名单提交，记录写入改由三件原子层代理——索引翻转仍经 `ticket-ops.sh flip-index`，新增 `checkpoint-write.sh` 承载 User Review Checkpoint 写入，微账本行改经 `ledger-append.sh --micro` 落行（`ledger-append.sh` 由此同时成为 `changes.jsonl` 与 `micro.jsonl` 两账本唯一写入方）。CLI 与提交合同格式不变，调用方无需改命令；三件代理均同目录优先、PATH 回退，缺失即收尾预检停止（零提交零写入）。
- **`checkpoint-write.sh` 契约**：`review-checkpoint` 子命令按票体形态写记录块（`.md` 票追加票尾；`.json` 票体零追加、落 `<id>-review-checkpoint.md`），记录块格式与拆分前逐字节一致；stdout 末行 `checkpoint-write: 目标文件: <rel>` 为机器契约，供 lane-commit 登记记录提交面。安装闭包随快道门控补 `checkpoint-write.sh` 与 `ledger-append.sh`。
- **要不要跟**：启用分级交付道快道的项目建议跟（否则新 lane-commit 因代理缺失而在收尾预检停止）；升级后 `rules/implementation/scripts/` 应同时出现 `checkpoint-write.sh`、`ledger-append.sh`。未启用快道、仅用票务脚本的项目不受影响（`ledger-append.sh` 行为向后兼容，`--micro` 为新增模式）。

## 2026-10-26（文档分层波：README 回到索引与指针，执行契约与历史各归其位）

- **README 分层**：包内目录 README 收敛为成员、用途、入口与指针——schemas/README 不再承载唯一执行语义，scripts/README 不再兼任历史决策载体；templates/README 目录清单节＝当前 manifest，「取舍与过渡登记」历史档案原位保留（其条目行号是包清单数据表 layout-compat-exempt 节按检查 24 登记的锚点，整节迁出须联动数据表与测试夹具，归后续票承载），本波起新增迁移决策追加至本文件。
- **workflow 执行契约迁移**：schemas/README「workflow executor 支持子集」节的执行合同正文逐字迁至 `references/schemas/workflow.schema.json` 顶层 `description`（唯一声明处；零语义变化），原节改为 legacy 指针、入站引用可溯；workflow-contract 套件回归锁定不变；2026-10-28 合并重整随动：迁入正文按「条件语义结构化」定稿（2026-10-27 并入，溯源见提交历史与仓库票本）同步至现行节文——六键结构化步骤结果＋可实现条件词表，剥反引号与声明路径适配口径不变，仍零语义变化。
- **历史决策记录迁入**：scripts/README 契约头的历史决策记录与目录序言的入包采纳核对记录原文迁入下方两节，事实零删改；2026-10-28 合并重整随动：并行定稿（派发合同链，提交 cd152d4）追加的现行定稿事实按指针形态留驻 scripts/README 契约头 Input 现行事实句，其定稿史句续录于下方历史决策记录节末。
- **要不要跟**：纯包内文档分层，零行为、零脚本变化；未安装这些包内目录 README 的存量项目零影响。

### 自 scripts/README.md 契约头迁入：历史决策记录原文（2026-10-26 原样搬运）

<!-- Input: `check-package.sh` 的二十六项检查实现（清单数据驱动）与 SPEC-06 §5、包重组与例外登记的定稿事实（schemas/README.md 的 JSON 契约头例外、templates/README.md 的 artifacts-yaml YAML 契约头例外）；SPEC-06 §7 的 11 条场景验收执行记录与沉淀决定（`scenario-checklist.md`）；REQ-20260904-010 `check-stale-claims.sh` 的两模式、登记表条目与退出码实况；道脚本单写机制改造事实——flips 索引条目口径（单写 docs/issues/index.json → 票正文 Status 投影打印件 → 生成器投影再生）、微账本 `docs/agent/micro.jsonl` JSON 行、S3 投影 vs 索引比对与 S1-1e 缺口消除、`generate-progress.sh` 入包（与本仓根 `scripts/` 基线 cmp 一致）；语言登记表 Rust 扩展事实（mod 文件边存在性核验＋use 路径表达式原串，四语言）；引擎表驱动化事实（语言知识外置 `module-map.rules`，引擎通用管线零语言专名，四语言边集逐边回归＋哑语言规则行产边实证）；七语言批量扩展事实（Go/Java/C#/Ruby/PHP/Swift/Kotlin 规则行＋fixture 回归，覆盖语言十一种，零引擎改动）；ticket-ops.sh 入包采纳事实（与本仓根 `scripts/` 基线 cmp 零差异复制、专节与落位口径——记录层标配不门控快道，包内不运行声明）；检查项 8 脚本必需件存在性守卫定稿（六 `.sh`＋`module-map.rules`＋`scripts/README.md` 逐一存在性核对，fail-closed 指名缺失件，计数联动七项→八项）；`test-record-layer.sh` 记录层回归 harness 落位事实（六票 fixture 沉淀为常驻自检工具，缺省自测同目录包内脚本、mktemp 夹具 trap 清理、预期值独立重建、注入自检）；安装政策单源化定稿（`install-policy.rules` 政策数据表＋`install.sh` 安装脚本落位——安装政策映射唯一承载点改为外置数据、引擎零专名，检查 8 清单扩为 10 件）；包清单数据化定稿（`package-manifest.rules` 数据单源落位——入口文件/脚本必需件/模板清单/短码登记/platform 枚举唯一承载点，check-package.sh 检查 1/5/8 改读数据、新增检查 9（scripts/README.md 成员表↔数据一致）/10（短码使用⊆登记）/11（platform 枚举登记处↔数据一致），口径差定谳＝test-record-layer.sh 定为必需件 kind 标 test-harness）；小断言打包定稿（检查 11→13——检查 12 规则块体模糊措辞扫描（词表与行级豁免外置 `package-manifest.rules` vague-words/vague-exemptions 节，依据 R-GF-010，引擎零词表硬编码）、检查 13 镜像脚本与仓根同名件 cmp（mirrors 节登记，仓根无 scripts/ 或无同名件静默跳过）；`check-append-only.sh` Record 只追加守卫新建（changes.jsonl/micro.jsonl 尾部追加前缀语义＋progress.md 冻结零 diff，承接 Record 行级保护候选口径）；lane-commit.sh 微道预检两断言（白名单 ≤3、改动集零新建零删除）；harness 扩为五 suite（新增 append-only suite，check-package 套件断言随 12/13 增））；对账＋能力一致性定稿（检查 13→14——检查 14 能力映射一致性（九基元名单与检查目标外置 `package-manifest.rules` capability-primitives 节，基元名自 capability-contract.md §2.1 权威表现场提取，引擎零基元名硬编码；三角色 .tmpl 声明行＋五适配文件对照表逐一双向全等核验，锚点失效 exit 2）；`check-artifacts.sh` 治理产物对账器新建（artifacts.yaml 登记目标存在性＋受管口径登记覆盖双向对账，受管口径与豁免落数据块）；harness 扩为六 suite（新增 check-artifacts suite，ch... (line truncated to 2000 chars)

2026-10-28 合并重整轮续录（提交 cd152d4 于本波迁入快照后并入契约头同节的定稿史句，原样续接，快照块零触碰）：派发合同链定稿（`ticket-record.schema.json` 增 `dispatch` 三阶段派发合同数据节（键集镜像 contract_fields，键集权威＝dispatch-contract.schema.json，两处漂移由 dispatch-contract 套件守卫核对）；ticket-ops open 增 dispatch 节开票门——新 task 必备三阶段对象键集恰等且逐键非空白，缺节/缺阶段/缺键/多键/空白值拒开零写入，存量票读取面零回扫；`contract-build.sh` 渲染器入包——票 dispatch 节→stdout 派发合同纯函数、输出前经 check-dispatch-contract --check 自校验零输出 fail-closed；安装闭包随 ticket-ops 门控扩六件（渲染器＋校验器脚本件＋schema＋三模板数据件），install 套件金样 16→22 件随动；dispatch-contract 套件增渲染器正负例与键集单源守卫，ticket-ops 套件增开票门五负例与存量无节票 flip 兼容正例；检查 8/19 清单 28→29 件、检查 13 比对 15→16 对、检查 20 一级 31→32 项，check-package 套件金样串随动）。

### 自 scripts/README.md 目录序言迁入：入包采纳核对记录原文（2026-10-26 原样搬运）

`generate-progress.sh` 与本仓根 `scripts/generate-progress.sh`（e29090f 基线）cmp 一致，两处同源演化须互为镜像并登记差异。`ticket-ops.sh` 包内文件与本仓根 `scripts/ticket-ops.sh` 基线 cmp 零差异（入包采纳核对）；`run-record.sh` 与 `ticket-grade.sh` 包内文件与本仓根同名件基线 cmp 零差异（存量清算入包采纳——先包后仓，包自此为基准、仓侧为镜像，零语义迁移）。`lane-commit.sh` 与 `check-gates.sh` 包内文件与本仓根同名件 cmp 零差异落位（check-gates 为仓根镜像新增对——先包后仓）。

## 2026-10-16（安全与对账强化波：恶意输入拦得住、包封闭、对账不冤枉人）

- **规则表不再执行**：三个引擎（模块地图、包完整性检查、安装器）读规则表从"当脚本执行"改为"当纯文本解析"——规则表里混进命令、反引号、重定向或陌生指令，一律报错拒绝、零写入，不再有执行任意代码的可能。合法表行为逐字节不变。
- **包闭合检查**：包完整性检查升到二十项——scripts 目录里多出未登记文件（含隐藏文件）、指向包外的符号链接、登记路径被换成别名，全部拦截。
- **升级对账不冤枉人**：升级对账器分清"真落后"和"本来就没装"——快道证据认两源（配置文件在场，或快道专属脚本已装）；多门控共享脚本不再误点亮快道；扫描器报错不再被仪表盘吞掉伪装成健康。
- **票系统收紧**：开票时全量校验卡面格式（字段类型、枚举、条件必填），坏卡开不进来；**票分类换成业界四值 bug/enhancement/debt/chore**——你提卡时顺手用熟悉的词，老卡不用动；bug 类卡必须写清复现路径或回归验证。lane-commit 加了路径边界校验，白名单写 `../` 或指向仓库外的软链一律拒绝。
- **工具与文档保养**：ShellCheck 纳入门禁（脚本零告警＋豁免必须带理由）；架构派生视图过期会显式标 stale；文档指路与手抄数字清理（数字以数据表为唯一真相）。
- **要不要跟**：建议跟。升级对账器会把 `scripts/` 下所有脚本与三份规则手册标"落后"；老项目的 `docs/` 布局照旧兼容；未启用快道的项目 `delivery.rules` 报 N/A 不是问题。

## 2026-10-15（Review 发现两级分流：只报正确性缺口，改进建议不阻塞）

- **审查清单增「必要性复核」**：生成的 `rules/implementation/roles/review.md` 审查覆盖清单新增必要性复核——白名单内改动对照验收条件与编程思想五问（R-DP-032）判必要性：推测性抽象、超出验收条件要求的防御性校验与扩展点、提前抽象（同一规律至少三处或规格确认的变化方向才抽象）、读者难以快速理解的复杂度，命中即记 fail 或要求实现方说明依据；同时加反向警告——审查者被要求找缺口通常总会报出一些，须只报影响正确性或既定要求的缺口，其余视为可选，事实高于个人偏好。
- **改进建议单列「建议」节不混流**：审查报告的更好写法与可选优化单列「建议」节，明示不阻塞、不计入 fail；建议级仅限不改变行为与验收结果的写法优化，涉及行为或验收结果的一律按 fail 报。
- **要不要跟**：生成件条文变化，老仓升级后对 `rules/implementation/roles/review.md` 逐件确认；规则块集零变化，对账器升级面零落后。

## 2026-10-14（三种运行模式契约对齐：手册说什么，脚本就做什么）

- **模式路径全对齐**：新项目初始化、旧项目补缺、已治理项目升级三种模式的落位路径与判定口径对齐到脚本实际行为——`scripts/` 手册里 ticket-ops、lane-commit、check-stale-claims 等随道脚本的数据面路径、安装落位（新布局 `rules/implementation/scripts/`）、缺省仓库根推导（各脚本实际是向上一级还是两级）逐一对齐；旧项目的 `docs/` 布局仍是兼容目标，不删不改。
- **适配器角色合同路径变量化**：五份宿主适配器的角色合同示例改为按 `<role-contract-dir>` 变量展开——新项目默认 `rules/implementation/roles/`，旧项目按登记兼容目录展开，照抄示例不再指向不存在的文件。
- **升级对账补盲区**：`upgrade-check.sh` 现在把模板清单里条件生成的 README（specs、research 等）纳入对账——目录存在就核内容、不存在报 N/A 而非漏报；旧布局目录自动映射到 `docs/` 兼容路径；动态生成的文件明确标人工盘点，不再虚报"全同步"。
- **要不要跟**：老仓升级后对账器会把 `scripts/README.md`、`references/adapters/`、`references/old-project.md`、`references/upgrade.md` 标"落后"属预期；未启用快道的项目升级时 `delivery.rules` 报 N/A 不是问题。

## 2026-10-14（需求登记册退役：卡片是需求的唯一去处）

- **需求登记册（REQ 队列）退出**：新项目初始化不再生成 `facts/requirements/requests/` 目录——初始件从八件变七件；需求一律走上一波的卡片（任务票），不再有第二本需求账。状态机从三套（Session/Task/Request）变两套（Session/Task），规则书里所有指路登记册的引用同步清掉。
- **存量项目零影响**：已初始化项目的旧登记原样封存——不删不改不迁移，读法校验用的 schema 保留（标注退役）；旧项目升级手册写明「缺失不补建、旧件冻结只读」。要新需求？直接开卡片。
- **要不要跟**：老仓不跟也安全；跟着升级时对账器会把 `rules/project.md`（状态机两套化）标"落后"、把旧 requests 目录认作既有人工资产——确认保留即可，升级流程不碰它。

## 2026-10-14（卡片规矩：需求工作三道——方案拍板后存卡即止）

- **需求入口三道分流**（生成的 `rules/assessment.md` R-DP-042＋`AGENTS.md` 路由总纲）：用户以需求动作发话时按三道走——**新增需求**＝agent 先在对话出方案（做什么、不做什么、怎么做、影响面、怎么算完），你拍板后 agent 把方案存成卡片（一张卡一个文件，存进任务票目录）即停；**存卡不等于开工，动手必须等你明确说"做"**。**整理需求**＝只做梳理、总结与实施建议，只动嘴不动文件。**完成需求**＝按已确认的卡直接干，不重新出方案；没有卡或需求变了，回到新增需求道重新拍板。
- **卡片＝任务票的沟通用名**：不是新东西——票上"目标/不做什么/范围/验收/风险"这些格子就是方案四要素，`decision` 格存你的拍板原话与日期。票目录 README 新增「卡片」节：正面六格、一生五态（存好/进行中/卡住/归档/弃案）、证据三条（存卡带拍板原话、开工带发令原话、停着的卡不算过期）。
- **两条既有路径零影响**：小修小补的快道与只读问答照旧，不进卡流程；批量授权里"按推荐一路做到硬门禁"的老节奏对新增需求类不再适用——拍板即停，等你发令。
- **要不要跟**：生成件条文变化，老仓升级后对 `rules/assessment.md` 与 `AGENTS.md` 逐件确认；对账器会把这两件标"落后"属预期。

## 2026-10-10（派发合同生命周期：合同写全、地图保鲜、复盘进化）

- **合同完整性门**（生成的 `rules/implementation/discipline.md` R-DP-038）：派发合同必须承载两问回答——改动逐条清单＋每条一个机器判得了对错的验收句，**验收句数＝清单条数**，数不对不派发；合同给全时执行体禁止整文件重读重新发现（读放大是 token 浪费的最大来源）。两层协作不变：可列全的活照常派发 agent。
- **反问即改**：执行体的澄清问题答案必须补进合同原文，不留在聊天——合同随派发迭代，同形态活越派越准。
- **代码地图三时点**（R-DP-040）：升级时回访派生面（该生成没生成＝欠账、拓扑变了没更新＝过期标记）；派发前跑地图圈牵连面写进合同禁区；收口时比对圈定范围与实际改动（圈漏了扣合同分）。
- **复盘打分与规则进化**（R-DP-041）：票收口打三个机器分（合同质量/谓词命中/返工），落账必须表态沉淀去向；高分合同形态固化为例句、低分模式进禁区清单；规则被推翻走 superseded 标注不删除。
- **要不要跟**：生成件条文变化，老仓升级后对三件规则模板逐件确认；地图回访随升级自动执行，无需额外操作。
- **合同与票融合**（票本体 schema 增强派发合同字段）：新票可选 `constraints`（约束数组）与 `dispatch_mode`（派发通道声明）字段；`verification` 支持逐条谓词数组形态（与 scope 逐条等数——完整性门由 schema 机器核对）。存量票零回扫，旧形态继续合法。
- **吸收触发器**（R-DP-041 吸收面机械承载）：新脚本读教训账本的分数键，按任务聚合——同任务连续 3 次合同质量高分提示"固化为例句"、连续 2 次低分提示"进禁区清单"；提示不裁决（对齐票定级建议器先例），裁决归用户；阈值 80/40 为初值可调。
- **复盘扫描器 S8**（易腐断言扫描器登记表 7→8）：教训账本里承诺沉淀到某文件的教训，扫描器核对指针文件存在且锚点在场——沉淀被删或指针写错即报警；登记计数动态化随动。
- **体系仪表盘**（新脚本 health-summary）：一条命令一屏看完体系健康度——打分趋势（按任务最近分数）/吸收候选/扫描报警/升级对账状态，四分区只读聚合；空数据不虚构，提示与报警的裁决仍归用户。
- **机制版本化**：四个核心脚本头部挂机制版本注记（断言组数/账本行型集/触发窗口/投影列的变更计数，dp-parser 先例形态）——升级对账时版本不一致即 cmp 漂移自然暴露，消费仓可知道自己缺哪版机制。
- **打分复核**（R-RR-002 覆盖清单增条）：收口打分（三分数键）由独立 Review 对照客观事实复核（打回次数/验证输出/合同补记），不符报差异——自评分数从此有第二双眼睛。
- **复盘打分结构化**（R-DP-041 配套）：教训账本的 lesson 行支持追加三个分数键（合同质量/谓词命中/返工，0-100 或 N/A），既有行型向后兼容——收口打分从散文变数据，为后续自动扫描与吸收提示打地基。
- **派发通道分流定稿**（R-DP-038 出口校准）：两问全过的活默认亲写一次性脚本（脚本通道是默认出口）；含执行体判断力的活才派发 agent，两问回答以合同承载（完整性门不变）；派发合同随票 Checkpoint 落盘（打分与对账的凭证）；合同含糊处不问清即动手列入禁区；地图新鲜度核对接入收口点检。
- **升级对账看得全了**：对账器对三件规则文件做规则块核对——包新版新增的规则块（你实例里没有的）逐块列出来标"落后"，你项目自定义的块标"分歧候选"不误报；升级报告固定四节格式（同步面/差异面/派生面/结论），不再靠人翻文件找差异。

## 2026-10-10（派发判据：能写脚本就不派 agent）

- **派活先过两问闸**（生成的 `rules/implementation/discipline.md` R-DP-038 判据化改造）：改动面能逐条点名、且每处对错能用机器判定（唯一匹配/期望输出/可跑检查）的活，一律亲写一次性脚本执行，不再派 agent——脚本没有"重读大文件"这回事，同样的活成本从百万级 token 降到几千。改动可否列全按判据判定，不再按任务类型列清单（类型永远列不全，换个马甲就漏）。
- **脚本自带防空转**：派发脚本必须断言预期改动数，实际对不上就报错——杜绝"匹配零处也静默成功"。活里夹着少数需要人判断的点？脚本吃大部分、判断点单独裁决，不再整批交给 agent。
- **要不要跟**：行为面是派发纪律变化（生成件条文），老仓升级后对生成件逐件确认即可；无脚本行为变化。

## 2026-10-10（说人话：文档全面去行话）

- **面向你的文档改成了大白话**：`SKILL.md`、升级手册（`references/upgrade.md`）、旧项目手册（`references/old-project.md`）里的小圈子行话清洗了一遍——"落位/落点"改说"装到哪/写在哪"，"门禁"改说"检查关"，"契约头"改说"文件头登记块"，"决策账本"改说"决策记录账"，"漂移"首次出现处解释为"人工改过、和包对不上"。规则、命令、文件路径一个没变，改的只是说法。
- **新机制（上一波装入）第一次实跑**：本次清洗正是升级流程里"历史票清洗扫描"姊妹能力"行话清洗"的第一次执行，以后大改文档时按同口径保持。
- **要不要跟**：纯文档措辞更新，零行为变化；老仓可以不跟，跟着走一遍升级也无任何风险（对账器会把改动的四个文件标为"落后"，确认即可）。

## 2026-10-09（升级一等流程与六项体验改进）

- **修包补账**：三件记录层脚本（generate-progress／ticket-ops／ticket-grade）包内拷贝的注释、用法句与报错指路仍写旧布局路径（docs/…），本次对齐现行 rules/facts 布局事实——行为路径常量早已是新版，本次仅文案翻值，行为零变化。
- **升级流程补源仓分支**：`references/upgrade.md` 漂移裁决补例外——源仓/维护者仓发现"仓领先于包"（仓侧演进而包内未同步）时，三选项（沿用/跟包/登记分歧）均不适用，唯一合法出口＝先修包（翻值包内落后件）→ 推送 → 同步本机技能 → 再以消费者身份复跑对账器至全同步；顺序不可倒置，禁止绕开修包手工搬文件"修仓"。

- **升级有了正式流程**：已初始化的项目升级不再靠"重新初始化"或碰运气——`SKILL.md` 模式判定新增"已治理（升级）"态，新增 `references/upgrade.md` 升级手册（盘点落地面 → 逐件对比 → 差异清单确认 → 确认后 reconcile 更新 → 验证收尾），漂移件停报告等裁决，记录与用户事实永不触碰。
- **新增落地对账器 `scripts/upgrade-check.sh`**：一条命令看清你的仓与包新基线的差距（同步／落后／漂移三态，全程只读）；随快道门控分发，登记于安装政策表。
- **新增 `references/templates/delivery-rules.tmpl`**：仓根 `delivery.rules` 有了官方模板（四节锚点与解析器逐字一致），启用快道的项目不再需要手写或反编译；`worktree-add.sh` 对"空排除清单"（裸锚点＋注释条目）不再拒跑，配置缺失的报错自带模板最小示例。
- **解析器版本对齐机制**：内嵌 delivery.rules 解析器的四个脚本（check-artifacts／check-stale-claims／export-payload／worktree-add）头部带 `# dp-parser: 2` 版本注记；老落地仓遇到包新增锚点/指令时报错直接指明"落地拷贝可能早于包当前版本，请与包内同件 diff 后同步"，不再只报一句"解析破坏"。旧仓同步指引见 `references/old-project.md` §3。
- **验证清单可按改动面收窄**（生成的 `rules/implementation/discipline.md` §11）：默认全量；全部改动属于项目登记的安全集（纯数据文件）才允许短清单；拿不准即全量，门禁必跑必给结论，合并回 main 全量兜底。
- **一次性批量变换有了承载形态**（R-DP-038）：目录搬家、批量替换用用完即弃脚本执行＋逐条改动清单合同，不再默认派探索式执行体逐文件手搬。
- **差异清单增执行形态与预估**（`SKILL.md` 主流程步骤 4）：每项标注亲写脚本／单 agent／全三阶段管线及保证差，C2 以上任务给三形状对比。
- **`check-artifacts.sh` 新增 `--fix` 修复形态**：反向未登记文件一条命令生成登记条目骨架（dry-run 默认零写入，`--apply` 显式落盘且与预览逐字一致）；check 系验证器修复形态设计准则落 `scripts/README.md`。

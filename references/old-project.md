---
id: reference-old-project
kind: protocol
authority: 权威层级第 4 级（流程规则：旧项目路径手册）；冲突判定上游为 protocol/read-policy.md 权威层级与目标项目 development-process
lifecycle: Live
read_when: 主流程模式判定为已有代码或部分治理项目时；旧项目盘点、补缺与收尾报告全程
trigger: 旧项目硬边界、只补缺生成物清单或差异清单/收尾报告差异语义变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 硬边界与"只补缺"语义为定稿基线；语义变化须用户确认并同步 SKILL.md 主流程与模板 manifest
depends_on: agent-up/SKILL.md（主流程与差异清单规则）；生成物模板见 references/templates/README.md manifest
---
<!-- Input: 旧项目盘点事实与既有规则；新票/新 REQ JSON 本体补缺行（存量零改写）；模块地图生成器补缺行（项目地图触发行懒创建）；ticket-ops.sh 补缺行（记录层标配落位口径，不门控于快道启用）；道脚本与票务运维脚本安装政策单源化（落位集合改指公开包 scripts/install-policy.rules 数据，复制动作经 scripts/install.sh 执行，本表不再复写映射明细）。 -->
<!-- Output: 旧项目治理补缺路径。 -->
<!-- Pos: 旧项目路径参考手册；说明治理体系如何在不改既有事实的前提下补缺。（术语注：seed 件＝初始化时装上的基础文件；契约头＝文件开头三行登记块；懒创建＝用到才建。） -->

# 旧项目协调手册

目标是在**不打断既有工作方式**的前提下，让治理体系覆盖旧项目。旧项目的价值在于它的现状；本技能的价值是补上可接续性和规则自持，不是改造。

> 指路：目标项目**已按本体系初始化**（初始装上的文件都在）且要跟上包新版——那不是本手册的事，走 `references/upgrade.md` 升级手册（已治理仓升级）；本手册管"未治理仓补缺"这一半。

## 1. 盘点输出（动手前完成）

把以下事实列成一张清单，作为后续所有决定的依据：

- Git 状态：是否仓库、当前分支、脏文件及归属判断。
- 既有规则与文档：`AGENTS.md`、`CLAUDE.md`、`.cursorrules`、`CONTRIBUTING.md`、`docs/`、根/目录 `README.md`，各自覆盖什么、是否互相冲突。
- 既有权威事实源：架构文档、AIDR/决策记录、oncall/runbook、规格文档——这些就是未来的"权威来源"，登记即可，不搬家不重写。
- 技术栈与命令：包管理器、测试/构建/lint 命令（从 manifest 和 CI 配置里核实，不猜）。
- 顶层目录用途：抽查内部文件确认。

## 2. 硬边界

- **代码布局不动**：不把代码挪进 `private/` 之类的划分；那是特定项目的选择，不是本体系的组成部分。
- **不重写既有文档**：已有 README/架构文档保持原样；登记为权威来源，缺的才补。
- **不批量加文件头登记块**：文件头登记块（契约头，文件开头三行"输入/输出/定位"注释）先只加到本次生成的治理文档（`AGENTS.md`、docs 权威文档、新建目录 README）。存量源码和文档要不要补头，列为建议交给用户决定。
- **规则冲突不静默裁决**：既有规则（如 `.cursorrules`）与治理体系冲突时，报告差异并让用户选；不擅自删改任何一方的规则文件。
- **脏文件不碰**：未提交改动只做归属判断，不清理、不覆盖。

## 3. 生成物（只补缺）

| 缺失件 | 动作 |
| --- | --- |
| `AGENTS.md` | 按模板生成路由；权威来源映射指向既有文档（保留其原路径），流程细节路由到新生成的 `docs/development-process.md`；最小仓库边界按盘点事实填写（密钥不进 Git、不碰他人改动、不自动 push 三条通用边界 + 项目特有边界）。 |
| `docs/development-process.md` | 按模板生成；目录边界、验证命令等【按项目填写】处用盘点结果填；两层协作与 token 卫生固定写入，不裁剪、不作为决策点。 |
| `docs/CONTEXT.md` | 只在能从既有文档提炼出真实领域语言时生成；提炼不到就只放骨架 + `【待定】`，不编词汇。 |
| `docs/README.md` | 按模板生成。 |
| `docs/issues/index.json` | 状态真相源（票状态机唯一真相源，单文件一条目一行）；已有票的项目建快照登记（缺失才建，格式见公开包 `references/schemas/issue-index.schema.json`）。 |
| `docs/issues/` 新票 JSON 本体 | 既有项目采用本体系后，新开任务票（卡片）以 JSON 文件承载（`<NN>-<slug>.json`，schema 见公开包 `references/schemas/ticket-record.schema.json`；本体无 `status` 字段，票状态真相源＝`docs/issues/index.json`）；存量 Markdown 票与既有 REQ 冻结零改写（frontmatter 为历史形态，定稿口径）。 |
| `docs/requests/index.json` | 退役（2026-10-14：需求登记册不再生成，新需求走卡片）；存量项目已有 REQ 的旧登记冻结只读零改写，缺失不补建；读法校验仍可引用源仓参考件 `reference/request-index.schema.json`（已移出公开包、标注退役，仅为存量保留）。 |
| `docs/changes.jsonl` | 新的决策记录账（一行记一件事，只追加不修改，用到才建）；项目尚有旧 `docs/changes.md` 时冻结旧档并加指针注记，新事实只写 JSONL，不迁移历史。 |
| 根/目录 `README.md` | 缺失才生成；已存在的只把"直接成员登记"补齐，其余内容原样保留。 |
| `.gitignore` | 缺失才生成；已存在的只追加明显缺失的条目（依赖、构建产物、`.env`），追加前列出。 |
| 三阶段角色合同（兼容目录 `docs/agent/roles/`） | 旧项目已有合同保留并登记；若缺失才按兼容模式补齐。新项目默认合同目录是 `rules/implementation/roles/`，宿主适配器以 `<role-contract-dir>` 读取登记路径，不能把旧目录迁移或当成新项目默认。 |
| `scripts/` 共享验证脚本 | 旧项目已有 `scripts/` 登记为兼容布局的共享验证权威并保留；新安装脚本的默认落位是 `rules/implementation/scripts/`，两套同时存在时由升级对账器分别核对并报告冲突，不自动搬迁、覆盖或删除。 |
| 快道脚本（装哪几件、每件的复制来源见公开包 `scripts/install-policy.rules`） | 补缺经 agent-up 公开包 `scripts/install.sh` 复制到目标项目 `rules/implementation/scripts/`：不带门控开关＝全装（票务、交付道、模块地图与升级对账能力）；只要快道时带 `--fast-lane`（安装政策决定集合；缺目录由脚本创建，脚手架件＝目录 README 等静态模板件缺失才补位、已存在即跳过绝不重写不合并），逐件登记 `facts/project/artifacts.yaml`；旧项目已有 `scripts/` 副本只登记保留，不自动搬迁；目标已存在且与包内基线不一致的件默认按保留处理（逐条点名、原文件进备份目录、不覆盖）。 |
| 票务运维脚本（装哪几件同上数据源） | 目标项目采用任务票体系时补缺（记录层标配，与快道启用互不相干）：经 agent-up 公开包 `scripts/install.sh`（`--target <目标项目根>` 缺省全装；只要票务时带 `--ticket-ops`）复制到目标项目 `rules/implementation/scripts/`，逐件登记 `facts/project/artifacts.yaml`；旧项目已有 `scripts/` 副本保留并单独核对，不覆盖。 |
| `generate-module-map.sh` | 项目地图触发条件命中时才装；安装到 `rules/implementation/scripts/`，运行生成 `facts/project/architecture/module-map.json`（Derived 检索索引，不是 Scope 权威），并登记 `facts/project/artifacts.yaml`；旧项目已有 `scripts/` 与 `docs/architecture/module-map.json` 只登记保留，不自动迁移。 |
| 一次性批量变换（改动面可逐条列全的活——目录搬家、批量路径替换等是示例非穷举，判据见生成物的「复杂度两问」表） | 按生成的 `rules/assessment.md` 复杂度两问定通道：两问全过默认亲写用完即弃脚本执行；需执行体判断力时按变换合同派发（逐条改动清单＋标出需要人判断的点）；不默认派探索式执行体逐文件手搬；差异清单给执行方式与预估（见 `SKILL.md` 主流程步骤 4）。 |
| `dp-load-rules.sh` 共享解析库升级（四消费件 `check-artifacts.sh`／`check-stale-claims.sh`／`export-payload.sh`／`worktree-add.sh` 同目录 source；落地拷贝报「解析破坏」「共享解析器缺失」「共享解析器版本漂移」时的修复路径） | ①解析唯一实现＝包内 `scripts/dp-load-rules.sh`（版本唯一来源＝其 `DP_PARSER_VERSION`；消费件头部 `# dp-parser: N` 为各自最低要求版注记），文法与版本权威说明见 `delivery-rules.md`；②旧版落地拷贝（消费件内嵌解析器副本的形态）按整件替换对齐包新基线——四消费件与 `dp-load-rules.sh` 同批更新，勿手改单点 hunk；③替换后 `sh -n` 核对，并以未知锚点/指令、缺解析器、版本漂移夹具复跑验证定向报错；同步仅对齐解析表与报错文案，不改解析六规则与 fail-closed 语义。 |

## 4. 差异清单先行

差异清单按 `SKILL.md` 主流程"差异清单确认"步骤的通用规则执行——所有模式一律先行、含现状与目标对比、按四类分组。旧项目模式额外要求：

- **登记不动**一列要明确到具体文件，尤其是既有规则文件（`.cursorrules` 等）和架构文档，让用户看清哪些东西被登记为权威来源但保持原样。
- 用户否决的项记入报告，不悄悄绕过。

## 5. 收尾报告差异

旧项目模式下，报告额外包含：登记了哪些既有权威来源、哪些既有规则与体系存在冲突、建议后续补头/补登记的文件清单（不在本次执行）。

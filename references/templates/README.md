<!-- Input: `SKILL.md` 对新项目治理骨架的生成约定、seed 骨架与触发矩阵约定（`../protocol/` 手册）、SPEC-05 角色合同七节与能力声明约定（能力语义见 `../adapters/capability-contract.md`），以及本目录的模板文件；ticket-record schema 落 `../schemas/`、不以模板承载的定稿事实。 -->
<!-- Output: `agent-up` 生成治理文件时可读取的模板 manifest：直接成员、Emits 目标路径、创建触发条件、产物生命周期与规则块短码登记。 -->
<!-- Pos: Skill 治理模板目录索引与模板 manifest；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# 治理模板

本目录保存 `agent-up` 生成目标项目治理骨架时使用的模板。本 README 是模板 manifest：登记全部直接成员及其 Emits 目标路径、创建触发条件与产物生命周期；模板清单与本目录实际文件一致，增删模板必须在此登记理由，不静默增删。

## 规则块短码登记表

模板内规则块 ID 前缀为 `R-<模板短码>-<三位序号>`，全局唯一；新增短码先登记再使用。安装面收敛后本表只登记承载规则块的模板短码；历史引用码（`AG`/`DP`/`RI`/`RR`/`RC`/`RT`）仍留在清单 shortcodes 节，用途是覆盖 SKILL.md、协议/适配手册与本 README 历史登记中的 `R-<码>-NNN` 字面引用（模板本体已零对应块）：

| 短码 | 模板（生成产物） |
| --- | --- |
| `CO` | `core.md.tmpl`（→ `rules/core.md`，十条核心规则 R-CO-001～010） |

公开包 `../protocol/` 手册短码（`GF`、`RP`）见 `../protocol/governance-format.md`；`../adapters/` 手册短码（`CC`、`ZC`）见 `../adapters/capability-contract.md`，与模板短码互不重叠。

## seed 十件套映射

新项目初始化默认生成且仅生成十件 seed（含核心规则 `rules/core.md` 与项目自有条款 `project/` 两件；Seed 件初始化生成、升级只补缺、存在即不覆盖）（其余产物按触发矩阵与 Artifact Plan 处理；需求登记册已退役——存量项目旧登记冻结只读，新需求走卡片，见票目录 README「卡片」节）：

| seed 件（Emits） | 模板 | 生命周期 | 创建触发条件 |
| --- | --- | --- | --- |
| `AGENTS.md` | `AGENTS.md.tmpl` | Seed | always |
| `rules/README.md` | `dir-README.md.tmpl` | Seed | always |
| `facts/README.md` | `dir-README.md.tmpl` | Seed | always |
| `rules/core.md` | `core.md.tmpl` | Seed | always |
| `rules/assessment.md` | `assessment.md.tmpl` | Seed | always |
| `rules/implementation/discipline.md` | `discipline.md.tmpl` | Seed | always |
| `rules/project.md` | `project.md.tmpl` | Seed | always |
| `facts/project/artifacts.yaml` | `artifacts-yaml.tmpl` | Seed | always |
| `project/README.md` | `dir-README.md.tmpl` | Seed | always |
| `project/rules.md` | `project-rules.md.tmpl` | Seed | always |

## 目录清单（manifest）

| 名字 | 类别 | Emits 目标路径 | 创建触发条件 | 规则块短码 | 功能 |
| --- | --- | --- | --- | --- | --- |
| `README.md` | 目录索引 | 本 README | 目录创建 | 无 | 模板 manifest 与短码登记。 |
| `AGENTS.md.tmpl` | Seed | `AGENTS.md` | always | `AG` | 生成根 Agent 路由入口：核心规则索引（C1–C10）、先读什么、工作类型路由与最小仓库边界；不内嵌可执行条款。 |
| `assessment.md.tmpl` | Seed | `rules/assessment.md` | always | `DP` | 生成评估规则（决策表）：工作分类与接手、需求工作三道与方案格式（五段固定：结论／现状与证据／改法／代价与风险／拍板点）、分级交付道三车道准入判据、C0–C3 定级判据、复杂度两问、派发选型（难度定模型档位、任务类型定思考等级、无能力记 N/A 并上抬档位）与拆票判据、用户面输出（对话层人读契约：摘要先行／术语白话／证据只给路径；汇报四段全文不超过 15 行；差异清单＝摘要 3 行加可跳过明细；证据边界只约束对话层；正文唯一，其余件只引用）；条款以 C1–C10 引用。 |
| `discipline.md.tmpl` | Seed | `rules/implementation/discipline.md` | always | `DP` | 生成实现纪律：两层协作与阶段门禁、委派合同占位符与各阶段必备字段（计数以 `../schemas/dispatch-contract.schema.json` 的 `placeholders`／`contract_fields` 实值为准，本 manifest 不复写计数）、验证命令要求、冲突/中断/恢复处置指针；条款以 C1–C10 引用。 |
| `project.md.tmpl` | Seed | `rules/project.md` | always | `DP` | 生成项目规则骨架（项目协议与三张表）：读取阶梯与权威层级、目录边界、产物生命周期（五类/触发矩阵/登记）、同步门槛、状态机、会话恢复顺序、写入所有权矩阵；项目自有条款不在此件，另立 `project/rules.md` Seed。 |
| `project-rules.md.tmpl` | Seed | `project/rules.md` | always | 无 | 生成项目自有条款 Seed（验证安全集与额外门禁/约束占位）；初始化生成、升级只补缺、存在即不覆盖。 |
| `artifacts-yaml.tmpl` | Seed | `facts/project/artifacts.yaml` | always | 无 | 生成产物机器索引：十三字段说明与 seed 骨架初始登记。 |
| `dir-README.md.tmpl` | Seed（兼条件性） | `<目录>/README.md` | `project/`、rules/ 与 facts/ 目录：always（三处均属 Seed 十件套）；其他受 Git 管理目录：新建目录时 | 无 | 生成目录 README 与直接成员登记；`project/` 目录生成件同属 Seed，初始化生成、升级只补缺、存在即不覆盖。 |
| `CONTEXT.md.tmpl` | Conditional | `facts/project/CONTEXT.md` | 确认了项目特有术语、角色或状态 | 无 | 生成结构化词条 + 自然语言定义的领域上下文。 |
| `issues-README.md.tmpl` | Conditional | `facts/requirements/tickets/README.md` | 需要 ≥2 张票；存在 Blocked by 依赖；跨会话交接 | 无 | 生成任务票目录规则与票模板（含 category 类别声明与 superseded_by 替代标记注记，R-DP-039）。 |
| `specs-README.md.tmpl` | Conditional | `facts/requirements/specs/README.md` | 修改公共行为或接口；多条验收路径；跨会话交付；C2/C3 任务合同不足；用户要求 | 无 | 生成规格目录规则与规格模板。 |
| `research-README.md.tmpl` | Conditional | `facts/requirements/research/README.md` | 需要外部调研、方案对比或 spike | 无 | 生成调研目录归档规则与报告模板。 |
| `scripts-README.md.tmpl` | Conditional | `rules/implementation/scripts/README.md` | 可重复验证需要沉淀为共享 harness；采用任务票体系（随 ticket-ops/generate-progress 落位） | 无 | 生成新布局共享验证 harness 目录索引与登记约定；旧项目已有 `scripts/README.md` 作为兼容面保留并登记，不自动搬迁。 |
| `delivery-rules.tmpl` | Conditional | `delivery.rules` | 用户确认启用分级交付道快道（--fast-lane 语境；生成到目标项目仓库根） | 无 | 生成仓根 delivery 配置骨架：四节锚点（与包内共享解析器 `scripts/dp-load-rules.sh` 锚点表 `an[1..4]` 逐字一致——锚点逐字匹配，写错即解析失败；文法与版本见 `../delivery-rules.md`）＋每节 dp_ 指令注释形态示例与占位说明；main-only 节裸锚点＋注释条目＝空排除清单（栅栏已声明，`worktree-add.sh` 不再因缺失/未声明拒跑），用户取消注释前排除为空属预期；头部 `#` 形态契约头（解析器跳 `#` 行，check-package 检查 6 按此豁免）。 |
| `core.md.tmpl` | Seed | `rules/core.md` | always | `CO` | 生成十条核心规则（C1–C10）：授权先于写入、无验证证据不算完成、提交前须取得车道证据、只提交白名单、冲突即停、不删不盖不重置、状态落盘可接续、单一写者、记录只追加、角色不越界；每章一个七字段规则块，是安装面唯一可执行条款正文。 |
| `agents-implementation.md.tmpl` | Roles | `rules/implementation/roles/implementation.md` | 所有项目初始化生成编码层三阶段角色合同（与路由层 Triage 合同一并生成） | `RI` | 条款以 C1–C10 引用；含 R-RI-005 步数预算与到线行为判据：单任务步数上限默认 80，到线即收尾并报告未完成项，另起须带交接摘要（已完成／未完成／下一步，不重述全文），豁免须写理由与上限值）。 |
| `agents-review.md.tmpl` | Roles | `rules/implementation/roles/review.md` | 所有项目初始化生成编码层三阶段角色合同（与路由层 Triage 合同一并生成） | `RR` | 生成 Review 阶段平台无关角色合同（四节 + 只读能力声明与 `readonly_enforcement` 降级记录；写入面仅追加审查证据 checkpoint，条款以 C1–C10 引用；含 R-RI-005 步数预算到线审查判据：合同缺步数上限或到线收尾即按 fail 报，豁免须具名理由与上限值；含收据残余门：`PASS_WITH_NOTES` 须带 `findings`（`findings_version=1`），P1/P2 未标 `fixed` 拒收、P3 须 `accepted`＋`reason`，P1/P2 标 `fixed` 须复审（就地替换收据、`round` 递增、保留首轮），`close`／`flip`／`flip-index`／`ticket-audit` 四路径同口径、未同步即 fail）。 |
| `agents-commit.md.tmpl` | Roles | `rules/implementation/roles/commit.md` | 所有项目初始化生成编码层三阶段角色合同（与路由层 Triage 合同一并生成） | `RC` | 生成 Commit 阶段平台无关角色合同（四节 + 能力声明 inspect/vcs-read/vcs-write，按提交合同白名单直接 `git add`/`git commit`、不 push；`checkpoint.commit` 按合同经 §12.5 授权原子命令写入票本体；Review pass 证据含车道两类形态：Independent Review Checkpoint / User Review Checkpoint 或机械门禁输出，条款以 C1–C10 引用）。 |
| `agents-triage.md.tmpl` | Roles | `rules/implementation/roles/triage.md` | 所有项目初始化生成路由层角色合同（两层协作为固定规则，与编码层三阶段合同一并生成） | `RT` | 生成 Triage 路由层平台无关角色合同（四节 + 能力声明（inspect/search/read＋仅登记编排命令的 execute）与派发边界（`--check-dispatch` 核对 linked worktree 与 in_progress），条款以 C1–C10 引用；职责含先出方案与派发前选型（按复杂度定模型档位、按任务类型定思考等级，结果写入合同 CONSTRAINTS），输出含对话行为三条（先出方案／仅真分叉才问且带推荐／禁止反问替代方案），方案格式正文只在 `assessment.md.tmpl`；权威与写入边界见 `../protocol/read-policy.md` §2.3.1；含 R-RI-005 派发面判据：派发合同须写明步数上限（默认 80）、到线收尾与另起交接摘要要素，缺一不得派发）；用户面输出正文只在 `assessment.md.tmpl`，本件只引用。 |

## 取舍与过渡登记

- `scripts-README.md.tmpl` 纳入为条件性模板：新项目脚本目录是 `rules/implementation/scripts/`，其 README 必须随脚本目录一起生成才符合"受 Git 管理的目录必须有 README"约定；旧项目已有 `scripts/` 目录不迁移，按兼容模式登记。正文复制自外部源并同步三件流程模板的验证章节指向，故按条件性模板登记。
- 单一权威：流程细节只在 `assessment.md.tmpl`／`discipline.md.tmpl`／`project.md.tmpl` 三件事实源（唯一流程事实源拆三，节号沿用拆分前统一编号、三件共享编号空间互指）；`AGENTS.md.tmpl` 只路由加快速规则，`artifacts` 模板只承载登记格式（需求登记册 requests 模板已退役，2026-10-14；存量项目旧登记冻结只读），不复制其余流程细节。
- run record 机器 schema 不以模板承载：定稿落公开包 `../schemas/run-record.schema.json`（含样例 `run-record.example.json`，定稿；生成条件与字段语义在 `project.md.tmpl` §12.4），无 `run-record-yaml.tmpl`。
- 角色模板（`agents-*.tmpl`）平台绑定已剥离（I-04，2026-09-03）：宿主 frontmatter（name/color/tools 与描述内工具列举）移至 `../adapters/zcode.md` 运行时映射；模板改为治理格式九字段元数据 + SPEC-05 §4 角色合同七节，`required_capabilities` 只用能力基元；历史记录曾以 `docs/agent/roles/` 作为 Emits 路径，当前 manifest 以 `rules/implementation/roles/` 为准，旧项目兼容面由 `<role-contract-dir>` 登记变量承接。
- 模板目录形态定稿（I-05，2026-09-03）：以扁平目录 + manifest 类别列（Seed/Conditional/Roles）承载 SPEC-06 §2 的分组语义，不建 `seed/`、`conditional/`、`roles/` 子目录——早期定稿已把票面子目录方案收敛为扁平直改（消除双轨漂移），本组无独立文件组，建目录违反懒创建（R-06-001）；该次定稿零移动零增删，模板清单未变，旧模板正文改写由后续模板重写承担。
- `CONTEXT/dir-README/issues/specs/research/scripts` 模板保留为条件性模板（触发矩阵命中才使用）；收窄执行（2026-09-03）：该批模板正文维持已验收的结构化短文形态，不改写为规则块——其生成物是面向人的目录索引，规则权威在 development-process；各模板补 `read_when` 元数据注记行（对齐 `CONTEXT.md.tmpl` 先例，只做导航），语义未变。
- `artifacts-yaml.tmpl` 契约头以 YAML `#` 注释承载（文件第 1～3 行 `# Input:` / `# Output:` / `# Pos:`）：生成物 `docs/agent/artifacts.yaml` 是 YAML，顶部 HTML 注释会破坏解析，故不采用 `<!-- -->` 形态；包完整性检查对该模板的 `^<!-- Input:` 扫描按 `../schemas/README.md` 登记的 JSON 例外同口径豁免（2026-09-03）。
- `delivery-rules.tmpl` 纳入为条件性模板（2026-10-09，用户 2026-10-08 六条包改进拍板 issue 2 落地票承载）：`delivery.rules` 是仓根行式配置（dp_ 指令文法，锚点逐字匹配），无模板＝"给锁没给钥匙"；登记走模板 manifest 单路（Emits 仓库根 `delivery.rules`，触发=用户确认启用快道），不走 `install-policy.rules`——其结构校验要求基线路径为 `agent-up/scripts/` 前缀单段文件名且 install.sh 无仓根落位能力，仓根文件不可经安装器承载（登记在案的有意分歧）；本模板契约头同为 `#` 形态（解析器跳 `#` 行），check-package 检查 6 按 artifacts-yaml.tmpl 先例同口径豁免；main-only 节裸锚点＋注释条目＝空排除清单已声明（`worktree-add.sh` 随本票起认"锚点在场即已声明"，空清单不拒跑），栅栏 fail-closed 语义不弱化（文件缺失/锚点缺失仍拒跑）。
- `development-process.md.tmpl` §5.2 触发矩阵补 C2/C3 指引句（2026-09-03，收口 Checkpoint 未决项①）：复杂度与 Profile 权威表位置写为【按项目填写】占位，不硬编码 Agent Up 包路径；包内默认基线落 `../protocol/complexity-profile.md`（短码 `CP`，登记见 `../protocol/README.md`）。
- `development-process.md.tmpl` 增补治理生成收敛模式节（2026-09-04）：新增 §13 六小节与规则块 R-DP-022～027（Discovery Record、precedence/trust、profile/capability manifest、生成件登记并入 artifacts.yaml 单本账 + reconcile、checkpoint 管线、证据链登记），原 §13 解释与例外顺延为 §14；§1 快速摘要补一行、契约头 Output 同步；既有 §1～§12 与规则块 R-DP-001～021 零改动，manifest 行功能描述同步。
- `development-process.md.tmpl` 增补分级交付道（三车道）协议（2026-09-16，REQ-20260904-011 用户拍板）：§4 增"微维护（微任务道）"工作类、§6 新增"分级交付道"小节与规则块 R-DP-031（三车道定义、Triage 声明权、道脚本收尾）、R-DP-011 增快道替代形态、§5.2 触发矩阵增微账本 `docs/agent/micro.md` 行（"九行"→"十行"）、§12.5 增道脚本承载注记与派生载体独占写、§12.8 不变量 3 增车道条件、§1 摘要与契约头 Output 同步；`agents-commit.md.tmpl` Review pass 证据扩为车道两类形态；`agents-implementation.md.tmpl`/`agents-review.md.tmpl` 各增适用范围注记；快道准入判据落 `../protocol/complexity-profile.md` §2.3（R-CP-006），微道能力束与车道衔接注记落 `../adapters/capability-contract.md`；规则块编号 R-DP-031 与本仓根治理层 `docs/development-process.md` 的 R-DP-031（编程思想五问）重号为两文件各自连续编号，根治理层同步时统一重排（镜像同步面）。
- `development-process.md.tmpl` 回灌两层代理协作与编程思想五问（2026-09-17，本仓治理实例 2026-09-16 两层化变更按原文回灌）：契约头 Output 行"两层代理协作"改注"（路由层/编码层职责）"并增"实现纪律与编程思想五问"（插"验证与提交"前）、§1 摘要"主 agent 零写入"条目扩为两层职责句、§6 存在理由段后增"两层职责固定划分"两条 bullet 并标注"主 agent（路由层）是唯一负责人"、§10 标题扩为"实现纪律（编码层规则：最懒可行与编程思想五问）"、§10 末新增 §10.1 编程思想五问（引言 + 五问表七行 + 规则块 R-DP-032）；五问块规则编号在本模板取 R-DP-032（R-DP-031 已被分级交付道条目占用，两文件各自连续编号），分级交付道条目尾"根治理层同步时统一重排"口径延展为：本地实例 R-DP-031（编程思想五问）块按模板 R-DP-032 口径对齐，归镜像同步统一重排。
- `development-process.md.tmpl` 增补道脚本安装路径（2026-09-18，治理审计 P1"生成项目快道道脚本不可用"修复，用户对话指令"修复"）：§5.2 触发矩阵增道脚本行 `scripts/check-gates.sh`、`scripts/lane-commit.sh`（"十行"→"十一行"，§1 摘要计数同步；触发=用户确认启用分级交付道快道）、§12.5 道脚本承载注记增落位声明句（复制自 agent-up 公开包 `scripts/`、逐件登记、脚本本体以包内版本为生成基线）；道脚本不进本 manifest——脚本不走 `.tmpl` 模板，安装时从包内 `scripts/` 复制（落位与登记口径见 `../SKILL.md` 主流程步骤 5 与模板 §12.5），manifest `.tmpl` 计数保持 15；路线裁决：采用条件产物路线，否决"从 skill 安装位置调用"（目标项目治理须自持）与"seed 必装"（保 seed 七件套承诺与 R-AG-002/R-DP-006 懒创建纪律，快道未启用错配由 R-DP-031 Stop if 兜底）。
- 状态索引机器 schema 定稿落公开包 `../schemas/issue-index.schema.json`（2026-09-18，方案 C 终局拍板 T1/T2/T5/T6 终裁固化）：`docs/issues/index.json` 为票状态机唯一真相源（单文件 JSON、一条目一行、lane 枚举 `full`/`user-review`/`micro`、changes.jsonl `kind` 受控五值 `decision`/`change`/`gate`/`export`/`record`），登记见 `../schemas/README.md`；协议权威文本落位于本仓 `docs/specs/02-governance-format.md`、`docs/specs/03-seed-artifact-lifecycle.md` 与 `docs/development-process.md` 镜像及本模板 §1/§2/§4/§5/§12 对应条款（同票双改，非本 manifest 结构变化）；`progress.md.tmpl`/`changes.md.tmpl`/`development-process.md.tmpl` 正文协议改造与 check 三脚本、投影生成器 `generate-progress.sh` 改造由记录层改造票承担（方案 C 草案 5.4 M1-M4/S1-S3），该次不动任何 `.tmpl` 正文之外的本 manifest 成员清单，`.tmpl` 计数保持 15。
- `progress.md.tmpl`/`changes.md.tmpl` 退役删除（2026-09-18，User Review Checkpoint 补记 T8 终裁"公开包新项目全 JSONL 起步"，否决双轨模板）：`docs/archive/progress.md`/`docs/archive/changes.md`（2026-09-23 自 docs/ 根迁址；退役时居 docs/ 根）退出 seed，seed 定为五件（`AGENTS.md`、`docs/README.md`、`docs/development-process.md`、`docs/requests/README.md`、`docs/agent/artifacts.yaml`）；承接关系＝记录面新事实写 `docs/changes.jsonl`（懒创建，一行一事实）与现役状态投影 `docs/progress-current.md`（由 `docs/issues/index.json` 经生成器生成，生成器 `scripts/generate-progress.sh` 入包承接）；既有项目按 `../old-project.md` §3 只补缺、不追溯生成；manifest 成员 16→14、`.tmpl` 计数 15→13，`../scripts/check-package.sh` 检查 5 同步；上方各历史登记条目（含道脚本条目"计数保持 15"、状态索引条目中两退役模板文件名引述）为当时决策的过渡记录，按记录不改写纪律保留原文，不做追溯改写。
- `requests-README.md.tmpl` 退役删除（2026-10-14，用户拍板"去掉 REQ 这个概念"）：需求登记册退出 seed（八件→七件），请求侧三条队列规则随件退场（assessment.md.tmpl §16 索引三行移除）；存量项目旧登记（`facts/requirements/requests/` 或历史路径）冻结只读零回扫，老项目指引见 `../old-project.md`；`request-index.schema.json` 保留改退役标注（只服务存量读法）；新需求一律走卡片（卡片规矩，票目录 README「卡片」节）；manifest 成员 17→16、`.tmpl` 计数 16→15，`../scripts/check-package.sh` 检查 5 与 harness 预期串同步；上方各历史登记条目（含 RQ 短码行与 seed 八件表述）为当时决策的记录，按记录不改写纪律保留原文。
- 票/REQ 本体机器 schema 定稿落公开包 `../schemas/ticket-record.schema.json`（2026-09-18）：新开票/新 REQ 为过 schema 的 JSON 文件（task `<NN>-<slug>.json`、request `<REQ-id>.json`；无 `status` 字段，票状态真相源＝`docs/issues/index.json`），不以模板承载（沿状态索引 schema 先例，无 `ticket-record.tmpl`），本 manifest 成员清单与 `.tmpl` 计数（13）不变；schema 登记见 `../schemas/README.md`，协议权威文本＝SPEC-02 §5.1 与本模板/镜像 `development-process.md.tmpl` §5.2 开票形态注记、§12.5 承载注记（issues-README 状态列＝人工登记投影；道脚本安装清单含 `generate-progress.sh`）。
- 回灌核对义务句为源仓专属条文、模板不携带（2026-09-20，用户裁决）：源仓镜像 `docs/development-process.md` §5.4 成文的"回灌核对义务：凡是某票改了本仓治理实例 X 的收口，必须核对 X 的模板对应物……"一句不随模板分发——生成项目是纯消费者（拿模板、不养模板），无模板维护义务，该义务方向仅适用于同时维护模板与治理实例的源仓；镜像保留、模板删句为登记在案的有意分歧（登记过的分歧不破坏镜像纪律——防无意识漂移，不防源仓特权条文）；未来镜像演化若需携带该句入模板，须经用户裁决与本登记更新。
- `development-process.md.tmpl` 拆三为 `assessment.md.tmpl`／`discipline.md.tmpl`／`project.md.tmpl`（2026-10-01，流程权威拆三）：唯一流程事实源按评估面／执行纪律面／项目协议面拆三件，节号沿用拆分前统一编号、三件共享编号空间，跨件规则块按「定义于 <件名>」外定义形态互指、不在承载件索引表重复登记；规则块定义 33 与索引行 50 并集不变（拆分前单件索引 50 行＝拆三后三件 §16 索引并集），`DP` 短码沿用（R-DP 块分散三件，一码多件登记）；Emits 定稿为 `rules/assessment.md`、`rules/implementation/discipline.md`、`rules/project.md`，seed 扩为八件（rules/、facts/ 目录 README 与三件规则文件入 seed，见上方映射表）；manifest 成员 14→16、`.tmpl` 计数 13→15，`../../scripts/check-package.sh` 检查 5 计数与检查 15 语义（三件索引并集＝规则块全集）同步。
- `agents-triage.md.tmpl` 纳入为路由层角色合同模板（2026-10-21，用户拍板角色合同/Prompt 权威去重）：两层协作为固定不裁剪规则（discipline.md.tmpl §6），路由层合同与三阶段合同并列生成，manifest 成员 16→17、`.tmpl` 计数 15→16；新短码 `RT`（规则块 R-RT-001～002），索引行入 `discipline.md.tmpl` §16（机制列约定——路由层零写入与派发边界无机械断言无阶段卡，宿主运行时自觉承载）；能力声明只用 §2.1 九基元内的只读三基元（inspect/search/read），派发是路由职责非能力基元，治理写入许可＝需求卡与任务合同（对齐 capability-contract.md §2.2 Planning/Triage 行）。
- 角色合同/Prompt 权威去重定稿（2026-10-21，用户拍板）：角色合同模板（`agents-implementation/review/commit/triage.md.tmpl`）是 MUST 行为规则与写入权限正文的唯一承载面；`../prompts/` 三件派发 Prompt 收敛为只承载派发参数（占位符）、上下文（票信息与权威指针）和输出槽（输出格式指针），不再复制白名单清单、关键纪律正文与阶段出口——占位符全集不变（比对面零漂移；计数以 `../schemas/dispatch-contract.schema.json` 的 `placeholders` 实值为准），派发 Prompt 与合同冲突时以合同为准；机械边界由记录层 harness 的 role-prompt 套件常驻断言（正例＝四件合同模板承载 MUST/权限面＋三件 Prompt 零合同正文，负例＝duplicate-body Prompt 夹具指名角色失败）。

## 登记分层注记（2026-10-26，README 与历史记录分层）

- 本 README 的「目录清单（manifest）」节＝当前 manifest（机器真相＝源仓清单登记 `dev/package-manifest.rules` 的 `templates` 节，非载荷，消费项目无此件；双向一致性由源仓包检检查 5 机械核对）；「取舍与过渡登记」节＝历史迁移决策档案，按记录保护纪律原样保留、不改写不删减——其条目行号是 `package-manifest.rules` layout-compat-exempt 节的登记锚点（检查 24 按路径＋行号核对命中），增删其上文行须与该节数据及测试夹具联动迁移。
- 本目录后续新增的迁移决策自 2026-10-26 起追加至包根 `../../CHANGELOG.md`（波级记录），不再入本 README；「取舍与过渡登记」历史全录的迁出（含豁免锚点随动与 harness 夹具同步）归后续票承载。

## 安装器脚手架落位

以下静态模板件由 `scripts/install.sh` 作为**脚手架件**直接补位（登记在 `scripts/install-policy.rules` 的 `ip_scaffold` 行，本表只作人读投影）：目标文件**已存在即跳过，绝不重写或合并**（脚手架件是用户可改写的目录索引，安装器不做内容比较、不备份、不登记 lifecycle 与装机指纹锁）；缺失才从模板逐字复制并 cmp 自证。

| 模板 | Emits 目标路径 | 门控 |
| --- | --- | --- |
| `scripts-README.md.tmpl` | `rules/implementation/scripts/README.md` | fast-lane / ticket-ops / module-map（任一启用即补位） |
| `issues-README.md.tmpl` | `facts/requirements/tickets/README.md` | ticket-ops |

与 seed 口径的关系：Seed 件仍是"初始化生成、升级只补缺、存在即不覆盖"；本表是其中可由安装器机械补位的四件目录 README 子集，其余 seed 件（`AGENTS.md`、规则三件、`project/` 两件等）含【按项目填写】占位，仍由执行体按主流程生成，不走安装器。

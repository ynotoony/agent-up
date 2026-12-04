---
name: agent-up
description: 把 Agent Up 工作规则体系初始化或补齐到任意项目：AGENTS.md 路由入口、rules/facts 规则与事实文档分层、路由层 Triage 与编码层三阶段（Implementation / Review / Commit）的岗位合同、机器可查的产物索引、每个文件开头的工作登记块、可核查的交付检查。当用户要求"初始化这个项目"、"新项目开工"、"给项目加 agent 规则/治理"、"补 AGENTS.md"、"补 README 登记或文件头登记块"，或在空目录/已有仓库里开始正式工作前建立规则时使用；已初始化的项目要求"升级"、"同步包新版"、"拉新模板"时也用（升级模式，走 references/upgrade.md）；对新项目和旧项目都生效，旧项目只补缺、不覆盖既有事实。
---
<!-- Input: 目标项目的盘点结果、访谈结论、既有事实与用户确认的差异清单。 -->
<!-- Output: 目标项目工作规则骨架的安装与补缺执行路径、三阶段检查约束与收尾报告；详细协议按需读取 references/ 手册，不在本文件复制。 -->
<!-- Pos: Agent Up 公开包 Skill 入口，只承载定位、触发条件、核心规则、主流程、按需指引与输出要求六类内容；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。（术语注：本文件面向执行体与用户双语阅读——正文术语首次出现处带白话；规则块 ID 与命令名是机器引用锚点不改。） -->

# Agent Up 项目治理初始化

## 1. 定位

Agent Up 是给 AI Agent 的项目交付脚手架：本技能把「路由入口＋规则/事实文档分层＋机器可查的产物索引＋路由层 Triage 与编码层 Implementation / Review / Commit 三阶段岗位合同＋文件头工作登记块」安装到目标项目，让工作可验证、可接续、可审计。本技能只做初始化与补缺：不生成业务代码、不决定领域事实、不把外部 skill 变成内置角色。

## 2. 触发条件

- 用户要求初始化项目、新项目开工，或补工作规则、`AGENTS.md`、目录 README、文件头登记块。
- 用户要求升级、同步包新版或拉新模板（已按本体系初始化）——升级模式，先读 `references/upgrade.md`。
- 空目录或已有仓库中，正式开工前需要建立 Agent 工作规则。
- IF 已有治理体系且未要求升级 THEN 只补缺失件并校验联动，不执行全新安装；要求升级 THEN 走升级模式。

## 3. 不可违反的核心规则

违反即失败；完整条款与例外见生成的 `rules/core.md`（可执行条款 C1–C10）与流程规则三件（`rules/assessment.md`＋`rules/implementation/discipline.md`＋`rules/project.md`）：

1. **路由不复制**：`AGENTS.md` 只做路由和边界声明；流程细节只在规则三件，正文不复述。
2. **不覆盖事实**：既有文档、代码布局、命名和规则一律视为项目事实，只登记、只补缺；冲突报告用户，不静默改写。
3. **不编造事实**：领域词汇、目录职责、验证命令来自盘点和访谈；没有依据的写 `【待定：...】`。
4. **写代码→检查→提交三步不裁剪**：Implementation -> Review -> Commit 串行、不得合并；语义变化未经用户确认不写文件，无验证证据不算完成，提交前须取得对应车道证据（独立 Review／C0 裁决／微任务门禁）。小任务例外仅对 C0 且由 Triage 定级时按准入判据声明生效，执行体无权自选。判据与边界见 `references/protocol/complexity-profile.md` §2.3 与生成的 `rules/assessment.md`（R-DP-031）。
5. **平台无关**：核心协议与模板只写能力，不写宿主专名与方言；宿主映射只在 `references/adapters/`。
6. **冲突即停**：两个权威来源冲突时停止修改、报告双方与层级、给出选项、等用户裁决（见 `references/protocol/read-policy.md`）。
7. **包源唯一**：治理层变更只允许发生在包内（`agent-up/`）；目标项目的 `AGENTS.md`、`rules/` 由包初始化/升级同步生成，禁止直改（含本仓）。写前机械判定用 `scripts/governance-guard.sh`（语义见其文件头与 `rules/core.md` C1）。
8. **实现范围分三层**：C1+ 票 Scope 排除治理文件；测试文件（`dev/tests/`、`tests/`）允许随票修改；包文件（`agent-up/`）是变更源。
9. **检查红先查同步**：验证或包检红时，先判断是否「包→本机技能→目标仓」未同步；同步后复跑，禁止改仓侧抵消差异。
10. **默认路径必须默认**：包变更默认执行「改包 → rsync 本机技能 → 升级目标仓」；推送公开仓仅用户明确发令时执行。
11. **需要授权先问**：推送/发布/破坏性操作、语义变化、范围不清或需用户拍板的事项，先问用户，不自行推定、不代签、不先斩后奏。
12. **仓的三层内容**：治理文件只从包同步、禁止直改；测试文件允许开票修改；包文件是最终发布内容。`facts/` 按 `rules/project.md` §12.5 矩阵由对应写者写，不手工改。

## 4. 主流程

盘点 → 模式判定 → 访谈与待定 → 差异清单确认 → 安装/补缺 → Implementation → Review → Commit → 收尾报告。

全程按五段检查点管线：discovery → confirm → generate → verify → handoff（摸底→确认→生成→验证→交接）；只标注每件事写在哪。

1. **盘点**：查清 Git 状态、既有规则文件（`AGENTS.md`、`CONTRIBUTING.md` 等）、技术栈标记、验证命令与顶层目录用途（细目见 `references/old-project.md` §1）；目录职责抽查内部文件确认。盘点结果落 Discovery Record（来源/作用域/冲突/未知逐项登记，未知写 `【待定：...】`）。宿主探测：记录用户级配置路径，能力与模型键名以 `references/adapters/<host>.md` §2.6/§2.7 为准。
2. **模式判定**：全新（空目录或无工作规则文件）/ 已有代码（先读 `references/old-project.md`）/ 部分治理（只补缺）/ **已治理（升级）**（已有初始化件且用户要求升级、同步或拉新模板——先读 `references/upgrade.md`；既有事实与记录类产物不动）。非 Git 仓库时 `git init` 与否由用户确认。
3. **访谈与待定**：新项目先问清定位、角色、核心对象、状态与合法转换、主要流程、范围边界、技术栈与验证方式（一次一个问题）；项目特有术语按 `CONTEXT.md.tmpl` 词条格式写入领域上下文；没问到的写 `【待定：...】`。再问是否把模型档位与短上下文别名写进宿主用户级配置：默认只给片段，三选一（片段／勾选写入／跳过），记入 Discovery Record。
4. **差异清单确认**：任何写入之前，先给用户差异清单并等待确认。清单按四类分组——将新建 / 将修改 / 登记不动 / 冲突待决，另附**将修改（项目外）**组（未勾选不写）与**执行形态与预估**：改动面可逐条列全且每条有机械验收谓词的，默认亲写脚本（R-DP-038；两问判据见 `rules/assessment.md`），需判断力时派发 agent 且清单与谓词写进委派合同；三选项（脚本／单 agent／全三阶段）对探索类标注。每张票评估 Complexity/Profile 写入任务合同；分级、拆票与委派合同权威在生成的规则三件。取信两套：冲突裁决按权威层级（用户决策最高，见 `references/protocol/read-policy.md` §2.3）；生成输入只在用户未明确决定处按 既有事实 > 模板 > 自动推断 取信，未知只登记不推断。确认时选定能力档位（minimum/full）并落盘能力清单。
5. **安装/补缺**：按 `references/templates/README.md` 清单生成初始骨架（Seed/Roles）、命中条件产物与四份角色合同（Triage＋三阶段，入 `rules/implementation/roles/`），产物按以下目标形态安放：

   ```
   my-project/
   ├── AGENTS.md                入口（置根）
   ├── rules/                   约束面："应该怎样"
   │   ├── assessment.md            评估规则：需求大小判定（C0~C3）、车道准入、拆票与调研前置
   │   ├── implementation/          实现规则
   │   │   ├── roles/                 四份岗位合同（Triage 路由层＋实现/审查/提交编码层）
   │   │   ├── discipline.md          实现纪律、编程思想五问、三道门禁、worktree 纪律
   │   │   └── scripts/               快道脚本与验证工具（规则的机械执行体）
   │   └── project.md               项目规则：读取阶梯、权威层级、边界与生命周期
   ├── facts/                   事实面："实际怎样"，只追加不改写
   │   ├── requirements/            需求 facts
   │   │   ├── tickets/               卡片（＝任务票：需求方案存卡、状态索引、当前状态一览）
   │   │   ├── specs/                 规格（每需求的任务书）
   │   │   └── runs/                  大需求运行记录
   │   └── project/                 项目 facts
   │       ├── CONTEXT.md             术语
   │       ├── changes.jsonl          决策记录账（一行一事，只追加）
   │       ├── artifacts.yaml         产物总登记
   │       └── archive/ · micro.jsonl 冻结历史／小任务流水账
   ├── project/                 项目自有条款（Seed：生成一次，之后项目自持）
   │   ├── README.md                目录索引与直接成员登记
   │   └── rules.md                 验证安全集、额外门禁与命名/发布约束
   ```

   项目自有条款固定落 `project/`（`project/README.md`、`project/rules.md` 两件 Seed：初始化生成、升级只补缺、不覆盖）。"按项目填写"处按盘点与访谈填充、没问到写 `【待定：...】`。安装器默认全装，分件门控 `--fast-lane`／`--ticket-ops`／`--module-map` 由用户拍板；复制经 `scripts/install.sh`，装哪几件与登记建议见 `scripts/install-policy.rules`。重复执行走对齐更新（脚手架件跳过、改过件备份不覆盖；`--follow-lag` 三条件齐备才跟新）。宿主用户级配置经 `scripts/host-config.sh` 写：缺省 dry-run，`--write --confirm` 双开关、备份、标记块幂等；产出 `facts/project/host-profile.md` 并按 `references/adapters/README.md` 四列格式登记、入 `artifacts.yaml`。
6. **Implementation**：按任务合同实现变更并运行相关验证，记录检查点；完整交付后停止，不提交。
7. **Review**：由独立于实现者的执行体只读审查；失败则回 Implementation 修复并完整交付后重新独立审查。
8. **Commit**：仅在用户授权与白名单满足后提交；不 push、不部署。
9. **收尾报告**：报告模式判定、访谈结论、新建与修改文件、Complexity/Profile 及证据位置、`【待定】`清单、冲突、验证结果与建议下一步；并报告 `host-profile.md` 位置与宿主配置是否写入（未写入标「仅片段」）。

历史票记忆淘汰政策（R-DP-039 五面）：①类别保留（`category` 四值 bug/enhancement/debt/chore，缺省 chore）；②读取纪律（只认现行规则与当前状态，旧票只当历史证据）；③替代标记（索引登记 `superseded_by`，check-stale-claims.sh S7 硬断言指向存在）；④经验入册（「以后都要照做」当场写进规则/事实文件，票面留去向）；⑤清洗（升级专属：危险票名单交用户逐票裁决，不自动删，见 `references/upgrade.md` §5）。承载：`references/templates/issues-README.md.tmpl`、`references/schemas/README.md`。

## 5. 按需参考手册（不默认加载）

| 手册 | 何时读 |
| --- | --- |
| `references/protocol/governance-format.md` | 生成/修改治理文件、核对九字段时 |
| `references/protocol/read-policy.md` | 判定读取范围、权威冲突与档位加载时 |
| `references/protocol/complexity-profile.md` | 规划、拆票或写任务票前：需求画像与快道声明时 |
| `references/old-project.md` | 已有代码或部分治理项目的盘点与补缺 |
| `references/upgrade.md` | 已治理项目升级：模式判定命中升级态与对齐更新全程 |
| `references/templates/README.md` | 生成规则骨架前：模板清单与 Seed/Roles 映射 |
| `references/adapters/`（成员见其目录 README） | 判定宿主能力、`required_capabilities` 冲突或降级时 |
| `references/schemas/`（成员见其目录 README） | 会话恢复填写或校验 run record 时 |

## 6. 最小输出要求

- 验证记录真实命令、环境、日期、结果；未运行写 `N/A + reason`，不用"应该可以"顶替。
- 全部 `【待定】`项与用户否决的项进入最终报告，不悄悄绕过。
- 权威冲突停改、报告、等裁决，证据落盘（见 `references/protocol/read-policy.md`）。
- 报告说明安装的治理件、登记的既有权威来源与差异清单四类落点。
- 面向用户的输出按 `rules/assessment.md`「用户面输出」执行（摘要先行、术语白话、证据只给路径；汇报四段与差异清单形态同处），本文件不复制正文。
- 登记外部引用与证据链：规范标识加取阅日期、许可证经条款核验；侧通道工具登记关闭开关，无开关不引入。
- 未获用户明确要求，不执行 `git add`、`git commit`、push、部署或发布。

<!-- Input: SKILL.md 生成骨架约定、协议手册与角色合同约定、本目录模板文件。 -->
<!-- Output: 模板 manifest：直接成员、Emits 目标、触发条件、生命周期与规则块短码登记。 -->
<!-- Pos: Skill 治理模板目录索引与模板 manifest；更新同步本注释与目录 README。 -->

# 治理模板

本 README 是模板 manifest：登记全部直接成员及 Emits 目标路径、触发条件与生命周期；成员与本目录实际文件一致，增删必须登记。

## 规则块短码登记表

| 短码 | 模板（生成产物） |
| --- | --- |
| `CO` | `core.md.tmpl`（→ `rules/core.md`，十条核心规则 R-CO-001～010） |

历史引用码（`AG`/`DP`/`RI`/`RR`/`RC`/`RT`）留在清单 shortcodes 节；协议短码 `GF`/`RP`/`CP` 见 `../protocol/README.md`，适配短码 `CC`/`ZC` 见 `../adapters/README.md`。

## seed 十件套映射

Seed（初始化生成、升级只补缺、存在即不覆盖）：`AGENTS.md`←`AGENTS.md.tmpl`；`rules/README.md` 与 `facts/README.md`←`dir-README.md.tmpl`；`rules/core.md`←`core.md.tmpl`；`rules/assessment.md`←`assessment.md.tmpl`；`rules/implementation/discipline.md`←`discipline.md.tmpl`；`rules/project.md`←`project.md.tmpl`；`facts/project/artifacts.yaml`←`artifacts-yaml.tmpl`；`project/README.md`←`dir-README.md.tmpl`；`project/rules.md`←`project-rules.md.tmpl`。

## 目录清单（manifest）

| 名字 | 类别 | Emits 目标路径 | 创建触发条件 | 规则块短码 | 功能 |
| --- | --- | --- | --- | --- | --- |
| `README.md` | 目录索引 | 本 README | 目录创建 | 无 | 模板 manifest 与短码登记。 |
| `AGENTS.md.tmpl` | Seed | `AGENTS.md` | always | `AG` | 根路由入口（规则索引/先读/路由/停止/边界）。 |
| `assessment.md.tmpl` | Seed | `rules/assessment.md` | always | `DP` | 评估规则（分类/需求三道/方案/用户面/车道/C0–C3/选型/拆票）。 |
| `discipline.md.tmpl` | Seed | `rules/implementation/discipline.md` | always | `DP` | 实现纪律（协作/委派字段/验证/worktree/恢复/提交/worker）。 |
| `project.md.tmpl` | Seed | `rules/project.md` | always | `DP` | 项目规则（读取/边界/生命周期/状态机/恢复/所有权矩阵）。 |
| `project-rules.md.tmpl` | Seed | `project/rules.md` | always | 无 | 项目自有条款 Seed（验证安全集/约束占位）。 |
| `artifacts-yaml.tmpl` | Seed | `facts/project/artifacts.yaml` | always | 无 | 产物索引骨架（十三字段/Seed）。 |
| `dir-README.md.tmpl` | Seed（兼条件性） | `<目录>/README.md` | 项目/rules/facts 目录 always；其他受管目录新建时 | 无 | 目录 README 与成员登记。 |
| `CONTEXT.md.tmpl` | Conditional | `facts/project/CONTEXT.md` | 确认项目特有术语、角色或状态 | 无 | 词条+领域上下文。 |
| `issues-README.md.tmpl` | Conditional | `facts/requirements/tickets/README.md` | 需 ≥2 票；有 Blocked by 依赖；跨会话 | 无 | 任务票目录规则与卡片模板。 |
| `specs-README.md.tmpl` | Conditional | `facts/requirements/specs/README.md` | 改公共行为/接口；多验收；跨会话；C2/C3 不足 | 无 | 规格目录规则。 |
| `research-README.md.tmpl` | Conditional | `facts/requirements/research/README.md` | 需外部调研、方案对比或 spike | 无 | 调研归档规则。 |
| `scripts-README.md.tmpl` | Conditional | `rules/implementation/scripts/README.md` | 可重复验证沉淀为共享 harness；采用任务票体系 | 无 | 共享脚本目录索引与登记。 |
| `delivery-rules.tmpl` | Conditional | `delivery.rules` | 用户确认启用快道 | 无 | delivery 配置骨架（四节锚点与指令示例）。 |
| `core.md.tmpl` | Seed | `rules/core.md` | always | `CO` | 十条核心规则 C1–C10 七字段规则块。 |
| `agents-implementation.md.tmpl` | Roles | `rules/implementation/roles/implementation.md` | 所有项目初始化生成编码层三阶段角色合同（与路由层 Triage 合同一并生成） | `RI` | Implementation 角色合同（含 R-RI-005）。 |
| `agents-review.md.tmpl` | Roles | `rules/implementation/roles/review.md` | 所有项目初始化生成编码层三阶段角色合同（与路由层 Triage 合同一并生成） | `RR` | Review 角色合同（只读/证据/降级/收据残余门/R-RI-005）。 |
| `agents-commit.md.tmpl` | Roles | `rules/implementation/roles/commit.md` | 所有项目初始化生成编码层三阶段角色合同（与路由层 Triage 合同一并生成） | `RC` | Commit 角色合同（白名单/不 push/记录翻转/R-RI-005）。 |
| `agents-triage.md.tmpl` | Roles | `rules/implementation/roles/triage.md` | 所有项目初始化生成路由层角色合同（两层协作为固定规则，与编码层三阶段合同一并生成） | `RT` | Triage 路由层角色合同（能力/派发/对话行为/R-RI-005）。 |

## 历史登记

模板演进的迁出记录见包根 `../../CHANGELOG.md`（波级记录）；本 manifest 为现行成员事实源。

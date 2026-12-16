---
id: protocol-read-policy
kind: protocol
authority: 权威层级第 4 级（流程规则）；读取与权威语义上游为 SPEC-02（第 3 级）
lifecycle: Live
read_when: 会话开始取用治理资源时；判定读取范围、处理权威冲突或按档位加载时
trigger: 读取阶梯、任务型最小读取范围、权威层级或档位加载范围语义变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 阶梯表、任务型范围表与权威层级顺序为定稿基线；语义变化须用户确认并同步 SPEC-02；minimum 档清单已联动定稿为基线（2026-09-03）
depends_on: SPEC-02、SPEC-04（恢复顺序优先）、SPEC-05 §6（档位语义）、protocol-governance-format.md（格式规范）；minimum 档清单定稿联动收口（已完成，2026-09-03）
---
<!-- Input: SPEC-02 读取阶梯与权威层级、SPEC-05 档位语义、SPEC-04 恢复顺序边界。 -->
<!-- Output: 读取阶梯、任务型最小读取范围、权威层级冲突处理、权威矩阵与 capability profile 档位加载。 -->
<!-- Pos: protocol/read-policy.md；更新同步开头注释与目录 README。 -->

# 读取协议

本手册是会话取用治理资源的产品事实源；格式见 `governance-format.md`。

## 1. 快速摘要

- 读取阶梯五级：L0 `AGENTS.md` → L1 `facts/requirements/tickets/progress-current.md`（Derived）＋目录 README → L2 票/规格/artifacts.yaml → L3 源码/测试/模板 → L4 protocol/历史/架构按需。
- 按任务类型取最小读取范围；必读不得跳过；L4 按需不默认加载。
- 权威层级六层：用户决策＞目标项目代码/测试/事实记录＞规格/任务合同＞流程规则＞Agent Up 模板＞派生文件。
- 生成取信顺序只在用户未决定时生效：既有事实＞模板＞自动推断；用户决定不被旧事实或模板静默覆盖。
- 冲突即停：停改、报双方与层级、给选项、等用户裁决；用户不在场保持停止记阻塞。
- capability profile 分 `minimum`/`full`；档位只描述资源加载范围，非性能承诺。
- 恢复会话按 SPEC-04 顺序，读取阶梯不替代恢复顺序；规则块前缀 `R-RP-`。

## 2. 可执行规则

### 2.1 读取阶梯（L0-L4）

| Level | 内容 | 定位 |
| --- | --- | --- |
| L0 | 目标项目 `AGENTS.md` | 路由与边界 |
| L1 | `facts/requirements/tickets/progress-current.md`＋目录 `README.md` | 状态与导航 |
| L2 | 当前票、规格、`facts/project/artifacts.yaml` | 合同与规范 |
| L3 | 相关源码、测试、模板 | 实施事实 |
| L4 | protocol 手册、历史、架构资料、ADR、research | 按需背景 |

#### R-RP-001 按阶梯读取 `MUST`

- **When**：任何会话开始取用治理资源时。
- **Action**：按 §2.2 任务型最小读取范围表取用；必读集合不得跳过；L4 一律按需，不默认加载。
- **Forbidden**：跳过 L0 直接动手；用聊天记忆替代阶梯；一次全量加载全部治理文件。
- **Stop if**：必读集合内信息互相矛盾 → 走 R-RP-002 冲突处理。
- **Evidence**：会话产出能引用其读取层级来源（文件路径或检查点指针）。
- **Owner**：当前会话执行体。
- **Authority**：SPEC-02 §6（R-02-009）。

### 2.2 任务型最小读取范围

| 任务类型 | 必读 | 按需 |
| --- | --- | --- |
| 解释/问答 | L0 | L1 |
| 文档/治理维护 | L0、L1、L2（涉及件） | L4 |
| 新功能/实施 | L0、L1、L2、L3 | L4 |
| Review | L0、L2、实际 diff/文件 | L3、L4 |
| Commit | L0、L2（含 Review pass 证据）、Git 状态 | 无 |

### 2.3 权威层级与冲突处理

权威顺序固定：①用户决策；②目标项目代码、测试与事实记录；③规格、任务合同；④流程规则三件；⑤Agent Up 模板；⑥派生文件。权威顺序只承载冲突裁决：用户决策定义目标状态，实际文件、测试与 Git 观察定义当前状态；不一致时停止交用户裁决（R-RP-002）。生成输入仅在用户未明确决定时按 既有事实 > 模板 > 自动推断 取信——用户已明确决定不因旧事实或模板静默改写。

#### 2.3.1 权威与写入边界矩阵

| ID | 冲突域 | Authority | Writer | Resolution | Template consumer |
| --- | --- | --- | --- | --- | --- |
| AW-01 | user-decision-runtime-facts | 用户决定以用户原始决定为权威；运行事实以实际文件、测试与 Git 观察为准 | 用户作决定；Triage 记录决定；产生运行证据的阶段角色记录其实际观察 | 决定冲突按层级停止交用户裁决；运行事实冲突先核对实际文件、测试与 Git，再更正较低层记录 | project.md.tmpl;discipline.md.tmpl;AGENTS.md.tmpl ;agents-triage.md.tmpl |
| AW-02 | ticket-index-progress | `facts/requirements/tickets/index.json` 是票状态真相源；`progress-current.md` 是生成投影 | `ticket-ops.sh` 或获授权收尾阶段单写索引；`generate-progress.sh` 独占写投影 | 状态不一致以索引为准并重生成核对投影；禁止并发写索引 | project.md.tmpl;assessment.md.tmpl;agents-commit.md.tmpl;AGENTS.md.tmpl;agents-implementation.md.tmpl ;agents-triage.md.tmpl |
| AW-03 | task-intake-boundary-retired | （legacy 登记）**退役（2026-10-23）**——历史 Intake 阶段与 create-request 治理写入许可已退役；新需求走任务票，存量 REQ 冻结只读 | Triage 负责任务定级、拆分和派发；只写其职责范围 | 输入/分类/写入归属冲突停止报告；不得覆盖原始用户输入 | project.md.tmpl;assessment.md.tmpl;discipline.md.tmpl;AGENTS.md.tmpl;agents-triage.md.tmpl |
| AW-04 | review-checkpoint | 票内 Independent Review Checkpoint 是审查结论本体；run record 仅保存指向引用 | Review 执行体唯一写审查结论；当前运行执行体只回填 run record 指针 | 指针与票内结论冲突以票内为准；缺结论本体不得提交 | project.md.tmpl;agents-review.md.tmpl |
| AW-05 | commit-authorization | 主 agent 提交合同定义本次授权范围，且须有 Review PASS 证据 | Commit 执行体仅在授权与证据齐备后按白名单提交 | 授权/PASS 缺失或白名单冲突停止不提交；push/deploy 另需授权 | project.md.tmpl;discipline.md.tmpl;agents-commit.md.tmpl |
| AW-06 | ticket-body-checkpoints | ticket-record schema 定义票本体形状；阶段合同定义 checkpoint 内容；索引定义状态 | Triage 维护合同；三阶段分别写各自 checkpoint；索引按 AW-02 写 | 合同语义变更交 Triage；checkpoint 仅所属角色写；状态按 AW-02， schema 形状按 schema | project.md.tmpl;assessment.md.tmpl;discipline.md.tmpl;agents-implementation.md.tmpl;agents-commit.md.tmpl;agents-triage.md.tmpl |

#### R-RP-002 冲突即停 `MUST`

- **When**：任何两个权威来源对同一事实给出不一致结论时。
- **Action**：停止修改；报告冲突双方、各自层级与内容；给出可选项；等待用户裁决后继续。
- **Forbidden**：自行选择一种解释继续写；静默合并两种说法；用低层级来源覆盖高层级来源。
- **Stop if**：用户不在场 → 保持停止状态并记录阻塞，不推进。
- **Evidence**：冲突报告与用户裁决结果落盘到变更记录或任务票。
- **Owner**：当前会话执行体。
- **Authority**：SPEC-02 §7（R-02-010）、REQ-20260903-001。

### 2.4 capability profile 档位加载（minimum 档定稿）

#### R-RP-003 档位加载范围 `MUST`

- **When**：宿主或会话声明 capability profile 为 `minimum` 或 `full` 时。
- **Action**：`minimum` 档治理资源加载范围为读取阶梯 L0-L2 最小集（定稿清单见下表）；`full` 档按 §2.2 任务型最小读取范围执行并按需加载至 L4。档位只描述治理资源加载范围，不是宿主性能、可靠性或功能承诺。
- **Forbidden**：`minimum` 档默认加载 L4 资源；把档位描述为宿主能力承诺。
- **Stop if**：档位边界无法映射到读取阶梯 → 按定稿表报告冲突，不自行扩大加载范围。
- **Evidence**：会话记录声明档位与实际加载层级；profile 声明只含资源范围描述。
- **Owner**：当前会话执行体。
- **Authority**：SPEC-05 §6（R-05-005）、SPEC-02 §6。

`minimum` 档定稿清单：

| 档位 | 治理资源加载范围 |
| --- | --- |
| `minimum` | L0（目标项目 `AGENTS.md`）+ L1（`facts/requirements/tickets/progress-current.md` 与涉及目录 `README.md`）+ L2 最小集（当前任务票 + 直接相关规格；artifacts.yaml 在涉及产物关系时加入）；L3 仅按实施动作所需逐个文件加载；L4 不默认加载，protocol 手册仅按需读相关章节 |
| `full` | §2.2 任务型最小读取范围的完整必读集合；L4 按需加载 |

本表已联动定稿（2026-09-03）；档位边界冲突按 R-RP-003 Stop if 处理。

| 档位 | 治理资源加载范围 |
| --- | --- |
| `minimum` | L0（`AGENTS.md`）+ L1（`progress-current.md` 与涉及目录 `README.md`）+ L2 最小集（当前票+直接相关规格；涉及产物时含 artifacts.yaml）；L3 按实施动作逐文件加载；L4 不默认加载，protocol 仅按需读相关章节 |
| `full` | §2.2 任务型最小读取范围完整必读集合；L4 按需加载 |

## 3. 解释与例外

- 读取阶梯不替代 SPEC-04 恢复顺序；L4 精确清单由目标项目 artifacts.yaml 派生。
- frontmatter 只导航，读取义务以规则块为准；`minimum` 清单为 SPEC-05 §6 待决定稿（2026-09-03）；本手册自举合规。

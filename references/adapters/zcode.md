---
id: adapter-zcode
kind: protocol
authority: 权威层级第 4 级（流程规则）
lifecycle: Live
read_when: 在 zcode 宿主维护运行时入口时
trigger: 宿主形态或入口变化
owner: 公开包维护者（Review 门禁）
update_policy: 运行时映射非事实源；冲突以角色合同为准
depends_on: adapter-capability-contract；SPEC-05 §4
---
<!-- Input: 宿主官方文档取阅记录与结构基线。 -->
<!-- Output: 宿主差异面：独立执行体状态、模型档位、短上下文别名；公共规则唯一权威＝capability-contract.md。 -->
<!-- Pos: adapters/zcode.md（运行时映射）；更新同步本注释与目录 README。 -->

# zcode 宿主适配层映射（运行时入口）

本文件只承载 `zcode` 宿主差异面；公共规则不在此复述。

## 1. 快速摘要

- platform：`zcode`；接入面与方言按官方文档取阅记录，未核验面按状态词表标注。
- 独立执行体：本地观察：按独立 subagent 会话形态派发（官方指针未核验）。

## 2. 可执行规则

### 2.1 公共规则唯一权威（指针）

- 公共规则（映射免责/事实源、能力声明、readonly 等级、降级路径、档位、platform 扩展）唯一权威＝`capability-contract.md`；本文件只承载宿主差异面。
- 能力基元与阶段表：`capability-contract.md` §2.1/§2.2（R-CC-001）；只读等级与降级：§2.3（R-CC-002）；扩展登记：§2.5（R-CC-005）。

### 2.4 独立执行体声明与降级路径

声明：本宿主独立 subagent 执行体状态＝local-observation（本地观察：按独立 subagent 会话形态派发（官方指针未核验））。

- 降级：subagent 不可用或无内置时按 `capability-contract.md` §2.3 (a)/(b)/(c) 执行并记录 `independent_review: unavailable` 与实际路径。
- 记录面：审查字段与 run record 指针按 `capability-contract.md` §2.3/R-CC-002。

### 2.6 模型档位可用性

- 分档能力：可逐档
- 角色级模型键：`model`（frontmatter）
- 思考等级：`thoughtLevel: <档位>` 或 `model: provider/model$档位`；缺失 spawn 报 reasoning-level-missing
- 降级记录格式：`model_tier: inherit`

| 档位 | 取值来源 |
| --- | --- |
| small | 部署侧选定低成本模型（本文件不写模型名） |
| standard | 部署侧选定中间模型（本文件不写模型名） |
| strong | 部署侧选定高能力模型（本文件不写模型名） |

### 2.7 短上下文别名与到线策略

- 短上下文别名取值：262144 token
- 到线行为：待实测
- Agent 工具显式覆盖：否
- 降级记录格式：`short_context: <262144 token|none> boundary: <压缩|硬拒绝|待实测> evidence: <实测命令与环境>`

## 3. 解释与例外

适配层只承载运行时映射；与 `<role-contract-dir>/` 合同冲突以合同为准；未核验面标 pending/待实测，不冒充官方支持。本文件按 `governance-format.md` 格式书写。

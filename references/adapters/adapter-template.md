---
id: adapter-template
kind: protocol
authority: 权威层级第 4 级（流程规则：宿主适配层映射模板）；能力语义上游为 adapter-capability-contract 与 SPEC-05，冲突以平台无关角色合同与 SPEC-05 为准
lifecycle: Live
read_when: 新建平台适配文件（`adapters/<host>.md`）时；评估既有适配器结构完整性时
trigger: 新宿主适配器创建（R-CC-005 第②步）或适配器结构基线变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 结构基线变化须与 capability-contract 登记面同步，并核对既有适配器不漂移；本文件是结构模板，不承载任何平台的宿主事实，也不复述公共规则正文
depends_on: adapter-capability-contract（能力契约与 R-CC-005 扩展登记流程）；SPEC-05 §4（适配层地位）
---
<!-- Input: 能力契约、新宿主扩展登记流程与既有适配器结构先例。 -->
<!-- Output: 适配文件单文件结构基线：必填段落、骨架与说明。 -->
<!-- Pos: adapters/adapter-template.md；更新同步本注释与目录 README。 -->

# 平台适配文件模板（单文件 per 平台结构基线）

本模板定义 `adapters/<host>.md` 结构基线；公共规则正文不在适配文件承载，唯一权威＝`capability-contract.md`。

## 1. 快速摘要

- 单文件 per 平台，文件名 `<host>.md` 与 platform 枚举一致。
- 必含四段：公共规则唯一权威指针、独立执行体声明与降级路径、模型档位可用性、短上下文别名与到线策略。
- 事实准入：只登记官方可核验事实并注明来源/日期；未核验面用 pending/unsupported/local-observation 标注。
- 提及 `readonly-execute` 须给出 `readonly_enforcement: <等级>` 指针，等级词表见 `capability-contract.md` §2.3。
- `<role-contract-dir>` 生成时展开（新项目 `rules/implementation/roles/`，旧项目兼容目录保留）。
- 无实验数据不写 token 节省/速度/可靠性提升（R-CC-004）。
- 新宿主顺序：package-manifest adapter-registry 登记四字段→R-CC-005 登记枚举→复制本骨架。

## 2. 可执行规则

### 2.1 结构基线

#### R-AT-001 宿主差异面齐备 `MUST`

- **When**：新建或修改任何 `adapters/<host>.md` 时。
- **Action**：按 §2.2 骨架产出：frontmatter 九字段＋契约头三行（Input/Output/Pos）＋§1 宿主事实摘要＋§2 可执行规则（§2.1 公共规则唯一权威指针、§2.4 独立执行体声明与降级路径、§2.6 模型档位可用性、§2.7 短上下文别名与到线策略四段）＋§3 解释与例外；不设规则块；§2.7 的别名取值与到线行为取值落 `README.md` 两张受控词表，未实测一律写待实测。
- **Forbidden**：缺段落之一；在适配文件复述公共规则正文或另立第二权威；引用未核验的第三方观察作为分类依据；写平台无关角色合同中禁止的平台专名。
- **Stop if**：平台官方文档不可达或身份存疑 → 停止登记，写【待定】并报告，不虚构事实。<!-- pending-decl-exempt: 写入指引面——本行是【待定】标记机制的指令本体（R-AT-001 事实准入），非未核验规范事实 -->
- **Evidence**：适配文件可对照 §2.2 骨架逐段核对；四段各有对应小节，公共规则段只有指针。
- **Owner**：Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）。
- **Authority**：capability-contract R-CC-005、SPEC-05 §4（R-05-003）。

### 2.2 骨架（复制后按平台填入）

```text
---
id: adapter-<host>
kind: protocol
authority: 权威层级第 4 级（流程规则：宿主适配层映射）
lifecycle: Live
read_when: 在 <host> 宿主维护运行时入口时
trigger: <host> 方言/执行体/入口形态变化
owner: Agent Up 公开包维护者（Review 门禁）
update_policy: 运行时映射非事实源；冲突以角色合同为准
depends_on: adapter-capability-contract
---
<!-- Input: <官方文档取阅记录>。 -->
<!-- Output: <host> 差异面；公共规则唯一权威＝capability-contract.md。 -->
<!-- Pos: adapters/<host>.md（运行时映射）；更新同步本注释与目录 README。 -->

### 2.6 模型档位可用性
- 分档能力：<可逐档|仅单档|不可分档>
- 角色级模型键：<键名>／待实测
- 思考等级：<键名与来源>／不支持（记 thinking: N/A，档位上抬一级）
- 降级记录格式：`model_tier: <inherit|单档键名>`

| 档位 | 取值来源 |
| --- | --- |
| small | <small 取值> |
| standard | <standard 取值> |
| strong | <strong 取值> |

### 2.7 短上下文别名与到线策略
- 短上下文别名取值：<词表项|待实测>
- 到线行为：<压缩|硬拒绝|待实测>
- Agent 工具显式覆盖：<可|否|待实测>
- 降级记录格式：`short_context: <取值|none> boundary: <压缩|硬拒绝|待实测> evidence: <命令与结果>`

## 3. 解释与例外
<宿主本地适配层实例与角色合同冲突处理；宿主特有观察注记。>
```

## 3. 解释与例外

- 骨架占位注释成文时删除；规则块按 governance-format 七字段格式书写。
- 能力未核验逐项标注状态，不阻塞登记；所需能力无法满足按 R-CC-001 Stop if 处理。
- 多 profile 宿主须区分档位，不得以高配冒充默认。

---
id: adapter-claude-code
kind: protocol
authority: 权威层级第 4 级（流程规则：宿主适配层映射）；能力语义上游为 adapter-capability-contract 与 SPEC-05，冲突以平台无关角色合同与 SPEC-05 为准
lifecycle: Live
read_when: 在 Claude Code 宿主生成或维护运行时入口（subagent 定义、hooks、权限配置）时
trigger: Claude Code frontmatter 方言、运行时入口形态变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 本文件只是运行时映射，不是事实源；与角色合同冲突时以合同为准并修正本文件；宿主形态变化须重核本文件 §2.4/§2.6/§2.7 的人登记事实
depends_on: adapter-capability-contract（能力契约）；SPEC-05 §4（R-05-003 适配层地位）；被目标项目宿主适配层实例依赖
---

<!-- Input: adapter-capability-contract.md 能力契约、adapter-template.md 结构基线、Claude Code 官方文档（code.claude.com/docs/en/{hooks,sub-agents,settings}，取阅 2026-09-06）与 docs/research/2026-09-agent-host-adapters.md §3.1（historical 调研存档，non-normative，非运行时必读）。 -->
<!-- Output: 宿主差异面：独立执行体状态、模型档位可用性、短上下文别名；公共规则唯一权威＝capability-contract.md。 -->
<!-- Pos: 公开包 adapters/ 宿主映射文件（运行时映射，不是事实源；事实源是目标项目 <role-contract-dir>/ 角色合同）；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# Claude Code 宿主适配层映射（运行时入口）

本文件承载 Claude Code 宿主的运行时形态：subagent 定义、hooks 与权限配置形态；官方事实依据与取阅日期以各条目内官方文档取阅注记为准；`docs/research/2026-09-agent-host-adapters.md` §3.1 为 historical 调研存档（non-normative，非运行时必读，不作规范依据）。

## 1. 快速摘要

- platform 枚举值：`claude-code`；三类接入面归属：shell hooks 代表（官方 hooks 文档登记 `PreToolUse` 可阻断工具调用）；plugins/subagents 为辅。
- 独立执行体：官方 sub-agents 文档登记 `.claude/agents/<name>.md` 子代理定义（frontmatter `name`/`description`/`tools`/`model`）——支持。
- 权限模型登记：settings 分层文件 + `permissions.allow`/`ask`/`deny` 与 `permissions.defaultMode`；deny/ask 立即生效，allow 在目录受信后生效（官方 settings 文档）。
- 许可证登记：工具为专有（已核验 2026-09-06）——仓库无开源 LICENSE 文件（`LICENSE` raw 路径 404），存在 `LICENSE.md` 专有声明（© Anthropic PBC，Use is subject to Anthropic's Commercial Terms of Service，raw 原文核验），非开源；官方文档未标注独立文档许可证（historical 调研存档注记，non-normative，非运行时必读）。
- hooks（`PreToolUse` 可 deny 等）是宿主强制能力登记：可用于宿主侧护栏配置，不取代角色合同与阶段门禁的规则权威。

## 2. 可执行规则

### 2.1 公共规则唯一权威（指针）

- 公共规则（映射免责/事实源、能力声明、能力映射同步义务、readonly 等级、无 subagent 降级路径与记录义务、档位、platform 扩展）唯一权威＝`capability-contract.md`；本文件只承载宿主差异面，不复述其正文。
- 能力基元与阶段表：`capability-contract.md` §2.1/§2.2（规则块 R-CC-001）。
- 只读约束等级与降级路径：`capability-contract.md` §2.3（规则块 R-CC-002）；扩展登记：§2.5（R-CC-005）。
- Git 写强制等级与 fallback：`capability-contract.md` §2.2（规则块 R-CC-001）。

### 2.4 独立执行体声明与降级路径

声明：本宿主支持独立 subagent 执行体（官方 sub-agents 文档，`.claude/agents/<name>.md` 定义，取阅 2026-09-06）；独立 Review 默认由独立 subagent 执行。

- 降级：部署裁剪或权限配置导致 subagent 不可用时，走 `capability-contract.md` §2.3 降级路径 (a)/(b)/(c)，并记录 `independent_review: unavailable` 及实际所选路径（公共规则唯一权威，本文件不复述）。
- 记录面：审查记录字段与 run record 指针按 `capability-contract.md` §2.3/R-CC-002 登记（公共规则唯一权威，本文件不复述）。

### 2.6 模型档位可用性

- 分档能力：可逐档（官方 sub-agents 文档登记 subagent frontmatter `model` 字段，取阅 2026-09-06）。
- 角色级模型键：`model`（subagent frontmatter 字段；官方 sub-agents 文档，取阅 2026-09-06）。
- 思考等级：不支持（官方 sub-agents 文档只登记 `model` 字段，未登记独立思考等级键，取阅 2026-09-06）；按规则记 `thinking: N/A` 并把模型档位上抬一级，已到 strong 记顶档、无补偿。
- 降级记录格式：`model_tier: inherit`（取值解析为 `inherit` 时按会话模型执行，记录该行与实际继承的会话模型；本文件不写模型名）。

| 档位 | 取值来源 |
| --- | --- |
| small | subagent frontmatter `model: <部署选定的低成本模型标识>`（本文件不写模型名） |
| standard | subagent frontmatter `model: <部署选定的中间模型标识>`（本文件不写模型名） |
| strong | subagent frontmatter `model: <部署选定的高能力模型标识>`（本文件不写模型名） |

### 2.7 短上下文别名与到线策略

- 短上下文别名取值：待实测（本机无 claude-code 运行环境，未实测别名的上下文窗口上限取值；官方 sub-agents／settings 文档未登记短上下文别名口径，取阅 2026-09-06；核验前不写取值）。
- 到线行为：待实测（`max_input_size` 到线是压缩上下文还是硬拒绝未实测；核验前不据此判定档位为硬封顶或软封顶）。
- Agent 工具显式覆盖：待实测（§2.6 的 `model` 为 subagent frontmatter 声明面；运行期逐次派发显式传模型能否覆盖该声明未核验）。
- 降级记录格式：`short_context: <取值|none> boundary: <压缩|硬拒绝|待实测> evidence: <实测命令、环境与日期>`（未取短上下文别名时记 `none`；`boundary` 与 `evidence` 按实测填写，未实测保持待实测；本文件不写模型标识）。

## 3. 解释与例外

- hooks（`PreToolUse` 可 deny 等）是宿主强制能力登记：可用于宿主侧护栏配置，但不取代角色合同与阶段门禁的规则权威；本文件不定义任何 hooks 配置内容。
- 宿主本地适配层实例（目标项目内 `.claude/agents/` 目录）由使用者在自身项目内挂载，本包不提供模板；其与 `<role-contract-dir>/` 合同冲突时以合同为准，并报告差异。
- 只读性、档位与扩展规则见 §2.1 指针；本文件不复述公共规则正文。

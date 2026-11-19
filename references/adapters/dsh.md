---
id: adapter-dsh
kind: protocol
authority: 权威层级第 4 级（流程规则：宿主适配层映射）；能力语义上游为 adapter-capability-contract 与 SPEC-05，冲突以平台无关角色合同与 SPEC-05 为准
lifecycle: Live
read_when: 在 dsh 宿主生成或维护运行时入口（Cordis 插件、profile 选择、上下文约定）时
trigger: dsh 插件面、profile 形态或运行时入口形态变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 本文件只是运行时映射，不是事实源；与角色合同冲突时以合同为准并修正本文件；宿主形态变化须重核本文件 §2.4/§2.6/§2.7 的人登记事实
depends_on: adapter-capability-contract（能力契约）；SPEC-05 §4（R-05-003 适配层地位）；被目标项目宿主适配层实例依赖
---

<!-- Input: adapter-capability-contract.md 能力契约、adapter-template.md 结构基线、dsh 官方文档（deepseek-ai/deepseek-harness 仓库 docs/，取阅 2026-09-06）与 docs/research/2026-09-agent-host-adapters.md §3.4（historical 调研存档，non-normative，非运行时必读）。 -->
<!-- Output: 宿主差异面：独立执行体状态、模型档位可用性、短上下文别名；公共规则唯一权威＝capability-contract.md。 -->
<!-- Pos: 公开包 adapters/ 宿主映射文件（运行时映射，不是事实源；事实源是目标项目 <role-contract-dir>/ 角色合同）；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# dsh 宿主适配层映射（运行时入口）

本文件承载 dsh（DeepSeek Harness CLI）宿主的运行时形态：Cordis 插件注册、profile 口径；官方事实依据与取阅日期以各条目内官方文档取阅注记为准；`docs/research/2026-09-agent-host-adapters.md` §3.4 为 historical 调研存档（non-normative，非运行时必读，不作规范依据）。

## 1. 快速摘要

- platform 枚举值：`dsh`；三类接入面归属：插件扩展第二代表（官方架构文档："Every part of the product is a plugin"，Cordis 框架；插件为导出 `apply(ctx)` 的 TypeScript 模块，经 cordis.yml 注册，可逆卸载）；shell hooks 面未在取阅页出现；rules files 面未完整核验（状态 pending）。
- 独立执行体：官方 subagent 文档登记 subagent 为可选 capability seam（`ctx.subagents`，多 provider 并存：spawn-in-process / fork-in-process / acp / codex / claude-code / dsh-sdk）；`sdk-minimal` 明确排除 subagents——声明区分 profile（§2.4）。
- 权限模型登记：dsh-base 含 sandbox 与 approval policy；sdk-minimal 自述 danger-full-access；sandbox 后端 bwrap/Landlock/Seatbelt/ACL；官方 SAFETY 自述未经安全审计、不适合生产。
- 成熟度登记：README 自述 developer preview、预期 breaking changes——方言形态可能随版本失效，同步责任见 update_policy。
- 许可证登记：工具与文档 MIT（仓库 LICENSE 原文核验）。

## 2. 可执行规则

### 2.1 公共规则唯一权威（指针）

- 公共规则（映射免责/事实源、能力声明、能力映射同步义务、readonly 等级、无 subagent 降级路径与记录义务、档位、platform 扩展）唯一权威＝`capability-contract.md`；本文件只承载宿主差异面，不复述其正文。
- 能力基元与阶段表：`capability-contract.md` §2.1/§2.2（规则块 R-CC-001）。
- 只读约束等级与降级路径：`capability-contract.md` §2.3（规则块 R-CC-002）；扩展登记：§2.5（R-CC-005）。
- Git 写强制等级与 fallback：`capability-contract.md` §2.2（规则块 R-CC-001）。

### 2.4 独立执行体声明与降级路径

声明区分 profile：全量 profile 支持——官方 subagent 文档登记 subagent capability seam（`ctx.subagents`，多 provider：spawn-in-process / fork-in-process / acp / codex / claude-code / dsh-sdk，取阅 2026-09-06）；`sdk-minimal` 不支持——官方 README 明确排除 subagents；独立 Review 默认由独立 subagent 执行（全量 profile 且已注册 provider）。

- 降级：运行形态为 sdk-minimal、provider 未注册或部署裁剪时，走 `capability-contract.md` §2.3 降级路径 (a)/(b)/(c)，并记录 `independent_review: unavailable` 及实际所选路径（公共规则唯一权威，本文件不复述）。
- 记录面：审查记录字段与 run record 指针按 `capability-contract.md` §2.3/R-CC-002 登记（运行 profile 随记录注明；公共规则唯一权威，本文件不复述）。

### 2.6 模型档位可用性

- 分档能力：不可分档（官方文档未登记按角色或按档位选择模型的键，provider seam 未核验；核验前按不可分档从紧）。
- 角色级模型键：待实测（官方文档未见角色级模型键，取阅 2026-09-06；核验前不写键名）。
- 思考等级：待实测（官方文档未登记思考等级键，取阅 2026-09-06；核验前不写键名）；记 `thinking: N/A`；模型档位上抬在本宿主无落点（三档取值均为 inherit），按顶档记录、无补偿。
- 降级记录格式：`model_tier: inherit`（三档一律继承运行 profile 的 provider 选择，记录所继承的 provider 与运行 profile：全量 profile 或 sdk-minimal；本文件不写模型名）。

| 档位 | 取值来源 |
| --- | --- |
| small | `inherit`（继承运行 profile 的 provider 选定模型） |
| standard | `inherit`（继承运行 profile 的 provider 选定模型） |
| strong | `inherit`（继承运行 profile 的 provider 选定模型） |

### 2.7 短上下文别名与到线策略

- 短上下文别名取值：待实测（本机无 dsh 运行环境，未实测别名的上下文窗口上限取值；provider seam 与全量 roster 未核验（状态 pending），核验前不写键名与取值）。
- 到线行为：待实测（`max_input_size` 到线是压缩上下文还是硬拒绝未实测；approval/sandbox seam 不改变到线语义，核验前不据此判定档位为硬封顶或软封顶）。
- Agent 工具显式覆盖：待实测（provider 选择按运行 profile 决定；逐次派发显式指定模型能否覆盖 profile 选择未核验）。
- 降级记录格式：`short_context: none boundary: <压缩|硬拒绝|待实测> evidence: <实测命令、运行 profile 与日期>`（宿主未提供短上下文别名键时固定记 `none`；`evidence` 须写全量 profile 或 `sdk-minimal`；`boundary` 未实测保持待实测；本文件不写模型标识）。

## 3. 解释与例外

- 官方架构文档登记 guard 与审批感知的工具执行管线、sandbox 与 approval policy seam：属宿主强制能力登记面，可用于宿主侧护栏，但不取代角色合同与阶段门禁的规则权威。
- 官方 SAFETY 自述未经安全审计、不适合生产；本映射不声明任何隔离或安全能力，隔离责任在宿主环境部署。
- Experimental Agent Teams（opt-in 协调 seam）为官方实验面登记：不作为独立执行体默认形态。
- 宿主本地适配层实例（目标项目内 cordis.yml 与插件目录）由本映射生成；其与 `<role-contract-dir>/` 合同冲突时以合同为准，并报告差异。
- 只读性、档位与扩展规则见 §2.1 指针；本文件不复述公共规则正文。

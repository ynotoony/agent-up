# v1 → v2 承接对照表

每行恰好一个承接去向：**脚本门禁**（`bin/agent-up` 强制）/ **底线条目**（`templates/rules.md.tmpl` 五条底线）/ **负例测试**（`dev/tests/run.sh` 回归）/ **明确退役**（附一句理由）。覆盖 `agent-up/references/rules-index.md` 全部 36 条规则块 + `rules/implementation/roles/` 4 份角色合同文件。

## 规则块（36 条）

| 编号 | 标题 | 来源文件 | 承接去向 | 承接说明 |
| --- | --- | --- | --- | --- |
| R-AT-001 | 宿主差异面齐备 | references/adapters/adapter-template.md | 明确退役 | v2 只有单一 CLI，无宿主适配层与差异面清单。 |
| R-CC-001 | 能力声明 | references/adapters/capability-contract.md | 明确退役 | 取消角色能力声明，能力边界由 CLI 子命令本身承担。 |
| R-CC-002 | 只读约束等级与降级如实记录 | references/adapters/capability-contract.md | 明确退役 | 无只读等级与降级声明机制；审查独立性由 review 门禁承担。 |
| R-CC-003 | 档位语义 | references/adapters/capability-contract.md | 明确退役 | 档位属于宿主适配层，v2 无适配层与档位机制。 |
| R-CC-004 | 未测量不声明 | references/adapters/capability-contract.md | 明确退役 | 无能力测量与能力声明对象，条款失去承载。 |
| R-CC-005 | 新宿主扩展登记 | references/adapters/capability-contract.md | 明确退役 | v2 单宿主 CLI，无新宿主扩展登记台账。 |
| R-CO-001 | 授权先于写入（G1） | references/templates/core.md.tmpl | 底线条目 | 规则 1：新产物/语义变化先经用户授权；authorize 前 start/verify 由脚本门禁拒绝并有负例。 |
| R-CO-002 | 无验证证据不算完成（G2） | references/templates/core.md.tmpl | 底线条目 | 规则 5：完成需脚本落下验证记录；verify 记录被 review/commit 指纹校验消费。 |
| R-CO-003 | 审查证据才可提交（G3） | references/templates/core.md.tmpl | 底线条目 | 规则 5：独立审查通过；commit 只在 review_pass 且指纹一致时执行。 |
| R-CO-004 | 只提交白名单（G3） | references/templates/core.md.tmpl | 脚本门禁 | commit 只提交已审查的产品变更路径并核对记录与提交一致；`--strict-scope` 票硬拒 scope 外改动，默认非严格票记录越界（`out_of_scope`）并告警。 |
| R-CO-005 | 冲突即停、单一权威（G5） | references/templates/core.md.tmpl | 底线条目 | 规则 3：冲突停下、报双方、给选项、等裁决。 |
| R-CO-006 | 不删不盖不重置（G4、G5） | references/templates/core.md.tmpl | 底线条目 | 规则 4：不删除不覆盖他人内容，破坏性操作单独授权。 |
| R-CO-007 | 状态落盘、可接续（G4） | references/templates/core.md.tmpl | 脚本门禁 | 状态唯一落在工单 JSON，brief/next 只读恢复上下文与下一步。 |
| R-CO-008 | 单一写者（G5） | references/templates/core.md.tmpl | 脚本门禁 | 只有 agent-up CLI 写状态、事件与进度，按构造单写。 |
| R-CO-009 | 记录只追加（G5） | references/templates/core.md.tmpl | 负例测试 | CLI 只追加 events.jsonl；doctor 坏 JSON/进度过期负例见 dev/tests/run.sh。 |
| R-CO-010 | 角色不越界（G1、G3） | references/templates/core.md.tmpl | 脚本门禁 | review 强制 reviewer ≠ implementer；commit 是脚本动作，不再有 Triage/Commit 角色合同。 |
| R-CP-001 | 复杂度定级与记录 | references/protocol/complexity-profile.md | 明确退役 | v2 取消复杂度定级与 profile 记录。 |
| R-CP-002 | C3 拆票门禁 | references/protocol/complexity-profile.md | 明确退役 | 取消 C0–C3 分档；需要拆票时由用户决定并另开票。 |
| R-CP-003 | 七维独立评估 | references/protocol/complexity-profile.md | 明确退役 | 取消七维 profile 评估字段。 |
| R-CP-004 | 复杂度与 Profile 正交 | references/protocol/complexity-profile.md | 明确退役 | 随复杂度与 Profile 机制一并取消。 |
| R-CP-005 | 目标项目等价权威优先 | references/protocol/complexity-profile.md | 明确退役 | 随复杂度/Profile 机制取消；真实权威冲突归底线条目 3。 |
| R-CP-006 | 快道准入与声明 | references/protocol/complexity-profile.md | 明确退役 | v2 只有一条主流程，无快道声明。 |
| R-GF-001 | 规则块字段齐备 | references/protocol/governance-format.md | 明确退役 | 取消九字段规则块，rules.md 只留 5 条底线。 |
| R-GF-002 | Level 取值与适用性评估 | references/protocol/governance-format.md | 明确退役 | 无规则块 Level 字段与适用性评估。 |
| R-GF-003 | 条件表达 | references/protocol/governance-format.md | 明确退役 | 无规则块条件表达语法。 |
| R-GF-004 | 硬规则与状态结构化 | references/protocol/governance-format.md | 明确退役 | 不可机检判断写成底线规则；状态由脚本结构化，不再用规则块。 |
| R-GF-005 | 清单索引关系机器格式 | references/protocol/governance-format.md | 明确退役 | 取消 artifacts 登记与索引机器格式；留痕由工单/事件账本/脚本视图承载。 |
| R-GF-006 | 语义与背景保留自然语言 | references/protocol/governance-format.md | 明确退役 | 取消规则文档三层格式，语义留在工单 goal/why/acceptance。 |
| R-GF-007 | 三层组织 | references/protocol/governance-format.md | 明确退役 | 取消规则文档三层组织结构。 |
| R-GF-008 | 元数据九字段与承载形态 | references/protocol/governance-format.md | 明确退役 | 取消九字段元数据格式与承载形态。 |
| R-GF-009 | 分工绑定 | references/protocol/governance-format.md | 明确退役 | 取消规则块归属治理文件的分工登记。 |
| R-GF-010 | 关键规则禁用模糊措辞 | references/protocol/governance-format.md | 明确退役 | 无规则散文措辞检查，措辞不再有门禁地位。 |
| R-GF-011 | 索引投影纪律 | references/protocol/governance-format.md | 明确退役 | 取消规则索引投影；progress.md 由脚本生成、doctor 校验新鲜度。 |
| R-RP-001 | 按阶梯读取 | references/protocol/read-policy.md | 明确退役 | 取消强制读取阶梯；brief 提供接手读取顺序。 |
| R-RP-002 | 冲突即停 | references/protocol/read-policy.md | 底线条目 | 与 R-CO-005 重复，合并为底线规则 3。 |
| R-RP-003 | 档位加载范围 | references/protocol/read-policy.md | 明确退役 | 无档位机制，无需档位加载范围。 |

## 角色合同（4 份，文件级）

| 编号 | 标题 | 来源文件 | 承接去向 | 承接说明 |
| --- | --- | --- | --- | --- |
| ROLE-IMPL | 角色合同：Implementation | rules/implementation/roles/implementation.md | 明确退役 | 七节角色合同、委派合同字段、输出格式退役；scope 记录与 `--strict-scope` 硬白名单、验证/不覆盖他人由工单脚本门禁与负例承接。 |
| ROLE-REVIEW | 角色合同：Review | rules/implementation/roles/review.md | 明确退役 | 合同格式、降级声明与手写收据退役；独立审查、reviewer≠implementer、diff 指纹绑定由 review 命令与负例承接。 |
| ROLE-COMMIT | 角色合同：Commit | rules/implementation/roles/commit.md | 明确退役 | Commit 不再是角色；产品提交与记录收口由 commit 子命令执行，脚本门禁承接。 |
| ROLE-TRIAGE | 角色合同：Triage | rules/implementation/roles/triage.md | 明确退役 | 取消 Triage 角色合同；路由即主会话，brief/next 提供只读交接与下一步命令。 |

## 核对

- 规则块行数：36（R-AT 1 + R-CC 5 + R-CO 10 + R-CP 6 + R-GF 11 + R-RP 3）；角色合同行数：4；无遗漏。
- 去向取值仅四类之一：脚本门禁 / 底线条目 / 负例测试 / 明确退役。

## v2 新增能力（非 v1 承接）

| 能力 | v2 实现 | 与 v1 关系 |
| --- | --- | --- |
| 每票 worktree | `start` 默认创建/复用 `.worktrees/<id>`（`ticket/<id>` 分支），`verify`/`review`/`commit` 针对产品树，记录留主工作树，`commit` 合入 main 并默认清理 worktree 与票分支（`--keep-worktree` 保留两者）；`start --no-worktree` 保持单树 | v1 worktree 脚本栈（备料单/sparse 栅栏/合并）已明确退役，v2 用单 CLI 重建隔离层 |
| subagent 派发 | 纯只读 `handoff <id> --stage implementation\|review [--by <label>]` 在任意状态渲染派发文本（`--by` 可选默认取 git 身份）；`verify --by` 可选并记录实际标签（可 ≠ implementer），`review --by` 必填且 ≠ implementer | v1 `contract-build`/prompt/schema/worker 栈已明确退役，v2 以单条 CLI 命令替代 |

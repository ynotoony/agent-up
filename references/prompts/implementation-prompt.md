---
id: implementation-dispatch-prompt-template
kind: template
authority: 权威层级第 4 级（流程规则：Implementation 派发模板）；唯一权威为角色合同
lifecycle: Live
read_when: 派发 Implementation 任务时
trigger: 派发 Implementation 任务
owner: 主 agent（路由层）
depends_on: rules/implementation/roles/implementation.md（角色合同事实源）
---
<!-- Input: 主 agent 填充占位符后直接派发。 -->
<!-- Output: Implementation 执行体按角色合同实现并交付报告。 -->
<!-- Pos: Implementation 派发模板；占位符格式 {{KEY}}；本模板只承载参数/上下文/输出槽，唯一权威＝角色合同。 -->

# Implementation 阶段派发

按 Implementation 角色合同 `rules/implementation/roles/implementation.md` 实施票 {{TICKET_ID}}。

- 角色合同（唯一事实源）：`rules/implementation/roles/implementation.md`（所需能力、Scope 边界、禁止行为、验收、输出格式与阶段出口以合同为准）。
- 流程权威：`rules/assessment.md`、`rules/implementation/discipline.md`、`rules/project.md`。

**票信息**：ID `{{TICKET_ID}}`；票文件 `{{TICKET_PATH}}`；状态 `{{STATUS}}`。

**委派合同**（字段以合同 schema 实值为准）：

```text
Repository / Absolute Path:
{{REPOSITORY_PATH}}

Task:
{{TASK_DESCRIPTION}}

Goal:
{{GOAL}}

Scope:
{{SCOPE_TREE}}

Out of Scope:
{{OUT_OF_SCOPE}}

Context / Evidence:
{{CONTEXT_EVIDENCE}}

Constraints:
{{CONSTRAINTS}}

Forbidden Changes:
{{FORBIDDEN_CHANGES}}

Acceptance Criteria / Definition of Done:
{{ACCEPTANCE_CRITERIA}}

Verification:
{{VERIFICATION_COMMANDS}}

Output Contract:
按角色合同输出格式执行（唯一权威，本模板不复写）。

Dependencies / Blockers:
{{DEPENDENCIES_BLOCKERS}}

Risks:
{{RISKS}}

Budget / Checkpoints:
{{BUDGET_CHECKPOINTS}}

## Budget
{{BUDGET}}

## Batching
{{BATCHING}}

## Negative Cases
{{NEGATIVE_CASES}}

Estimated Time:
{{ESTIMATED_TIME}}

Actual Time:
{{ACTUAL_TIME}}
```

**阶段指派**：只完成 Implementation（实现+验证），不做 Review/Commit；完成后写 Implementation Checkpoint 并按合同输出报告。

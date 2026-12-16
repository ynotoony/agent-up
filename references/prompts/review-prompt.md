---
id: review-dispatch-prompt-template
kind: template
authority: 权威层级第 4 级（流程规则：Review 派发模板）；唯一权威为角色合同
lifecycle: Live
read_when: 派发 Review 任务时
trigger: 派发 Review 任务
owner: 主 agent（路由层）
depends_on: rules/implementation/roles/review.md（角色合同事实源）
---
<!-- Input: 主 agent 填充占位符后直接派发。 -->
<!-- Output: Review 执行体按角色合同独立审查并交付报告。 -->
<!-- Pos: Review 派发模板；占位符格式 {{KEY}}；本模板只承载参数/上下文/输出槽，唯一权威＝角色合同。 -->

# Review 阶段派发

按 Review 角色合同 `rules/implementation/roles/review.md` 独立审查票 {{TICKET_ID}} 的 Implementation 交付。

- 角色合同（唯一事实源）：`rules/implementation/roles/review.md`；流程权威：`rules/assessment.md`、`rules/implementation/discipline.md`、`rules/project.md`。
- 派发前置门只适用 implementation 合同，本阶段不承载 `REPOSITORY_PATH` 实值块；前置核对（linked worktree＋in_progress）由主 agent 派发前完成，字段完整性以 `--check` 自查。

**票信息**：ID `{{TICKET_ID}}`；票文件 `{{TICKET_PATH}}`；状态 `{{STATUS}}`。

**审查合同**：

```text
审查范围：
{{REVIEW_SCOPE}}

Implementation 交付报告摘要：
{{IMPLEMENTATION_SUMMARY}}

规格与验收条件：
{{ACCEPTANCE_CRITERIA}}

实际 diff 位置：
{{DIFF_LOCATION}}

检查维度：
{{REVIEW_DIMENSIONS}}

## Budget
{{BUDGET}}

## Batching
{{BATCHING}}

## Mutation Check
{{MUTATION_CHECK}}
```

**阶段指派**：只完成 Review（独立审查+结论记录），不做修复/Commit；完成后写 Independent Review Checkpoint 并按合同输出报告。

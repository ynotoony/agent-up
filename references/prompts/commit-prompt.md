---
id: commit-dispatch-prompt-template
kind: template
authority: 权威层级第 4 级（流程规则：Commit 派发模板）；唯一权威为角色合同
lifecycle: Live
read_when: 派发 Commit 任务时
trigger: 派发 Commit 任务
owner: 主 agent（路由层）
depends_on: rules/implementation/roles/commit.md（角色合同事实源）
---
<!-- Input: 主 agent 填充占位符后直接派发。 -->
<!-- Output: Commit 执行体按角色合同提交并交付报告。 -->
<!-- Pos: Commit 派发模板；占位符格式 {{KEY}}；本模板只承载参数/上下文/输出槽，唯一权威＝角色合同。 -->

# Commit 阶段派发

按 Commit 角色合同 `rules/implementation/roles/commit.md` 提交票 {{TICKET_ID}} 的审查通过交付。

- 角色合同（唯一事实源）：`rules/implementation/roles/commit.md`；流程权威：`rules/assessment.md`、`rules/implementation/discipline.md`、`rules/project.md`。
- 派发前置门只适用 implementation 合同，本阶段不承载 `REPOSITORY_PATH` 实值块；前置核对由主 agent 派发前完成，字段完整性以 `--check` 自查。

**票信息**：ID `{{TICKET_ID}}`；票文件 `{{TICKET_PATH}}`；状态 `{{STATUS}}`。

**提交合同**：

```text
Review pass 结论位置：
{{REVIEW_PASS_CHECKPOINT}}

文件白名单（只暂存这些文件）：
{{FILE_WHITELIST}}

提交信息：
{{COMMIT_MESSAGE}}

记录翻转授权：
{{RECORD_FLIP_AUTHORIZATION}}

范围检查命令：
{{SCOPE_CHECK_COMMAND}}

## Budget
{{BUDGET}}
```

**阶段指派**：只完成 Commit（白名单提交+授权范围内记录翻转）；完成后按合同与 §12.5 授权原子命令写 Commit Checkpoint 并报告。

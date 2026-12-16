---
id: prompts-directory
kind: registry
authority: 权威层级第 4 级（流程规则：派发模板目录）
lifecycle: Live
read_when: 查找或新增派发模板时
trigger: 派发模板成员或占位符变化
owner: 主 agent（路由层）
depends_on: rules/implementation/roles/（角色合同事实源）
---
<!-- Input: 主 agent 查找标准派发模板。 -->
<!-- Output: 三阶段派发模板清单与占位符说明。 -->
<!-- Pos: prompts 目录索引（references/prompts/README.md；仓侧三份模板副本）。 -->

# 三阶段派发 Prompt 模板目录

本目录承载 Implementation/Review/Commit 三阶段标准派发 prompt；角色合同（`rules/implementation/roles/*.md`）是 MUST 与权限正文唯一权威；Prompt 只承载派发参数、上下文指针与输出槽。Prompt 与合同冲突以合同为准；机械边界由 `dev/tests` 的 role-prompt 套件断言（源仓件，非载荷）。

## 目录成员

| 文件 | 描述 | 角色合同事实源 | 关键占位符 |
| --- | --- | --- | --- |
| `implementation-prompt.md` | Implementation 派发模板 | `rules/implementation/roles/implementation.md` | `{{TICKET_ID}}` `{{TICKET_PATH}}` `{{REPOSITORY_PATH}}` `{{SCOPE_TREE}}` `{{ACCEPTANCE_CRITERIA}}` `{{VERIFICATION_COMMANDS}}` |
| `review-prompt.md` | Review 派发模板 | `rules/implementation/roles/review.md` | `{{TICKET_ID}}` `{{TICKET_PATH}}` `{{REVIEW_SCOPE}}` `{{IMPLEMENTATION_SUMMARY}}` `{{ACCEPTANCE_CRITERIA}}` `{{DIFF_LOCATION}}` |
| `commit-prompt.md` | Commit 派发模板 | `rules/implementation/roles/commit.md` | `{{TICKET_ID}}` `{{TICKET_PATH}}` `{{REVIEW_PASS_CHECKPOINT}}` `{{FILE_WHITELIST}}` `{{COMMIT_MESSAGE}}` `{{RECORD_FLIP_AUTHORIZATION}}` |

派发前置门 `check-dispatch-contract.sh --check-dispatch` 只适用 implementation 型合同（含 REPOSITORY_PATH/TICKET_ID 实值块）；review/commit 阶段由主 agent 派发前核对 linked worktree 与票 in_progress。

## 使用与维护

1. 主 agent 读取对应模板，填充 `{{KEY}}` 占位符后派发。
2. 模板完整性：角色合同权威指针＋票信息/合同字段块＋阶段指派与输出槽（输出格式指向合同）。
3. 占位符全集由 `scripts/check-dispatch-contract.sh --check-template` 与 schema 双向核对；角色合同语义变化不需同步 Prompt 正文；占位符面或指针变化才同步。
4. 成员增删必须更新本 README 成员表；不得回填角色合同 MUST 正文、白名单清单或阶段出口；三阶段模板为固定不裁剪规则（`rules/implementation/discipline.md` §6）。

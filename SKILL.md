---
name: agent-up
description: 给项目接入/推进 Agent Up 工作流：调用 agent-up 初始化项目（AGENTS.md、rules.md、project.md 与 CLI）；带 upgrade 参数时做 v1→v2 迁移或 v2→v2 日常更新（更新 CLI 与模板/AGENTS.md/rules.md）；日常按工单流程实现、验证、独立审查与提交。
---

# agent-up v2

最小工作流骨架：**文件 = 留痕**（工单、事件账本、进度视图）、**脚本 = 机制**（互斥锁、环境预检、状态机、哈希链、白名单提交、校验）、**规则 = 仅不可机检的判断**（`rules.md` 五条底线）。状态写入只走 CLI；`.agent-up/agent-up` 自带模板可独立运行。

## 调用方式

- 无参数/“初始化”→初始化；`upgrade`/“升级”→升级（有 v1 标记走 v1→v2 迁移，已是 v2 骨架走 v2→v2 日常更新）；已有骨架+需求→工作流程。

## 初始化（由你执行）

1. 确认目标仓库；`init` 不覆盖已有文件。目标含 v1 标记（`rules/core.md`、`rules/project.md`、`facts/requirements/tickets`）会拒绝写入并指向 `upgrade --migrate-v2`。
2. 执行 `bin/agent-up init --target <repo>` 或已安装 `.agent-up/agent-up init --target <repo>`：写入 `AGENTS.md`、`rules.md`、`project.md`，安装 CLI 到 `.agent-up/agent-up`、模板到 `.agent-up/templates/`，创建忽略 `state.lock` 的 `.agent-up/.gitignore`。
3. 读取生成文件并补全 `project.md`（未知写 `【待定：…】`），报告结果与下一步。

## 工作流程（由你驱动）

`.agent-up/agent-up open → authorize → start → verify → review → commit → done`；`.agent-up/agent-up next <id>` 给唯一下一步（`done`/`cancelled` 输出 `none`）。

- 仅支持 POSIX（Linux/macOS）+ git + sh（原生 Windows/非 POSIX 入口退出 2，`help`/`--help` 可用）。状态命令持 `.agent-up/state.lock` 锁；预检 `git`/`sh`/目录可写与 git 身份（`user.name`/`user.email` 缺失退出 2 并给配置提示）；语义变化与新产物先经用户授权再 `authorize`。
- **open** 记范围与可判定验收；`--record-only` 工单允许空 scope 且不得有产品改动。**scope** 仅允许在 proposed/authorized/in_progress/review_ready/review_fail 增删（`--add`/`--remove`、`--why`/`--by`，写 `scope_changed`）；blocked 须先 `unblock`，review_pass/done/cancelled 拒绝。
- **start** 记录实现者；非 record-only 票默认在主仓 `.worktrees/<id>` 创建/复用 worktree（`ticket/<id>` 分支）并写工单 `worktree` 字段；`--no-worktree` 或 record-only 保持单工作树。记录只写主工作树，产品根是票 worktree（无 worktree 则主树）。
- **verify** `--by` 必须等于工单 implementer；在票 worktree 跑验证命令并记录退出码、输出 sha256、产品树指纹；失败或超时保持 `in_progress`；`AGENT_UP_VERIFY_TIMEOUT`（默认 600s）超时杀进程组并记 `timed_out`。
- **handoff** 只读输出子代理派发文本：`handoff <id> --stage implementation|review --by <label>`，含主仓/CLI 路径、票 worktree/分支、目标/原因/范围/验收/验证命令与阶段指令；implementation 限 authorized/in_progress/review_fail 且已有 implementer 时必须同名，review 限 review_ready 且不得与实现者同名。主会话按此文本派发子代理，CLI 不启动子进程。
- **review** 只由独立审查者执行（`--by` ≠ 实现者）；`record-only` 有产品改动时拒绝；不得自审。
- **commit** 校验 `review_pass`、指纹一致与 scope 白名单；在票 worktree 生成白名单产品提交并合入 main（冲突 `decision-required`、abort 并恢复工作树变更），随后在主树做记录提交并标 `done`、默认移除 worktree 并删除 `ticket/<id>` 分支（`--keep-worktree` 两者都保留）；`record-only` 生成空提交并审计无产品路径。
- **block**（记 `blocked_from` 且仍须满足原状态不变量，阻止后续流程）、**unblock**（恢复原状态）、**cancel**（`cancelled` 终态，拒绝后续命令且不得带 commit/`blocked_from` 记录）。
- `facts/events.jsonl` 为哈希链账本（`seq`/`prev`/`hash` + `ticket_hash`）；不手改 `facts/` 状态文件。`brief`/`next` 恢复上下文（含活跃票 worktree）；`doctor` 校验环境、一致性、活跃票 worktree 路径/分支、账本链、最新 `ticket_hash`、事件引用缺失工单与 done 提交审计，异常非零。

## v1 → v2 升级（由你执行）

有 v1 标记时：

1. 包入口/安装副本 dry-run：`bin/agent-up upgrade --migrate-v2 --target <repo>`（零写入），报告写入/备份/退役、`project/` 与冲突；**等用户确认**。
2. `--confirm`：冲突预检（目标已存在则退 1 且零写入），移动失败回滚；差异 `AGENTS.md`/`rules.md`/`.agent-up/agent-up`/`.agent-up/templates/*` 备份到 `.agent-up/backup-v1/<UTC>/` 再更新；`project.md`/`.agent-up/.gitignore` 缺失才建（不同不覆盖）；v1 路径（`rules/`、`facts/requirements/`、`facts/project/`、`facts/README.md`、`.zcode/`、`.githooks/`、`delivery.rules`）原样移到 `retired/v1/<同路径>` 并写 README，不删除；`project/` 保留、提示 `--retire-project`（加 flag 才移入 `retired/v1/project`）；`.githooks` 移动提示 unset `core.hooksPath`；幂等。
3. 完成后跑 `.agent-up/agent-up doctor` 报告结果与备份位置。

## v2 → v2 日常更新（由你执行）

已是 v2 骨架的项目同步新版 CLI 与模板/文档（更新 `.agent-up/agent-up`、`.agent-up/templates/`、`AGENTS.md`/`rules.md`）时走同一 `upgrade --migrate-v2` 命令，不会重复退役已不存在的 v1 路径：

1. 前置 git 干净提交：先确认目标仓工作区干净、已有改动已提交（`git status`），让升级后的覆盖与备份可通过 `git diff` 清楚核对。
2. 先 dry-run（零写入）再确认：用新版包入口 `bin/agent-up upgrade --migrate-v2 --target <repo>` 跑 dry-run，把计划逐项报告给用户（写入/跳过/备份后覆盖/保留清单），**等用户确认**后再加 `--confirm` 执行：`bin/agent-up upgrade --migrate-v2 --target <repo> --confirm`。若已安装 `.agent-up/agent-up` 且就是要用该副本自更新，也可用 `<repo>/.agent-up/agent-up upgrade --migrate-v2 --target <repo> --confirm`（注意 CLI 更新源是正在执行的脚本自身，跨版本升级优先用新版包的 `bin/agent-up`）。
3. 覆盖与备份语义：`AGENTS.md`、`rules.md` 与当前模板逐字节一致时跳过（`skip-identical`），不一致时**整文件覆盖为模板内容**，原件先备份到 `.agent-up/backup-v1/<UTC时间戳>/`（如 `.agent-up/backup-v1/<UTC时间戳>/AGENTS.md`、`rules.md`）；`.agent-up/agent-up` 与 `.agent-up/templates/` 三个模板按差异备份后更新；`project.md` 已存在则保留不覆盖（`keep-existing`，缺失才创建）；`.agent-up/.gitignore` 已存在且内容不同也保留不覆盖。
4. 备份目录不被默认忽略：`.agent-up/.gitignore` 只忽略 `state.lock`，**不忽略 `.agent-up/backup-v1/`**，因此升级后 `git status` 会出现备份文件。
5. 收尾检查：跑 `.agent-up/agent-up doctor` 并检查 `git diff`/`git status`；提醒用户 `AGENTS.md`/`rules.md` 的本地修改已被模板覆盖（可从备份找回合并），由用户自行决定把更新（及备份）提交进 git，还是清理/删除 `.agent-up/backup-v1/` 备份。

## 五条底线

见目标仓 `rules.md`：授权先于语义变化与新产物；不编造事实（`【待定：…】`）；权威冲突即停；不删不盖、破坏性操作单独授权；完成 = 脚本验证记录 + 独立审查通过（审查者 ≠ 实现者）。

## 留痕位置

- 工单 `facts/tickets/<id>.json`；事件账本 `facts/events.jsonl`（只追加哈希链）；进度 `facts/progress.md`（脚本生成）；票 worktree 位于 `.worktrees/<id>`（产品改动，不写记录）。
scope/指纹仅排除 v2 记录路径与 `.agent-up/state.lock`；`facts/` 其他文件照常受 scope 检查。

## 停止条件

未授权、冲突、验证失败、越 scope、审查/指纹不一致、环境预检失败时停下报告，不绕过门禁、不扩范围。

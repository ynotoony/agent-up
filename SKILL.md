---
name: agent-up
description: 给项目接入/推进 Agent Up 工作流：调用 agent-up 初始化项目（AGENTS.md、rules.md、project.md 与 CLI）；带 upgrade 参数时做 v1→v2 迁移或 v2→v2 日常更新（只更新 CLI，模板直接取技能包、不放进项目，默认保留本地 AGENTS.md/rules.md/project.md）；日常按工单流程实现、验证、独立审查与提交。
---

# agent-up v2

最小工作流骨架：**文件 = 留痕**（工单、事件账本、进度视图、验证日志）、**脚本 = 机制**（状态机、互斥锁、指纹、账本哈希链、提交与校验）、**规则 = 仅不可机检的五条底线**（`rules.md`）。状态写入只走 CLI，不手改 `facts/` 或 `.agent-up/` 安装副本。运行环境：**Python 3（POSIX 平台，仅标准库，含 `fcntl`）+ git + sh**，支持 Linux/macOS；原生 Windows 不支持（`help`/`--help` 可用）。

## 调用路由

- 无参数 / 「初始化」→ `init`；目标已有 v1 治理标记时 `init` 会拒绝并指向升级。
- `upgrade` / 「升级」→ `upgrade --migrate-v2`：检测到 v1 治理路径即 v1→v2 迁移（含退役移动），已是 v2 骨架则做 v2→v2 日常更新；两者共用同一命令与覆盖/保留规则。
- 已有骨架 + 需求 → 日常工单流程。

## 初始化（由你执行）

1. 确认目标仓库并检查 `git status`；`init` 永不覆盖已有文件。目标含 v1 标记（`rules/core.md`、`rules/project.md`、`facts/requirements/tickets`）时停止并走升级。
2. 用技能包入口执行 `python3 <skill>/bin/agent-up init --target <repo>`。模板只从技能包 `templates/` 直接读取，**不会复制到项目里**；它会写入缺失的 `AGENTS.md`、`rules.md`、`project.md`，安装 `.agent-up/agent-up` 并创建只忽略 `state.lock` 的 `.agent-up/.gitignore`（已有不同内容保留不覆盖）。已安装的项目副本 `.agent-up/agent-up` 只用于日常工单命令，不能执行 `init`/`upgrade`。
3. 读取生成文件，按实际项目事实补全 `project.md`；未知事实按底线第 2 条如实标注并向用户确认。按 CLI 尾部提示先提交种子文件，再开第一张票。

## 日常工作流（由你驱动）

日常流程入口在目标仓 `AGENTS.md`，底线在 `rules.md`，技术栈/测试/目录约定在 `project.md`；各子命令参数与当前门禁以 `.agent-up/agent-up <cmd> --help` 和 `.agent-up/agent-up next <id>` 为准。主链路为 `open <slug>`（只传语义 slug，数字编号由 CLI 自动分配，后续命令用输出里的完整 id；可加 `--authorize NOTE` 一步授权，否则 `authorize`）→ `start`（默认建票 worktree，`--no-worktree` 单树）→ 改代码 → `verify` → 独立审查 `review --by <NAME> --verdict pass|fail`（`--by` 必填且 ≠ implementer）→ `commit`。出错或改主意用 `edit`/`note`，接手用 `brief`/`next`，自检用 `doctor`；子代理派发用纯只读的 `handoff` 文本，由主会话交给宿主创建子代理。`scope` 默认允许为空、越界只告警并记入 `out_of_scope`，`open --strict-scope` 才启用硬白名单。

## 升级总则（v1→v2 与 v2→v2 共用）

两类升级都必须先 **dry-run → 向用户报告并等确认 → 加 `--confirm` 执行**，不得跳过确认：

1. dry-run（不加 `--confirm`）零写入，报告逐条使用 `would-create`（缺失将创建）、`keep-existing`（已存在保留）、`skip-identical`（一致跳过）、`backup-write`（将备份后覆盖）、`backup-remove`（将备份后删除旧模板）、`remove-empty-dir`（移除空目录）以及 `retire` / `conflict` 计划。有任何退役目的地冲突时退出 1 且不写入。
2. 本地文档默认保留：`AGENTS.md`、`rules.md` 与 `project.md` 已存在时一律 `keep-existing`（即使与模板不同也不覆盖、不备份），缺失才创建。只有显式加 `--overwrite-docs` 时，`AGENTS.md`/`rules.md` 才恢复“相同 `skip-identical`、不同先备份再整文件覆盖”的行为；`project.md` 始终保留。 dry-run 会对与模板不同的 `keep-existing` 文档报告 `+A/-B` 行数差异统计（`local→template` 方向）；加 `--diff-docs` 输出 local→template unified diff（标明 `local/<rel>`/`template/<rel>`，每文件超 200 行截断并注明总行数），`--confirm` 默认不打印 diff 除非显式传 `--diff-docs`，dry-run 始终零写入。
3. `.agent-up/agent-up` 不受 `--overwrite-docs` 影响：缺失创建、相同跳过、不同先备份到 `.agent-up/backup-v1/<UTC>/` 再更新。CLI 更新源固定是**正在执行的脚本自身**，跨版本升级必须运行新版技能包的 `bin/agent-up`。模板只在 `init`/`upgrade` 时从技能包 `templates/` 读取（升级始终校验三份模板齐全，用于补建或 `--overwrite-docs` 覆盖文档），不会写入项目；存量 `.agent-up/templates/` 中的三个标准模板文件（即使本地改过）在 `--confirm` 时先备份到 `.agent-up/backup-v1/<UTC>/` 再删除，无残留非模板项时移除空目录；陌生文件、子目录、符号链接一律保留并提示目录未删。
4. `.agent-up/.gitignore` 缺失时创建（内容 `state.lock`），已存在且不同则保留不覆盖；`retired/v1/README.md` 缺失才创建。
5. 幂等与备份可见性：重复执行无 `--overwrite-docs` 的更新不会产生新写入或新备份；`--overwrite-docs` 第二次执行也会 `skip-identical`。`.agent-up/.gitignore` 只忽略 `state.lock`，不忽略 `backup-v1/`——备份目录只在实际发生备份后出现，出现后会在 `git status` 中显示。

## v1 → v2 迁移补充

- dry-run：`bin/agent-up upgrade --migrate-v2 --target <repo>`；确认后加 `--confirm`。确认执行在任何写入前预检全部 `retired/v1/...` 目的地冲突，移动失败会回滚已移动项，不删除旧数据。
- v1 治理路径 `rules/`、`facts/requirements/`、`facts/project/`、`facts/README.md`、`.zcode/`、`.githooks/`、`delivery.rules` 原样移到 `retired/v1/<同路径>` 并生成冻结只读 README；移动了 `.githooks` 时按提示处理 git `core.hooksPath`。
- v1 seed `project/`（`project/README.md` 或 `project/rules.md`）默认保留并提示 `--retire-project`；只有加该 flag 才移入 `retired/v1/project`。
- 收尾运行 `.agent-up/agent-up doctor` 并报告迁移、保留与备份情况（仅在有覆盖备份时给出备份路径）。

## v2 → v2 日常更新补充

1. 建议先让用户提交或收好现有未提交改动，保持 `git status` 干净以便核对升级 diff。
2. 用新版技能包入口跑 dry-run 并报告：`python3 <skill>/bin/agent-up upgrade --migrate-v2 --target <repo>`。把默认保留 `AGENTS.md`/`rules.md`/`project.md`、只更新 CLI 及是否显式使用 `--overwrite-docs` 向用户说明，等确认后执行 `--confirm`。 当用户想吸收模板更新又保留本地自定义（或 dry-run 显示本地文档与模板有 `+A/-B` 差异）时，agent 用 dry-run `--diff-docs`（`python3 <skill>/bin/agent-up upgrade --migrate-v2 --target <repo> --diff-docs`）获取 `+A/-B` 统计与 unified diff 预览，自行把模板新增/更新内容合并进本地 `AGENTS.md`/`rules.md`（`project.md` 只参考差异自行修改）而非直接 `--overwrite-docs` 整文件覆盖（`--diff-docs` 只展示差异不自动合并，`project.md` 始终不被覆盖）。不要调用项目内的 `.agent-up/agent-up upgrade`（安装副本不支持 `upgrade`/`init`，会拒绝并提示用技能包入口）。
3. 收尾跑 `.agent-up/agent-up doctor` 与 `git status`/`git diff`：核对 `.agent-up/agent-up` 更新与存量 `.agent-up/templates/` 清理结果；若出现 `non-template entries kept` 提示，说明目录里保留了陌生文件/子目录/符号链接所以目录未删，告知用户确认后可自行处理；备份与文档覆盖原件都在 `.agent-up/backup-v1/<UTC>/` 下，由用户决定提交或清理备份。

## 留痕与停止条件

- 留痕：工单 `facts/tickets/<id>.json`、只追加哈希链账本 `facts/events.jsonl`、脚本生成的 `facts/progress.md`、验证日志 `facts/runs/<id>-<seq>.log`；以上均只写主工作树。票 worktree 位于 `.worktrees/<id>/` 只承载产品改动。
- 未获授权、退役/合并冲突、验证失败、strict-scope 越界、审查/指纹不一致或环境预检失败时停下报告，不绕过门禁，不手改 `facts/`。

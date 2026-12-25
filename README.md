# Agent Up

**让仓库对 AI Agent 可靠**：所有流程都有文件留痕，能机械化的步骤交给脚本，规则只保留机器判断不了的五条底线。

Agent Up 是最小工作流脚手架：不生成业务代码、不替项目做事实决策，只安装一份精简入口 `AGENTS.md`、五条底线 `rules.md`、项目事实文件 `project.md` 和一个单文件 CLI。模板只放在技能包里，供 `init`/`upgrade` 直接读取，不复制到项目。

## 用法

把本包放进 Agent 的 skill 目录（例如 `~/.agents/skills/agent-up`），然后：

- **新项目 / 接入项目**：调用 `agent-up`（Kimi Code 里 `/agent-up`）。
- **已有 v1 项目升级到 v2**：调用 `agent-up upgrade`（`/agent-up upgrade`）。
- **已有 v2 项目日常更新（v2 → v2）**：同样调用 `agent-up upgrade`，默认只更新 `.agent-up/agent-up`，保留本地 `AGENTS.md`/`rules.md`/`project.md`（模板直接读技能包，不放进项目）。

不用斜杠命令的 Agent 可直接说「用 agent-up 初始化这个项目」「用 agent-up 把项目升级到 v2」或「用 agent-up 更新这个 v2 项目」。初始化、迁移与日常更新都会先 dry-run 报告、等你确认后再执行；日常建票与授权由你拍板，其余流程由 Agent 按 [`SKILL.md`](SKILL.md) 驱动。

## 工作流程

```text
open → (authorize) → start → 改代码 → verify → review → commit → done
```

`open --authorize "授权说明"` 可一步建为已授权；`next <id>` 始终给出下一步命令，`brief` 给出接手上下文。

- **工单与身份**：建票用 `open <slug>` 只传语义名（如 `login-fix`），完整工单 id `<NN>-<slug>`（编号取当前最大数字前缀+1、两位补零）由 CLI 在锁内自动分配，始终匹配 `^[a-z0-9][a-z0-9-]+$`；不提供手写完整 id 或编号开关，后续 `authorize`/`start` 等命令与 `--after` 使用 `open` 输出 `opened <完整id>` / `next:` 给出的完整 id。slug 只要求是合法小写字母/数字/连字符语义段（长度、数字或日期内容不限，单字符也可），空白或非法字符报错且零写入。历史工单（含旧的非数字 id 或同号前缀票）原样兼容。可用 `open --after <id>[,<id>]` 或 `edit --after`（`edit --clear-after` 清空，与 `--after` 互斥）声明可选依赖 `depends_on`（目标须存在且 DFS 无环）；`start` 默认拒绝依赖未完成（非 `done` 或票缺失）并列出状态，`start --ignore-deps` 仅豁免依赖并 stderr 警告、在 `started` 事件记 `unmet_dependencies`。`next`（首行不变）/`brief`（文本与 `--json`）/`handoff` 都会展示未满足依赖（`handoff` 的 start 指令不带 `--ignore-deps`）；`edit` 只改 `depends_on` 时保留当前 review 与状态，与目标/验收等其他字段同改才走原回退。多数命令 `--by` 可省略并取 `git config user.name`（空则 `agent`）；`review` 的 `--by` 必填且不得与实现者同名，`verify` 可由任意标签执行并记录实际标签。
- **工单 worktree**：`start` 默认在主仓 `.worktrees/<id>` 创建或复用 `ticket/<id>` 分支 worktree，并记录主工作树当前分支为 `worktree.target_branch`；`verify`、`review` 与产品提交针对该 worktree，状态、事件、日志等留痕只写主工作树。`commit` 预检主工作树在目标分支（老票缺字段回退 main→master→当前非 detached 并 stderr 提示）、无 `MERGE_HEAD`、无豁免外脏改动（否则零写入拒绝），把产品/空提交先在票 worktree 生成再按祖先关系（跳过/`--ff-only`/`--no-ff`）合入目标分支，并在主树生成 `chore(records): <id>` 记录提交（含验证日志），随后默认移除 worktree、删除票分支（`--keep-worktree` 保留两者，之后可用 `clean` 清理）；合并失败只对本次新产生的 merge 做 abort 并以 `reset --soft` 恢复票分支产品改动，`review_pass` 保留，可按报错提示处理后重跑 `verify`→`review`→`commit`；若在记录提交/清理阶段中断，对已 `done` 的票重跑 `commit` 可幂等补齐记录提交与清理（不重复产品提交或 `committed` 事件）。`start --no-worktree` 保持单工作树。`doctor`/`next` 检查活跃票 worktree 路径与分支。
- **scope 与空提交**：`scope` 默认允许为空 `[]`，review pass/commit 遇到越 scope 改动只在 stderr 告警并把 `out_of_scope` 写入记录与事件；`open --strict-scope` 才启用硬白名单（拒绝越界与清空 scope）。`open`/`start` 与其他非终态票的非空 scope 按路径段边界重叠时 stderr 告警并在 `opened`/`started` 事件记可选 `scope_overlaps`（不阻断，`src` 与 `src2` 不算重叠）。`facts/progress.md` 为单表，非终态在前、终态在后各自按 id 排序。审查通过后即使没有产品改动也能 `commit`：脚本在票分支（单工作树则在当前分支）生成同树空提交（`paths: []`）合入后再提交记录，`doctor` 核对记录路径与实际提交一致。
- **验证与日志**：`verify` 在票 worktree 跑验证命令并记录退出码、输出摘要与产品树指纹，完整输出写入主仓 `facts/runs/<id>-<seq>.log`（记录带 `log_path`）。跑测试期间不持状态锁，跑完短暂持锁写记录。支持 `AGENT_UP_VERIFY_TIMEOUT`（正数秒，默认 600；超时杀进程组并记 `timed_out`）。若 verify 前后产品树指纹不一致（测试副作用或外部编辑），验证记录与 `verified` 事件带 `tree_changed_during_verify: true`、stderr 列出变化路径，后续 `review` pass/`commit` 命中该验证时 stderr 提醒但不改验证退出码。最近验证失败时，`next` 与 `brief` 会附日志路径和末 30 行日志尾部；`review_fail` 时 `next` 首行仍是下一步命令、紧随列出 review findings（再附日志尾部），`brief` 文本与 `--json` 活跃项带 `review_findings`。
- **修改与备注**：非终态工单用 `edit` 改 `goal/why/accept/verify/scope`（清空当前 review 并按规则回退到 `in_progress` 或保持原状态），用 `note` 追加 `notes` 备注（不改状态）；`scope` 子命令单独增删范围并写 `scope_changed` 事件；`block`/`unblock`/`cancel` 管理阻塞与取消。终态 `done`/`cancelled` 不再接受这些修改。
- **subagent `handoff`**：`handoff <id> --stage implementation|review [--by <label>]` 纯只读输出派发文本（CLI/主仓路径、worktree/分支、目标/原因/范围/验收/验证命令与阶段指令；`authorized` 下 `worktree`/`product_root` 为统一的绝对路径；`review` 阶段附逐条 AC 勾选清单、验证命令与末次 `exit_code` 对照及 `tree_changed_during_verify`/指纹树变更提示；`implementation` 阶段在 `review_fail` 时附 review findings 清单），不写文件或事件；只要工单 JSON 存在且可解析，任何状态都能渲染，不限制 `--by` 标签。主会话把文本交给子代理执行，CLI 本身不启动子代理。
- **防篡改留痕**：`facts/events.jsonl` 是只追加哈希链账本（`seq`/`prev`/`hash` + 工单 `ticket_hash`），`facts/progress.md` 由脚本生成。状态命令在 `.agent-up/state.lock` 锁内写事件（锁默认超时 60 秒，可用 `AGENT_UP_LOCK_TIMEOUT` 覆盖），`append_event` 只读末行 O(1) 续链（末行自校验失败回退全链校验报错且账本零字节写入；末行缺尾换行时先补分隔换行再追加）；`doctor` 保留全链哈希审计（中间行篡改不会被后续追加洗白），并审计工单一致性、活跃 worktree、done 提交与实际 diff 路径集及进度新鲜度；`doctor` 仅对无票孤儿 `.worktrees/<dir>`、`ticket/*` 分支和 `cancelled` 票残留 worktree/分支在 stderr 输出 `warning:`（不改退出码，stdout 仍为 `doctor: ok`，`--keep-worktree` 的 `done` 票不报 warning）；`brief`/`next`/`doctor` 分别负责接手简报、下一步和自检。

## 五条底线

见目标项目 `rules.md`（仅 5 条编号规则，由执行者判断）：授权先于语义变化与新产物；不编造事实、未知如实标注（如 【待定：…】）并确认；权威冲突停下裁决；不删不盖、破坏性操作单独授权；完成 = 脚本验证记录 + 独立审查通过（审查者 ≠ 实现者）。

## 留痕位置

- `facts/tickets/<id>.json` —— 工单状态与记录（可含 `strict_scope`、`notes`、`worktree`、`records.review_history`，新 review/commit 记录带 `out_of_scope`）
- `facts/events.jsonl` —— 只追加哈希链事件账本
- `facts/progress.md` —— 脚本生成的进度视图
- `facts/runs/<id>-<seq>.log` —— 每次 `verify` 的完整命令输出日志（相对路径记入 `log_path`）

产品树指纹与 scope 判断只排除上述 v2 记录路径和 `.agent-up/state.lock`；`facts/` 下其他文件照常参与。通常一次 `commit` 产生产品提交（无产品改动时为空提交）和记录提交两个提交；CLI 只写本地，不推送、不部署。

## 从 v1 升级到 v2

调用 `/agent-up upgrade` 后，Agent 先跑 dry-run（零写入）并报告 v1 检测、文件动作、备份与退役计划；你确认后才加 `--confirm`：

- **冲突预检与回滚**：任何写入/备份前检查全部 `retired/v1/...` 目的地，已存在即退出 1、目标树零写入；移动 v1 路径中途失败会把已移动项移回原处，不删除数据。
- **文档默认保留**：`AGENTS.md`、`rules.md` 已存在一律保留（`keep-existing`），缺失才创建，不生成它们的默认覆盖备份；`project.md` 同样保留、缺失才创建。dry-run 会对与模板不同的 `keep-existing` 文档报告 `+A/-B` 行数差异统计；加 `--diff-docs` 可预览 `local→template` unified diff（标明 `--- local/<文件>` / `+++ template/<文件>`，每文件超 200 行截断并注明总行数，`--confirm` 默认不打印 diff 除非显式加 `--diff-docs`）。确需用模板整文件替换 `AGENTS.md`/`rules.md` 时显式加 `--overwrite-docs`：与模板不同才先把原件备份到 `.agent-up/backup-v1/<UTC>/` 再覆盖，相同则跳过；第二次执行幂等 `skip-identical`。
- **CLI 更新、旧模板清理**：`.agent-up/agent-up`（以正在执行的脚本自身为源）按缺失创建、相同跳过、不同先备份到 `.agent-up/backup-v1/<UTC>/` 再更新。模板直接读技能包 `templates/`，不创建或更新 `.agent-up/templates/`。项目里若已有旧版留下的 `.agent-up/templates/`：dry-run 会逐项列出计划；确认执行时把三个标准模板文件（含本地改过的）先备份到 `.agent-up/backup-v1/<UTC>/.agent-up/templates/` 再删除，清完没有残留项就把空目录一并移除；里面的陌生文件、子目录或符号链接不会被删（因此目录非空时也会保留并提示），可从备份找回被清理的模板。`.agent-up/.gitignore` 缺失时创建（只忽略 `state.lock`），已有不同内容保留不覆盖。
- **v1 退役移动**：`rules/`、`facts/requirements/`、`facts/project/`、`facts/README.md`、`.zcode/`、`.githooks/`、`delivery.rules` 原样移到 `retired/v1/<同路径>` 并生成 `retired/v1/README.md`（冻结只读、可恢复）。v1 seed `project/` 默认保留并提示 `--retire-project`，加 flag 才移入 `retired/v1/project`。移动 `.githooks` 后会提示按需 unset `core.hooksPath`。
- **幂等与收尾**：源路径已移走且目标已存在不算冲突，重复执行无新增写入或备份。`.agent-up/backup-v1/` 不被默认忽略，只在实际发生备份（文档覆盖或旧模板清理）时出现；完成后跑 `.agent-up/agent-up doctor` 核对。

## v2 → v2 日常更新

已是 v2 骨架的项目用同一个 `upgrade --migrate-v2` 同步新版 CLI（`/agent-up upgrade`）：

1. 建议先提交或暂存现有改动，保持 `git status` 干净以便核对升级 diff。
2. 先 dry-run（零写入）看计划，确认后再加 `--confirm`：
   - dry-run：`python3 <skill>/bin/agent-up upgrade --migrate-v2 --target <repo>`
   - 执行：`python3 <skill>/bin/agent-up upgrade --migrate-v2 --target <repo> --confirm`
   - `init` 和 `upgrade` 统一用技能包入口 `bin/agent-up`，因为模板从技能包 `templates/` 读取、CLI 更新源是**正在执行的脚本自身**；项目里的 `.agent-up/agent-up` 只跑日常工单命令，不能用于 `init`/`upgrade`。
3. 默认动作：
   - `AGENTS.md`、`rules.md`、`project.md` 已存在一律 `keep-existing`（保留本地内容与自定义修改，不备份覆盖），缺失才创建；dry-run 报告明确区分 `keep-existing` 与 `would-create`。
   - 显式加 `--overwrite-docs` 才把不一致的 `AGENTS.md`/`rules.md` 备份后覆盖为技能包模板内容（一致的 `skip-identical`）。`project.md` 即使加该 flag 也始终保留。
   - `.agent-up/agent-up` 按有差异先备份再更新、相同跳过处理；`.agent-up/templates/` 不再写入或更新，存量的三个标准模板会在备份后清理并移除空目录（非模板项保留）。
4. 备份与 git：`.agent-up/.gitignore` 只忽略 `state.lock`，不忽略 `backup-v1/`；只有实际发生备份（文档覆盖或旧模板清理）时才会生成或新增 `.agent-up/backup-v1/<UTC时间戳>/` 内容并出现在 `git status` 中。默认无备份时不产生该目录新内容，重复运行也不会新增备份。
5. 收尾：运行 `.agent-up/agent-up doctor` 并检查 `git diff`/`git status`；若用户想吸收模板更新又保留本地自定义，agent 应先跑 dry-run 加 `--diff-docs` 获取 `+A/-B` 统计与 `local→template` 差异，自行把模板新增内容合并进本地 `AGENTS.md`/`rules.md`（`project.md` 仅参考差异、始终不覆盖），而非直接 `--overwrite-docs` 整文件覆盖；若用了 `--overwrite-docs` 覆盖了文档，需要本地旧内容时从备份合并找回，再由你决定提交更新（及备份）还是清理备份目录。

## v1 → v2 变化

- 取消角色分工治理、九字段规则块、规则索引、产物登记表、三车道与复杂度/Profile 评估。
- 哈希、时间戳、指纹与进度由脚本计算；账本、工单与进度不再手写。
- 实现、审查、提交保留，其中提交是脚本动作；v1 规则块与角色定义的逐条去向对照属维护资料，不随包分发。

## 包内文件

- `SKILL.md` —— Agent 执行手册（路由、init、日常指引、两类 upgrade 与停止条件）
- `SPEC.md` —— v2 一页契约（命令表、状态与字段、机制与发布约束）
- `bin/agent-up` —— 单文件 CLI（Python 3 标准库）
- `templates/` —— 技能包模板：`AGENTS.md.tmpl`、`rules.md.tmpl`、`project.md.tmpl`（仅供技能包 `init`/`upgrade` 直接读取，不复制到项目）
- `README.md` / `CHANGELOG.md` / `LICENSE`（MIT）

## 边界

- 运行平台与环境：**Python 3（POSIX 平台，仅标准库，含 `fcntl`）+ git + sh**，支持 Linux/macOS；原生 Windows 或非 POSIX 入口退出 2，`--help`/`help` 可用。
- `--by` 是执行者自我声明标签（除 `review` 必填且 ≠ 实现者外多可省略取 git 身份），不是密码学身份证明。
- 不生成业务代码、不做产品决策；`init` 不覆盖已有文件，`upgrade` 默认保留本地 `AGENTS.md`/`rules.md`/`project.md`。
- 不推送、不部署；`commit` 只做本地产品/空提交与记录提交。公开包主体为 `agent-up/` 目录内容；维护仓 `export-payload.sh` 默认还会用临时索引把 `dev/ci/smoke.py` 与 `dev/ci/public-agent-up.yml` 注入导出树 `.github/scripts/agent-up-smoke.py` 与 `.github/workflows/public-agent-up.yml`（`--no-ci` 可跳过），其余 `dev/` 文件不随包分发。注入的公开 CI 在 `ubuntu-latest` 与 `macos-latest` 上以 `permissions: contents: read` 直接运行 `python3 .github/scripts/agent-up-smoke.py`（标准库 unittest 契约 smoke，可用 `AGENT_UP_SKILL_DIR` 指定包根）。维护仓本地可用 `sh dev/tools/verify-all.sh` 一键跑齐 `check-budget.sh`、全量 `run.sh` 与含 smoke 的 `test-export-payload.sh`。

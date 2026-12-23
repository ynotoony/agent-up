# Agent Up

**让仓库对 AI Agent 可靠**：所有流程都有文件留痕，能机械化的步骤都交给脚本，规则只保留机器判断不了的判断。

Agent Up 是给 AI Agent 项目用的最小工作流脚手架。它不生成业务代码、不替你决定项目事实，只往仓库里装三样东西：一份最小入口文档、五条底线规则、一个单文件 CLI。

## 用法

把本包放进 Agent 的 skill 目录（例如 `~/.agents/skills/agent-up`），然后：

- **新项目 / 接入项目**：调用 `agent-up`（Kimi Code 里就是 `/agent-up`）
- **已有 v1 项目升级到 v2**：调用 `agent-up` 并带上参数 `upgrade`（即 `/agent-up upgrade`）
- **已有 v2 项目日常更新（v2 → v2）**：同样调用 `agent-up upgrade`，更新 `.agent-up/agent-up`、`.agent-up/templates/` 与 `AGENTS.md`/`rules.md`

不用斜杠命令的 Agent 就说「用 agent-up 初始化这个项目」「用 agent-up 把项目升级到 v2」或「用 agent-up 更新这个 v2 项目」。后续的初始化、建工单、验证、独立审查、提交、迁移与日常更新都由 Agent 按 [`SKILL.md`](SKILL.md) 自己完成，你只负责授权和拍板。

## Agent 会做什么

```text
open → authorize → start → verify → review → commit → done
```

- 初始化：写入 `AGENTS.md`、`rules.md`、`project.md`（不覆盖已有文件），安装 `.agent-up/agent-up`，把模板复制到 `.agent-up/templates/`，并写入 `.agent-up/.gitignore`（忽略 `state.lock`）；输出尾部提示先提交种子文件再开第一张票。安装后的 `.agent-up/agent-up` 自带模板，可独立执行 `init --target`、`upgrade --migrate-v2` 等全部命令。目标已有 v1 标记时 `init` 拒绝写入并指向 `upgrade --migrate-v2`。
- 每张工单一步一条命令：建工单 → 用户授权 → 实现并跑验证 → 独立审查者给结论 → 脚本按白名单提交。
- subagent 派发：`handoff <id> --stage implementation|review --by <label>` 只读输出确定性派发文本（主仓/CLI 绝对路径、票 worktree/分支、goal/why/scope/acceptance/verification、阶段指令与停止条件），不写文件或事件；implementation 仅 authorized/in_progress/review_fail 且已有 implementer 时 label 必须一致，review 仅 review_ready 且 label ≠ implementer。子代理由宿主创建，`verify --by` 强制等于工单 implementer，审查者仍须使用不同标签。
- 工单 worktree：`start` 对非 record-only 票默认在主仓 `.worktrees/<id>` 创建/复用 `ticket/<id>` 分支并把 `worktree {path,branch,base_sha}` 写入工单；`verify`/`review` 在票 worktree 执行，`commit` 在那里做白名单产品提交并合入 main（冲突 `decision-required` 并回滚工作树变更），随后在主工作树做记录提交并默认移除 worktree、删除票分支（`--keep-worktree` 保留两者）；`start --no-worktree` 保持单工作树旧行为。记录与 `.agent-up/state.lock` 始终只在主工作树，`.worktrees/` 经 git common dir 的 `info/exclude` 忽略。`doctor`/`next` 校验活跃票 worktree 路径与分支。
- 工单生命周期：`scope` 仅允许在 `proposed`/`authorized`/`in_progress`/`review_ready`/`review_fail` 增删 scope（写 `scope_changed` 事件，拒绝删除不存在路径或清空 scope；`blocked` 须先 `unblock`，`review_pass`/`done`/`cancelled` 拒绝）；`block` 记录 `blocked_from`（且须继续满足原状态不变量）并阻塞后续流程，`unblock` 恢复原状态，`cancel` 置 `cancelled` 终态并清除 `blocked_from`（`cancelled` 不得带 commit 记录）；`done` 与 `cancelled` 为终态，`next` 输出 `none`，`brief` 不再列为活跃。
- 只记录工单：`open --record-only` 可省略 scope，但不能有 v2 记录路径外的产品改动；`review` 拒绝产品改动，`commit` 生成同树空提交（`paths: []`）后再提交记录；一致性检查与 doctor 的 `diff-tree` 审计均要求记录型提交无产品路径。
- 并发与预检：状态命令持有 `.agent-up/state.lock` 互斥锁（并发自动重试，超时干净报错并给出持锁者），运行前预检 `git`、`sh`、仓库可写性与 git 身份（`user.name`/`user.email` 非空；缺失退出 2 并提示 `git config user.name "..."` / `git config user.email "..."`），缺失时给出干净错误而不是异常栈；`doctor` 同时报告环境状态（含身份）并把环境问题计入退出码。
- `verify` 记录退出码、输出摘要与工作树指纹；支持 `AGENT_UP_VERIFY_TIMEOUT`（正数秒，默认 600；非法值退出 2），每条验证命令在独立进程组运行，超时杀死进程组、捕获部分输出并把记录标记为 `timed_out: true` / `ok: false` / `exit_code: 124`、状态保持 `in_progress` 并释放锁。
- `review` 必须由审查者与实现者不同的标识执行；`commit` 校验审查通过、指纹一致、改动在 scope 内才提交；记录提交会纳入全部已存在的 `facts/tickets/*.json` 与事件、进度视图，避免其他已开工单卡片遗留未提交。
- 防篡改留痕：`facts/events.jsonl` 是哈希链（`seq` / `prev` / `hash`），每个事件带对应保存后工单的 `ticket_hash`；`doctor` 校验整条链（报告首个断裂行）、校验每张工单最新事件的 `ticket_hash`、检测事件引用但已缺失的工单记录（missing ticket），接受 `cancelled` 并拒绝非 `blocked` 上的 `blocked_from`、`cancelled` 上的 commit 记录，按 `blocked_from` 校验被阻塞工单的原状态不变量，并核对 `done` 工单的提交 sha、提交信息与 `diff-tree` 路径集合（`record_only` 要求实际路径集为空）。
- `brief` / `next <id>` / `doctor` 负责接手简报、下一步命令和记录/环境自检。
- 从 v1 升级：先 dry-run 报告（零写入），用户确认后才 `--confirm`；差异文件先备份，随后自动把 v1 治理路径原样移入 `retired/v1/<同路径>` 并生成 `retired/v1/README.md`，不删除旧内容；v2 的 `AGENTS.md`、`rules.md`、`project.md`、`.agent-up/` 保持生效。

## 五条底线

写在目标项目的 `rules.md` 里，是脚本判不了、需要执行者自己判断的部分：

1. 语义变化与新产物先经用户授权；已有授权范围内的机械写入不再重问。
2. 不编造事实：未知处写 `【待定：…】` 并向用户确认。
3. 权威冲突时停下：报双方、给选项、等裁决。
4. 不删除、不覆盖他人内容；破坏性操作须单独授权。
5. 完成 = 脚本落下的验证记录与独立审查通过；审查者不得是实现者。

其余门禁全部由 CLI 强制。

## 留痕位置

目标项目里只有三类 v2 记录承载流程状态，全部由 CLI 写入：

- `facts/tickets/<id>.json` —— 每个工单的完整状态与记录
- `facts/events.jsonl` —— 只追加哈希链事件账本
- `facts/progress.md` —— 脚本生成的进度视图

scope 与产品树指纹只排除这三类 v2 记录路径以及内部的 `.agent-up/state.lock`（由 `.agent-up/.gitignore` 忽略）；`facts/` 下的其他文件（例如 `facts/other.txt`）照常受 scope 检查约束。记录根固定为主工作树；票 worktree 只承载产品改动，不写记录。

每次 `commit` 产生两个提交：票 worktree 上的产品改动一个（随后合入 main），主工作树上的 `chore(records): <id>` 记录收口一个。

## 从 v1 升级到 v2

调用 `/agent-up upgrade` 后，Agent 会先 dry-run（零写入），把检测到的 v1 文件、将写入/备份的清单、将退役移动的路径、`project/` 处理与冲突报告给你；你确认后才 `--confirm`：

- 原子预检与回滚：任何写入/备份前先检查全部退役目的地，若目标 `retired/v1/...` 已存在则退出 1 并列出冲突路径、不改动目标树；移动 v1 路径按步骤执行，任一步失败会把已移动项移回原路径并报告失败，不删除数据。
- 差异的 `AGENTS.md`、`rules.md`、`.agent-up/agent-up` 与 `.agent-up/templates/*` 先备份到 `.agent-up/backup-v1/<UTC>/` 再更新；`project.md` 缺失才创建（不覆盖已有）；`.agent-up/.gitignore` 缺失时创建（忽略 `state.lock`），已有不同内容保留不覆盖。
- 自动退役 v1 治理：`rules/`、`facts/requirements/`、`facts/project/`、`facts/README.md`、`.zcode/`、`.githooks/`、`delivery.rules` 原样移到 `retired/v1/<同路径>`（移动不删除），并写入 `retired/v1/README.md` 说明冻结只读、可从备份或 git 恢复。
- v1 seed `project/`（含 `project/README.md` 或 `project/rules.md`）默认保留在原处并提示 `--retire-project`；加 `--retire-project` 才把 `project` 移入 `retired/v1/project`（同样受冲突预检与回滚保护）。
- 若移动了 `.githooks`，输出会提示：如 git 的 `core.hooksPath` 指向 `.githooks`，请由用户自行 unset。
- 重复执行幂等（源路径已移走且目标已存在不算冲突），不产生额外备份；完成后跑 `.agent-up/agent-up doctor` 并报告结果与备份位置。

## v2 → v2 日常更新

已经是 v2 骨架的项目要同步新版 CLI、模板和入口文档时，也用 `upgrade --migrate-v2`（`/agent-up upgrade`）：

1. 前置先做一次干净的 git 提交（工作区无未提交改动），方便升级后核对 diff。
2. 先跑 dry-run（零写入）看报告，确认无误后再加 `--confirm`：
   - dry-run：`bin/agent-up upgrade --migrate-v2 --target <repo>`
   - 确认执行：`bin/agent-up upgrade --migrate-v2 --target <repo> --confirm`
   - 若已安装 `.agent-up/agent-up`，也可用 `<repo>/.agent-up/agent-up upgrade --migrate-v2 --target <repo> --confirm`（CLI 以被执行的脚本自身为更新源，升级到新版本建议用新版包的 `bin/agent-up`）。
3. 覆盖与保留规则：
   - `.agent-up/agent-up` 更新为新版 CLI，`.agent-up/templates/` 下三个模板同步更新（有差异时同样先备份再写）。
   - `AGENTS.md`、`rules.md` 与模板逐字节相同时跳过（`skip-identical`）；不同时**整文件覆盖为模板内容**，原文件先备份到 `.agent-up/backup-v1/<UTC时间戳>/`（例如 `.agent-up/backup-v1/<UTC时间戳>/AGENTS.md`）。
   - `project.md` 已存在则保留不覆盖（`keep-existing`），缺失才创建；`.agent-up/.gitignore` 已存在且不同也不覆盖。
4. 备份会出现在 git 里：`.agent-up/.gitignore` 只忽略 `state.lock`，不忽略 `backup-v1/`（即 `.agent-up/backup-v1/`）。
5. 升级后检查与提交：运行 `.agent-up/agent-up doctor`，并用 `git status` / `git diff` 核对改动（特别是 `AGENTS.md`/`rules.md` 的本地修改被模板覆盖的部分，需要的话从备份找回合并）；随后由你自行决定提交更新（以及是否把备份一起提交留存），或删除/清理 `.agent-up/backup-v1/` 备份。

## v1 → v2 变化

- 取消角色合同、九字段规则块、规则索引、产物登记表、三车道与复杂度/Profile 评估。
- 哈希、身份、时间戳、指纹全部由脚本计算；账本行、工单字段、进度视图不再手写。
- 阶段保留实现、审查、提交，其中提交是脚本动作，不再是角色。
- 取消用户面输出格式、方案模板、读取阶梯、步数自报等表达习惯类规则。
- v1 的 36 条规则块与 4 份角色合同逐条给出唯一去向，见 [`MAPPING.md`](MAPPING.md)。

## 包内文件

- `SKILL.md` —— Agent 执行手册（初始化、工作流程、v1 → v2 升级、v2 → v2 日常更新、停止条件）
- `SPEC.md` —— v2 一页契约
- `MAPPING.md` —— v1 → v2 承接对照表
- `PILOT.md` —— 3 个真实任务试跑记录与指标
- `bin/agent-up` —— 单文件 CLI（无第三方依赖）
- `templates/` —— 安装模板：`AGENTS.md`、`rules.md`、`project.md`
- `CHANGELOG.md` / `LICENSE`（MIT）

## 边界

- 支持的平台：POSIX（Linux/macOS），需要 `git` 与 `sh`；原生 Windows 不支持（入口会干净退出 2）；`--help`/`help` 不依赖运行环境。
- CLI 不创建子代理或子进程；子代理由宿主调度，主会话把 `handoff` 文本交给子代理执行。
- 不生成业务代码、不做产品决策、不覆盖已存在的项目文件；未知事实只标 `【待定】`。
- 不推送、不部署；`commit` 只做白名单内的本地提交。
- `--by` 是执行者自我声明的标签（审查门禁会拒绝与实现者同名），不是密码学身份证明。
- 试跑实测（见 `PILOT.md`）：3/3 真实任务完成，模型手写机器字段 0，单任务读取 1488–1522 字符。

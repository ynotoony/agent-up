# agent-up v2 契约（一页）

**目标形态**：文件 = 留痕（工单/账本/视图）；脚本 = 机制（状态流转、哈希、白名单、追加、生成、校验）；规则 = 只有机器判不了的判断契约。没有第四层。

## 底线规则（仅 5 条，见 `rules.md`）

1. 语义变化与新产物先经用户授权；授权范围内的机械写入不再重问。
2. 不编造事实：未知写 `【待定：…】` 并向用户确认。
3. 权威冲突时停下：报双方、给选项、等裁决。
4. 不删除、不覆盖他人内容；破坏性操作须单独授权。
5. 完成 = 脚本落下验证记录与独立审查通过；审查者不得是实现者。

## 命令表

目标仓内统一以 `.agent-up/agent-up <command>` 调用（`init` 自动安装该可执行副本）。

| 命令 | 作用 | 状态流转 / 产物 |
| --- | --- | --- |
| `.agent-up/agent-up init [--target DIR]` | 播种 `AGENTS.md`、`rules.md`、`project.md`，安装 CLI 到 `.agent-up/agent-up`、复制模板到 `.agent-up/templates/` 并写入 `.agent-up/.gitignore`（忽略 `state.lock`）（CLI/模板缺失复制、相同跳过、不同保留不覆盖）；目标含 v1 标记时拒绝写入并指向 `upgrade --migrate-v2` | 幂等；`--target` 可用已安装副本执行 |
| `.agent-up/agent-up open <id> --goal --why [--scope ...] --accept --verify [--record-only]` | 建工单（AC1..ACn，UTC 时间）；普通工单要求非空 scope；`--record-only` 可省略 scope（默认 `[]`）并禁止产品改动 | → proposed；工单 JSON + 事件 |
| `.agent-up/agent-up authorize <id> --by --note` | 记录用户授权 | proposed → authorized |
| `.agent-up/agent-up start <id> --by [--no-worktree]` | 记录实现者；非 record-only 默认在主仓 `.worktrees/<id>` 创建/复用 worktree（`ticket/<id>` 分支，`.git/info/exclude` 忽略 `.worktrees/`）并写入工单 `worktree`；`--no-worktree` 或 record-only 保持单工作树 | authorized → in_progress |
| `.agent-up/agent-up verify <id> --by` | `--by` 必须等于工单 `implementer`；在票 worktree（无 worktree 则主工作树）`sh -c` 逐条跑验证命令（独立进程组，记退出码/输出 sha256/产品树指纹）；`AGENT_UP_VERIFY_TIMEOUT` 正数秒默认 600，非法值 exit 2；超时杀进程组并记 `timed_out: true`、`exit_code: 124`、`ok: false` | 全 0 → review_ready；否则保持 in_progress，exit 1 |
| `.agent-up/agent-up review <id> --by --verdict pass\|fail [--finding]` | 独立审查；pass 要求产品树指纹匹配、审查者≠实现者、改动全在 scope（改名计旧+新路径）；record-only 要求 v2 记录路径外无改动 | → review_pass / review_fail |
| `.agent-up/agent-up commit <id> --message [--keep-worktree]` | 校验 review_pass、产品树指纹一致、scope 白名单；在票 worktree 做白名单产品提交（临时索引，支持改名/删除）并合入 main（优先 ff，main 已前进则 no-ff；冲突 abort 并把工作树变更回滚为未提交后 `decision-required`），随后在主工作树做记录提交并纳入全部 `facts/tickets/*.json` 及事件/进度；record-only 要求无产品改动并生成同树空提交；默认移除已合入的票 worktree 并用 `git branch -d` 删除票分支（`--keep-worktree` 两者都保留） | → done；记录提交 `chore(records): <id>` |
| `.agent-up/agent-up scope <id> --add PATH[,PATH...] --remove PATH[,PATH...] --why TEXT --by NAME` | 在 scope 增删路径（可重复/逗号，归一化并拒绝绝对/`..`；删除不存在或结果为空即拒；仅 proposed/authorized/in_progress/review_ready/review_fail；blocked 须先 unblock；review_pass/done/cancelled/未知拒绝；不改状态） | 保存工单并追加 `scope_changed` 事件 |
| `.agent-up/agent-up block <id> --reason TEXT --by NAME` | 阻塞工单（允许 proposed..review_pass），记录 `blocked_from` | → blocked；追加 `blocked` 事件；阻塞期间后续状态命令拒绝 |
| `.agent-up/agent-up unblock <id> --by NAME` | 从 blocked 恢复 `blocked_from` 并移除该键；缺失/非法即报错 | → 原状态；追加 `unblocked` 事件 |
| `.agent-up/agent-up cancel <id> --reason TEXT --by NAME` | 取消非终态工单（含 blocked；拒绝 done/cancelled），清除 `blocked_from` | → cancelled 终态；追加 `cancelled` 事件；后续命令拒绝 |
| `.agent-up/agent-up brief [--json]` | 只读接手简报：分支、git status、活跃工单（含 worktree 路径，done/cancelled 不算活跃）、末条验证、下一步 | 只读输出 |
| `.agent-up/agent-up next <id>` | 只读，按状态给出唯一一条下一步命令；done/cancelled 输出 `none`；活跃票 worktree 缺失/分支不符时返回 decision-required | 不一致时 exit 1 decision-required |
| `.agent-up/agent-up handoff <id> --stage implementation\|review --by <label>` | 只读派发：从工单输出确定性文本（主仓/CLI 绝对路径、票 worktree/分支、goal/why/scope/acceptance/verification、阶段指令与停止条件）；implementation 允许 authorized/in_progress/review_fail 且已有 implementer 时 label 必须一致；review 允许 review_ready 且 label≠implementer；不写文件或事件 | 状态/label/worktree 不符时 exit 1 decision-required |
| `.agent-up/agent-up doctor [--check]` | 报告环境（`git` 版本、`sh`、git 身份 `user.name`/`user.email`、仓库可写）；校验工单形状/状态一致（接受 cancelled、拒绝非 blocked 上的 `blocked_from` 与 cancelled 上的 commit 记录、按 `blocked_from` 应用原状态不变量、record_only 要求 commit paths 为空、验证记录接受可选 `timed_out` 布尔、`worktree` 字段形状与活跃票 worktree 路径/分支有效）、事件哈希链（首个断裂行）、每票最新事件 `ticket_hash`、事件引用但缺失的工单记录（missing ticket）、`done` 提交 sha/消息/`diff-tree` 路径集（record_only 实际路径集必须为空）与进度新鲜度 | 有问题/环境异常 exit 1 |
| `agent-up upgrade --migrate-v2 [--target DIR] [--retire-project] [--confirm]` | 显式迁移存量 v1：检测 v1 治理并报告；默认 dry-run 不写（也做冲突预检并报告 `project/`）；`--confirm` 在任何写入前做全量退役目的地冲突预检（任一目标已存在则 exit 1 且目标树零写入），分步移动 v1 路径并在失败时回滚已移项；备份差异文件（含 `.agent-up/templates/`）后安装 v2 `AGENTS.md`/`rules.md`/CLI，`project.md`/`.agent-up/.gitignore` 仅缺失时创建（不同内容不覆盖）；v1 治理路径（`rules/`、`facts/requirements/`、`facts/project/`、`facts/README.md`、`.zcode/`、`.githooks/`、`delivery.rules`）原样移到 `retired/v1/<同路径>` 并生成 README（不删除；`.githooks` 移动时提示 unset `core.hooksPath`）；v1 seed `project/`（`project/README.md` 或 `project/rules.md`）默认保留并提示 `--retire-project`，加 flag 才移入 `retired/v1/project` | 缺 `--migrate-v2` exit 2；已迁移幂等 |
| `.agent-up/agent-up help` | 用法 | — |

## 工单状态机与字段

`proposed → authorized → in_progress → (verify 失败循环) → review_ready → review_pass → done`；`review_ready → review_fail → verify …`；任一可阻塞状态可 `blocked`（保留 `blocked_from`，`unblock` 恢复）。状态词表：`proposed/authorized/in_progress/review_ready/review_pass/review_fail/done/blocked/cancelled`。`done` 与 `cancelled` 为终态；`cancel` 可从任意非终态（含 `blocked`）进入 `cancelled` 并清除 `blocked_from`。

工单 `facts/tickets/<id>.json` 仅含必填字段 `id, goal, why, scope[], acceptance[{id,text}], verification[], status, created_at, authorization, implementer, records{verifications[],review,commit}`，以及可选字段 `blocked_from`（仅 `blocked` 状态允许，值为阻塞前状态，且 `blocked` 工单须同时满足该 `blocked_from` 状态的全部一致性不变量）、`record_only`（布尔；为 true 时允许空 `scope`、禁止产品改动，且 `review_pass`/`done` 的 `records.commit.paths` 必须为空、实际提交 `diff-tree` 路径集必须为空，不得带 `worktree`）与 `worktree`（`{path,branch,base_sha}`，由 `start` 在非 record-only 票上写入；`proposed`/`authorized` 不得带；活跃票在 `doctor` 校验路径为有效 git worktree 且分支匹配）。记录根固定为主工作树：`facts/`、事件账本、进度视图与 `.agent-up/state.lock` 只写主根；产品根为票 worktree（无 `worktree` 的票为主根），验证、指纹、scope 与产品提交针对产品根，合入 main 后记录提交在主根。`cancelled` 不得携带 `records.commit` 或 `blocked_from`，其余中止前记录允许保留；`done`/`cancelled` 为终态。时间戳 UTC 秒级。事件账本 `facts/events.jsonl` 只追加，每行是哈希链：`seq`（1 起连续）、`prev`（上一行完整规范 JSON 的 sha256，首行为 64 个 0）、`hash`（去掉 `hash` 字段后的事件对象规范 JSON 的 sha256），状态变更/scope/block/unblock/cancel 事件另含保存后工单的 `ticket_hash`；进度 `facts/progress.md` 由脚本生成。所有状态写入只经 CLI（按构造单写；目标仓内为 `.agent-up/agent-up`）。状态变更命令（open/authorize/start/verify/review/commit/scope/block/unblock/cancel/init/upgrade confirm）持有 `<repo>/.agent-up/state.lock` 的 `flock` 互斥锁（短暂重试，超时干净报错并注明持锁者；`state.lock` 由 `.agent-up/.gitignore` 忽略）；仓库命令与 `doctor` 做环境预检（`git --version`、`sh`、目录可写、git 身份 `user.name`/`user.email` 非空），`git` 缺失时干净退出 2 而非异常栈；仅支持 POSIX（Linux/macOS）+ `git` + `sh`，原生 Windows 或缺失 `sh` 时入口干净退出 2（`help`/`--help` 可用），`doctor` 报告对应环境问题并退出 1。验证记录可选择带 `timed_out` 布尔；超时命令失败记录 `ok: false`、`exit_code: 124`。指纹 = 对 `git status --porcelain -z -uall` 的路径按其内容 sha256（删除记 `deleted`）排序哈希；仅排除 v2 记录路径 `facts/tickets/`、`facts/events.jsonl`、`facts/progress.md` 与内部锁文件 `.agent-up/state.lock`（改名同时计旧路径与新路径），`facts/` 下其他文件照常参与 scope 检查；票 worktree 位于 `.worktrees/<id>`（由 `git common dir` 的 `info/exclude` 忽略，不污染主工作树）。`init` 输出尾部提示先提交种子文件：`git add AGENTS.md rules.md project.md .agent-up && git commit -m "chore(agent-up): init"`。

## 禁止清单

- 不设 Triage / Commit 角色合同（角色仅实现者与独立审查者）。
- 不设九字段规则块、规则索引/机制登记/负例台账。
- 不设 `artifacts.yaml` 产物登记表。
- 不设复杂度 / Profile / 三车道 / C0–C3 派发选型。
- 不设 v1 worktree 备料单 / sparse-checkout 栅栏 / `delivery.rules`；worktree 只由 CLI 按票创建并合入。
- 不设 v1 派发合同 schema / prompt 模板 / worker-run 进程隔离；子代理派发文本由 `handoff` 从工单即时生成。
- 不把手写的收据/哈希/机器字段当证据（全部由脚本计算写入）。
- 不设用户面输出格式规则、方案五段格式、读取阶梯、步数自报。
- 不保留只服务于散文登记/规则块格式的检查；只留脚本行为与负例测试。

## 检查（`dev/tests/check-budget.sh`，非字符预算）

- 必须存在三个模板：`AGENTS.md.tmpl`、`rules.md.tmpl`、`project.md.tmpl`；多余模板文件不报错。
- `rules.md.tmpl` 必须恰为 5 条编号条目（五条底线；规则只减不增：新增一条先删一条并说明为何脚本管不了）。
- 模板不得含 v1 禁止词（`profile_reason`、`user_stories`、`R-CO-`、`三车道`、`dispatch-contract`、`artifacts.yaml`）、`#### R-` 规则块或角色合同语言。
- `SKILL.md` 只检查存在；字符数与模板字符数仅在 PASS 行报告，不设上限。

## 波闸

- 波 0/1（已完成）：契约 + 对照表 + 原型 CLI + 模板 + 测试 + 预算检查；仅新增 `agent-up/`。
- 波 2（已完成，见 `PILOT.md`）：3 个真实任务 × 新旧会话试跑——模型手写机器字段 0、读取 1488–1522 字符、3/3 完成且独立审查通过。
- 波 3：替换 `agent-up/` 与迁移；任一波达标前停止，不得靠加规则/加检查推进。

## 发布导出约束（非载荷脚本）

`dev/tools/export-payload.sh --ensure-v1-tag` 只在推送 v2 分支前、远端 tag `v1-final-public` 不存在、远端分支头存在且可识别为旧 v1 载荷（导出树根含 `references` 与 `scripts` 条目）且不等于当前导出头时创建 tag；已存在跳过，远端为空跳过。若 v2 已导出（远端头==导出头）或候选头无 v1 布局/不在本地对象库则 exit 1 拒绝且零远端写；此时手动回退：`git push public 8c479903ceb37f630abc68b01e48d8dc5f280055:refs/tags/v1-final-public`。不传 `--ensure-v1-tag` 时脚本行为不变（只推分支）；dry-run 只打印计划命令。

## 承接要求

`MAPPING.md` 必须为 v1 的 36 条规则块与 4 份角色合同逐行给出**唯一**去向：脚本门禁 / 底线条目 / 负例测试 / 明确退役（含一句理由）。没有去向的条目不得进入切换。

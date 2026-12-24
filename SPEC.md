# agent-up v2 契约（一页）

**目标形态**：文件 = 留痕（工单/账本/进度/日志）；脚本 = 机制（状态流转、哈希、提交、追加、生成、校验）；规则 = 仅机器判不了的 5 条底线。没有第四层。

## 底线规则（5 条，见 `rules.md`）

1. 语义变化与新产物先经用户授权；已有授权范围内的机械写入不再重问。
2. 不编造事实：未知如实标注（如 【待定：…】）并向用户确认。
3. 权威冲突时停下：报双方、给选项、等裁决。
4. 不删除、不覆盖他人内容；破坏性操作须单独授权。
5. 完成 = 脚本落下的验证记录与独立审查通过；审查者不得是实现者。

## 命令表

日常命令在目标仓内以 `.agent-up/agent-up <command>` 调用；`init` 与 `upgrade` 只通过技能包入口 `<skill>/bin/agent-up` 调用（模板只从技能包 `templates/` 读取，不安装到项目，也不内嵌进 CLI）。各命令完整选项以 `agent-up <cmd> --help` 与当前实现为准。

| 命令 | 契约要点 | 状态流转 / 事件 |
| --- | --- | --- |
| `init [--target DIR]` | 仅从技能包入口执行，模板读取自技能包 `templates/`；播种缺失的 `AGENTS.md`/`rules.md`/`project.md`，只安装 `.agent-up/agent-up` 与 `.agent-up/.gitignore`（`state.lock`），不写 `.agent-up/templates/`；已有文件不覆盖（CLI 不同则保留并提示）；目标含 v1 标记（`rules/core.md`、`rules/project.md`、`facts/requirements/tickets`）拒绝写入并指向技能包入口 upgrade；`init` 对存量 `.agent-up/templates/` 不删不改（提示可由 upgrade 清理或手动删） | 幂等；尾部提示先提交种子文件 |
| `open <id> --goal G --why W [--scope P ...] --accept A ... --verify C ... [--strict-scope] [--authorize NOTE] [--record-only]` | 建票（`--accept` 生成 `AC1..ACn`；`--scope` 可重复且支持逗号分隔、允许空 `[]`；id 匹配 `^[a-z0-9][a-z0-9-]+$`）；`--strict-scope` 写 `strict_scope: true`；`--authorize NOTE`（非空）直接落 `authorized` 并写 `authorization {by,at,note}`（`by` 取默认身份）；`--record-only` 为废弃兼容参数，忽略并 stderr 提示 | 默认 `proposed`（`opened`）；带 `--authorize` → `authorized`（`opened`+`authorized`，同一最终 `ticket_hash`） |
| `authorize <id> --note TEXT [--by NAME]` | 记录授权；`--by` 缺省取默认身份 | `proposed` → `authorized`（`authorized`） |
| `start <id> [--by NAME] [--no-worktree]` | 记录 `implementer`（`--by` 缺省取默认身份）；默认在主仓 `.worktrees/<id>` 创建/复用 `ticket/<id>` 分支 worktree 并写 `worktree {path,branch,base_sha}`；`--no-worktree` 用单工作树 | `authorized` → `in_progress`（`started`） |
| `verify <id> [--by NAME]` | 允许 `in_progress`/`review_ready`/`review_fail`/`review_pass`；`--by` 可选记录实际执行标签，不要求等于 implementer；在票 worktree（无则主树）逐条 `sh -c` 跑验证，跑测试不持锁，写记录时持锁重读工单（状态不再允许则冲突 exit 1 不写）；记录 `by/at/ok/exit_code/output_sha256/fingerprint/results/log_path`（超时另记 `timed_out: true`），完整日志写主仓 `facts/runs/<id>-<seq>.log`（0644）；`AGENT_UP_VERIFY_TIMEOUT` 正数秒默认 600，超时杀进程组记 `124`；失败时若 `records.review` 为 pass 则清为 `None`（历史留在 `review_history`） | 全过 → `review_ready`（exit 0）；有失败/超时 → `in_progress`（exit 1）；写 `verified` 事件 |
| `review <id> --by NAME --verdict pass\|fail [--finding F ...]` | 允许 `in_progress`/`review_ready`/`review_fail`/`review_pass`；`--by` 必填非空且 ≠ `implementer`；pass 要求当前产品树指纹有通过的 verify，`strict_scope` 票还要求无越界改动；fail 不要求 verify；越界在非严格票 stderr warning 并写入 `out_of_scope`；更新 `records.review` 并追加 `records.review_history` | pass → `review_pass` / fail → `review_fail`（`reviewed`） |
| `commit <id> --message M [--keep-worktree]` | 要求 `review_pass`、当前 `records.review` 为 pass 且 `diff_sha` 等于当前指纹、当前指纹有通过验证；`strict_scope` 票硬拒越界，非严格 warning 并记 `out_of_scope`；在票 worktree 提交产品改动并合入 main（冲突 abort、恢复改动并 `decision-required`），无产品改动生成同树空提交（`paths: []`）；在主树生成记录提交 `chore(records): <id>`（含全部工单、事件、进度、存在的 `facts/runs`），默认移除 worktree 并删票分支 | `review_pass` → `done`（`committed`）；`records.commit` 写 `sha/at/message/paths/out_of_scope` 等 |
| `scope <id> [--add P ...] [--remove P ...] --why W [--by NAME]` | 允许所有非终态（含 `blocked`）；`--why` 非空，至少一个非空 `--add`/`--remove`，支持逗号分隔；删除不存在路径即拒；非严格可删到 `[]`，strict 票拒绝删空；不改状态 | 状态不变（`scope_changed`） |
| `edit <id> [--goal G] [--why W] [--accept A ...] [--verify C ...] [--scope P ...] [--by NAME]` | 非终态工单至少改一项；`--accept` 重建 AC 编号，`--verify` 任一项空白即拒，`--scope` 允许空；清空 `records.review`；`review_ready`/`review_fail`/`review_pass` → `in_progress`（`blocked` 且 `blocked_from` 为这些状态时改为 `in_progress`），`proposed`/`authorized` 不变；改后须过一致性校验 | 写 `edited` 事件（`fields`） |
| `note <id> --text TEXT [--by NAME]` | 非终态工单追加 `notes[{at,by,text}]`（`--text` strip 非空），不改状态与其他字段 | 状态不变（`noted`） |
| `block <id> --reason R [--by NAME]` | 允许 `proposed`..`review_pass`（`BLOCKABLE_STATUSES`），工单记录 `blocked_from`，`reason` 必填非空并写入 `blocked` 事件 | → `blocked`（`blocked`） |
| `unblock <id> [--by NAME]` | 从 `blocked` 恢复 `blocked_from` 并移除该键；缺失/非法 `blocked_from` 干净报错 | → 原状态（`unblocked`） |
| `cancel <id> --reason R [--by NAME]` | 非终态工单（含 `blocked`）取消，`--reason` 非空，清除 `blocked_from`，保留既有记录 | → `cancelled` 终态（`cancelled`） |
| `brief [--json]` | 只读接手简报：分支、工作区状态、活跃工单（含 worktree）、末次验证（失败有日志时含 `log_path`/`log_tail` 末 30 行）、下一步 | 只读 |
| `next <id>` | 只读给出下一步命令（首行）；`done`/`cancelled` 输出 `none`；建议重跑 verify 且末次失败带 `log_path` 时附日志路径与末 30 行；活跃票 worktree 缺失/分支不符时报 `decision-required`（exit 1） | 只读（异常 exit 1） |
| `handoff <id> --stage implementation\|review [--by NAME]` | 纯只读渲染子代理派发文本：只要工单存在且 JSON 可解析即输出，不限状态、不校验 label 与实现者异同、不做一致性拒绝，不写文件或事件；`--by` 默认取默认身份；“run start before editing”仅 `authorized` 出现 | 只读（id/文件/JSON 异常非零） |
| `doctor [--check]` | 检查环境（git、sh、可写性、git 身份）、全部历史与当前工单字段及状态一致性、账本哈希链与最新 `ticket_hash`、事件引用的工单存在性、活跃票 worktree、`done` 提交 sha/消息/`diff-tree` 路径集（含空提交）与 `progress.md` 新鲜度；不改写旧票补可选键 | 全部通过打印 `doctor: ok`，否则 exit 1（环境预检异常按环境错误码） |
| `upgrade --migrate-v2 [--target DIR] [--retire-project] [--overwrite-docs] [--confirm]` | 仅从技能包入口执行，模板读取自技能包 `templates/`；默认 dry-run 零写入（仍做冲突预检与计划报告），`--confirm` 才应用；默认 `AGENTS.md`/`rules.md`/`project.md` 已存在一律 `keep-existing`、缺失 `create`；`--overwrite-docs` 时 `AGENTS.md`/`rules.md` 恢复 `skip-identical` 或 `backup-write`；`.agent-up/agent-up`（源为当前执行脚本自身）始终按 `create`/`skip-identical`/`backup-write` 更新；不创建/更新 `.agent-up/templates/*`；存量 `.agent-up/templates/` 下三个标准模板普通文件（`AGENTS.md.tmpl`/`rules.md.tmpl`/`project.md.tmpl`，非符号链接，含本地修改过的）在 dry-run 中逐项报 `plan: backup-remove`，`--confirm` 时先备份到 `.agent-up/backup-v1/<UTC>/.agent-up/templates/` 再删除；陌生文件、子目录、符号链接与非标准目录形态保留（dry-run 报 `plan: keep-existing`），若清理后无保留项则报 `plan: remove-empty-dir` 并在执行时 `rmdir` 移除空目录（非空则保留目录并打印提示）；`.agent-up/.gitignore` 与 `retired/v1/README.md` 不覆盖已有不同内容；v1 治理路径移到 `retired/v1/`（冲突 exit 1 零写入，移动失败回滚），`project/` 默认保留、加 `--retire-project` 才移入 | 幂等；缺 `--migrate-v2` exit 2；写 `.agent-up/backup-v1/<UTC>/` 仅在发生备份时 |
| `help` / `--help` | 打印用法；`--help` 与 `help` 不受平台/仓库预检阻断 | 只读 |

## 工单字段与一致性契约

`facts/tickets/<id>.json` 位于主工作树，必填键：

- `id, goal, why, scope, acceptance, verification, status, created_at, authorization, implementer, records`。
- `scope` 为路径字符串列表（允许空 `[]`；路径归一化为仓内相对路径、拒绝绝对路径与 `..`）；`acceptance` 为非空 `{id,text}` 列表；`verification` 为非空命令字符串列表；`authorization` 为 `null` 或 `{by,at,note}`；`implementer` 为 `null` 或非空字符串。
- `records` 必含 `verifications[]`、`review`、`commit`，另可含 `review_history[]`。验证记录含 `by/at/ok/exit_code/output_sha256/fingerprint/results`，可选 `log_path`（非空相对路径）与 `timed_out`（为 `true` 时 `ok` 必须为 `false`）。review 含 `by/at/verdict/findings/base_sha/diff_sha`（新记录带 `out_of_scope` 列表），`review_history` 每项为含 `verdict/by/at` 的对象。commit 含非空 `sha` 等字段，`paths` 在无产品改动时为 `[]`。

可选键：`strict_scope`（布尔，true 时 review pass/commit 硬拒越 scope、`scope` 拒删空）、`worktree`（精确 `{path,branch,base_sha}`，`path` 为仓内相对路径、`base_sha` 为 40 位小写 hex；仅非 `proposed`/`authorized` 可带，活跃票 `doctor` 校验其 worktree 与分支有效）、`notes`（精确 `{at,by,text}` 非空字符串对象数组）、`blocked_from`（仅 `blocked` 状态允许且必须是 `BLOCKABLE_STATUSES` 之一）、`record_only`（历史遗留可选布尔键；CLI 不再写入，`true` 也不触发任何特殊规则）。历史工单不会为补可选键被改写。

状态词表：`proposed/authorized/in_progress/review_ready/review_fail/review_pass/blocked/done/cancelled`，其中 `done`/`cancelled` 为终态。主链 `proposed → authorized → in_progress → review_ready → review_pass → done`；`open --authorize` 直达 `authorized`；`review` 可从 `in_progress`/`review_ready`/`review_fail`/`review_pass` 进入 `review_pass` 或 `review_fail`。非 `blocked` 不得带 `blocked_from`；`blocked` 只校验 `blocked_from` 合法（不套原状态不变量）；`cancelled` 不得带 `blocked_from`、可保留既有 review/commit 记录。其余状态规则：`proposed` 无授权/实现者/验证/review/commit/worktree；`authorized` 有授权且无实现者/验证/review/commit/worktree；`in_progress` 有授权与实现者、无 commit 且无当前 pass review；`review_ready` 末次验证通过；`review_fail` 当前 review 为 fail；`review_pass` 当前 review 为 pass 且其 `diff_sha` 有通过验证；`done` 有匹配 pass review 的验证与有效 commit 记录。

## 机制与边界要点

- **双根与 worktree**：记录根固定为主工作树（`facts/`、事件账本、`progress.md`、验证日志与 `.agent-up/state.lock` 只写主根）；产品根为票 worktree（无 `worktree` 则主根），验证、指纹、scope 检查与产品提交针对产品根。`.worktrees/` 写入 git common dir 的 `info/exclude`；`commit` 默认合入 main、移除 worktree 并 `git branch -d` 删 `ticket/<id>` 分支，`--keep-worktree` 保留两者；合并冲突回滚工作树改动并提示 `decision-required`。
- **指纹与 scope**：产品树指纹基于 `git status --porcelain -z -uall` 路径及内容 sha256（删除记 `deleted`、改名同时计旧+新路径）排序哈希；排除 `facts/tickets/`、`facts/runs`（含目录）、`facts/events.jsonl`、`facts/progress.md` 与 `.agent-up/state.lock`。`facts/` 下其他文件照常参与指纹与 scope 判断。非严格票 review pass/commit 遇越界只 stderr warning 并在记录/事件写 `out_of_scope`；strict 票拒绝。
- **锁与并发**：`open/authorize/start/review/commit/scope/block/unblock/cancel/edit/note` 由入口统一持 `.agent-up/state.lock`（`fcntl` 互斥、重试超时干净报错），`init` 与 `upgrade --confirm` 在各自流程内持锁；`verify` 跑测试阶段不持锁，仅在锁内重读工单、写日志与记录、追加事件。锁文件由 `.agent-up/.gitignore` 忽略。
- **事件账本与进度**：`facts/events.jsonl` 只追加哈希链，每行含连续 `seq`、`prev`（上一行完整规范 JSON 的 sha256，首行为 64 个 `0`）、`hash`（去掉 `hash` 后规范 JSON 的 sha256）及保存后工单的 `ticket_hash`；`facts/progress.md` 由脚本生成。所有状态写入只经 CLI，不手改 `facts/`。
- **身份**：`--by` 是执行者自我声明标签而非密码学身份证明；除 `review --by` 必填且 ≠ implementer 外，多数命令 `--by` 可省略或空白，回退 `git config user.name`（空则 `agent`）；`verify` 记录实际执行标签。
- **预检与平台**：Python 3（POSIX 平台，仅标准库，锁使用 `fcntl`）+ `git` + `sh`，支持 Linux/macOS。仓库命令预检 git、sh、目标可写与 git 身份（`user.name`/`user.email` 非空）；缺 git/sh 或身份缺失干净退出 2（`doctor` 报环境问题并退出非零）。原生 Windows 或非 POSIX 不支持（exit 2），`help`/`--help` 可用。含 lone surrogate 的 argv 统一干净 exit 1 无 traceback、不写状态。参数与门禁细节以 `agent-up <cmd> --help` 与当前实现为准；`init` 输出尾部提示 `git add AGENTS.md rules.md project.md .agent-up && git commit -m "chore(agent-up): init"`。

## 禁止清单

- 不设 Triage / Commit 角色分工或额外派发角色；只有实现者与独立审查者标签，commit 是脚本动作。
- 不设九字段规则块、规则索引/机制登记/负例台账、`artifacts.yaml`、复杂度/Profile/三车道选型。
- 不设 v1 worktree 备料单 / sparse-checkout 栅栏 / `delivery.rules`；worktree 只由 CLI 按票创建并合入。
- 不设 v1 派发 schema / prompt 模板 / worker-run 进程隔离；`handoff` 从工单即时只读生成文本。
- 不把用户手写的收据/哈希/机器字段当证据；不设用户面输出格式、读取阶梯或步数自报规则。
- 不保留只服务于散文登记/模板字面的检查；只留结构存在性、五条底线计数与脚本行为/负例测试。

## 检查（`dev/tests/check-budget.sh`）

- 必须存在三个模板 `AGENTS.md.tmpl`、`rules.md.tmpl`、`project.md` 对应 `.tmpl` 文件与包根 `SKILL.md`；多余模板文件不报错。
- 包根顶层成员白名单：`SKILL.md`、`README.md`、`SPEC.md`、`CHANGELOG.md`、`LICENSE`、`bin/`、`templates/`（检查忽略本机 `.DS_Store`），其余顶层条目报错。
- `rules.md.tmpl` 必须恰为 5 条编号条目；`AGENTS.md.tmpl` 约定保持 ≤20 行（模板精简约定，非字符上限门禁）。
- 不做禁止词、规则块标题或措辞 grep 检查；字符数只在 PASS 汇总行报告，不设上限。

## 历史承接资料（非载荷）

- v1 → v2 逐条承接对照（`MAPPING.md`）与早期试点记录（`PILOT.md`）为历史维护资料，存于维护仓 `dev/docs/` 下，不随公开包分发。

## 发布导出约束（非载荷脚本）

`dev/tools/export-payload.sh --ensure-v1-tag` 只在推送 v2 分支前、远端 tag `v1-final-public` 不存在、远端分支头存在且可识别为旧 v1 载荷（导出树根含 `references` 与 `scripts` 条目）且不等于当前导出头时创建 tag；已存在跳过，远端为空跳过。若 v2 已导出（远端头==导出头）或候选头无 v1 布局/不在本地对象库则 exit 1 拒绝且零远端写；此时手动回退：`git push public 8c479903ceb37f630abc68b01e48d8dc5f280055:refs/tags/v1-final-public`。不传 `--ensure-v1-tag` 时脚本行为不变（只推分支）；dry-run 只打印计划命令。公开载荷只取 `agent-up/` 子树；本仓 `dev/`（测试、`check-budget.sh`、`sync-local.sh`、`export-payload.sh`）不随公开包分发。本仓维护者改 `agent-up/bin/agent-up` 后运行 `sh dev/tools/sync-local.sh` 同步 `.agent-up/agent-up` 安装副本，不手改副本；模板只保留在 `agent-up/templates/`。

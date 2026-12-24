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
| `open <id> --goal G --why W [--scope P ...] [--after ID[,ID...] ...] --accept A ... --verify C ... [--strict-scope] [--authorize NOTE] [--record-only]` | 建票（`--accept` 生成 `AC1..ACn`；`--scope` 可重复且支持逗号分隔、允许空 `[]`；id 匹配 `^[a-z0-9][a-z0-9-]+$`；`--after` 可重复/逗号分隔，写入可选 `depends_on`，校验 id 合法、不含自身、目标票存在且 DFS 无环）；与其他非终态票非空 `scope` 按路径段边界重叠时 stderr `warning` 不阻断并在 `opened` 事件写可选 `scope_overlaps`；`--strict-scope` 写 `strict_scope: true`；`--authorize NOTE`（非空）直接落 `authorized` 并写 `authorization {by,at,note}`（`by` 取默认身份）；`--record-only` 为废弃兼容参数，忽略并 stderr 提示 | 默认 `proposed`（`opened`）；带 `--authorize` → `authorized`（`opened`+`authorized`，同一最终 `ticket_hash`） |
| `authorize <id> --note TEXT [--by NAME]` | 记录授权；`--by` 缺省取默认身份 | `proposed` → `authorized`（`authorized`） |
| `start <id> [--by NAME] [--no-worktree] [--ignore-deps]` | 默认拒绝未满足依赖（`depends_on` 目标票缺失或状态非 `done`，stderr 列出 `<id> (<status>)`，零写入 exit 1）；`--ignore-deps` 仅豁免依赖检查并 stderr warning、`started` 事件写 `unmet_dependencies`（id 列表），不改变 `authorized` 状态等其他门禁；与其他非终态票非空 `scope` 路径段边界重叠时 stderr warning 并在 `started` 事件写可选 `scope_overlaps`（不阻断）；记录 `implementer`（`--by` 缺省取默认身份）；默认在主仓 `.worktrees/<id>` 创建/复用 `ticket/<id>` 分支 worktree 并写 `worktree {path,branch,base_sha}`（主工作树处于命名分支时另写 `target_branch` 为该分支名）；`--no-worktree` 用单工作树 | `authorized` → `in_progress`（`started`） |
| `verify <id> [--by NAME]` | 允许 `in_progress`/`review_ready`/`review_fail`/`review_pass`；`--by` 可选记录实际执行标签，不要求等于 implementer；在票 worktree（无则主树）逐条 `sh -c` 跑验证，跑测试不持锁，写记录时持锁重读工单（状态不再允许则冲突 exit 1 不写）；记录 `by/at/ok/exit_code/output_sha256/fingerprint/results/log_path`（超时另记 `timed_out: true`；若 verify 前后产品树双指纹不一致，验证记录与 `verified` 事件另带 `tree_changed_during_verify: true`，stderr 列出变化路径并注明测试副作用或外部编辑 `test side effects or external edits`，`fingerprint` 记跑后指纹，exit code/ok 仍按测试结果），完整日志写主仓 `facts/runs/<id>-<seq>.log`（0644）；`AGENT_UP_VERIFY_TIMEOUT` 正数秒默认 600，超时杀进程组记 `124`；失败时若 `records.review` 为 pass 则清为 `None`（历史留在 `review_history`） | 全过 → `review_ready`（exit 0）；有失败/超时 → `in_progress`（exit 1）；写 `verified` 事件 |
| `review <id> --by NAME --verdict pass\|fail [--finding F ...]` | 允许 `in_progress`/`review_ready`/`review_fail`/`review_pass`；`--by` 必填非空且 ≠ `implementer`；pass 要求当前产品树指纹有通过的 verify（命中带 `tree_changed_during_verify: true` 的验证记录时 stderr warning 提醒但不拒绝），`strict_scope` 票还要求无越界改动；fail 不要求 verify；越界在非严格票 stderr warning 并写入 `out_of_scope`；更新 `records.review` 并追加 `records.review_history` | pass → `review_pass` / fail → `review_fail`（`reviewed`） |
| `commit <id> --message M [--keep-worktree]` | 常规路径要求 `review_pass`、当前 `records.review` 为 pass 且 `diff_sha` 等于当前指纹、当前指纹有通过验证；`strict_scope` 票硬拒越界，非严格 warning 并记 `out_of_scope`；命中带 `tree_changed_during_verify: true` 的通过验证时 stderr warning 提醒但不拒绝；worktree 票合并前零写入预检：目标分支取 `worktree.target_branch`（老票缺字段按 `main`→`master`→当前非 detached 分支回退并 stderr 提示），主工作树当前分支须等于目标分支、无 `MERGE_HEAD`、主工作树无非豁免脏改动（豁免 `is_facts` 与 `.agent-up/state.lock`，单工作树 `--no-worktree` 不套主树干净/分支相等检查但仍查 `MERGE_HEAD`），不满足 exit 1 零写入；产品提交（`paths` 非空）或同树空提交统一先在 `prod_root` 生成，再在主工作树向目标分支合并一次（按祖先关系：票分支已包含于目标则跳过，目标 HEAD 为票分支祖先则 `--ff-only`，分叉则 `--no-ff`）；merge 失败仅 abort 本次新产生的 `MERGE_HEAD` 并对 `prod_root` 分支 `reset --soft` 恢复原提交前指针（产品改动回到未提交态、指纹与 `review_pass` 不变），报错 `decision-required`/`merge conflict` 附重试指引；空提交落在票分支，`records.commit.sha` 为其 sha；随后在主树生成记录提交 `chore(records): <id>`（含全部工单、事件、进度、存在的 `facts/runs`，暂存树与 HEAD 相同则跳过重复提交），默认移除 worktree 并删已合入票分支（`--keep-worktree` 保留）。已 `done` 且 `records.commit.sha` 已写入但 records 未提交的票重跑 `commit`：不重复做产品提交、不发新 `committed` 事件，幂等补记录提交（无差异则跳过）并清理残留 worktree/分支 | `review_pass` → `done`（`committed`）；恢复路径保持 `done`；`records.commit` 写 `sha/at/message/paths/out_of_scope` 等 |
| `scope <id> [--add P ...] [--remove P ...] --why W [--by NAME]` | 允许所有非终态（含 `blocked`）；`--why` 非空，至少一个非空 `--add`/`--remove`，支持逗号分隔；删除不存在路径即拒；非严格可删到 `[]`，strict 票拒绝删空；不改状态 | 状态不变（`scope_changed`） |
| `edit <id> [--goal G] [--why W] [--accept A ...] [--verify C ...] [--scope P ...] [--after ID[,ID...] ...] [--clear-after] [--by NAME]` | 非终态工单至少改一项；`--after`（可重复/逗号分隔，校验存在/非自身/DFS 无环）与 `--clear-after` 互斥（同传 exit 1）；仅改 `depends_on`（`--after` 或 `--clear-after`）时保留当前 `records.review` 与 `status`（不动 `blocked_from`），`edited` 事件 `fields` 含 `depends_on`；与 `goal`/`why`/`accept`/`verify`/`scope` 同改时才走原回退逻辑（清空 `records.review`、`review_ready`/`review_fail`/`review_pass` → `in_progress`，`blocked` 对应 `blocked_from` 改为 `in_progress`，`proposed`/`authorized` 不变），`--clear-after` 移除 `depends_on` 键；`--accept` 重建 AC 编号，`--verify` 任一项空白即拒，`--scope` 允许空；改后须过一致性校验 | 写 `edited` 事件（`fields`） |
| `note <id> --text TEXT [--by NAME]` | 非终态工单追加 `notes[{at,by,text}]`（`--text` strip 非空），不改状态与其他字段 | 状态不变（`noted`） |
| `block <id> --reason R [--by NAME]` | 允许 `proposed`..`review_pass`（`BLOCKABLE_STATUSES`），工单记录 `blocked_from`，`reason` 必填非空并写入 `blocked` 事件 | → `blocked`（`blocked`） |
| `unblock <id> [--by NAME]` | 从 `blocked` 恢复 `blocked_from` 并移除该键；缺失/非法 `blocked_from` 干净报错 | → 原状态（`unblocked`） |
| `cancel <id> --reason R [--by NAME]` | 非终态工单（含 `blocked`）取消，`--reason` 非空，清除 `blocked_from`，保留既有记录；状态逻辑不变，若工单仍有 `worktree` 且目录仍存在则输出 `clean` 清理提示 | → `cancelled` 终态（`cancelled`） |
| `clean [<id>]` | 清理 worktree/分支但保留工单 `worktree` 元数据、不写工单或事件账本：仅当 worktree status 完全干净（`--porcelain -uall` 无输出）且待删提交（分支 tip，或分支缺失时的 worktree HEAD）已合入 `target_branch`（老票回退 `fallback_target_branch`）或 `tip == base_sha` 时才用非 force 的 `git worktree remove` 与 `git branch -d` 移除，否则绝不强删；允许状态仅限 `done`/`cancelled`（`clean <id>` 对其他状态拒绝 exit 1；不带 `id` 时遍历全部 `done`/`cancelled` 票清理可清残留，跳过项 stderr 说明原因，整体幂等 exit 0）；已清理项重复执行幂等 exit 0；注册于 parser/handlers/`run_cli` 状态锁列表/`PLATFORM_HELP_TEXT` | 只改 git worktree/分支（工单状态不变、无新事件） |
| `brief [--json]` | 只读接手简报：分支、工作区状态、活跃工单（含 worktree、`review_findings` 列表与 `unmet_dependencies` 列表，文本含 `unmet dependencies:` 明细，文本在有 findings 时列出 `review_findings:` 明细）、末次验证（失败有日志时含 `log_path`/`log_tail` 末 30 行）、下一步 | 只读 |
| `next <id>` | 只读给出下一步命令（首行）；`done`/`cancelled` 输出 `none`；`review_fail` 时首行命令不变并紧随输出 `review findings:` 列表（在日志尾块之前）；有未满足依赖时展示 `unmet dependencies:` 列表（首行命令不变，在 review findings 之后、日志尾块之前）；建议重跑 verify 且末次失败带 `log_path` 时附日志路径与末 30 行；活跃票 worktree 缺失/分支不符时报 `decision-required`（exit 1） | 只读（异常 exit 1） |
| `handoff <id> --stage implementation\|review [--by NAME]` | 纯只读渲染子代理派发文本：只要工单存在且 JSON 可解析即输出，不限状态、不校验 label 与实现者异同、不做一致性拒绝，不写文件或事件；`--by` 默认取默认身份；“run start before editing”仅 `authorized` 出现；`authorized` 状态 `worktree` 与 `product_root` 均展示绝对路径 `.worktrees/<id>`；`--stage review` 另含 `ac-coverage:` 逐条 AC 勾选清单、`verification-last-exit-codes:` 验证命令与末次 `results` `exit_code` 对照、`tree-change:`（末次 `tree_changed_during_verify`、当前指纹与末次验证指纹比较及树变更提示）；`--stage implementation` 在 `review_fail` 时输出 `review-findings:` 清单；有未满足依赖时输出 `unmet dependencies:` 列表，且 `start` 指令始终不含 `--ignore-deps` | 只读（id/文件/JSON 异常非零） |
| `doctor [--check]` | 检查环境（git、sh、可写性、git 身份）、全部历史与当前工单字段及状态一致性、账本全链哈希（`verify_event_chain`）与最新 `ticket_hash`、事件引用的工单存在性、活跃票 worktree、`done` 提交 sha/消息/`diff-tree` 路径集（含空提交）与 `progress.md` 新鲜度；不改写旧票补可选键；额外**仅**对无票孤儿 `.worktrees/<dir>`（忽略点开头条目如 `.DS_Store`）、无票 `ticket/*` 分支及 `cancelled` 票的残留 worktree 目录/分支输出 `warning:` 到 stderr | 无其他问题时即使存在上述孤儿/cancelled 残留 warning 仍 exit 0 且 stdout 为 `doctor: ok`；`--keep-worktree` 的 `done` 票不报 warning；其他检查失败 exit 1 |
| `upgrade --migrate-v2 [--target DIR] [--retire-project] [--overwrite-docs] [--diff-docs] [--confirm]` | 仅从技能包入口执行，模板读取自技能包 `templates/`；默认 dry-run 零写入（仍做冲突预检与计划报告），`--confirm` 才应用；默认 `AGENTS.md`/`rules.md`/`project.md` 已存在一律 `keep-existing`、缺失 `create`；`--overwrite-docs` 时 `AGENTS.md`/`rules.md` 恢复 `skip-identical` 或 `backup-write`；`.agent-up/agent-up`（源为当前执行脚本自身）始终按 `create`/`skip-identical`/`backup-write` 更新；不创建/更新 `.agent-up/templates/*`；存量 `.agent-up/templates/` 下三个标准模板普通文件（`AGENTS.md.tmpl`/`rules.md.tmpl`/`project.md.tmpl`，非符号链接，含本地修改过的）在 dry-run 中逐项报 `plan: backup-remove`，`--confirm` 时先备份到 `.agent-up/backup-v1/<UTC>/.agent-up/templates/` 再删除；陌生文件、子目录、符号链接与非标准目录形态保留（dry-run 报 `plan: keep-existing`），若清理后无保留项则报 `plan: remove-empty-dir` 并在执行时 `rmdir` 移除空目录（非空则保留目录并打印提示）；`.agent-up/.gitignore` 与 `retired/v1/README.md` 不覆盖已有不同内容；v1 治理路径移到 `retired/v1/`（冲突 exit 1 零写入，移动失败回滚），`project/` 默认保留、加 `--retire-project` 才移入；`AGENTS.md`/`rules.md`/`project.md` 为 `keep-existing` 且与模板不同时 dry-run 报告 `+A/-B` 行数统计（`plan: docs-diff <rel> +A/-B`，`local→template` 方向：+ 为模板相对本地新增行、- 为本地行被替换/删除数，不含 `---`/`+++` 文件头，内容行以 `---`/`++` 开头同样计数），`--diff-docs` 额外输出 local→template unified diff（`--- local/<rel>`/`+++ template/<rel>` 标明方向，每文件 diff 超 200 行截断并注明总 diff 行数）；`--confirm` 默认不打印 diff，仅显式 `--diff-docs` 时打印；`project.md` 始终只展示差异不被覆盖，dry-run 零写入 | 幂等；缺 `--migrate-v2` exit 2；写 `.agent-up/backup-v1/<UTC>/` 仅在发生备份时 |
| `help` / `--help` | 打印用法；`--help` 与 `help` 不受平台/仓库预检阻断 | 只读 |

## 工单字段与一致性契约

`facts/tickets/<id>.json` 位于主工作树，必填键：

- `id, goal, why, scope, acceptance, verification, status, created_at, authorization, implementer, records`。
- `scope` 为路径字符串列表（允许空 `[]`；路径归一化为仓内相对路径、拒绝绝对路径与 `..`）；`acceptance` 为非空 `{id,text}` 列表；`verification` 为非空命令字符串列表；`authorization` 为 `null` 或 `{by,at,note}`；`implementer` 为 `null` 或非空字符串。
- `records` 必含 `verifications[]`、`review`、`commit`，另可含 `review_history[]`。验证记录含 `by/at/ok/exit_code/output_sha256/fingerprint/results`，可选 `log_path`（非空相对路径）、`timed_out`（为 `true` 时 `ok` 必须为 `false`）与 `tree_changed_during_verify`（布尔，表示 verify 前后产品树指纹不一致）。review 含 `by/at/verdict/findings/base_sha/diff_sha`（新记录带 `out_of_scope` 列表），`review_history` 每项为含 `verdict/by/at` 的对象。commit 含非空 `sha` 等字段，`paths` 在无产品改动时为 `[]`。

可选键：`strict_scope`（布尔，true 时 review pass/commit 硬拒越 scope、`scope` 拒删空）、`worktree`（必填 `{path,branch,base_sha}` 加可选非空 `target_branch`；`path` 为仓内相对路径、`base_sha` 为 40 位小写 hex；仅非 `proposed`/`authorized` 可带，活跃票 `doctor` 校验其 worktree 与分支有效）、`notes`（精确 `{at,by,text}` 非空字符串对象数组）、`depends_on`（字符串列表：每项为合法 `ID_RE` id、唯一、不含自身，允许 `[]`；`open`/`edit --after` 另校验存在与 DFS 无环）、`blocked_from`（仅 `blocked` 状态允许且必须是 `BLOCKABLE_STATUSES` 之一）、`record_only`（历史遗留可选布尔键；CLI 不再写入，`true` 也不触发任何特殊规则）。历史工单不会为补可选键被改写。

状态词表：`proposed/authorized/in_progress/review_ready/review_fail/review_pass/blocked/done/cancelled`，其中 `done`/`cancelled` 为终态。主链 `proposed → authorized → in_progress → review_ready → review_pass → done`；`open --authorize` 直达 `authorized`；`review` 可从 `in_progress`/`review_ready`/`review_fail`/`review_pass` 进入 `review_pass` 或 `review_fail`。非 `blocked` 不得带 `blocked_from`；`blocked` 只校验 `blocked_from` 合法（不套原状态不变量）；`cancelled` 不得带 `blocked_from`、可保留既有 review/commit 记录。其余状态规则：`proposed` 无授权/实现者/验证/review/commit/worktree；`authorized` 有授权且无实现者/验证/review/commit/worktree；`in_progress` 有授权与实现者、无 commit 且无当前 pass review；`review_ready` 末次验证通过；`review_fail` 当前 review 为 fail；`review_pass` 当前 review 为 pass 且其 `diff_sha` 有通过验证；`done` 有匹配 pass review 的验证与有效 commit 记录。

## 机制与边界要点

- **双根与 worktree**：记录根固定为主工作树（`facts/`、事件账本、`progress.md`、验证日志与 `.agent-up/state.lock` 只写主根）；产品根为票 worktree（无 `worktree` 则主根），验证、指纹、scope 检查与产品提交针对产品根。`.worktrees/` 写入 git common dir 的 `info/exclude`；`commit` 把票分支产品/空提交按祖先关系（跳过/ff-only/no-ff）合入 `worktree.target_branch`（老票回退 main→master→当前非 detached），随后移除 worktree 并 `git branch -d` 删 `ticket/<id>` 分支，`--keep-worktree` 保留两者；合并失败仅 abort 本次新产生的 `MERGE_HEAD` 并对票分支 `reset --soft` 恢复产品改动，附重试指引。
- **指纹与 scope**：产品树指纹基于 `git status --porcelain -z -uall` 路径及内容 sha256（删除记 `deleted`、改名同时计旧+新路径）排序哈希；排除 `facts/tickets/`、`facts/runs`（含目录）、`facts/events.jsonl`、`facts/progress.md` 与 `.agent-up/state.lock`。`facts/` 下其他文件照常参与指纹与 scope 判断。非严格票 review pass/commit 遇越界只 stderr warning 并在记录/事件写 `out_of_scope`；strict 票拒绝。`open`/`start` 对其他非终态（含 `proposed`/`blocked`）非空 `scope` 按路径段边界判定重叠（相等或互为 `x/` 前缀，`src` 与 `src2` 不算），仅 stderr `warning` 不阻断并在 `opened`/`started` 事件写可选 `scope_overlaps`（`[{ticket,path,other_path}]`，无重叠不写该键）。
- **锁与并发**：`open/authorize/start/review/commit/scope/block/unblock/cancel/edit/note` 由入口统一持 `.agent-up/state.lock`（`fcntl` 互斥、`AGENT_UP_LOCK_TIMEOUT` 秒超时干净报错，默认 60 秒，显式环境变量优先，非法值回退 60），`init` 与 `upgrade --confirm` 在各自流程内持锁；`verify` 跑测试阶段不持锁，仅在锁内重读工单、写日志与记录、追加事件。锁文件由 `.agent-up/.gitignore` 忽略。
- **事件账本与进度**：`facts/events.jsonl` 只追加哈希链，每行含连续 `seq`、`prev`（上一行完整规范 JSON 含 `hash` 的 sha256，首行为 64 个 `0`）、`hash`（去掉 `hash` 后规范 JSON 的 sha256）及保存后工单的 `ticket_hash`；`append_event` 在持锁状态下只读末行 O(1) 续链（校验末行自身 `hash`/`seq` 后取 `seq+1` 与末行规范 JSON 哈希作 `prev`；末行自校验失败时回退 `verify_event_chain` 全链校验并在有断链问题时拒绝追加、账本零字节写入；末行自身校验通过但文件末尾缺换行符时先补写 `\n` 分隔符再追加新行）。`doctor` 始终用 `verify_event_chain` 做全链审计，中间行被手改后即使后续正常续链也不会洗白（仍在断点行报 `hash`/`prev` mismatch）。`facts/progress.md` 由脚本生成（保持单表与 `| ID | 状态 | 目标 |` 表头，排序为非终态在前、终态在后，各自按 `id` 字典序）。所有状态写入只经 CLI，不手改 `facts/`。
- **身份**：`--by` 是执行者自我声明标签而非密码学身份证明；除 `review --by` 必填且 ≠ implementer 外，多数命令 `--by` 可省略或空白，回退 `git config user.name`（空则 `agent`）；`verify` 记录实际执行标签。
- **预检与平台**：Python 3（POSIX 平台，仅标准库，锁使用 `fcntl`）+ `git` + `sh`，支持 Linux/macOS。仓库命令预检 git、sh、目标可写与 git 身份（`user.name`/`user.email` 非空）；缺 git/sh 或身份缺失干净退出 2（`doctor` 报环境问题并退出非零）。原生 Windows 或非 POSIX 不支持（exit 2），`help`/`--help` 可用。含 lone surrogate 的 argv 统一干净 exit 1 无 traceback、不写状态。参数与门禁细节以 `agent-up <cmd> --help` 与当前实现为准；`init` 输出尾部提示 `git add AGENTS.md rules.md project.md .agent-up && git commit -m "chore(agent-up): init"`。

## 禁止清单

- 不设 Triage / Commit 角色分工或额外派发角色；只有实现者与独立审查者标签，commit 是脚本动作。
- 不设九字段规则块、规则索引/机制登记/负例台账、`artifacts.yaml`、复杂度/Profile/三车道选型。
- 不设 v1 worktree 备料单 / sparse-checkout 栅栏 / `delivery.rules`；worktree 由 CLI 按票创建并合入，残留 worktree/分支由 `clean` 在安全条件满足时清理。
- 不设 v1 派发 schema / prompt 模板 / worker-run 进程隔离；`handoff` 从工单即时只读生成文本。
- 不把用户手写的收据/哈希/机器字段当证据；不设用户面输出格式、读取阶梯或步数自报规则。
- 不保留只服务于散文登记/模板字面的检查；只留结构存在性、五条底线计数与脚本行为/负例测试。

## 检查（`dev/tests/check-budget.sh`）

- 必须存在三个模板 `AGENTS.md.tmpl`、`rules.md.tmpl`、`project.md` 对应 `.tmpl` 文件与包根 `SKILL.md`；多余模板文件不报错。
- 包根顶层成员白名单：`SKILL.md`、`README.md`、`SPEC.md`、`CHANGELOG.md`、`LICENSE`、`bin/`、`templates/`（检查忽略本机 `.DS_Store`），其余顶层条目报错。
- `rules.md.tmpl` 必须恰为 5 条编号条目；`AGENTS.md.tmpl` 约定保持 ≤20 行（模板精简约定，非字符上限门禁）。
- 不做禁止词、规则块标题或措辞 grep 检查；字符数只在 PASS 汇总行报告，不设上限。
- 当维护仓存在 `.agent-up/agent-up` 时，强制 `cmp` 与 `agent-up/bin/agent-up` 一致，不一致报 `FAIL` 并提示运行 `sh dev/tools/sync-local.sh`。
- 本仓维护用回归套件 `dev/tests/run.sh` 支持可选单个位置参数 `PATTERN` 按区块标题字面子串过滤（awk 抽取临时脚本执行，匹配 0 个区块 exit 1）；过滤仅用于开发自测，提交前完整验证必须无参全量跑 `run.sh` 以及 `test-export-payload.sh`、`check-budget.sh`，或用一键 `sh dev/tools/verify-all.sh`（依次跑这三项）。

## 历史承接资料（非载荷）

- v1 → v2 逐条承接对照（`MAPPING.md`）与早期试点记录（`PILOT.md`）为历史维护资料，存于维护仓 `dev/docs/` 下，不随公开包分发。

## 发布导出约束（非载荷脚本）

`dev/tools/export-payload.sh` 导出主体为 `main` HEAD 的 `agent-up/` 子树（`agent-up/` 有未提交改动拒绝导出）：默认用临时索引（`GIT_INDEX_FILE` 指向临时目录，不动工作区与真实 `.git/index`）注入 `dev/ci/smoke.py` → `.github/scripts/agent-up-smoke.py` 与 `dev/ci/public-agent-up.yml` → `.github/workflows/public-agent-up.yml` 得到 `export_tree`，以 `export_tree` 与父提交树做幂等比较并生成 `commit-tree`（重复导出同一内容为 `up-to-date`）；`--no-ci` 跳过注入（`export_tree` 即纯 `agent-up/` 子树）。`--dry-run` 零分支/远端/索引/工作区写，推送前测试与 fast-forward（`ff`）断言不变；本仓 CI workflow `dev/ci/public-agent-up.yml` 在公开仓以 `ubuntu-latest` + `macos-latest` matrix、`permissions: contents: read` 直接运行 `python3 .github/scripts/agent-up-smoke.py`。`dev/ci/smoke.py` 为纯标准库 `unittest`（`AGENT_UP_SKILL_DIR` 指定包根，默认本仓 `agent-up/` 或公开导出根包），覆盖 `init`/`upgrade`/主链/空提交/`strict-scope`/`verify` 超时/账本/`depends_on`/`clean` 及 `git init -b master` 契约。公开包主体为 `agent-up/` 内容（加默认注入的两个 `.github` 文件），其余 `dev/`（测试、`check-budget.sh`、`sync-local.sh`、`export-payload.sh` 等）不随公开包分发，脚本本身永不推送除非显式 `--push`。`dev/tools/export-payload.sh --ensure-v1-tag` 只在推送 v2 分支前、远端 tag `v1-final-public` 不存在、远端分支头存在且可识别为旧 v1 载荷（导出树根含 `references` 与 `scripts` 条目）且不等于当前导出头时创建 tag；已存在跳过，远端为空跳过。若 v2 已导出（远端头==导出头）或候选头无 v1 布局/不在本地对象库则 exit 1 拒绝且零远端写；此时手动回退：`git push public 8c479903ceb37f630abc68b01e48d8dc5f280055:refs/tags/v1-final-public`。不传 `--ensure-v1-tag` 时脚本不额外建 tag；dry-run 只打印计划命令。本仓维护者改 `agent-up/bin/agent-up` 后运行 `sh dev/tools/sync-local.sh` 同步 `.agent-up/agent-up` 安装副本，不手改副本；模板只保留在 `agent-up/templates/`。

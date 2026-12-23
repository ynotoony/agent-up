# CHANGELOG

## v2.4.0 — 2026-12-23

- `commit` 默认在移除票 worktree 成功后执行 `git branch -d` 自动删除已合入的 `ticket/<id>` 分支：成功打印 `removed branch: <branch>`，失败打印 `note:` 不影响 `done` 与记录提交；`--keep-worktree` 同时保留 worktree 与分支，`--no-worktree` / `record-only` 行为不变。同步更新 SPEC/README/SKILL/MAPPING、模板与根 `AGENTS.md`，回归断言覆盖默认删分支、`--keep-worktree` 保留分支与并行票分支清理。

## v2.3.1 — 2026-12-23

- 纯文档补充（不改 CLI 行为）：`SKILL.md` 与 `README.md` 补齐 v2→v2 日常更新说明——`upgrade`/「升级」同时覆盖 v1→v2 迁移与 v2→v2 更新（同步 `.agent-up/agent-up`、`.agent-up/templates/` 与 `AGENTS.md`/`rules.md`），写明 dry-run 报告、用户确认后 `--confirm`、前置 git 干净提交、`AGENTS.md`/`rules.md` 与模板不一致时整文件覆盖并备份原件到 `.agent-up/backup-v1/<UTC>/`、`project.md` 保留不覆盖，以及 `.agent-up/backup-v1/` 不被 `.agent-up/.gitignore` 默认忽略、升级后需检查 diff 并自行决定提交或清理备份。

## v2.3.0 — 2026-12-22

- 每票 worktree：`start` 对非 record-only 票默认创建/复用主仓 `.worktrees/<id>`（`ticket/<id>` 分支），在工单写入 `worktree {path,branch,base_sha}`；`start --no-worktree` 或 record-only 保持单工作树旧行为。记录根固定为主工作树（`facts/`、事件账本、进度与 `.agent-up/state.lock` 只写主根），产品根为票 worktree；`.worktrees/` 经 git common dir 的 `info/exclude` 忽略。
- worktree 门禁与收口：`verify` 在票 worktree 执行并记录产品树指纹，`review` 校验该指纹与 scope；`commit` 在票 worktree 生成白名单产品提交并合入 main（优先 ff，main 已前进则 no-ff；冲突 abort 并把工作树变更回滚为未提交后 `decision-required`），随后在主工作树做记录提交并标 `done`，默认移除已合入 worktree（`--keep-worktree` 保留）；`doctor`/`next` 校验活跃票 worktree 路径与分支缺失，`brief` 显示 worktree。
- 回归补充 worktree 默认流程/双根解析、`--no-worktree` 与 `--keep-worktree`、已有 worktree 复用、并行两票合并、合并冲突 `decision-required`、活跃票 worktree 缺失检测。
- subagent 派发：新增只读 `handoff <id> --stage implementation|review --by <label>`，从工单输出确定性派发文本（主仓/CLI 路径、worktree/分支、goal/why/scope/acceptance/verification、阶段指令与停止条件）；implementation 限 authorized/in_progress/review_fail 且已有 implementer 时 label 必须一致，review 限 review_ready 且 label≠implementer；不写文件或事件。`verify --by` 收紧为必须等于工单 implementer，发现不匹配时干净报错且不写验证记录、不改状态；新增回归覆盖 handoff 字段/确定性/只读/拒绝分支与 verify 身份拒绝。

## v2.2.0 — 2026-12-18

- 工作流命令补齐：新增 `scope <id> --add/--remove --why --by`（仅允许在 proposed/authorized/in_progress/review_ready/review_fail 增删 scope 并写 `scope_changed` 事件，blocked 须先 unblock，review_pass/done/cancelled 拒绝；校验删除存在性/非空结果/归一化路径）；新增 `block`（记录 `blocked_from`，并继续应用原状态的全部一致性不变量）、`unblock`（恢复原状态并清除 `blocked_from`）、`cancel`（`cancelled` 终态，清除 `blocked_from`，拒绝 `records.commit`）；新增状态词表 `cancelled` 与可选字段 `blocked_from`/`record_only`；`doctor`/校验接受 `cancelled` 并拒绝非 `blocked` 上的 `blocked_from` 与 `cancelled` 上的 commit 记录；`next`/`brief`/进度正确处理终态与阻塞/取消。
- 记录型工单：`open --record-only` 允许空 scope 且禁止 v2 记录路径外产品改动；`review` 拒绝产品改动，`commit` 生成同树空提交并记录 `paths: []`，随后正常提交记录；一致性检查要求 `record_only` 的 review_pass/done `records.commit.paths` 为空，`doctor` 的 `diff-tree` 审计要求实际提交路径集为空。
- 记录提交：`commit` 的记录提交现在纳入全部已存在的 `facts/tickets/*.json`（排序）以及 `facts/events.jsonl`、`facts/progress.md`，多张已开工单卡片一并入库。
- 初始化提示：`init` 输出尾部提示先提交种子文件（`git add AGENTS.md rules.md project.md .agent-up && git commit -m "chore(agent-up): init"`）。
- 环境与验证强化：仓库命令预检 git 身份（`user.name`/`user.email` 非空，缺失干净退出 2 并提示配置命令），`doctor` 报告身份缺失为环境问题；支持平台限定为 POSIX（Linux/macOS）+ `git` + `sh`（缺失 `sh` 或非 POSIX 入口干净退出 2，`help`/`--help` 仍可用；`fcntl` 仅在持锁时导入、`shutil`/`tempfile`/`pathlib` 仅在 POSIX 导入，非 POSIX 不构造 argparse 而直接输出 help 或退出 2，不会先抛 `ModuleNotFoundError`；`doctor` 报告 sh 缺失）；`verify` 支持 `AGENT_UP_VERIFY_TIMEOUT`（正数秒，默认 600，非法值退出 2），在独立进程组运行验证命令，超时杀死进程组并记录 `timed_out: true` / `ok: false` / `exit_code: 124`，导出部分输出，状态保持 `in_progress` 并释放锁。
- 同步更新 SKILL、README、SPEC、开发测试文档与回归用例；取消 SKILL.md 3000 字符上限；进一步精简 `check-budget`：取消模板字符预算（总/AGENTS+rules/rules 上限）、模板数量/多余文件硬失败与 SKILL 字面引用断言，只保留三模板存在、五条底线、v1 禁止词/结构守卫与 SKILL 存在检查，字符数仅报告（SPEC 同步）。

## v2.1.0 — 2026-12-18

- 并发保护：状态变更命令（open/authorize/start/verify/review/commit/init/upgrade confirm）使用 `<repo>/.agent-up/state.lock` 互斥锁串行执行，短暂重试后超时干净报错并注明锁文件/持锁者，不破坏状态。
- 环境预检：仓库命令与 `doctor` 校验 `git --version`、`sh` 与目标路径可写；`git` 缺失时干净退出 2 不再出现异常栈；`doctor` 输出环境报告并把环境问题计入退出。
- 防篡改记录：`facts/events.jsonl` 升级为哈希链（`seq`/`prev`/`hash`），每个状态事件带保存后工单的 `ticket_hash`；`doctor` 校验整条链并报告首个断裂行、校验工单最新事件的 `ticket_hash`、报告事件引用但缺失的工单记录（missing ticket），并审计 `done` 工单的提交 sha、提交信息与 `diff-tree` 路径集。
- 初始化与安装副本：`init` 同时复制 3 份模板到 `.agent-up/templates/` 并写入 `.agent-up/.gitignore`（忽略 `state.lock`，已有不同保留不覆盖），模板解析兼容源码包布局与已安装布局，`.agent-up/agent-up` 可独立执行命令；目标含 v1 标记时 `init` 拒绝写入并指向 `upgrade --migrate-v2`。
- 升级迁移：`upgrade --migrate-v2` 在任何写入/备份/退役 README/模板/`.gitignore`/CLI 前原子预检全部退役目的地，若目标已存在则 exit 1 并列出冲突路径、目标树零写入（dry-run 同样报告冲突并 exit 1）；`--confirm` 分步移动 v1 路径，任一步失败回滚已移动项并报告、不删除数据；自动把 v1 治理路径（`rules/`、`facts/requirements/`、`facts/project/`、`facts/README.md`、`.zcode/`、`.githooks/`、`delivery.rules`）原样移到 `retired/v1/<同路径>` 并生成冻结说明 README，同时安装 `.agent-up/templates/`、缺失时创建 `.agent-up/.gitignore`，重复执行幂等（源路径已移走且目标存在不冲突）；检测 v1 seed `project/`（`project/README.md` 或 `project/rules.md`）默认保留并提示 `--retire-project`，加 flag 才一并移入 `retired/v1/project`（受同一预检/回滚规则）。
- 导出脚本 `dev/tools/export-payload.sh --ensure-v1-tag`：在 `--push` 或 dry-run 下，仅在**推送 v2 分支前**、远端 tag `v1-final-public` 不存在、远端分支头存在且可识别为旧 v1 载荷（导出树根含 `references` 与 `scripts` 条目，且远端头不等于当前导出头）时，以裸 push 创建该 tag 指向旧 v1 头（失败停手不推分支）并用 `ls-remote` 复核；tag 已存在则跳过不移动；远端分支为空/首次推送时跳过并报告；若 v2 已导出（远端头==导出头）或候选头不是 v1 布局/不在本地对象库，则 dry-run 与 push 都 exit 1 拒绝、零远端写，需手动在原始 v1 提交 `8c479903` 打 tag；dry-run 只打印计划命令。
- scope 与指纹排除收窄为仅 v2 记录路径（`facts/tickets/`、`facts/events.jsonl`、`facts/progress.md`）与 `.agent-up/state.lock`（由 `.agent-up/.gitignore` 忽略），`facts/` 下其他文件照常参与 scope 检查。

## v2.0.0 — 2026-12-17

- 用「文件 = 留痕、脚本 = 机制、规则 = 仅不可机检判断」重写 agent-up：单文件 CLI（`bin/agent-up`，无第三方依赖）承担 init/open/authorize/start/verify/review/commit/brief/next/doctor/upgrade 状态机、指纹校验、白名单提交与进度视图生成；工单 JSON + 只追加事件账本 + 生成进度视图。
- 规则收敛为 `rules.md` 5 条底线；模板收敛为 `AGENTS.md`、`rules.md`、`project.md` 3 件；新增 `SKILL.md` 与 `LICENSE`。
- 移除 v1 角色合同（Triage/Commit 等）、九字段规则块、三车道/复杂度/Profile、手写收据与哈希、散文式检查台账（逐条承接见 `MAPPING.md`）。
- 新增存量项目迁移：`upgrade --migrate-v2` 默认 dry-run；`--confirm` 在备份差异文件后安装 v2 骨架与 CLI，旧记录只读保留。
- v1 公开包与源仓 v1 治理层原样保存在源仓 `retired/agent-up-v1/` 与 `retired/v1-workspace/`（可经 git tag `v1-final` 恢复），保留一轮发布后删除。

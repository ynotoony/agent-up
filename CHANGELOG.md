# CHANGELOG

## v2.9.0 — 2026-12-24

- 账本 O(1) 末行续链与锁超时：`append_event` 在持锁状态下只读账本末行续链（`prev` 为上一行完整规范 JSON 含 `hash` 的 sha256，首行 `seq=1, prev=0*64`；末行自身 `hash`/`seq` 自校验失败时回退 `verify_event_chain` 全链校验并在断链时报错拒绝追加），不再每次写事件全量重算 O(N) 账本；`doctor` 保留 `verify_event_chain` 全链审计，中间行篡改不会被后续续链洗白。`AGENT_UP_LOCK_TIMEOUT` 默认值由 10 秒提高到 60 秒（显式环境变量优先，非法值回退 60）。回归用例数由 78 增至 82。
- `commit` 合并与回滚安全、空提交归属统一与断点恢复：`start` 在 `worktree` 记录可选 `target_branch`（主工作树当前分支名，`validate_ticket` 兼容旧三键或加 `target_branch`）；`commit` 合并前预检目标分支匹配（老票缺 `target_branch` 按 `main`→`master`→当前非 detached 回退并 stderr 提示）、无 `MERGE_HEAD`、主工作树无 `facts`/锁以外脏改动，违反时零写入 exit 1。`merge_ticket_branch` 按祖先关系决定跳过/`--ff-only`/`--no-ff`，失败仅 abort 本次新产生的 `MERGE_HEAD` 并对 `prod_root` `reset --soft` 恢复产品分支改动（指纹不变、`review_pass` 保留），报错附重试指引；产品提交与同树空提交统一先在 `prod_root` 生成再合并一次进目标分支（空提交落在票分支、`records.commit.sha` 为其 sha）。对已 `done` 且 `records.commit` 已写但 facts 未提交的票重跑 `commit` 幂等补记录提交（树无差异跳过）与 worktree/分支清理，不重复发 `committed` 事件。回归用例数由 82 增至 88。
- verify 与 review 反馈闭环：`verify` 对比运行前后产品树双指纹，不一致时验证记录与 `verified` 事件带 `tree_changed_during_verify: true` 并 stderr 列出变化路径（注明测试副作用或外部编辑），exit code 仍按测试结果，`review` pass 与 `commit` 命中该验证时 stderr 提醒。`handoff --stage review` 新增逐条 AC 覆盖核对清单（`ac-coverage:`）、验证命令与末次 `results` `exit_code` 对照（`verification-last-exit-codes:`）及 `tree-change:` 提示；`next` 在 `review_fail` 时首行命令不变并紧随输出 review findings 列表（日志尾块之前），`brief` 文本与 `--json` 活跃项带 `review_findings`；`handoff --stage implementation` 在 `review_fail` 时输出 `review-findings:` 清单；`handoff` 在 `authorized` 状态 `worktree` 与 `product_root` 统一为绝对路径。回归用例数由 88 增至 91。
- 安全清理命令 `clean` 与收敛的 doctor 孤儿提示：新增 `clean [<id>]`（注册 parser/handlers/`run_cli` 状态锁列表/`PLATFORM_HELP_TEXT`），仅对 `done`/`cancelled` 票在 worktree status 完全干净且提交已合入 `target_branch`（或 `tip==base_sha`）时用非 force `git worktree remove` 与 `git branch -d` 移除，保留工单 `worktree` 元数据、不写 facts/事件；`clean <id>` 遇脏树/未合入/非终态拒绝并 stderr 说明原因（exit 1），不带 id 的批量 `clean` 清理所有可清的 `done`/`cancelled` 残留、跳过项 stderr 说明原因并幂等 exit 0。`cancel` 状态逻辑不变，存在残留 worktree 目录时输出 `clean` 提示。`doctor` 仅对无票孤儿 `.worktrees/<dir>`、`ticket/*` 分支和 `cancelled` 票残留 worktree/分支输出 stderr `warning`（exit 0，stdout 仍 `doctor: ok`；`--keep-worktree` 的 `done` 票不报 warning）。回归用例数由 91 增至 95。

- `upgrade` 文档差异统计与 `--diff-docs` 预览：dry-run 对 `keep-existing` 且与模板不同的 `AGENTS.md`/`rules.md`/`project.md` 报告 `+A/-B` 行数差异统计（`local→template` 方向，零写入不变）；新增 `--diff-docs` 输出 local→template unified diff（`--- local/<rel>`/`+++ template/<rel>` 标明方向，每文件超 200 行截断并注明总 diff 行数）；`--confirm` 默认不打印 diff 除非显式传 `--diff-docs`；`project.md` 始终只展示差异不被覆盖。`SKILL.md` 写明用户想吸收模板更新又保留本地自定义时，agent 用 `--diff-docs` 获取差异自行合并模板新增内容进本地文档而非直接 `--overwrite-docs`。回归用例数由 95 增至 100。

- 工单依赖 `depends_on`、scope 重叠告警与 progress 排序：新增可选 `depends_on`（合法唯一 `ID_RE` id 列表、不含自身，`validate_ticket` 校验）；`open`/`edit` 支持 `--after`（可重复/逗号分隔，校验目标存在与 DFS 无环），`edit` 另有互斥 `--clear-after`；`edit` 仅改 `depends_on` 时保留当前 review 与状态（`edited` `fields` 含 `depends_on`），与 `goal`/`why`/`accept`/`verify`/`scope` 同改才走原回退。`start` 默认拒绝未满足依赖（缺失或非 `done`）并列出状态、零写入，`--ignore-deps` 仅豁免依赖并 stderr 警告、`started` 事件写 `unmet_dependencies`；`next`（首行不变）/`brief`（文本与 `--json`）/`handoff` 展示未满足依赖，`handoff` start 指令不含 `--ignore-deps`。`open`/`start` 与其他非终态非空 `scope` 按路径段边界重叠时 stderr warning 并在事件写可选 `scope_overlaps`（不阻断）。`progress.md` 保持单表与表头，改为非终态在前、终态在后各自按 id 排序。回归用例数由 100 增至 106。

- 公开仓双平台契约 CI、导出 `.github` 注入与本地全检闭环：新增 `dev/ci/smoke.py`（纯标准库 `unittest`，10 用例，支持 `AGENT_UP_SKILL_DIR` 指定包根、默认本仓 `agent-up/` 或导出根包，覆盖 `init`/`upgrade`/主链/空提交/`strict-scope`/`verify` 超时/账本/依赖/`clean` 及 `git init -b master`）与 `dev/ci/public-agent-up.yml`（`ubuntu-latest` + `macos-latest` matrix、`permissions: contents: read`、直接运行注入后的 `python3 .github/scripts/agent-up-smoke.py`）。`export-payload.sh` 默认用临时索引把上述两文件注入导出树 `.github/` 并以 `export_tree` 做幂等比较与 `commit-tree`（支持 `--no-ci` 跳过，`--dry-run` 零分支/远端/索引/工作区写、`ff` 断言不变）；`test-export-payload.sh` 增加逐字节一致、幂等/`--no-ci`/dry-run 断言并本地与导出树实跑 smoke（用例数 12 → 16，`run.sh` 保持 106）。新增 `dev/tools/verify-all.sh` 一键依次跑 `check-budget.sh`、全量 `run.sh`、`test-export-payload.sh`；同步 SPEC/README/dev README/CHANGELOG 与 `project.md`。本次不推送远端。

- 推送前审计修复（账本尾换行与 diff 统计精度、测试分支可移植性）：修复 `append_event` 在账本末行自身校验通过但缺末尾换行符时直接 `O_APPEND` 拼接导致 JSON 粘行的问题（现先补写 `\n` 分隔符再写新行，链与 `doctor` 校验保持有效；末行自校验失败/断链回退报错时保持账本零字节写入）。修复 `upgrade` `docs-diff` 的 `+A/-B` 统计误用 `startswith("---")`/`"+++"` 过滤导致漏计以 `---`/`--`/`++` 开头内容行的问题（改为只对去掉前两行文件头的 unified diff 行按首字符计数，含 `---` 分隔线场景回归断言手写精确值）。修正 `run.sh` T3 分支回切/回退测试与 `test-export-payload.sh` 裸远端 `HEAD` 对全局 `init.defaultBranch` 的依赖（未设默认分支默认 `master` 的 Linux 下也可全过）。补齐 `run.sh` 对 `run.sh` 过滤参数与 `check-budget` `cmp` 自检的自动回归，`smoke.py` 新增账本尾换行与 diff 精确统计 2 个测试方法使公开 CI 同步防回归。最终 `run.sh` 用例数由 106 增至 **108**，`smoke.py` 用例数由 10 增至 **12**，`test-export-payload.sh` 保持 **16** 用例。

- `open` 编号收归 CLI 自动分配（只给 agent 用，不留手写编号入口）：位置参数由调用者手写完整 `<id>` 改为只传语义 `<slug>`，去掉一切手写完整 id 参数与编号开关。`open` 在入口已持有的 `state.lock` 内扫描 `facts/tickets/*.json` 文件名 `^([0-9]+)-`（仅 ASCII 数字）最大数字前缀（去前导零按长度+字典序比较，纯字符串十进制递增后 `zfill(2)`）+1 生成 `<NN>-<slug>`，循环避开已存在完整文件名；并发 `open` 各自拿到不同编号且账本哈希链合法。slug 宽松：strip 后非空且 `<NN>-<slug>` 匹配 `ID_RE` 即可（单字符、含数字/日期段如 `2026-12-25-x` 均可），空白或非法字符干净 exit 1 且 `facts/` 零写入。stdout `opened <完整id>` 与 `next:` 行输出真实完整 id，供后续命令与 `--after` 使用；历史已存在同号前缀多票不阻碍分配新号（不告警不拒绝）。`load_ticket` 与 `cmd_next` 缺票提示改为 `open <slug>`；`ID_RE`、工单/事件 schema、`validate_ticket`、`doctor` 与其他子命令不变，存量历史工单（含非数字 id 或同号前缀票）原样兼容。`run.sh`（保持 **108** 区块）、`smoke.py`（保持 **12** 用例）适配新契约，`test-export-payload.sh` 保持 **16** 用例不变。

## v2.8.2 — 2026-12-24

- 精简公开包成员：`MAPPING.md`（v1 承接对照）与 `PILOT.md`（早期试点记录）移至维护仓非载荷 `dev/docs/`，不再随公开包分发；包根收敛为 `SKILL.md`、`README.md`、`SPEC.md`、`CHANGELOG.md`、`LICENSE`、`bin/`、`templates/`。
- `check-budget.sh` 新增包根顶层成员白名单检查（忽略本机 `.DS_Store`）；`agent-up/bin/agent-up` 与 `templates/` 零改动，已安装到项目的 CLI 行为不变。

## v2.8.1 — 2026-12-24

- `upgrade` 自动清理存量 `.agent-up/templates/`：三个标准模板文件（`AGENTS.md.tmpl`/`rules.md.tmpl`/`project.md.tmpl` 普通文件，即使本地改过）在 dry-run 中逐项报告 `plan: backup-remove`，`--confirm` 时先备份到 `.agent-up/backup-v1/<UTC>/.agent-up/templates/` 再删除；清理后无残留项则移除空目录（`plan: remove-empty-dir`）。陌生文件、子目录、符号链接一律保留并在 dry-run 标 `plan: keep-existing`，目录非空时打印保留提示。
- `init` 仍不删除存量模板目录，提示改为说明可由技能包 `upgrade` 清理或手动删除。回归测试覆盖本地修改模板的备份移除、陌生文件/符号链接保留、空目录移除与二次升级幂等（用例数仍为 78）。

## v2.8.0 — 2026-12-24

- 模板只留在技能包、不再放进项目：`templates/` 不内嵌进 CLI，`init` 与 `upgrade` 只从技能包 `templates/` 直接读取模板；项目内只安装/更新 `.agent-up/agent-up`（及 `.gitignore` 和缺失的根目录文档），不再创建、更新或备份 `.agent-up/templates/`。存量 `.agent-up/templates/` 不会被 `upgrade` 自动删除，仅打印提示说明已不再使用、可由用户手动删除。
- 行为变化（安装副本职责收窄）：已安装到项目的 `.agent-up/agent-up` 只执行日常工单命令；直接用它运行 `init` 或 `upgrade` 会干净报错（exit 1，零写入）并提示改用技能包入口 `python3 <skill>/bin/agent-up ...`。跨版本升级统一运行新版技能包的 `bin/agent-up upgrade --migrate-v2`。
- 维护与文档：`dev/tools/sync-local.sh` 只同步 `.agent-up/agent-up`（本仓不再跟踪 `.agent-up/templates/`）；同步更新 SPEC、SKILL、README 与回归测试，用例数仍为 78。

## v2.7.1 — 2026-12-23

- 修复 `facts/runs/*.log` 被目标仓 `*.log` gitignore 规则跳过的问题：`commit` 的记录提交对 `facts/runs` 使用 `git add -f` 强制暂存（产品提交不加 `-f`），确保验证日志正文始终随 `chore(records)` 提交入库；回归用例 96-fr 补充 `.gitignore` 含 `*.log` 场景（用例数仍为 78）。

## v2.7.0 — 2026-12-23

- `upgrade --migrate-v2` 默认保留本地文档：已存在的 `AGENTS.md`、`rules.md` 与 `project.md` 一律 `keep-existing`（即使与模板不同也不覆盖、不生成其默认备份），缺失才创建；dry-run 计划改用 `would-create`/`keep-existing`/`skip-identical`/`backup-write` 明确标注动作。新增 `--overwrite-docs`：显式传入时 `AGENTS.md`/`rules.md` 恢复“相同 `skip-identical`、不同先备份到 `.agent-up/backup-v1/<UTC>/` 再整文件覆盖”，`--overwrite-docs` 重复执行幂等；`project.md` 始终保留。`.agent-up/agent-up`（源仍为当前执行脚本自身）与 `.agent-up/templates/` 继续按差异备份后更新。`init` 不覆盖语义不变。
- 修复 `review_pass` 后再次 `verify` 失败的边界：`cmd_verify` 锁内写回失败结果时，若 `records.review` 为 `pass` 则清为 `None`，状态退回 `in_progress` 并保留 `verifications` 新记录与 `review_history` 历史 pass，`doctor` 一致性校验保持通过。
- 入口模板与底线精简：`templates/AGENTS.md.tmpl` 重写为 17 行执行入口（核心循环、`edit`/`note`/`brief`/`next`/`handoff`、`scope` 默认提醒与 `--strict-scope`、留痕位置），本仓根 `AGENTS.md` 同步精简并写明本仓同步命令；`rules.md` 第 2 条改为「不编造事实：未知如实标注（如 【待定：…】）并向用户确认。」（仍恰好 5 条编号项）。
- 文档去重与平台事实统一：`SKILL.md` 聚焦触发路由、init、两类 upgrade 的 dry-run→确认→`--confirm` 与新保留/覆盖语义及简短日常指引；`SPEC.md` 将巨型段落拆为命令表、字段一致性要点与机制要点，更新 `edit`/`note`/`strict_scope`/`review_history`/`notes`/`log_path`/`facts/runs`/无锁跑测试锁内写回等现行契约；`README.md` 改为使用者说明，去掉 record-only 特判与默认覆盖文档旧描述，`handoff` 明确任意可解析状态纯只读渲染；统一运行环境为 Python 3（POSIX 标准库含 `fcntl`）+ git + sh。`MAPPING.md` 仅最小修正现行能力描述。
- 维护工具与检查：`dev/tests/check-budget.sh` 只保留三模板存在、`rules.md.tmpl` 恰 5 条编号项与 `SKILL.md` 存在检查（删除禁词/规则块/措辞 grep 与字符上限，字符数仅汇总报告）；新增非载荷 POSIX 脚本 `dev/tools/sync-local.sh` 将 `agent-up/bin/agent-up` 与 `templates/*.tmpl` 幂等同步到 `.agent-up/`。回归更新 upgrade 默认保留与 `--overwrite-docs` 正/反/幂等断言并新增 review_pass verify 失败清 review 用例，`dev/tests/run.sh` 用例数由 76 调整为 **78**。

## v2.6.0 — 2026-12-23

- scope 默认宽松与 `--strict-scope`：普通票 `open`/`edit`/`scope` 均允许空 `scope=[]`；非严格票 `review` pass 与 `commit` 遇越 scope 改动不再 `die`，改为 stderr `warning: changed paths outside ticket scope: ...` 并把 `out_of_scope` 写入 `records.review`/`records.commit` 与 `reviewed`/`committed` 事件（新记录统一带该字段，空为 `[]`，旧记录可省略，`validate_ticket` 校验若存在为字符串列表）。`open --strict-scope` 写入可选布尔 `strict_scope: true`（事件带 `strict_scope: true`），仅此类票在 review pass/commit 硬拒越 scope、在 `scope` 子命令禁止删到空；`scope` 允许状态放宽为所有非终态（含 `review_pass` 与 `blocked`，拒绝 `done`/`cancelled`/未知状态）。`passing_verification_for`、review pass 需当前指纹通过验证、commit 需 `review.diff_sha` 匹配当前指纹与通过验证等门禁保持不变。
- 移除 `record_only` 特判、支持无产品改动空提交：`--record-only` 参数保留兼容但忽略（stderr 提示 deprecated，不写 `record_only` 键、事件不带）；`start` 仅按 `--no-worktree` 决定是否建 worktree；`review`/`commit`/`consistency_problems`/`audit_done_commit` 删除全部 `record_only` 分支（`validate_ticket` 仅保留 `record_only` 布尔类型校验，不再要求空 commit paths、不再禁 `worktree`、不再要求非空 scope）；`audit_done_commit` 统一核对 `sorted(recorded_paths) == actual_paths`。任何票 `commit` 时 `paths` 为空即走 `commit_empty` 生成同树空提交（worktree 流程先确保分支合入 main，再移除干净 worktree），`records.commit.paths = []`。
- 简化一致性不变量与 `edit` 校验：`blocked` 只校验 `blocked_from` 存在且属于 `BLOCKABLE_STATUSES`（非 blocked 状态带 `blocked_from` 仍报错），不再套 `status_rule_problems(blocked_from)`；`cancelled` 不再禁带 `commit` 记录（仍禁 `blocked_from`，其余既有记录保留）；`unblock` 对缺/非法 `blocked_from` 保持干净 `die`；`edit --verify` 任一项 strip 后为空即拒绝（与 `--accept` 一致），不再静默过滤。
- 放开 verify/review/handoff 状态与标签：`verify` 删除 `--by` 必须等于 `implementer` 的检查（含锁内重读后的 implementer 检查；锁内仅重查状态仍可 verify，否则保留 `verify conflict` exit 1 不写记录），`--by` 改可选默认 `default_actor(repo)`，验证记录 `by` 写实际执行者标签。`review` 允许状态改为 `in_progress`/`review_ready`/`review_fail`/`review_pass`，`--by` 仍必填非空且 ≠ implementer；`in_progress` pass 后转 `review_pass`。`handoff` 改为纯只读渲染：只要工单存在且 JSON 可解析即输出，不再调 `validate_ticket`/`consistency_problems` 或做状态/label/worktree 拒绝，`--by` 改可选默认 `default_actor`，保留全部段落与 worktree/product_root 行，“run start before editing”仅在 `status == "authorized"` 时写。
- 身份默认值、ID 格式与一步授权：`authorize`/`start`/`scope`/`block`/`unblock`/`cancel` 的 `--by` 改为可选，省略或纯空白回退 `default_actor(repo)`（`git config user.name`，空则 `agent`）；`review` 的 `--by` 保持必填。`ID_RE` 放宽为 `^[a-z0-9][a-z0-9-]+$`（兼容 `01-demo` 与 `fix-login` 等，分支 `ticket/<id>` 仍安全无路径穿越），同步全部错误提示与 doctor 文案。`open --authorize NOTE`（NOTE strip 非空）直接以 `authorized` 保存工单并写 `authorization {by,at,note}`，随后依次追加 `opened` 与 `authorized` 事件（两条事件均指向最终保存工单的同一 `ticket_hash`），输出 `opened <id> (status=authorized)` 与 `next: ... start ...`。`main()` 捕获/预检 `UnicodeEncodeError`（含 lone surrogate 的参数），干净 `die` 退出 1 且无 traceback、不写状态。
- 文档与测试：同步 SPEC/README/SKILL/dev README（含 SPEC 命令表、工单字段段、doctor 校验说明）；`dev/tests/run.sh` 更新原门禁预期并新增 strict_scope 越界/删空拒绝、非严格越界 warning 与 `out_of_scope` 落盘、废弃 `--record-only` 等价普通票、worktree 无改动空提交、`open --authorize` 事件序列、新 ID 格式、各命令默认 `--by`、非 implementer verify 与 `in_progress` review、纯只读 handoff（含不一致 JSON 票）、surrogate 参数无 traceback 拒绝等回归，用例总数由 71 调整为 **76**。

## v2.5.0 — 2026-12-23

- `verify` 解锁与验证日志：`verify` 运行测试命令期间不再持有 `.agent-up/state.lock`，测试结束后进入 `with state_lock` 重新读取工单再写入验证记录、状态与事件（并发 `note`/`edit` 不被旧内存对象覆盖；若测试期间工单变为 `done`/`cancelled` 或其他不允许 verify 的状态，干净报错 exit 1 且不写验证记录）。每次 verify 将全部命令的完整输出写入主仓 `facts/runs/<id>-<run_seq>.log`（0644，锁内按已有文件与记录递增序号防并发覆盖），验证记录新增可选 `log_path`（相对主仓路径）；`is_facts` 同步排除 `facts/runs`，使其不参与指纹与 `changed_paths`/scope 检查，`commit` 的记录提交在 `facts/runs` 存在时将其一并纳入 `chore(records)`。建议为 verify 且最近一次验证失败且带 `log_path` 时，`next <id>` 首行保持原命令字符串并追加 `last failure log: <log_path>` 与日志末 30 行（文件缺失时提示不崩溃）；`brief`（文本与 `--json`）在末次验证失败且带 `log_path` 时于 `last_verification` 中包含 `log_path` 与 `log_tail`（末 30 行）。
- 新增 `edit` 与 `note`：`edit <id> [--goal] [--why] [--accept ...] [--verify ...] [--scope ...] [--by]` 修改非终态工单字段（至少一项，`--accept`/`--verify`/`--scope` 可重复，非空与归一化校验同 `open`），改后 `records.review = None`，`review_ready`/`review_fail`/`review_pass` 退回 `in_progress`，`blocked` 且 `blocked_from` 为上述状态或需保持一致的值时把 `blocked_from` 调整为 `in_progress`，`proposed`/`authorized` 保持原状态，写入 `edited` 事件（字段列表、`by`）。`note <id> --text TEXT [--by NAME]` 为非终态工单追加顶层可选 `notes[{at,by,text}]` 而不改状态，写 `noted` 事件；终态（`done`/`cancelled`）拒绝 `edit`/`note`。两者 `--by` 省略时取 `git config user.name`（空则 `agent`），均走 `preflight_repo` + `state.lock`。
- 审查历史与字段校验：`review` 在写 `records.review` 的同时追加到可选 `records.review_history`；`validate_ticket` 允许并校验可选 `notes`（`{at,by,text}` 非空字符串）、`records.review_history`（含 verdict/by/at 的对象列表）与验证记录可选 `log_path` 字符串，旧工单不带这些可选键照常通过 `doctor`（不补写旧票磁盘 JSON）。
- 测试与文档：新增 7 个回归用例（`run.sh` 共 71 个用例），覆盖并发无锁 verify、日志内容与尾部回显、`facts/runs` 排除与记录提交、`edit` 各分支、`note`、`review_history`；同步 SPEC/README/SKILL/dev README。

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

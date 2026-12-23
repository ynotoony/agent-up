# 波 2 试跑记录（2026-12-17）

3 个真实小任务在独立临时 git 仓库（`/tmp/agent-up-pilot/`，主仓不可见）按 v2 流程试跑：每个任务由新会话实现者开工、另一个新会话独立审查者审查，`commit` 由脚本执行。参与者的过程文档只有目标仓的 `AGENTS.md`、`rules.md`、`project.md` 与 `.agent-up/agent-up`；v1 文档不提供。工单由试跑脚手架用 CLI `open` 后模拟用户 `authorize`（`--by user`）。

## 结果

| 任务 | 仓库 | 读取字符（3 件合计） | 模型手写机器字段 | 工具调用（实现/审查，自报） | 结果 | 审查发现 |
| --- | --- | --- | --- | --- | --- | --- |
| A 修复 `calc.average` 分母 | `/tmp/agent-up-pilot/A-bugfix` | 1493 | 0 | 11 / 11 | done；3 个 unittest OK；独立审查复跑通过 | 0 |
| B 修正 README 用法对齐 `greet.sh` | `/tmp/agent-up-pilot/B-doc` | 1522 | 0 | 6 / 10 | done；`tests/check_docs.sh` exit 0；独立审查复跑通过 | 0 |
| C 实现 `Notes.search` 并补测试 | `/tmp/agent-up-pilot/C-feature` | 1488 | 0 | 16 / 4 | done；4 个 unittest OK；独立审查复跑通过 | 0 |

每个仓库收口状态：`doctor: ok`，工作区干净，日志含产品提交与 `chore(records): <id>` 记录提交；工单 JSON 仅 11 个顶层键、事件账本 6 行（全部由 CLI 写入）；审查记录含脚本计算的 `base_sha`/`diff_sha`/指纹，审查者与实现者标识不同。

## 对波 2 闸门

| 指标 | 目标 | 实测 | 判定 |
| --- | --- | --- | --- |
| 模型手写机器字段 | 0 | 0（3 票全部由 CLI 写状态；参与者自述未手改 `facts/`） | 达成 |
| 读取字符 | ≤ 2500 | 1488–1522（其中 AGENTS+rules 1426） | 达成 |
| 任务质量 | 不降 | 3/3 完成，验收命令通过，独立审查复核 diff/范围/验证并给 pass | 达成（样本小） |

与 v1 对照：v1 单票审查收据需手写 18 个顶层字段（含 3 个 sha、2 个时间戳、2 个身份；例 `facts/requirements/tickets/442-….review-evidence.json`），每次状态流转还要手拼 `--ledger-line` JSON；阶段读取集约 11k 字符。v2 对应为 0 个手写机器字段、~1.5k 字符读取。

## 试跑暴露的问题与处置

| 问题 | 来源 | 处置 |
| --- | --- | --- |
| `--by <NAME>` 语义不清（写人名还是角色？） | B、C 实现者与 A 审查者报告 | 试点时在 `AGENTS.md.tmpl` 补过说明；现行精简模板在 `review` 行注明 `--by` 必填且 ≠ implementer，身份规则详见 `SPEC.md` |
| 生成的 `facts/progress.md` 等文件权限 0600 | A 审查者观察 | CLI 写入改为 0644（进度、工单、账本） |
| `verify --by` 无身份校验，`--by` 为自由文本可冒充 | A 实现者观察 | 记录为残余风险（与 v1 身份真实性风险同级）；波 3 前不扩规则，可在后续用 git 提交者身份/签名加固 |
| 任务过小，审查未抓到真缺陷（findings=0） | 试跑设计 | 作为样本局限记录；门禁拒绝能力由 `dev/tests/run.sh` 23 个正负例覆盖，本次试跑只走通正常路径 |

## 结论

满足波 2 闸门，可进入波 3（替换与迁移）；因涉及替换 `agent-up/` 与迁移本仓治理层，按计划停在拍板点等用户确认。试点原始仓库位于 `/tmp/agent-up-pilot/`（临时证据，可弃）。

<!-- Input: 本目录机器 schema 成员定稿事实与目录登记。 -->
<!-- Output: 机器 schema 目录索引、直接成员与用途、契约头例外。 -->
<!-- Pos: references/schemas/README.md；更新同步本注释与目录 README。 -->

# 机器 schema

本目录承载运行时读取与核对的机器格式 schema；成员与实际文件一致。

## 目录清单

| 名字 | 地位 | 功能 |
| --- | --- | --- |
| `README.md` | 目录索引 | 用途与直接成员登记。 |
| `run-record.schema.json` | run record 机器 schema | 十三字段 JSON Schema（draft-07）：字段语义、生成条件、可选 `independent_review` 指针与工作区指纹说明。 |
| `run-record.example.json` | 标注样例 | `x-sample: true` 结构样例，不含真实运行数据。 |
| `issue-index.schema.json` | 票状态索引 schema | `facts/requirements/tickets/index.json` JSON Schema：条目字段 id/status/lane/complexity/blocked_by/checkpoint_ref/last_verified/updated_at＋可选 superseded_by；lane 枚举 `full`/`user-review`/`micro`，status 取任务状态机。 |
| `ticket-record.schema.json` | 票本体 schema | 新任务票 JSON Schema：`<NN>-<slug>.json`；kind=task（request 自 2026-10-23 退役，存量只读兼容）；required id/kind/title/created_at，task 必含 complexity/profile/blocked_by；可选 category（bug/enhancement/debt/chore）；`profile_reason` 七维 reason 合同（对象恰七键 D/B/I/U/S/M/O 非空，语义权威见 `../protocol/complexity-profile.md` §2.2，与 verification 的 `record_only.reason` 分立）；`dispatch` 三阶段合同数据节（键集镜像自 `dispatch-contract.schema.json` contract_fields）；verification 支持 expect_exit；无 status 字段（状态真相源＝索引）。 |
| `dispatch-contract.schema.json` | 派发合同占位符清单 | `placeholders` 全集与 `contract_fields` 三阶段必备字段表；消费者 `../../scripts/check-dispatch-contract.sh`（`--check-template` 双向零差集、`--check`、`--check-dispatch` implementation 前置校验）。 |
| `ticket-record.example.json` | 标注样例 | `x-sample: true` task 结构样例，字段为占位值，含 dispatch 三阶段样例。 |
| `ledger-row.schema.json` | 账本行格式合同 | 账本行键集/键序/值域单一合同：`changes.jsonl` 五/六/八/九键族与 `micro.jsonl` 七键/既有六键族；消费者 `ticket-ops.sh`、`lane-commit.sh`、`../templates/project.md.tmpl`。 |
| `receipt.schema.json` | 审查收据 schema | draft-07 `additionalProperties: false`：顶层必备 schema_version/receipt_kind/ticket_id/created_at/actor；四阶段 allOf if/then 字段；verdict 三值 PASS/PASS_WITH_NOTES/FAIL；acceptance 非空逐项 ac_id/result(pass|fail|unknown)；sha 40 位小写十六进制，时间 UTC 秒。消费者 `ticket-audit.sh` 与 `ticket-run.sh record`。 |

## 契约头例外登记

- JSON 不支持注释：schema JSON 以 `$id`/`title`/`description` 承载导航元数据，契约头检查对 JSON 按例外处理。
- 流程规则（run record 生成条件、票状态索引落点、开票形态）在目标项目 `rules/project.md` 与流程规则三件；本目录只承载机器格式。
- REQ 状态索引自退役（2026-10-14）：新项目不生成需求登记册，schema 移出公开包（源仓 reference/request-index.schema.json 仅存量读法保留）。

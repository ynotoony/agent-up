---
id: reference-old-project
kind: protocol
authority: 权威层级第 4 级（流程规则：旧项目路径手册）；冲突判定上游为 protocol/read-policy.md 权威层级与目标项目 development-process
lifecycle: Live
read_when: 主流程模式判定为已有代码或部分治理项目时；旧项目盘点、补缺与收尾报告全程
trigger: 旧项目硬边界、只补缺生成物清单或差异清单/收尾报告差异语义变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 硬边界与"只补缺"语义为定稿基线；语义变化须用户确认并同步 SKILL.md 主流程与模板 manifest
depends_on: agent-up/SKILL.md（主流程与差异清单规则）；生成物模板见 references/templates/README.md manifest
---
<!-- Input: 旧项目盘点事实、既有规则与补缺口径。 -->
<!-- Output: 未治理旧项目只补缺路径与边界。 -->
<!-- Pos: references/old-project.md（旧项目路径手册）；更新同步本注释与目录 README。 -->

# 旧项目协调手册

在不打断既有工作方式前提下补上可接续治理；已治理项目升级走 `references/upgrade.md`。

## 1. 盘点

查 Git 状态/分支/脏文件归属、既有规则与文档（`AGENTS.md`/`CLAUDE.md`/`.cursorrules`/`CONTRIBUTING.md`/`docs/`/README）、既有权威来源（架构/ADR/runbook/规格）、技术栈与验证命令、顶层目录用途（抽查文件确认）；未知写 `【待定：…】`。

## 2. 硬边界

- 布局不动；既有文档不重写（登记为权威来源，缺才补）；存量源码/文档不批量加契约头（列建议交用户）。
- 规则冲突不静默裁决（报差异交用户）；脏文件只判断归属不清理不覆盖。

## 3. 生成物（只补缺）

| 缺失件 | 动作 |
| --- | --- |
| `AGENTS.md` | 按模板生成路由，权威来源指向既有文档，边界按盘点事实填。 |
| `docs/development-process.md` | 按模板生成并填【按项目填写】项。 |
| `docs/CONTEXT.md` | 能从既有文档提炼真实领域语言才生成，否则骨架+`【待定】`。 |
| `docs/README.md` | 按模板生成。 |
| `docs/issues/index.json` | 票状态真相源（单文件一条目一行，格式见 `references/schemas/issue-index.schema.json`）。 |
| `docs/issues/` 新票本体 | 新任务票 JSON（`<NN>-<slug>.json`，schema 见 `references/schemas/ticket-record.schema.json`，无 status）；存量 Markdown 票与旧 REQ 冻结零改写。 |
| `docs/requests/index.json` | 退役（2026-10-14）：不再生成，存量冻结只读缺失不补建。 |
| `docs/changes.jsonl` | 新决策账本一行一事实，只追加；旧 `docs/changes.md` 冻结加指针，不迁移历史。 |
| 根/目录 `README.md` | 缺失才生成；已存在只补直接成员登记。 |
| `.gitignore` | 缺失才生成；已存在只追加缺失条目并列清单。 |
| 角色合同（兼容目录 `docs/agent/roles/`） | 旧项目保留登记；缺失按兼容模式补；新项目默认 `rules/implementation/roles/`，<role-contract-dir> 不迁移旧目录。 |
| 共享验证脚本 `scripts/` | 旧 `scripts/` 登记为兼容布局保留；新脚本默认 `rules/implementation/scripts/`；两套并存分别核对不搬迁。 |
| 快道脚本 | 经包 `scripts/install.sh` 复制到 `rules/implementation/scripts/`（缺省全装；分件 `--fast-lane`/`--ticket-ops`/`--module-map`；脚手架件已存在跳过；保留件进备份）；逐件登记 `artifacts.yaml`；旧 `scripts/` 保留。 |
| 票务运维脚本 | 采用任务票体系时经 `install.sh --target <根>`（可 `--ticket-ops`）落位并登记；旧副本保留。 |
| `generate-module-map.sh` | 触发时安装并生成 `facts/project/architecture/module-map.json`（Derived，登记 artifacts.yaml）；旧地图只登记保留。 |
| 一次性批量变换 | 按 `rules/assessment.md` 复杂度两问定通道：可逐条列全且有机械验收→亲写脚本，否则派发合同；不默认探索式逐文件手搬。 |
| `dp-load-rules.sh` 升级 | 文法/版本权威见 `delivery-rules.md`；旧内嵌副本按整件替换（四消费件与解析库同批），`sh -n` 并复跑定向报错。 |

## 4. 差异清单先行

按 `SKILL.md` 主流程通用规则：四类分组（新建/修改/登记不动/冲突待决）；登记不动列明具体既有规则与架构文档保持原样；用户否决项进报告不绕过。

## 5. 收尾报告差异

额外报告：登记的既有权威来源、既有规则冲突、建议后续补头/补登记清单（不在本次执行）。

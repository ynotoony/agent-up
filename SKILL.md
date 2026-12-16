---
name: agent-up
description: 初始化或补齐 Agent Up 工作规则体系：AGENTS.md 路由入口、rules/facts 分层、路由层 Triage 与编码层三阶段（Implementation / Review / Commit）岗位合同、机器可查产物索引、文件头登记块与交付检查。用于"初始化这个项目""新项目开工""补 AGENTS.md 或 README/文件头登记块"、空目录或已有仓库开工，也用于已初始化项目的"升级/同步包新版/拉新模板"；旧项目只补缺、不覆盖事实。
---
<!-- Input: 盘点结果、访谈结论、既有事实与确认的差异清单。 -->
<!-- Output: 治理骨架安装/补缺路径、三阶段检查约束与收尾报告；细节按需读 references/ 手册。 -->
<!-- Pos: Agent Up 公开包入口（定位/触发/核心规则/主流程/按需指引/输出）；更新同步本注释与目录 README。 -->

# Agent Up 项目治理初始化

## 1. 定位

Agent Up 为 Agent 提供项目治理脚手架：路由入口＋规则/事实分层＋产物索引＋路由层 Triage 与编码层三阶段合同＋文件头登记块；只做初始化与补缺，不生成业务代码、不决定领域事实、不内置外部 skill。

## 2. 触发条件

- 用户要求初始化项目、新项目开工，或补工作规则、`AGENTS.md`、目录 README、文件头登记块。
- 要求升级、同步包新版、拉新模板（已治理）→ 先读 `references/upgrade.md`。
- 空目录或已有仓库开工前需建立工作规则。
- IF 已有治理体系且未要求升级 THEN 只补缺并校验联动；要求升级 THEN 走升级模式。

## 3. 不可违反的核心规则

1. 路由不复制：`AGENTS.md` 只做路由与边界，流程细节只在流程三件。
2. 不覆盖事实：既有文档、布局、命名、规则视为项目事实，只登记、只补缺，冲突报用户。
3. 不编造事实：词汇/职责/验证命令来自盘点与访谈；无依据写 `【待定：…】`。
4. 写代码→检查→提交三步不裁剪：Implementation→Review→Commit 串行；语义变化先经确认；无验证证据不算完成；提交前取车道证据（独立 Review/C0 裁决/微任务门禁），小任务例外仅 C0 且 Triage 定级；判据见 `references/protocol/complexity-profile.md` §2.3 与 `rules/assessment.md`。
5. 平台无关：协议/模板只写能力，宿主映射只在 `references/adapters/`。
6. 冲突即停：权威冲突→停改、报双方与层级、给选项、等用户裁决（`references/protocol/read-policy.md`）。
7. 包源唯一：治理层变更只在包内 `agent-up/`；`AGENTS.md`、`rules/` 由包同步，禁直改；写前判定用 `scripts/governance-guard.sh`。
8. 实现范围三层：C1+ Scope 排除治理文件；`dev/tests/`、`tests/` 随票改；包文件是变更源。
9. 检查红先查同步：核对「包→本机技能→目标仓」，同步后复跑，禁止改仓侧抵消。
10. 默认路径必须默认：改包→同步本机技能→升级目标仓；推送公开仓仅发令。
11. 需要授权先问：推送/发布/破坏性操作、语义变化或范围不清先问用户。
12. 仓三层内容：治理文件只从包同步；测试文件可开票修改；包文件是发布内容；`facts/` 按 `rules/project.md` §12.5 写。

## 4. 主流程

盘点→模式判定→访谈与待定→差异清单确认→安装/补缺→Implementation→Review→Commit→收尾报告（检查点管线：discovery→confirm→generate→verify→handoff）。

1. **盘点**：查 Git 状态、既有规则、技术栈/验证命令与目录（`references/old-project.md` §1）；未知写 `【待定：…】`；宿主键名见 `references/adapters/<host>.md` §2.6/§2.7。
2. **模式判定**：全新／已有代码（`old-project.md`）／部分治理（补缺）／升级（`upgrade.md`，事实与记录不动）；非 Git 仓 `git init` 问用户。
3. **访谈与待定**：问清定位、角色、核心对象、状态转换、流程、边界、技术栈与验证；术语写 `facts/project/CONTEXT.md`；模型档位与别名配置三选一。
4. **差异清单确认**：写入前确认；分组新建/修改/登记不动/冲突待决＋项目外修改＋执行形态与预估；可逐条列全且有机械验收→亲写脚本，否则派发 agent 并写合同；每票评估 Complexity/Profile 与能力档位；取信只在用户未决定处：既有事实＞模板＞自动推断。
5. **安装/补缺**：按 `references/templates/README.md` 生成 Seed/Roles 与条件产物；骨架：`AGENTS.md`、`rules/`、`facts/`、`project/`（两件 Seed）；「按项目填写」按盘点填，未问到 `【待定：…】`。安装器默认全装，门控 `--fast-lane`/`--ticket-ops`/`--module-map` 由用户拍板；复制经 `scripts/install.sh`（政策 `scripts/install-policy.rules`）；重复执行对齐更新（脚手架跳过/改过件备份/`--follow-lag`）。宿主配置经 `scripts/host-config.sh`（缺省 dry-run；`--write --confirm`），产出 `facts/project/host-profile.md` 并登记 `artifacts.yaml`。历史票淘汰五面见 `R-DP-039`。
6. **Implementation**：按合同实现并验证、记检查点；完整交付后停，不提交。
7. **Review**：独立执行体只读审查；失败回实现修复后重审。
8. **Commit**：授权与白名单满足后提交；不 push、不部署。
9. **收尾报告**：模式、访谈、新建/修改文件、Complexity/Profile 证据、`【待定】`、冲突、验证与下一步；报 `host-profile.md` 是否写入。

## 5. 按需参考手册（不默认加载）

| 手册 | 何时读 |
| --- | --- |
| `references/protocol/governance-format.md` | 改治理文件、核对九字段 |
| `references/protocol/read-policy.md` | 读取范围、权威冲突、档位 |
| `references/protocol/complexity-profile.md` | 规划/拆票/写票前 |
| `references/old-project.md` | 已有代码盘点补缺 |
| `references/upgrade.md` | 已治理项目升级 |
| `references/templates/README.md` | 生成骨架前 |
| `references/adapters/` | 宿主能力/降级 |
| `references/schemas/` | 会话恢复/校验 run record |

## 6. 最小输出要求

- 验证记真实命令/环境/日期/结果；未运行写 `N/A + reason`。
- `【待定】` 与被否决项进报告；权威冲突停改报裁决落盘。
- 报告治理件、权威来源与差异清单四类落点；输出按 `rules/assessment.md`「用户面输出」。
- 外部引用与侧通道工具登记完整（标识/日期/许可证/开关）。
- 未经用户明确要求不执行 git add/commit/push/部署/发布。

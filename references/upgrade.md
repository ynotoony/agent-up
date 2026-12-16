---
id: reference-upgrade
kind: protocol
authority: 权威层级第 4 级（流程规则：已治理仓升级路径手册）；冲突判定上游为 protocol/read-policy.md 权威层级与目标项目 rules/ 三件
lifecycle: Live
read_when: 主流程模式判定为已治理（升级）时；已安装本体系的项目要跟上包新版时；用户要求升级、同步包新版或拉新模板时
trigger: 升级模式判别、升级主链步骤、对比四态分类或漂移处置语义变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 升级主链与四态口径为定稿基线；语义变化须用户确认并同步 SKILL.md 模式判定与主流程
depends_on: agent-up/SKILL.md（主流程与模式判定）；reconcile 规则权威＝目标项目 rules/project.md 生成收敛模式节；对账工具＝scripts/upgrade-check.sh；目录 README 三步工具＝scripts/generate-dir-readmes.sh
---
<!-- Input: 已装件现状、包新基线、既有登记与差异清单确认结果。 -->
<!-- Output: 升级主链：盘点、四态对比、差异确认、对齐更新、验证收尾、分叉口径与报告格式。 -->
<!-- Pos: 已治理仓升级手册；流程权威在目标项目 rules/project.md。 -->

# 已治理仓升级手册

升级＝把已安装件经用户确认后对齐到包新版；既有事实、记录与用户改过件不动。只读对账：`sh <pkg-dir>/scripts/upgrade-check.sh <pkg-dir> <repo-root>`。

## 1. 判别与盘点

- 判别：用户确认「升级/同步包新版/拉新模板」进入本手册；布局信号：现代=`AGENTS.md`+`rules/` 流程规则三件+`facts/project/artifacts.yaml`；旧式=`AGENTS.md`+`docs/development-process.md`+`docs/agent/artifacts.yaml`；两套都在记混合；都不全停止报用户。
- 盘点：已装脚本（`rules/implementation/scripts/` 或旧 `scripts/`）、模板生成件、配置 `delivery.rules`、包新版目录。`.zcode/` 运行时入口由宿主适配层管理。

## 2. 逐件对比（四态）

| 态 | 判定 | 动作 |
| --- | --- | --- |
| 同步 | 与包版本相同 | 无 |
| 落后 | 包有新版且无人工改动迹象 | 可跟新版，走 §4 确认 |
| 滞后 | 仓内=装机指纹锁记录（仅包更新，无人工改） | 可机械跟新：`install.sh --follow-lag`（先确认） |
| 漂移 | 与包已知版本均不同 | 停，报用户三选一：保留改/跟包/登记分歧 |

- 规则块 ID 集核对：实例缺块=落后；多余块=漂移；块内语义差异归独立 Review。
- 装机指纹锁：`rules/implementation/scripts/.install-state`（sha256 行式；勿手改）。缺锁/不可读按现两态对账并提示；滞后不计退出码。
- 项目自有条款槽位不覆盖；是否采纳新版条款逐件由用户决定。

## 3. 差异清单确认（确认前零写入）

按目标项目 `rules/assessment.md` 输出差异清单：四类分组＋将更新列标旧→新＋改过件逐件三选项＋新增件单列＋项目外修改单列（宿主配置路径/片段/备份路径，未勾选写「未勾选，不写入」）。写入经 `<pkg-dir>/scripts/host-config.sh`（缺省 dry-run；`--write --confirm`，备份 `.bak.<UTC>`，标记块幂等，人工改过即 stop）。宿主能力写没写都登记 `facts/project/host-profile.md`（`kind: adapter`，四列格式见 `references/adapters/README.md`）并入 `artifacts.yaml`。

## 4. 对齐更新（确认后逐件）

- 规则权威＝目标项目 `rules/project.md` 对齐更新节；本手册只定顺序：①`install.sh --target <repo-root>`（缺省全装；分件 `--fast-lane`/`--ticket-ops`/`--module-map`；一致自动跳过、新增复制、已存在不一致默认保留并入备份 `rules/implementation/scripts/.install-backup/<UTC>/`；权限随源件，存量差异出 MODE-FIX 行；`--follow-lag` 仅人工确认后用于锁证明滞后件）；②配置面 `delivery.rules` 按模板逐节对齐（锚点逐字匹配）；③模板生成件逐件备份→重生成/回填→确认 diff；④每件重跑配套验证（`sh -n`＋夹具；条款对账）。
- **目录 README 三步**（生成器 `scripts/generate-dir-readmes.sh` 与 `scripts/dir-readme.rules` 随同批落位）：`--init` 补缺失四段骨架（已存在/目录不存在 exit 2 零写入）；`--sync` 只重建生成块（显式修复动作，收口链不调用）；`--check` 校验四段结构与成员表，`--freshness` 重算生成块并逐行比对；旧格式 `--migrate-dry-run [--diff]` → 人工裁剪 → `--sync`。项目级叠加规则：`<repo-root>/project/dir-readme.rules` 只接受 `exclude <pattern>` 行，追加不覆盖。收口门禁：close/flip/flip-index 至 done 前跑 `--check --blocks-only`＋`--freshness`，失败 exit 1 零写入。
- 镜像面（源仓）：`rules/implementation/scripts/` 下 mirror 件由 `dev/tools/generate-mirrors.sh` 从包侧源生成，不手改，`--check` 只读核对。
- 解析器升级：`scripts/dp-load-rules.sh`（`DP_PARSER_VERSION` 为版本单源）与消费件头部 `# dp-parser: N` 最低要求对齐；版本漂移/缺件报错见 `delivery-rules.md`。
- 用量计量器 `scripts/usage-report.sh` 为包侧源＋仓侧镜像；源仓改包侧重跑镜像；消费项目升级按 `install.sh` 对齐（保留件走备份裁决）。四宿主存储契约见 `references/adapters/README.md`；源不可用 `status=unavailable` exit 0。
- 记录类（账本、索引、运行记录）与用户事实不在升级范围，永不触碰（C9）。

## 5. 验证与收尾

- 收据残余门（findings v1）：复跑 `ticket-audit.sh <NN> --operation merge`；旧收据祖父放行；`PASS_WITH_NOTES` 须带 findings，P1/P2 标 fixed、P3 标 accepted+reason；单源 `audit-predicates.rules` fr 行。
- 全套验证：源仓 `sh dev/check-package.sh`；仓侧 check 三件；`upgrade-check.sh` 复跑清零；目录 README 两检；Derived 回访（未生成且命中=欠账，拓扑变未再生=落后）。
- 模块地图重生成与指纹重置：`generate-module-map.sh <repo-root>`；旧指纹作废；项目级排除文件 `facts/project/architecture/module-map.exclude`（每行模式，`#` 注释，行首 `/` 锚根，否则段名，不支持通配符/`..`，违规生成器 exit 2）。
- 历史票清洗扫描：升级时输出危险票名单（票 id+冲突点+建议），交用户逐票裁决，名单零改写；处置走 R-DP-039 搬运或 `superseded_by`。
- 升级演练（临时副本）：复制目标仓到 mktemp 保留 `.git`，记来源提交，按 §4 跑 `install.sh`；核对 `git status` 仅 `rules/` 落位改动；与全新安装 `diff -r`；旧 `scripts/` 保留；漂移件保留；复跑 `upgrade-check.sh` 清零；源仓另跑 `--suite adversarial`。
- 收尾报告列更新件（旧→新）、裁决、登记同步（artifacts.yaml `generated_from`/`update_policy`）、清洗结果；对账报告四节：自动检查面（脚本/配置/规则块 ID 集）｜差异面（落后/滞后/漂移/双布局冲突/分歧候选＋证据）｜人工面（README/artifacts/块内语义/Derived 回访）｜结论行（全同步或待核对项）。

## 6. 包基线获取

新版＝公开仓最新 main（`git clone/pull`）；更新内容读包根 `CHANGELOG.md`（每次发布一条）；未 pull 旧包不能作升级基准。

## 7. 升级汇报固定格式

```text
上次装机：<上次装机日期；锁缺失照抄「日期未知」>
本次变化：新增 <n> 件、跟新 <n> 件、保留 <n> 件；备份在 <备份目录>；变更清单 <变更清单文件>
能力变化：<仅引用「更新日志待读」区间 CHANGELOG 条目逐条白话转述；无条目明说「该区间没有条目，本次没有可汇报的能力变化」>
保留件：<逐条列保留件与建议；无则写「无」>
```

约束：只引用该区间条目；区间无条目须明说；不得从文件名倒推能力。

## 8. 模板与实例的结构分叉

### 8.1 结构单元与判定

- 规则块 ID（`#### R-XX-NNN` 与 `**R-XX-NNN**` 同抽）双向全等，不设登记豁免；两侧均无 ID 报 N/A。
- 章节单元：H2/H3 编号键与去全角括注标题键逐对双向差集：实例独有未登记=漂移；模板独有未登记=落后；已登记=登记分歧（只报不计差距）。
- 登记面：本手册 8.6 登记块或仓侧 `rules/implementation/instance-divergence.rules`；行式 `div <实例路径> <模板相对路径> <instance-only|template-only> chapter <单元>`；不合式 exit 2。

### 8.2 逐对结构差异与对齐策略

| 对 | 实例独有 | 模板独有 | 策略 |
| --- | --- | --- | --- |
| AGENTS ↔ templates/AGENTS | 1 权威来源 | 1 治理层写前硬停 | 登记分歧；模板侧下沉后删行 |
| core ↔ templates/core | 0 | 0 | 切换对齐 |
| assessment ↔ templates/assessment | 2 | 0 | 实例槽位登记分歧 |
| discipline ↔ templates/discipline | 5 | 0 | 同上 |
| project ↔ templates/project | 4 | 0 | 同上 |
| roles/* ↔ templates/agents-* | 11/11/11/10 | 4 | 七节对四节登记分歧；收敛走 §8.4 |

### 8.3 目标式追加的合法口径

1. 可同步改两侧共享章节（标题逐字一致）；实例项目自有条款槽位自由；新增章节两侧同时加；规则块 ID 集双向全等。
2. 必须同步：章节标题、规则块 ID 集、受控词表（`enum-parity.rules`）、登记块。
3. 自证：实例 diff 零删除行＋`upgrade-check.sh` 全绿、登记分歧计数不减。
4. 过法：② exit 0（源仓 `check-package` 检查 38 同源复跑）。
5. 禁止：只改一侧靠登记掩盖、规则块 ID 写登记块、删既有登记行以外内容。

### 8.4 无重生成通路与唯一合法出口

`install-policy.rules` 无角色/纪律模板落位行，无模板→实例重生成通路。唯一出口：源仓先把实例现值翻进包模板→推送→本机技能→消费者复跑对账至全同步；顺序不可倒。通路补齐前人工双写（两侧同改＋自证＋登记同步）。补通路另开票授权。

### 8.5 祖父口径

新判定只对登记面在场后的新分叉判红；已收口票现存分叉登记为登记分歧不计差距；收敛后删登记行；对账器 `登记分歧 N 项` 为现存全集。

### 8.6 分叉登记块（机器读）

# div <实例路径> <模板相对路径> <instance-only|template-only> chapter <单元>
div AGENTS.md references/templates/AGENTS.md.tmpl instance-only chapter 权威来源
div AGENTS.md references/templates/AGENTS.md.tmpl template-only chapter 治理层写前硬停
div rules/assessment.md references/templates/assessment.md.tmpl instance-only chapter 一、需求请求目录与 Intake 边界
div rules/assessment.md references/templates/assessment.md.tmpl instance-only chapter 项目自有条款
div rules/implementation/discipline.md references/templates/discipline.md.tmpl instance-only chapter 一、子代理模型阶梯与派发模板
div rules/implementation/discipline.md references/templates/discipline.md.tmpl instance-only chapter 三、成本治理
div rules/implementation/discipline.md references/templates/discipline.md.tmpl instance-only chapter 二、脚本构建规约
div rules/implementation/discipline.md references/templates/discipline.md.tmpl instance-only chapter 四、镜像面维护
div rules/implementation/discipline.md references/templates/discipline.md.tmpl instance-only chapter 项目自有条款
div rules/project.md references/templates/project.md.tmpl instance-only chapter 一、变更交付顺序
div rules/project.md references/templates/project.md.tmpl instance-only chapter 三、目录 README 四段契约与范围规则
div rules/project.md references/templates/project.md.tmpl instance-only chapter 二、Git 钩子与推送门禁
div rules/project.md references/templates/project.md.tmpl instance-only chapter 项目自有条款
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 1. 输入
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 2. 所需能力
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 3. Scope 边界
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 4. 禁止行为
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 5
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 5. 验收条件
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 6
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 6. 输出格式
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 7
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 7. 阶段出口
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl instance-only chapter 可写字段白名单
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl template-only chapter 1. 职责
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl template-only chapter 2. 读什么
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl template-only chapter 3. 写什么
div rules/implementation/roles/implementation.md references/templates/agents-implementation.md.tmpl template-only chapter 4. 输出与停止
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 1. 输入
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 2. 所需能力
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 3. Scope 边界
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 4. 禁止行为
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 5
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 5. 验收条件
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 6
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 6. 输出格式
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 7
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 7. 阶段出口
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl instance-only chapter 可写字段白名单
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl template-only chapter 1. 职责
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl template-only chapter 2. 读什么
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl template-only chapter 3. 写什么
div rules/implementation/roles/review.md references/templates/agents-review.md.tmpl template-only chapter 4. 输出与停止
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 1. 输入
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 2. 所需能力
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 3. Scope 边界
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 4. 禁止行为
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 5
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 5. 验收条件
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 6
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 6. 输出格式
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 7
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 7. 阶段出口
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl instance-only chapter 可写字段白名单
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl template-only chapter 1. 职责
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl template-only chapter 2. 读什么
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl template-only chapter 3. 写什么
div rules/implementation/roles/commit.md references/templates/agents-commit.md.tmpl template-only chapter 4. 输出与停止
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 1. 输入
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 2. 所需能力
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 3. Scope 边界
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 4. 禁止行为
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 5
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 5. 输出
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 6
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 6. 检查点
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 7
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl instance-only chapter 7. 停止条件
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl template-only chapter 1. 职责
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl template-only chapter 2. 读什么
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl template-only chapter 3. 写什么
div rules/implementation/roles/triage.md references/templates/agents-triage.md.tmpl template-only chapter 4. 输出与停止
<!-- agent-up:divergence-registry:end -->

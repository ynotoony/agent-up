---
id: protocol-governance-format
kind: protocol
authority: 权威层级第 4 级（流程规则）；格式语义上游为 SPEC-02（第 3 级）
lifecycle: Live
read_when: 编写或修改任何治理文件、模板或规则块时；Review 治理文件格式 diff 时
trigger: 规则块字段、Level 取值、元数据承载形态、文件格式分工或措辞禁令语义变化
owner: Agent Up 公开包维护者（变更经 Implementation -> Review -> Commit 门禁）
update_policy: 字段序、类型、规则块格式与短码登记为定稿基线；语义变化须用户确认并同步 SPEC-02 与本手册；规则块 ID 全局唯一不得复用
depends_on: SPEC-02；被 read-policy.md 与模板、SKILL 重写依赖
---
<!-- Input: SPEC-02 格式协议、待决收敛决定与公开包结构事实。 -->
<!-- Output: 统一规则块、机器优先格式、三层结构、元数据承载形态、文件分工与规则索引投影。 -->
<!-- Pos: protocol/governance-format.md；更新同步开头注释与目录 README。 -->

# 治理格式协议

本手册是治理文件格式产品事实源；读取阶梯与权威层级见 `read-policy.md`。

## 1. 快速摘要

- 治理文件机器优先：硬规则、状态、条件、权限、验收结构化可定位。
- 可执行规则统一用规则块：ID、Level、When、Action、Forbidden、Stop if、Evidence、Owner、Authority 九字段。
- 规则块 ID 全局唯一：`R-<短码>-<三位序号>`；Level 只取 `MUST`/`MUST NOT`/`SHOULD`/`MAY`；不适用记 `N/A + reason`。
- 条件一律 IF/THEN/ELSE，逐条可判真伪；关键规则禁用模糊措辞。
- 清单/索引产物关系用 YAML/JSON；领域语义与决策背景放解释层。
- 三层结构：快速摘要（10-20 行）→可执行规则→解释与例外。
- 元数据九字段只做导航，承载双轨：YAML frontmatter 或 HTML 契约头+元数据表；字段序固定。
- 规则索引为规则块导航投影，机制受控三值：机械/门禁/约定（约定带非空 Reason）。

## 2. 可执行规则

### 2.1 统一规则块

规则块标题含 ID/Level，块体七字段（When/Action/Forbidden/Stop if/Evidence/Owner/Authority），合计九字段。短码登记：`GF`=`governance-format.md`，`RP`=`read-policy.md`（`CP`/`CC`/`ZC` 见目录 README 登记面）；新增手册先登记短码。

#### R-GF-001 规则块字段齐备 `MUST`

- **When**：任何治理文件表达可执行规则（硬规则、门禁、权限、验收）时。
- **Action**：使用统一规则块：标题行含 `R-<所属文件短码>-<三位序号>` 与 Level；块体含 `When`、`Action`、`Forbidden`、`Stop if`、`Evidence`、`Owner`、`Authority` 七字段。
- **Forbidden**：缺字段；字段改名；把可执行规则散落在无可定位结构的散文中。
- **Stop if**：某字段在语境下确无内容 → 写 `无`；确不适用 → 写 `N/A + reason`；不得删除字段。
- **Evidence**：规则块含全部九字段，且可被按标题前缀的静态检索定位。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §2（R-02-001）。

#### R-GF-002 Level 取值与适用性评估 `MUST`

- **When**：填写规则块 Level 字段，或对具体任务评估规则适用性时。
- **Action**：Level 只取 `MUST`、`MUST NOT`、`SHOULD`、`MAY`。对具体任务评估时，不适用的 `MUST`/`SHOULD` 记录 `N/A + reason`；`SHOULD`/`MAY` 未执行时记录理由。
- **Forbidden**：自造等级（如"建议优先""强制推荐"）；无 reason 的 `N/A`。
- **Stop if**：规则的义务强度无法判定 → 停止并向用户确认，不猜测。
- **Evidence**：每条规则 Level 在允许集合内；适用性评估含 `N/A + reason` 或执行证据。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §2（R-02-002）。

#### R-GF-003 条件表达 `MUST`

- **When**：规则块或流程表达条件分支时。
- **Action**：条件用 `IF <条件> THEN <动作> ELSE <动作>` 表达；多条件用编号子句展开，逐条可判真伪。
- **Forbidden**：用"尽量""适当""必要时""通常""原则上""酌情"表达关键规则的触发或分支。
- **Stop if**：条件本身是未确认事实 → 标 `【待定：...】` 并报告。
- **Evidence**：条件在给定输入下可被逐字判真/判假。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §2（R-02-003）。

### 2.2 机器优先格式

#### R-GF-004 硬规则与状态结构化 `MUST`

- **When**：编写或修改治理文件中的硬规则、状态、条件、权限、验收内容时。
- **Action**：以规则块、表格或状态机结构化表达，可被静态定位与核对。
- **Forbidden**：用连续散文承载上述内容。
- **Stop if**：不结构化就无法如实表达（含待定事实）→ 标 `【待定：...】` 并报告，不编造。
- **Evidence**：对应内容存在结构化块。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §3（R-02-004）、REQ-20260903-001。

#### R-GF-005 清单索引关系机器格式 `MUST`

- **When**：表达清单、索引或产物间关系时。
- **Action**：用 YAML/JSON 机器可读格式（如 artifacts.yaml、项目地图 JSON、票状态索引 JSON）；JSONL 为机器可读清单/账本合法形态（如 `changes.jsonl` 一行一事实）；人类可读说明放配套 README。
- **Forbidden**：用表格或散文替代要求机器消费的索引；机器格式中夹叙事。
- **Stop if**：无。
- **Evidence**：索引文件可被工具直接解析。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §3（R-02-005）。

#### R-GF-006 语义与背景保留自然语言 `MUST`

- **When**：表达领域语义、决策背景或面向人的说明时。
- **Action**：写成自然语言，放"解释与例外"层；README 面向人；语义与结构化规则各归其位。
- **Forbidden**：把语义背景包装成 `MUST` 规则；把可执行规则藏进解释层逃避字段约束。
- **Stop if**：无。
- **Evidence**：解释层内容不承担门禁职能。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §3（R-02-006）。

### 2.3 治理文件三层结构

#### R-GF-007 三层组织 `MUST`

- **When**：编写或大改任何治理文件时。
- **Action**：按三层组织：①快速摘要（10-20 行，让人一分钟看懂定位与硬规则）；②可执行规则（规则块/表格/状态机）；③解释与例外（按需，可省略）。
- **Forbidden**：摘要超载为全文复述；规则层混入叙事；无摘要直接堆规则。
- **Stop if**：摘要压不进 20 行 → 说明文件职责过多，报告用户考虑拆分，不自行拆。
- **Evidence**：文件依次含三层；摘要行数在 10-20 行。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §4（R-02-007）。

### 2.4 元数据承载形态（定稿）

双轨：YAML frontmatter（首选：`---` 围栏九字段标量固定序，后接 HTML 契约头）或等价头部块（HTML 契约头+`## 元数据` 键值表，同序同义）。字段序固定：`id`、`kind`、`authority`、`lifecycle`、`read_when`、`trigger`、`owner`、`update_policy`、`depends_on`；全为标量字符串、禁嵌套；缺值写 `【待定：…】` 不留空；元数据只导航，正文为规范本体。`kind` 受控枚举含 spec/request/process/protocol/ticket/template/index/record/context/map/readme；`lifecycle` 取 `Record`/`Live`；新增值先登记。

#### R-GF-008 元数据九字段与承载形态 `MUST`

- **When**：创建或大改治理文件时。
- **Action**：头部元数据含九字段 `id`、`kind`、`authority`、`lifecycle`、`read_when`、`trigger`、`owner`、`update_policy`、`depends_on`，按本节定稿的承载双轨、字段序与类型书写。
- **Forbidden**：在元数据中写规范性内容——元数据只做导航；正文才是规范本体；重排字段序；使用嵌套结构。
- **Stop if**：元数据与正文冲突 → 以正文为准，修复元数据，报告差异。
- **Evidence**：九字段齐备，顺序与类型符合本节；导航用途与正文不冲突。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §5（R-02-008）、SPEC-02 §11 第一项待决收敛。

### 2.5 文件格式分工

| 文件 | 格式定位 |
| --- | --- |
| `AGENTS.md` | 极短路由入口与边界 |
| `rules/` 流程规则三件（assessment／discipline／project） | 完整协议与唯一事实源 |
| `facts/project/artifacts.yaml` | 机器索引 |
| 任务票 | 元数据+固定区块 |
| `facts/requirements/tickets/index.json` | 票状态索引（JSON Schema），唯一真相源 |
| `facts/requirements/tickets/progress-current.md` | 现役状态投影（Derived，生成器独占写） |
| `facts/project/changes.jsonl` | 追加历史 JSONL（kind 五值，只追加） |
| `CONTEXT.md` | 词条+语义 |
| 项目地图/架构图 | JSON / diagram-as-code |
| `README.md` | 面向人目录索引（一层成员登记） |

#### R-GF-009 分工绑定 `MUST`

- **When**：创建或修改上表所列治理文件时。
- **Action**：按分工表选择形态；越界内容移到对应文件。
- **Forbidden**：在 `AGENTS.md` 复制流程细节；在 `progress.md` 展开叙事；改写 `changes.md` 历史条目。
- **Stop if**：内容找不到归属文件 → 报告用户决定归属，不新建冗余文件。
- **Evidence**：各文件形态与分工表一致。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §8（R-02-011）。

### 2.6 措辞规范

#### R-GF-010 关键规则禁用模糊措辞 `MUST NOT`

- **When**：书写任何 `MUST`/`MUST NOT`/门禁/验收语句时。
- **Action**：柔性指引降级为 `SHOULD`/`MAY` 并写清判断依据；关键规则条件用 IF/THEN/ELSE。
- **Forbidden**：在关键规则中使用"尽量、适当、必要时、通常、原则上、酌情"等不可判定的措辞。
- **Stop if**：规则本意确实模糊 → 向用户确认语义后再落规则。
- **Evidence**：对关键规则做模糊词静态扫描，无可判定性命中（禁令条款内的引述除外）。
- **Owner**：该治理文件元数据登记的 owner。
- **Authority**：SPEC-02 §9（R-02-012）、REQ-20260903-001。

### 2.7 规则索引节投影

规则索引节（`| ID | 一句话内容 | 执行机制 |`）为规则块导航投影，不独立权威；机制受控三值：机械（点名脚本/检查项在管）、门禁（Review Checkpoint/Commit 核对/用户终审）、约定（靠自觉，须带非空 Reason 渲染为 `约定（理由：<Reason>）`）；机械行括注点名出处须在 package-manifest scripts 节登记。索引由源仓生成器 `dev/tools/generate-docs-index.sh` 独占产出（`references/rules-index.md`）；改索引先改生成器登记表再改规则块；索引序言与四标注头由生成器输出，人工不补写。

#### R-GF-011 索引投影纪律 `MUST`

- **When**：维护规则索引、在索引机制列标注执行机制，或修改任何规则块标题行时。
- **Action**：包内规则索引只由源仓生成器生成（`dev/tools/generate-docs-index.sh`，非载荷；消费项目无该生成器），产物见 `references/rules-index.md`，agent 不手写该文件；改规则块后重跑生成器并以 `--check` 收尾。机制列按 §2.7 受控三值取值，约定行须带非空 Reason，机械行须在括注内点名出处（`.sh`/`.py` 脚本须在 scripts 节登记），遵守"索引变更先改生成器登记表再改规则块"顺序。
- **Forbidden**：手写或部分修补生成索引；用手写索引表替代生成器；索引表自任权威或与规则块正文互判权威。
- **Stop if**：生成器 `--check` 报漂移 → 以规则块正文为准重新生成，不手工改索引迁就差异。
- **Evidence**：索引文件带 Derived 四标注头且 `--check` 零漂移；机制列取值在受控三值内，约定行带非空 Reason，机械行括注出处可定位。
- **Owner**：包内脚本登记面与规则块所属文件的 owner。
- **Authority**：SPEC-02 §2（R-02-001）、本文档 §2.1 与 §2.7。

## 3. 解释与例外

- 历史 `changes.md`/`progress.md` 条目不追溯改写；既有治理文件契约头过渡态不追溯判罚。
- 元数据九字段适用于治理文件与 protocol 手册；`README.md` 只承载契约头，不强制九字段。
- 本手册自举合规：frontmatter、三层结构、`R-GF-` 规则块。

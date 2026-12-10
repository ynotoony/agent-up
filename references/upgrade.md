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
<!-- Input: 目标项目落地面现状（落位脚本、模板生成件、delivery.rules）、包新基线（clone/pull 后的包目录）、既有登记（facts/project/artifacts.yaml）。 -->
<!-- Output: 已治理仓把已安装的部分对齐到包新版的升级主链：盘点已装件、逐件对比四态、差异清单确认、确认后对齐更新（含目录 README init→sync→check 三步与迁移清单）、验证与收尾（含临时副本升级演练验收与对抗回归）。 -->
<!-- Pos: 已治理仓升级路径手册（与 old-project.md 平级的第三入口：old-project 管"未治理仓补缺"，本手册管"已治理仓跟上新版"）；只承载流程步骤与四态口径，对齐更新与记录保护的规则权威在目标项目 rules/project.md（发现被改过即停、写入前备份、模板升级不得覆盖记录），本手册照引不复制。 -->

# 已治理仓升级手册

目标项目已按本体系初始化（初始那套文件都在）后，公开包演进出新版（新脚本、新模板、新条款），升级＝**把你仓里已经装上的部分，经你确认后对齐到包的新版本**。升级不是重装：既有事实、记录与用户改过的一切照旧，动的只有你确认要跟的件。

## 1. 判别与盘点（动手前完成）

- 判别：以用户话语（"升级/同步包新版/拉新模板"）确认进入本手册；布局再由完整信号组合核对，不单凭某个 `docs/` 或 `rules/` 路径自行定轨。现代完整面是 `AGENTS.md`＋`rules/` 流程规则三件＋`facts/project/artifacts.yaml`（`rules/core.md` 为后加核心件：对账器对它做规则块比对，缺失或落后即报「落后」，但不参与布局判定）；旧式完整面是 `AGENTS.md`＋`docs/development-process.md`＋`docs/agent/artifacts.yaml`。两套都完整时标记混合并分别核对；两套都不完整时停止，列出缺失项等用户裁决。
- 盘点已装的部分（列成清单供第 2 步对比）：
  - **装上的脚本**：`rules/implementation/scripts/`（新布局）或旧项目已有的 `scripts/`（兼容布局）内来自包的件（登记面以目标项目实际布局为准）；两处同时存在时两份都核对，不静默选边。
  - **模板生成的文件**：`rules/assessment.md`、`rules/implementation/discipline.md`、`rules/project.md`、各 README、`AGENTS.md`（登记 `generated_from` 指向包内 `.tmpl`）。
  - **配置**：仓根 `delivery.rules`（如有）。
  - 包的新版本：用户 clone/pull 后的包目录（本手册命令里的 `<pkg-dir>`）。

## 2. 逐件对比（四种情况）

跑 `sh <pkg-dir>/scripts/upgrade-check.sh <pkg-dir> <repo-root>`（全程只读），或人工逐件 `cmp`。每个文件只有四种情况：

| 态 | 判定 | 含义 |
| --- | --- | --- |
| 一致（工具输出作"同步"） | 和包内版本相同（字节一致或关键节都在） | 无需动作 |
| 落后 | 包里有新版（或新件），仓内是旧版/缺失，且没有人工改过的迹象 | 可以跟新版，走第 3 步确认 |
| 滞后 | 仓内文件与包当前基线不同，但装机指纹锁的记录证明它就是某次安装时包给的内容（与装机指纹一致——没有被人工改动，只是包更新了） | 可以机械跟新：升级器只报告、永不自动改仓；经你确认后按 §4 步 1 用 `install.sh --follow-lag` 跟新（该参数是人工升级决定的承接，不是自动化常驻参数） |
| 改过（漂移） | 仓内文件和包的任何已知版本都不一样（人工改过或本地演化） | **停**：报告用户，等裁决（保留你的改 / 放弃本地改跟包 / 登记分歧保持现状）。重跑安装器时这类件默认按**保留**处理：逐条点名、原文件进备份目录、不覆盖。**源仓例外**：若本仓即包的源仓/维护者（仓内携带包目录与导出配置），"仓领先于包"（仓侧演进而包内未同步）时三选项均不适用——唯一合法出口＝先修包（开票把包内落后件翻值，内容可取自仓侧现值，落点必须先是包）→ 按交付流程推送并同步本机技能 → 再以消费者身份用本机技能包基线复跑本对账器至全同步；顺序不可倒置，禁止绕开修包直接手工搬文件"修仓"。 |

装机指纹锁注记（`rules/implementation/scripts/.install-state`，`install.sh` 安装时写入的运行时状态，行式记录每件的 SHA-256 与安装日期；勿手改——手改会把滞后误标成漂移或反向）：滞后判定只在锁在位时发生；缺锁或锁不可读时按原两态现口径对账，汇总行后多一行提示（重装可启用滞后态）；旧布局 `scripts/` 落位件没有锁写入者，恒走现口径；滞后不计入退出码（退出码语义见 `scripts` 手册对账器专节）。

模板生成件项目侧可能合法改写过（项目自有条款槽位本就设计为随生长追加），对账器只标"落后"不判"改过"——是否采纳新版条款由你按第 3 步逐件决定，执行体不得整文件覆盖。对账器对 `AGENTS.md`、现代布局 `rules/` 三件与 `rules/implementation/roles/` 三份合同做**规则块 ID 集核对**（抽取 `#### R-XX-NNN` 标题 ID 集合与包内模板比对）：实例缺块＝落后（逐块列 ID）；实例多余块＝**漂移**（计入漂移并 exit 1，不静默放过）；块内语义差异归独立 Review。旧布局角色合同从登记路径读取，只检查存在并提示人工核对；README、artifacts.yaml 等项目定制正文也只查存在，不据此宣称内容同步。

## 3. 差异清单确认（确认前零写入）

按 `SKILL.md` 主流程步骤 4 通用规则执行（含现状与目标、四类分组、执行形态与预估）；升级态额外要求：

- 差异清单按目标项目 `rules/assessment.md`「用户面输出」的差异清单形态呈现：摘要 3 行写件数与结论，明细逐项一句「这文件管什么」，整段可跳过。
- **将更新**一列逐件标注来源版本去向（旧拷贝 → 包新版），让你看清每一件跟不跟。
- 改过的文件逐件给三选项（保留你的改／跟包／登记分歧），你逐项裁决后才能进第 4 步。
- 新增件（包有而仓无，如新模板、新脚本）单列，标注其触发条件与生成义务（如 `delivery-rules.tmpl` 生成 `delivery.rules` 归仓根）。
- **将修改（项目外）**单列一组：宿主用户级配置逐条列目标路径、将追加的逐行片段与备份路径；未勾选写入时只列片段并标「未勾选，不写入」。写入由 `<pkg-dir>/scripts/host-config.sh` 执行（缺省 dry-run；写入须 `--write --confirm`），写前备份为 `<file>.bak.<UTC>`，标记块逐字一致即幂等跳过，标记块被人工改过即 exit 1 停手、不覆盖；备份路径与是否写入进收尾报告。
- 宿主能力写没写都登记 `facts/project/host-profile.md`（kind: adapter，四列格式见 `references/adapters/README.md`），多宿主多行，并逐条登记 `facts/project/artifacts.yaml`。

## 4. 对齐更新（确认后逐件）

提交面按目标项目纪律 §13 Git 提交执行（本手册不复写条款）：任何提交禁用 `--no-verify` 及等效跳钩子手段，门禁顺序冲突即停并修链，豁免须先开票登记理由与补偿验证。

- 规则权威＝目标项目 `rules/project.md` 的对齐更新节（发现被改过即停、写入前备份、重复执行结果一致），本手册不复制判据，只定顺序：
  1. 先更新脚本（`install.sh --target <repo-root>`：**不带门控开关＝全装**（票务、交付道、模块地图与升级对账能力）；要只装一部分才带 `--fast-lane`／`--ticket-ops`／`--module-map`。已一致的自动跳过、复制新增件；已存在且与包内基线不一致的件默认按**保留**处理——逐条点名、原文件进备份目录（`rules/implementation/scripts/.install-backup/<UTC>/`）、不覆盖；本次新增/跟新/保留三数、备份目录与变更清单文件（`rules/implementation/scripts/.install-changes/<UTC>.txt`）由安装器输出。**权限位随源件**：落位件权限位一律取包内源件（`umask` 与临时件 0600 不参与，旧版安装器把脚本落成 0600 的问题不再复现）；内容一致但权限位与源件不同的存量件（典型＝旧版装成 0600 的 `.sh`）在重装时按源件对齐，逐条出 `install: MODE-FIX:` 行并记入变更清单的「权限」行——只改权限位，不动内容、不写装机指纹锁；内容不同的**保留件**与**脚手架件**（存在即跳过）权限位一律不动。人工刻意改过权限位的件若不想被对齐，先按 §2 走保留裁决或自行记录。**滞后件跟新例外（`--follow-lag`）**：带该参数时安装器对装机指纹锁证明「在盘内容＝某次装机基线」且该件相对 HEAD 无未提交改动的滞后件（§2 滞后态）放行覆盖为包新基线，覆盖前先把原文件备份进同一备份目录，逐件出 FOLLOW-LAG 行。该参数是人工升级决定的承接（承接第 1–3 步的确认结果），不是自动化常驻参数；锁整体不可解析、行不合法、指纹不符、相对 HEAD 有未提交改动或非 Git 语境仍一律停（写面 fail-closed，零覆盖零半套）。**源仓语境**：源仓/含包副本的仓安装目的地（`rules/implementation/scripts/`）与复制基线（`agent-up/scripts/`）是不同目录，安装器的包内误运行守卫只拦"目标即包根本体／目标＝脚本所在目录／落位目录＝脚本所在目录"三类自写自毁场景，源仓经 `install.sh` 正常安装，无须绕开脚本手工搬文件；
     - **源仓镜像面（本仓维护语境）**：源仓 `rules/implementation/scripts/` 下 mirror 类件是包侧 `agent-up/scripts/` 的生成物，不手工复制；改动包侧源后运行 `sh dev/tools/generate-mirrors.sh`（幂等、逐件 cmp 自证），只读核对用 `--check`（漂移/缺件 exit 1）；消费者逐件对齐仍走上一条 `install.sh`。package-only 件不生成；生成物不得手工编辑（check-package 检查 13 拦截）。
  2. 再配置面（`delivery.rules` 按模板生成或按 diff 逐节对齐——锚点行逐字匹配，禁手抄）；
  3. 后更新模板生成的文件（逐件：备份现件 → 按新模板重生成 → 项目自有条款与【按项目填写】值按现件回填 → 你确认关键条款 diff）；
  4. 每件更新后重跑该件配套验证（脚本 `sh -n`＋家族夹具；条款件过包对账器）。
- **目录 README 三步（`--init` 补缺失 → `--sync` 重建生成块（显式修复）→ `--check --freshness` 校验）**：生成器 `scripts/generate-dir-readmes.sh` 与范围规则 `scripts/dir-readme.rules` 随脚本同批落位（安装布局：脚本件与规则数据件都落 `rules/implementation/scripts/`，生成器按同目录定位规则表）；两者缺失时收口预检即 fail-closed，不按空范围放行。对范围内每个子目录：
  1. **init（补缺失）**：`sh <pkg-dir>/scripts/generate-dir-readmes.sh --target <repo-root> --init <rel-dir>` 生成四段骨架（一句话职责／`## 权威`／`## 读取禁忌`／`## 子目录`），判断位留 `【填写：…】`；目录不存在或 README.md 已存在即 exit 2 零写入。骨架占位须由 agent 按 `references/templates/dir-README.md.tmpl` 补写，**不得静默跳过缺失目录**。
  2. **sync（显式修复动作）**：`--sync` 只重建 `<!-- dir-readme: generated dir=<rel> -->` 至 `<!-- /dir-readme -->` 之间的子目录表（新增子目录出行、消失子目录删行），块外逐字节不动；无生成块的旧格式逐件 `SKIP`，不新建、不改写。**`--sync` 会写文件，只在人工确认后显式调用，改后由操作者提交**——收口链不调用它，收口遇漂移只阻断。
  3. **check（结构与生成块新鲜度）**：`--check` 零写入校验四段、行数、成员表、计数/状态句、引用路径与生成块成对；`--freshness` 零写入在内存重算 `--sync` 应产出的生成块并逐行比对，漂移即 exit 1 并逐条 `path:line: 缺失行／多余行: <原文>`（补 `--check` 单独发现不了的「新增子目录未入表」）。两者可连用，失败即停并逐条报 `path:line`；旧格式或块级结构不合规被拦时，先跑 `--migrate-dry-run`（加 `--diff` 看逐件详情）取迁移清单——**只出清单、不自动改写**，按清单人工裁剪确认后才落笔。
- 收口侧已按只读口径接线：close 与 flip／flip-index 至 done 在取锁与任何写入之前跑 `--check --blocks-only`（只校验含生成块的 README）＋`--freshness`，任一失败即 exit 1、本次零写入并指名 `path:line` 与断言；收口链**不调用 `--sync`**（漂移须按第 2 步显式修复并提交后再重跑）。升级完成后可用同款两检作为验证。
- **扫描范围收窄与存量子目录表迁移（范围规则跟新后必做）**：新版范围规则把嵌套依赖与前端构建产物（`**/node_modules/**`、`**/.next/**`、`**/.next-gate/**`）加入默认排除，扫描清单改为 Git 感知——取跟踪件＋未忽略未跟踪件（gitignored 构建目录与未跟踪产物不再入范围），无 Git 语境回退 `os.walk` 全树扫描。存量 README 按下面四步迁移，每步都可重复执行：
  1. **预演（只读）**：`sh <pkg-dir>/scripts/generate-dir-readmes.sh --target <repo-root> --migrate-dry-run --diff` 取迁移清单与逐件详情，零写入。
  2. **重建生成块**：`sh <pkg-dir>/scripts/generate-dir-readmes.sh --target <repo-root> --sync`——已排除目录（嵌套 node_modules、gitignored 构建目录）的行由生成器整行删除，块外正文逐字节不动；改后由操作者提交。
  3. **无生成块的旧格式**：`--sync` 逐件 `SKIP`、不新建不改写，收口门禁也不阻断（`--freshness` 只比对生成块）；要纳入新口径时把该 README 的子目录表用 `<!-- dir-readme: generated dir=<rel> -->` 与 `<!-- /dir-readme -->` 两行包住（表头与分隔行原样保留），再跑第 2 步。
  4. **复核（只读）**：`--check --blocks-only` 与 `--freshness` 两检零输出即迁移完成；任一漂移按 `path:line` 逐条修。
- **项目级叠加规则（可选 seed 与缺省行为）**：消费仓可在 `<repo-root>/project/dir-readme.rules` 追加自己的排除面，生成器与收口门禁按 `--target` 自动读取：只接受 `exclude <pattern>` 行，**追加**在包默认排除之后、不覆盖包默认；文件缺省即零叠加、不报错；含 `include` 行、行不合规或该路径是目录即 exit 2 fail-closed。seed 内容按项目改路径：

  ```text
  # 项目级目录 README 范围叠加：只写 exclude 行，追加在包默认排除之后。
  exclude vendor/**
  exclude .cache/**
  ```

  写完跑 `--check --blocks-only` 与 `--freshness` 复核；收口门禁日志打印「项目级叠加规则: 在场／缺省」。
- 生成器与范围规则表随安装政策（`install-policy.rules` 的 `fast-lane`／`ticket-ops` 两门控）在升级对齐时一并落位到 `rules/implementation/scripts/`，消费者无需手工放置；缺件时收口预检 fail-closed 指名。
- 解析器升级（共享解析库 `scripts/dp-load-rules.sh`＋载荷消费件 `check-artifacts.sh`／`check-stale-claims.sh`／`worktree-add.sh`；`export-payload.sh` 归仓根 `dev/tools/`，仅源仓语境）整件对齐包新基线：解析版本唯一来源＝解析库 `DP_PARSER_VERSION`，消费件头部 `# dp-parser: N` 为最低要求版注记，报「共享解析器版本漂移」即解析库落后；安装语境下解析库随 fast-lane 门控与消费件同批落位（安装闭包见 `scripts/install-policy.rules`）。文法与版本详见 `delivery-rules.md`。
- 用量计量器转镜像（`scripts/usage-report.sh`）：该件由历史仓侧专属件转为包侧源＋仓侧镜像，随 `fast-lane`／`ticket-ops` 两门控落位。源仓语境下仓侧同名件是 `dev/tools/generate-mirrors.sh` 的生成物，改动只落包侧源后重跑生成器；消费项目升级时按本节第 1 步 `install.sh` 对齐（已存在且与包内基线不一致的件默认保留并进备份目录，由你裁决保留改／跟包／登记分歧）。四宿主（dsh／opencode／claude／codex）存储落位与去重口径见 `references/adapters/README.md` 用量存储契约节；源不可用一律 `status=unavailable` 且 exit 0，不以 0 值伪装可用。
- 记录类产物（决策账本、状态索引、运行记录）与用户事实**不在升级范围**：模板升级不得覆盖（核心规则 C9 记录只追加口径），永不触碰。

## 5. 验证与收尾

- **收据残余门复跑（findings v1）**：包新版起审查收据带 findings 结构（severity／summary／disposition／ticket／reason）与残余硬出口门；升级后对存量票复跑 `sh rules/implementation/scripts/ticket-audit.sh <NN> --operation merge`：生效日前的旧收据按祖父态放行（零回扫，不误杀存量）；显式带 findings_version 或收据日期不早于生效日的收据须满足「PASS_WITH_NOTES 时 findings 非空、P1／P2 标 fixed、P3 标 accepted 且带 reason」，否则判 nonconformant。版本与生效日的单源是注册表 `audit-predicates.rules` 的 fr 行，缺行即 exit 2 fail-closed（门不得静默缺位）。P1／P2 修复后须重新审查并出新收据，不得在原收据上改 disposition。
- 全套验证：**源仓维护者**运行公开包自检 `sh dev/check-package.sh`（包检引擎与检查件位于源仓仓根 `dev/`，非载荷；**消费项目**跳过此项、只跑下述仓侧检查）；仓侧检查（装好的 check-artifacts/check-stale-claims/check-gates 一族）；`upgrade-check.sh` 复跑确认自动检查面差距清零。对 `README.md`、`artifacts.yaml` 和其他项目自有正文，工具只核存在性并输出“人工核对”，不能据此宣称无保留的全同步；其中目录 `README.md` 另按 §4「目录 README 三步」跑 `--check` 核验结构、`--freshness` 核验生成块与子目录一致（两者都只读；`--sync` 是显式修复动作，不属于校验），存在性通过不等于四段契约通过。
- **Derived 面回访**（升级专属步骤，项目地图回访面）：对账派生文件——项目地图触发矩阵命中而未生成＝欠账，补生成；已生成但代码拓扑已变未再生＝标 `stale`（生成物产物状态机口径，恢复前不当可信导航）。三态为本步骤自定义（比对轴是拓扑新鲜度，非 §2 的包版本轴）：未生成且命中＝欠账（补）、已生成且拓扑未变＝同步、已生成但拓扑已变未再生＝落后（再生）；漂移判定不适用（Derived 可再生，不存在"人工改过"保护面）。
- **模块地图存量重生成与指纹重置**（跟上本版清单口径后必做）：生成与指纹的输入集已收敛为同一份文件清单（`git ls-files --cached --others --exclude-standard`；非 Git 目录回退 `find`；只收录工作区实际在场的文件），默认排除改由规则表 `mm_exclude` 行承载，并新增可选项目级排除文件 `<repo-root>/facts/project/architecture/module-map.exclude`（每行一个模式；`#` 起注释行、空行忽略；行首 `/` ＝仓库根锚定路径前缀，否则＝任意层级路径段名；不支持通配符，含通配符或 `..` 段的模式即生成器 exit 2；文件不存在＝零项目排除，不报错）。存量收敛三步：① `sh rules/implementation/scripts/generate-module-map.sh <repo-root>` 重跑生成（Derived 整文件重建，`nodes`／`edges` 与 `workspace_fingerprint` 同步刷新）；② 目标仓此前若把构建产物或本地产物扫进了地图与指纹，先在项目级排除文件补齐模式再重跑一次；③ 重跑后的 `workspace_fingerprint` 即新基线——旧指纹一律作废，消费侧按 `rules/project.md` §5.5 判 stale 的比对从新值起算，不得手工改写地图内的指纹字段。
- **历史票清洗扫描**（升级专属步骤，历史票清洗面）：升级时对存量票面做一次清洗扫描，专找"看着像现行规定、实际已与权威层对不上"的危险内容——票面说明与 rules 三件/specs 冲突、`superseded` 票的说明仍被现行票引用、与新版模板条款相抵的旧口径句。输出危险票名单（票 id＋冲突点＋建议处置），**交用户逐票裁决**：名单本身零改写，裁决后走收口搬运（说明提炼进规则/事实层，R-DP-039 第 4 面）或替代标记（索引登记 `superseded_by`）。不升级时不主动扫描（翻到谁处理谁）。
- **升级演练（临时副本，零风险验证）**：正式动目标仓之前，先在临时副本上把同一套升级命令跑一遍——复制目标仓到 `mktemp` 目录并保留 `.git`（不保留则先 `git init` 建基线），记录升级来源提交（`git -C <副本> rev-parse HEAD`），按 §4 顺序执行 `install.sh <门控>`，然后逐项验收：
  1. 变更面核对：`git -C <副本> status --porcelain -uall` 逐行看，`rules/` 与 `.zcode/` 内不属于安装器落位路径（`rules/implementation/scripts/*`、`rules/implementation/references/*`）的改动计数必须为 0——非 0 即有人工搬运或安装器越界写。
  2. 与全新安装对照：同版本包在另一份裸初始化副本上装完后，`diff -r <演练副本>/rules <全新副本>/rules` 应无差异；有差异即说明演练副本带进了手工内容，先查清再进正式仓。
  3. 旧布局保留：旧 `scripts/` 内的件升级后仍在且字节不变（安装器不静默覆盖、不删除），对账器逐件标「旧布局」并提示人工核对，按 §3 确认后才移除。
  4. 人工漂移保留：预置一个与包内基线不一致的同名件，重跑安装器须按「保留」处理——逐条点名、原文件进备份目录、该件字节不变、退出 0；要覆盖为包新基线须先裁决并走 reconcile（锁可证明的滞后件用 `--follow-lag`）。
  5. 演练副本上复跑 `upgrade-check.sh`，按 §2 四态核对差距清零；新装目录若缺 Conditional 目录 README，按 §4「目录 README 三步」的 `--init` 补齐后再复跑。
- **本仓对抗回归**（**源仓维护者**执行；**消费项目**无此套件，跳过本节）：`sh <repo>/dev/tests/test-runner.sh --suite adversarial`（源仓仓根 `dev/tests`，非载荷）逐条真跑十条核心规则的负例与 G1–G5 正负例、一票 ready→done 正常路径，以及上面这套临时副本升级演练与安装后 `run-record` 落位；安装面场景需要 `install.sh` 在场（不在场的站按既有关卡显式 SKIP 并归主检出复跑；在链接 worktree 内跑该套件时正例引擎用临时副本，自拒面照常断言）。
- 收尾报告按 `SKILL.md` 步骤 9，额外列：更新件清单（旧→新）、改过件的裁决结果、登记同步情况（artifacts.yaml 条目 `generated_from`/update_policy 括注随更新件刷新）、清洗扫描结果（名单与你的裁决，未执行写 `N/A + reason`）。
- **对账报告标准四节**（升级对账的固定呈现格式，upgrade-check 输出即骨架，收尾报告照此四节组织、不再自由发挥）：①自动检查面——逐件列脚本、条件配置、规则块 ID 集结果；②差异面——落后/滞后/漂移/双布局冲突/分歧候选分类并附证据；③人工面——README、artifacts.yaml、块内语义与 Derived 回访结果；④结论行——自动检查面无差距且人工面已完成后才能称“全同步”，否则写明待核对项或待裁决差距数。

## 6. 包基线获取

包的新版本＝公开仓最新 main（`git clone`/`git pull` 更新包目录）；更新了什么读包根 `CHANGELOG.md`（每次发布一条）。没 pull 的旧包目录不能当升级基准——先更新包，再谈升级仓。

## 7. 升级汇报固定格式（脚本只给事实，能力由 agent 说）

升级对账器（`upgrade-check.sh`）末尾的「升级事实」行给出五类可核对事实：上次装机日期、新增/跟新/保留三数、备份目录、变更清单文件、更新日志待读日期区间。agent 面向用户汇报时说能力，**必须按以下固定格式**组织（不自由发挥、不把文件数当能力清单）：

```text
上次装机：<上次装机日期；锁缺失时照抄「日期未知」>
本次变化：新增 <n> 件、跟新 <n> 件、保留 <n> 件；备份在 <备份目录>；变更清单 <变更清单文件>
能力变化：<只引用「更新日志待读」区间内的 CHANGELOG 条目，逐条用大白话转述；区间无条目时明说「该区间没有条目，本次没有可汇报的能力变化」>
保留件：<逐条列脚本给出的保留件与处置建议；无则写「无」>
```

三条台词约束（每次汇报都适用）：

1. **只引用该区间条目**：能力变化只能来自脚本给出的「更新日志待读」日期区间内的 CHANGELOG 条目，区间外条目一律不提。
2. **区间无条目须明说**：区间为空时必须明确说「该区间没有条目，本次没有可汇报的能力变化」，不得用沉默或泛泛而谈敷衍。
3. **不许从文件名倒推**：不得根据新增/变更的文件名猜测能力（如看到 `module-map.rules` 就说"新增模块地图能力"），能力只以区间内 CHANGELOG 的文字为准；脚本没给的结论一律不下。

## 8. 模板与实例的结构分叉（章节单元差集、目标式追加与祖父口径）

本节是对 §2「规则块 ID 集核对」的结构补全。规则块 ID 集只覆盖带 ID 的规则块，而 `AGENTS.md`、
`rules/implementation/roles/*`、`rules/implementation/discipline.md` 等件两侧都没有规则块 ID
（或模板用粗体形态），旧口径下两侧空集即报「同步」——那是假绿。本节给出可机械核对的结构口径与合法改法。

### 8.1 结构单元与判定

- **规则块 ID**：标题形态 `#### R-XX-NNN` 与粗体形态 `**R-XX-NNN**` 同抽，双向全等是硬要求，
  **不设登记豁免**；两侧均无 ID 时报 `N/A`（空集不判同步），不再报「同步」。
- **章节单元**：H2/H3 各出两个键——编号键（`## 12.1 写入边界` → `12.1`）与去全角括注的标题键
  （`## 项目自有条款（本仓补充）` → `项目自有条款`）。逐对双向差集：
  - 实例独有且未登记 → `漂移`（exit 1，指名单元）；
  - 模板独有且未登记 → `落后`（exit 1，指名单元）；
  - 已登记 → `登记分歧`（只报、不计差距、exit 0）。
- **登记面**（两处，任一在场即生效；两处皆无则整节报 `N/A` 并维持单向章节口径）：
  - 包内 `references/upgrade.md` 的登记块（本节 8.6 的两个标记行之间）；
  - 仓侧 `rules/implementation/instance-divergence.rules`（消费仓登记自有分叉用，行式同语法）。
- 行式：`div <实例路径> <模板相对路径> <instance-only|template-only> chapter <单元>`；任一行不合式
  或标记块未闭合即 exit 2（fail-closed），登记面不会被静默忽略。

### 8.2 逐对结构差异与对齐策略

| 对（实例 ↔ 模板） | 实例独有 | 模板独有 | 对齐策略 |
| --- | --- | --- | --- |
| `AGENTS.md` ↔ `references/templates/AGENTS.md.tmpl` | 1（权威来源） | 1（治理层写前硬停） | 登记分歧；模板侧章节应下沉到实例，补齐后删登记行 |
| `rules/core.md` ↔ `references/templates/core.md.tmpl` | 0 | 0 | 已对齐（唯一两侧都带规则块 ID 的一对） |
| `rules/assessment.md` ↔ `references/templates/assessment.md.tmpl` | 2（项目自有条款＋一、需求请求目录与 Intake 边界） | 0 | 实例自有槽位，登记分歧；共享章节逐字对齐 |
| `rules/implementation/discipline.md` ↔ `references/templates/discipline.md.tmpl` | 5（项目自有条款＋四个子节） | 0 | 实例自有槽位，登记分歧；共享章节与规则块 ID 集逐字对齐 |
| `rules/project.md` ↔ `references/templates/project.md.tmpl` | 4（项目自有条款＋三个子节） | 0 | 同上 |
| `rules/implementation/roles/implementation.md` ↔ `references/templates/agents-implementation.md.tmpl` | 11 | 4 | 七节合同对四节骨架的已知分叉，登记分歧；收敛走 8.4 源仓例外 |
| `rules/implementation/roles/review.md` ↔ `references/templates/agents-review.md.tmpl` | 11 | 4 | 同上 |
| `rules/implementation/roles/commit.md` ↔ `references/templates/agents-commit.md.tmpl` | 11 | 4 | 同上 |
| `rules/implementation/roles/triage.md` ↔ `references/templates/agents-triage.md.tmpl` | 10 | 4 | 同上 |

两个计数即对账器 `登记分歧` 行打印的数；逐单元清单以 8.6 登记块为准。

### 8.3 目标式追加的合法口径（同时改模板与实例）

适用于任何一对，**尤其 `rules/implementation/discipline.md` ↔
`agent-up/references/templates/discipline.md.tmpl`**：

1. **允许改哪些区**
   - 两侧**共享章节**（编号与标题逐字相同的章节）：可同步改写，改后两侧标题仍须逐字一致。
   - 实例的**项目自有条款槽位**（`项目自有条款` 及其子节）：实例自有，可自由增删改，不进模板。
   - **新增章节**：必须两侧同时新增且编号与标题逐字相同；只加一侧即未登记分叉（exit 1）。
   - **规则块**：两侧 ID 集必须双向全等（标题形态与粗体形态都算），不设登记豁免。
2. **必须同步什么**
   - 章节标题逐字一致（编号键与标题键都算单元）；新增或删除章节两侧同步；
   - 规则块 ID 集双向全等；
   - 受控词表（`enum-parity.rules` 各组；提交类型组以实例 `type ∈` 行为权威源、模板为载体）；
   - 登记块：新增合法分叉同步加登记行，收敛后删登记行。
3. **怎么自证没有丢实例自有内容**（两条都要跑，任一不过即停）
   ```sh
   # ① 实例侧零删除行：必须真取到 diff；取不到（非仓／git 失败／路径写错）即失败，不得把空输入当 0
   git diff -U0 -- rules/implementation/discipline.md > /tmp/uc-inst.diff 2>/tmp/uc-inst.err \
     || { echo '自证①失败：取不到实例 diff'; cat /tmp/uc-inst.err; exit 1; }
   [ -s /tmp/uc-inst.diff ] || { echo '自证①失败：实例 diff 为空（未改实例或基线写错）'; exit 1; }
   del=$(grep -c '^-[^-]' /tmp/uc-inst.diff || true)
   [ "$del" -eq 0 ] && echo '自证①通过' || { echo "自证①失败：实例删除 $del 行"; exit 1; }
   # ② 对账器全绿：登记分歧只报不计差距；未登记分叉与落后/漂移即 exit 1
   sh agent-up/scripts/upgrade-check.sh "$PWD/agent-up" "$PWD" > /tmp/uc.out 2>&1 \
     && echo '自证②通过' || { echo '自证②失败：见 /tmp/uc.out'; grep -E '漂移|落后' /tmp/uc.out; exit 1; }
   grep -E '登记分歧' /tmp/uc.out
   ```
   ①的删除行数必须为 0（除非该删除同时发生在模板侧且登记块同步删行）；②必须打印 `自证②通过`，
   且 `登记分歧` 的实例独有计数不得小于改前值——丢内容即登记项变少，差额单元会作为未登记分叉转红。
4. **怎么过 upgrade-check**：②exit 0 即过。源仓跑 `sh dev/check-package.sh` 时，检查 38
   （实例/模板结构对账）以同一条命令复跑，同源判定。
5. **不得做的事**：不得只改一侧后靠改登记块掩盖；不得把规则块 ID 分叉写进登记块（登记块只接受
   `chapter` 单元）；不得为过门禁删改既有登记行以外的内容。

### 8.4 无重生成通路与唯一合法出口

`agent-up/scripts/install-policy.rules` 全文没有 `discipline.md.tmpl`、`agents-implementation.md.tmpl`、
`agents-review.md.tmpl`、`agents-commit.md.tmpl`、`agents-triage.md.tmpl` 的 `ip_file`／`ip_scaffold`
落位行（脚手架只有 `scripts-README.md.tmpl` 与 `issues-README.md.tmpl` 两件），因此
`rules/implementation/discipline.md` 与 `rules/implementation/roles/*.md` **没有模板→实例的重生成通路**：
`install.sh` 不会重生成它们，§4 步骤 3 的「按新模板重生成 → 回填自有条款」在这几件上无法机械执行。

- **唯一合法出口＝源仓例外先修包**：把实例侧现值翻进包内模板（落点必须先是包），按交付流程推送并
  同步本机技能，再以消费者身份用本机技能包基线复跑对账器至全同步；顺序不可倒置，禁止绕开修包
  直接手工搬文件「修仓」。
- 通路补齐之前，8.3 的**人工双写**是唯一允许的改法：两侧同改＋自证①②＋登记块同步。
- 补通路（给 `install-policy.rules` 加落位行或补生成器）属包侧结构变更，须另开票授权，本节不代为授权。

### 8.5 祖父口径（已收口票不追溯判红）

- 新判定只对**登记面在场之后新出现的分叉**判红；已收口票留下的现存分叉逐单元登记在 8.6 登记块，
  判为 `登记分歧`：只报、不计差距、exit 0。**已收口票不因本节判定被追溯判红。**
- 机械核对：跑对账器时 `登记分歧 N 项` 即现存分叉全集；删掉任一登记行 → 该单元立即转红；
  在实例新增任一未登记章节 → 立即转红；两侧同加同标题章节 → 不产生分叉。
- 登记块是待收敛清单而非永久豁免：收敛（模板下沉或实例上收）后必须删掉对应登记行；
  登记块只接受 `chapter` 单元，规则块 ID 集不设登记豁免。

### 8.6 分叉登记块（机器读；对账器按标记行解析，行式见 8.1）

登记块是**待收敛清单**（祖父口径的机器读载体）：登记项只报不计差距；收敛（模板下沉或实例上收）后
必须删掉对应行，否则对账器会把已消失的分叉继续计入登记计数。块内 `#` 开头为注释行。

<!-- agent-up:divergence-registry:begin -->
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

## 9. 本版新增面逐项升级卡（391–408）

本节只给「要不要跟、动哪、怎么验」三件事，条款正文仍以各权威件为准，不在本手册复制。执行顺序＝§2 盘点、§3 确认后按表逐项；每项做完跑右侧验证命令，表后再走 §5 收尾。

| 面 | 升级动作（消费仓） | 验证命令 |
| --- | --- | --- |
| 391 用户面输出新节 | 按 §4 步骤 3 用包模板重生成 `rules/assessment.md` 并回填项目自有条款；`AGENTS.md` 与 `rules/implementation/roles/triage.md` 只同步引用，不手写正文。 | `grep -n '^### 用户面输出' rules/assessment.md` |
| 392 目录 README 新范围与迁移 | 取新 `generate-dir-readmes.sh`＋`dir-readme.rules`；先 `--migrate-dry-run --diff` 看清单，再显式 `--sync`，改后提交。 | `sh rules/implementation/scripts/generate-dir-readmes.sh --target <项目根> --check --blocks-only` 与同命令 `--freshness` |
| 393 模块地图新范围与迁移 | 取新 `generate-module-map.sh` 与规则表；按 §5「模块地图存量重生成与指纹重置」三步重跑，旧指纹作废。 | `sh rules/implementation/scripts/generate-module-map.sh <项目根>` 后核对 `facts/project/architecture/module-map.json` 的 `workspace_fingerprint` 已刷新 |
| 394 安装权限位修复 | 重跑 `install.sh`；存量 0600 脚本按源件对齐并出 `MODE-FIX` 行，只改权限不动内容。 | `find rules/implementation/scripts -name '*.sh' ! -perm -u+x -print`（应零输出） |
| 395 审查收据残余门 | 取新 `ticket-audit.sh` 与 schema/注册表；存量票收据按祖父口径放行，新收据按 findings 版本执行。 | `sh rules/implementation/scripts/ticket-audit.sh <NN> --operation merge` |
| 396 验证分层 | 取新 `ticket-run.sh` 与提交钩子映射；实现/审查阶段用点名单套件，合并门仍只跑一次 `verify-full`。 | `sh rules/implementation/scripts/ticket-run.sh <NN> verify-full`（票站内） |
| 397 批量检查入口 | 取 `check-batch.sh`＋`check-batch.rules`；`verify-full` 自动经批量入口，项目级叠加表按需自备。 | `sh rules/implementation/scripts/check-batch.sh --group verify-full --repo-root <项目根>`（源仓；消费仓无 dev 套件时用 `--help` 核对落位） |
| 398 usage 导出 | 取新 `usage-report.sh`；按宿主 `--host` 或 `--store` 指定源，源不可用记 `unavailable` 不伪造。 | `sh rules/implementation/scripts/usage-report.sh --host <宿主> --sessions <会话 id> --json` |
| 399 worker 隔离规格 | `rules/implementation/discipline.md` 无模板→实例重生成通路：按 §8.3 两侧同改＋自证①②，或走 §8.4 源仓例外先修包；规格全文在源仓 `facts/requirements/specs/worker-process-isolation.md`，消费仓以落位章节为执行面。 | `grep -n '^## 14\.' rules/implementation/discipline.md` |
| 400 worker 进程 | 取 `worker-run.sh`；`ticket-run <NN> implementation 或 review --worker process` 在独立进程执行，主会话只收一行路径。 | `sh rules/implementation/scripts/worker-run.sh --help`；实跑后读 stdout 的 run record 路径 |
| 401 worker 精简与度量 | 取新 `usage-report.sh` 的 `--runs` 聚合；启动底噪与固定基线只在源仓 `agent-up/scripts/worker-config/`，不随安装闭包分发。 | `sh rules/implementation/scripts/usage-report.sh --runs facts/requirements/runs`；源仓另跑 `sh agent-up/scripts/worker-config/measure-startup.sh --phase implementation --repo-root . --json` |
| 402 计数单源 | 消费仓无载荷动作；源仓包检 43 核文档数字与 schema 派生值。 | 源仓：`sh dev/tests/test-runner.sh --suite check-package`（消费仓记 N/A + reason） |
| 403 派发前影响扫描 | 取 `impact-scan.sh`；编排入口 `ticket-run <NN> impact` 读票面 boundaries 逐路径扫描，未识别不猜。 | `sh rules/implementation/scripts/ticket-run.sh <NN> impact` 或 `sh rules/implementation/scripts/impact-scan.sh <路径>...` |
| 407 成本验收报告 | 报告脚本只在源仓/包侧 `agent-up/scripts/cost-report.sh`，不随安装闭包落位；消费仓此项记 `N/A + reason`，不伪造安装命令。 | 源仓：`sh agent-up/scripts/cost-report.sh "$PWD"`；源仓套件 `sh dev/tests/test-runner.sh --suite context-cost` |
| 408 模板与实例结构分叉口径 | 对账器已启用章节双向差集；新分叉先按 §8.3 目标式追加/双写，收敛前登记 §8.6，实例自有章节写仓侧 `rules/implementation/instance-divergence.rules`。 | `sh <包目录>/scripts/upgrade-check.sh <包目录> <项目根>` 看 `登记分歧` 与 `汇总` 行 |

升级卡之外仍须完成 §5 的收据复跑、Derived 回访、历史票清洗与临时副本演练；`upgrade-check` 只自动核对可机械比对的面。

## 10. 每波发布清单（出口动作，推送单独授权）

每个导出波按下列顺序收口，缺一项即不出波：

1. **CHANGELOG 每波一条**：在包根 `CHANGELOG.md` 顶部按日期降序加一条；只写消费者视角的新增/行为变化与「要不要跟」，溯源细节不展开。同一天多波合并为一条并在标题写波号。
2. **export-payload 试跑**：在源仓跑 `sh dev/tools/export-payload.sh --dry-run <仓根>`，全程零远端写、零本地分支写；记录载荷件数、树比对与 check-package 结果、差异摘要。试跑不等于推送。
3. **推送单独授权**：真跑 `export-payload.sh`（不带 `--dry-run`）与任何 `git push` 前，必须取得用户对该波的明确发令；本手册不代授权，执行体不得自行推送。
4. **发布前套件**：`sh dev/check-package.sh`、点名单套件与镜像 `--check` 全绿；镜像生成物不得手工编辑。
5. **发布后核对**：以消费者身份用本机技能包基线复跑 `upgrade-check.sh`，确认自动检查面无差距；人工面与 Derived 另按 §5 完成。

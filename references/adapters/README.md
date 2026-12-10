<!-- Input: 同级适配手册（`capability-contract.md`、`adapter-template.md`、五份宿主映射文件与独立执行体状态数据表 `adapter-diffs.rules`）的定位、来源状态与短码投影（机器真相＝`../../../dev/package-manifest.rules` adapter-registry 节），以及 `../README.md` 对本目录的登记。 -->
<!-- Output: `agent-up` 运行时可读取的平台适配目录索引：直接成员登记与短码导航投影（不另立登记事实）。 -->
<!-- Pos: Skill 参考资料平台适配目录索引；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# 平台适配

本目录承载 `agent-up` 运行时读取的宿主能力契约与宿主映射手册。适配层是运行时映射，不是事实源；事实源是平台无关角色合同（目标项目 `<role-contract-dir>/`）与核心协议。成员清单与本目录实际文件一致，增删手册必须在此登记，不静默增删。

`<role-contract-dir>` 是目标项目已登记的角色合同目录变量：新项目默认为 `rules/implementation/roles`；旧项目兼容模式读取其登记的等价目录（通常为 `docs/agent/roles`），保留既有文件，不自动迁移。宿主映射示例必须在生成时展开该变量，不能把任一布局写成所有项目的唯一事实源。

## 目录清单

| 名字 | 地位 | 规则块短码 | 功能 |
| --- | --- | --- | --- |
| `README.md` | 目录索引 | 无 | 说明本目录用途、C0–C3 到模型档位的派生表、短上下文别名取值与到线行为两张受控词表，并登记直接成员。 |
| `adapter-template.md` | 平台适配文件结构模板（单文件 per 平台基线） | `AT` | 新建 `<host>.md` 的结构基线：必填段落与骨架（四段＝公共规则唯一权威指针、独立执行体声明与降级路径、模型档位可用性、短上下文别名与到线策略）；公共规则只留唯一权威指针，不复制规范正文。 |
| `capability-contract.md` | 宿主能力契约手册（adapters/ 内宿主映射文件的共同上游） | `CC` | 九能力基元、两层协作→能力表（路由层 Triage＋编码层三阶段；历史 Intake 行已于 2026-10-23 退役，现行口径不含该行）、required_capabilities 声明规则、无 subagent 降级路径（含分级交付道车道衔接注记）、微任务道能力束、readonly_enforcement 只读约束等级模型（四级＋pending）与 git_write_enforcement execute 行 git 写强制等级、capability profile 档位定稿、platform 枚举扩展登记。适配器公共规则的唯一权威。 |
| `adapter-diffs.rules` | 独立执行体状态数据表（五宿主状态机器数据行；数据＝机器真相，宿主 Markdown＝现行文档基线） | 无 | executor-status 单节机器数据行（`pm_adapter_exec <platform> <status> <anchor>`：独立执行体状态与宿主 §2.4 声明句锚语）；与五份宿主映射文件 §2.4 的一致性由 `check-package.sh` 检查 27 机械核对，锚语不在场即 FAIL 指名宿主（表文修正归人工裁决，不静默互改）。原能力对照、角色映射与方言签名三节于 2026-11-19 随工具对照表退役，本表不再承载。 |
| `zcode.md` | zcode 宿主映射手册（运行时映射，不是事实源） | `ZC` | 独立执行体状态声明（local-observation，官方指针未核验）；公共规则只留 capability-contract 指针；§2.6 模型档位可用性登记分档能力、角色级模型键、思考等级与三档取值来源；§2.7 短上下文别名与到线策略登记别名取值、到线行为、显式覆盖与降级记录格式。 |
| `claude-code.md` | claude-code 宿主映射手册（运行时映射，不是事实源；shell hooks 代表） | `CL` | 独立执行体声明（supported）；公共规则只留 capability-contract 指针；§2.6 模型档位可用性登记分档能力、角色级模型键、思考等级与三档取值来源；§2.7 短上下文别名与到线策略登记别名取值、到线行为、显式覆盖与降级记录格式。 |
| `codex.md` | codex 宿主映射手册（运行时映射，不是事实源；规则文件代表） | `CX` | 独立执行体声明（supported）；公共规则只留 capability-contract 指针；§2.6 模型档位可用性登记分档能力、角色级模型键、思考等级与三档取值来源；§2.7 短上下文别名与到线策略登记别名取值、到线行为、显式覆盖与降级记录格式。 |
| `pi.md` | pi 宿主映射手册（运行时映射，不是事实源；插件扩展代表） | `PI` | 独立执行体声明（默认无内置，none）；公共规则只留 capability-contract 指针；§2.6 模型档位可用性登记分档能力、角色级模型键、思考等级与三档取值来源；§2.7 短上下文别名与到线策略登记别名取值、到线行为、显式覆盖与降级记录格式。 |
| `dsh.md` | dsh 宿主映射手册（运行时映射，不是事实源；插件扩展第二代表） | `DS` | 独立执行体声明（按 profile 区分，profile-dependent）；公共规则只留 capability-contract 指针；§2.6 模型档位可用性登记分档能力、角色级模型键、思考等级与三档取值来源；§2.7 短上下文别名与到线策略登记别名取值、到线行为、显式覆盖与降级记录格式。 |

## 短码投影（导航，非登记事实）

- 本 README 目录清单表的短码列是导航投影：宿主短码（`ZC`/`CL`/`CX`/`PI`/`DS`）与宿主绑定事实（platform/shortcode/adapter_file/evidence_status）的机器真相唯一承载于 `../../../dev/package-manifest.rules` `adapter-registry` 节，短码全局唯一由该节单源验证；表列与 `../README.md` adapters 行的一致性由 `check-package.sh` 检查 26 机械核对，漂移即 FAIL（表文修正归人工裁决，不静默互改）。非宿主短码 `AT` = `adapter-template.md`，`CC` = `capability-contract.md`，与 templates/protocol 短码同源登记于同表 `shortcodes` 节。去重后五宿主映射文件不设 `R-<短码>-` 规则块，宿主短码作导航与登记标识保留。
- 新增宿主适配（R-CC-005 收敛后口径）：先在 `../../../dev/package-manifest.rules` `adapter-registry` 节登记四字段行（数据先行，短码两字母不与既有重叠），再按 `capability-contract.md` R-CC-005 落 platform 枚举登记处、按 `adapter-template.md` 结构基线创建 `adapters/<host>.md` 并在 `adapter-diffs.rules` 补一行 executor-status；shortcodes 节镜像行与本 README、`../README.md` 投影行随动，漏项由检查 26/27 指名。

## 模型档位派生表

模型档位是复杂度的派生值，不是独立判级标准：C0–C3 判级只按 `../protocol/complexity-profile.md` §2.1 执行，档位按本表机械取值，不得反向用档位改判复杂度。

| 复杂度 | 模型档位 | 与 `../protocol/complexity-profile.md` §2.1 对应行（触发条件摘要） |
| --- | --- | --- |
| C0 | small | 仅文档、登记、注释或不影响运行行为的元数据，单上下文直接交付 |
| C1 | standard | 单一模块或治理件内的行为/配置变更，单上下文直接交付 |
| C2 | strong | 跨 2 个既有模块或改 1 个公共接口，一个上下文可完成并验证 |
| C3 | 不派发（先拆为 C0–C2 垂直票） | 不得直接开工，先拆垂直票或升级协调 |

- 本表恰四行、无第五档；C0–C2 行的第二列是模型档位，C3 行的第二列是拆票动作而非档位。
- 档位落到宿主的方式由各宿主文件 §2.6 决定：可逐档宿主按档位选择模型；仅单档或不可分档宿主按该节登记的取值与降级记录格式执行，不虚构键名、不把未核实键写成已支持。
- 「模型档位」与 `capability-contract.md` R-CC-003 的 capability profile 档位（minimum／full）是两套维度：前者选推理成本，后者定能力覆盖，互不替代。
- 派发选型取两维：模型档位按本表由复杂度派生，思考等级由任务类型定（取值表见 `../templates/assessment.md.tmpl`「派发选型」）；两维结果写入委派合同 CONSTRAINTS 文本。

## 短上下文别名与到线词表

五份宿主映射文件的 §2.7 登记短上下文别名取值、到线行为、能否被 Agent 工具显式 `model` 覆盖与降级记录格式；两张受控词表是本节的唯一取值来源，宿主文件的对应 bullet 不得越表取值。别名取值与到线行为都以实测为准：未实测一律记 `待实测`，不以推测或代码阅读替代运行实测。

### 别名取值词表

| 取值 | 单位与含义 | 登记准入 |
| --- | --- | --- |
| `262144 token` | 262144 个 token（约 256Ki）：短上下文别名声明的上下文窗口上限 | 须有本机实测（命令、环境、日期、结果落 Implementation Checkpoint）方可登记 |
| `1048576 token` | 1048576 个 token（约 1Mi）：满上下文别名口径，作短上下文对照登记 | 同上 |
| `待实测` | 取值未实测（本机无该宿主环境，或未核对该别名） | 登记时须在降级记录格式写明待补的实测项 |

### 到线行为词表

| 取值 | 含义 | 登记准入 |
| --- | --- | --- |
| `压缩` | 到线前或到线时压缩上下文后继续，请求不被直接拒绝 | 须有实测证据（命令、环境、日期与结果）方可登记 |
| `硬拒绝` | 到线即拒绝该请求，不做压缩 | 同上 |
| `待实测` | 到线行为未实测，不得以推测或代码阅读替代 | 登记时须在降级记录格式写明待补的实测项 |

- 口径说明：`max_context_size` 是别名声明的上下文窗口上限，`max_input_size` 是输入上限；两者都可能构成到线条件，任一未实测即记 `待实测`，不把窗口上限直接写成到线行为。
- 显式覆盖列的取值集为 `可`／`否`／`待实测`，由 `check-package.sh` 检查 37 断言（与 §2.6 分档能力三值同款引擎内闭集，不另设词表）。

## 宿主配置对账与 host-profile

宿主用户级配置里该写什么、实际写没写，逐宿主登记到目标项目的 `facts/project/host-profile.md`（`kind: adapter`，`lifecycle: Adapter`，并随 `facts/project/artifacts.yaml` 登记）。该文件不属包内模板，成员随宿主数量生长；表格固定四列，一个宿主一行：

| 宿主 | 三档取值 | 落地方式 | 状态 |
| --- | --- | --- | --- |
| `<宿主>` | `small=<值>；standard=<值>；strong=<值>`，不可分档写 `仅单档：<值>` | 用户级配置文件路径＋写入键名；或 `不写（仅片段）` | `已写入`／`仅片段`／`降级 inherit＋原因`／`待实测` |

- 状态取值恰四个：`已写入` 表示标记块已落盘且与期望一致；`仅片段` 表示只给用户片段、未写入；`降级 inherit＋原因` 用于宿主不能逐档落值的场合，原因写明依据（如仅单档）；`待实测` 用于键名或取值未经本机实测，不得以推测代替。
- 写没写都登记：只给片段时状态写 `仅片段`，不留空行、不省略行。多宿主多行；同一宿主再次对账更新原行，不追加重复行。
- 「三档取值」列同时承载该宿主可选模型清单：初始化时逐档登记该宿主可选的模型标识；该列未登记或清单过期时按 `inherit` 执行，不现场探测。
- 写入与对账的引擎是包内 `scripts/host-config.sh`（缺省 dry-run 零写入；写入须 `--write --confirm`）；该脚本只从包目录运行（调用方按 `<pkg-dir>/scripts/` 路径调用，包目录指初始化时在场的 skill 包根），不随安装落位目标项目；标记块、备份、幂等与冲突停手口径以该脚本 `-h` 输出为唯一权威，本节不复写。

## 公共规则去重

宿主映射文件只承载宿主差异面；公共规则（映射免责、能力声明、能力映射同步义务、readonly 等级、无 subagent 降级路径与记录义务、档位、platform 扩展）的唯一权威是 `capability-contract.md`，每份宿主文件只保留「§2.1 公共规则唯一权威（指针）」一段，不设规则块、不复述规范正文。`adapter-template.md` 同步收敛为结构基线（骨架与必填段说明）。复发护栏＝`role-prompt` 套件 P6（五宿主指针在位＋零规则块＋零公共规则正文）与 N6（公共规则正文回写即失败），以及 `check-package` 检查 14/22/27。

## 独立执行体状态登记

五宿主「有没有真 subagent」无法从公共规则推导，且直接决定要不要走无 subagent 降级路径，故单列人登记面：`adapter-diffs.rules` 的 executor-status 节每平台恰一行（`pm_adapter_exec <platform> <status> <anchor>`，status ∈ supported/none/profile-dependent/local-observation），宿主文件 §2.4 的声明句须含该行锚语原文（`grep -F` 口径，不规约化）。数据表是唯一人登记面，漂移由 `check-package.sh` 检查 27 指名宿主；表文修正归人工裁决，不静默互改。

- 迁移注记（2026-11-19）：原 §2.2 能力→宿主工具对照表、§2.3 三角色能力映射表与 §2.5 方言承载模板自本目录五份宿主文件删除，**无替代件**：工具名与方言形态由使用者在自己项目的宿主实例里按官方文档处理，本包不预映射；既有已挂载入口不受影响，公共规则与档位、短上下文别名口径不变。

## 用量存储契约（四宿主）

`../../../scripts/usage-report.sh` 是多宿主用量计量的实现权威（只读宿主存储、零写入、零网络、不输出会话正文）；本节只登记四宿主的存储落位与去重口径，作为该脚本 `-h` 与头注的人读投影，不另立执行契约。

| 宿主 | 存储落位 | 读取口径 | 去重口径 |
| --- | --- | --- | --- |
| dsh | `<DSH_HOME>/sessions/--<cwd 编码>--/<id>/session.v4.jsonl.zstd` | `zstd -dc` 后 `type=assistant/message` 记录的 `data.usage` 三键（`inputTokens`／`cacheReadTokens`／`outputTokens`）求和，`calls`＝条数 | 不去重（历史口径不变） |
| opencode | SQLite 库（`--store` 显式给库文件，或源目录内 `opencode.db`／`*.db`／`*.sqlite`）的 `message` 表 `data` 列 JSON | 先把库与 `-wal` 复制到临时目录再读副本（源目录零写入，不产生 `-shm`／`-wal`；副本不可建即 `status=unavailable` 并在 stderr 声明降级，不回落为写源），`tokens` 的 `input`／`output`／`cache.read` 三键求和；`reasoning` 属 output 子集不重复计入，`cache.write` 不计 | 按 `message` 行 `id` 去重；缺表／缺列／不可读／无匹配会话即 `status=unavailable` |
| claude | `<dir>/<id>.jsonl` 与 `<dir>/<id>/**/*.jsonl`（含 sidechain 文件） | `message.usage` 的 `input_tokens`／`cache_read_input_tokens`／`output_tokens`，无 `usage` 的记录不计 | 按 `message.id`（缺省回落 `uuid`／`requestId`）全局去重；`isSidechain` 记录同命名空间计入一次，不漏算不双算 |
| codex | 与 claude 同款 jsonl 落位 | 累计快照 `total_token_usage` 的 `input_tokens`／`cached_input_tokens`／`output_tokens`，取最终累计值；只有 `last_token_usage` 时按逐条求和 | 同一累计快照重复上报只计一次 |

- 不可用语义：目录缺失、日志损坏、SQLite 不可读、无匹配会话一律 `status=unavailable` 且 exit 0，不输出 0 值伪装可用；参数错误（缺会话 id、未知参数、非法 id、未知宿主、glob 零命中）仍 exit 2。
- `--json` 保持 `schema_version=1` 主结构不变、只增字段：逐会话与合计各补逐条峰值 `peak_input`／`peak_cache_read`／`peak_output`／`peak_total`／`peak_at`，并补 `host` 与 `mode`（`sum`｜`cumulative`）；既有五键（`calls`／`input`／`cache_read`／`output`／`total`）语义不变。
- opencode 不在本包 platform 枚举与适配器注册表内（不新增宿主登记）；本节只登记其会话存储契约，供计量器读取。

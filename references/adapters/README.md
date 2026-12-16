<!-- Input: 适配手册、宿主映射与状态数据表的定位与短码投影。 -->
<!-- Output: 平台适配目录索引与直接成员登记。 -->
<!-- Pos: references/adapters/README.md；更新同步本注释与目录 README。 -->

# 平台适配

本目录承载宿主能力契约与宿主映射；适配层是运行时映射非事实源。`<role-contract-dir>` 生成时展开（新项目 `rules/implementation/roles`，旧兼容 `docs/agent/roles`）；机器真相＝`../../../dev/package-manifest.rules` adapter-registry 节。

## 目录清单

| 名字 | 地位 | 规则块短码 | 功能 |
| --- | --- | --- | --- |
| `README.md` | 目录索引 | 无 | 成员登记、模型档位派生表、短上下文别名/到线词表、host-profile。 |
| `adapter-template.md` | 结构模板 | `AT` | 新建 `<host>.md` 结构基线（四段：权威指针、独立执行体声明、模型档位、短上下文别名）。 |
| `capability-contract.md` | 能力契约手册 | `CC` | 九能力基元、两层协作能力表、required_capabilities、降级路径、readonly/git 写等级、档位、platform 枚举。 |
| `adapter-diffs.rules` | 执行体状态数据表 | 无 | `pm_adapter_exec <platform> <status> <anchor>` 五行；与宿主 §2.4 声明句由检查 27 核对。 |
| `zcode.md` | zcode 宿主映射 | `ZC` | 差异面：执行体状态、模型档位、短上下文别名。 |
| `claude-code.md` | claude-code 宿主映射 | `CL` | 同上（shell hooks 代表）。 |
| `codex.md` | codex 宿主映射 | `CX` | 同上（规则文件代表）。 |
| `pi.md` | pi 宿主映射 | `PI` | 同上（插件扩展代表）。 |
| `dsh.md` | dsh 宿主映射 | `DS` | 同上（插件扩展第二代表）。 |

短码 `ZC`/`CL`/`CX`/`PI`/`DS`/`AT`/`CC` 登记于 package-manifest shortcodes；新增宿主先登记 adapter-registry 四字段行，再按 R-CC-005 登记枚举、按 `adapter-template.md` 建文件并在 `adapter-diffs.rules` 补行。

## 模型档位派生表

| 复杂度 | 模型档位 | 触发条件摘要 |
| --- | --- | --- |
| C0 | small | 仅文档/登记/注释/元数据 |
| C1 | standard | 单模块或治理件内行为/配置变更 |
| C2 | strong | 跨 2 既有模块或改 1 公共接口 |
| C3 | 不派发（先拆为 C0–C2 垂直票） | 不得直接开工，先拆票或升级协调 |

档位由复杂度派生（`../protocol/complexity-profile.md` §2.1），不得反向改判；落宿主见各宿主 §2.6；与 capability profile（minimum/full）正交。

## 短上下文别名与到线词表

### 别名取值词表

| 取值 | 含义 | 准入 |
| --- | --- | --- |
| `262144 token` | 约 256Ki 上下文窗口上限 | 须有本机实测（命令/环境/日期/结果） |
| `1048576 token` | 满上下文对照 | 同上 |
| `待实测` | 未实测 | 降级记录写明待补项 |

### 到线行为词表

| 取值 | 含义 | 准入 |
| --- | --- | --- |
| `压缩` | 到线前压缩后继续 | 须有实测证据 |
| `硬拒绝` | 到线即拒绝 | 同上 |
| `待实测` | 未实测 | 降级记录写明待补项 |

`max_context_size`/`max_input_size` 任一未实测记 `待实测`；显式覆盖取值 `可`/`否`/`待实测`。

## 宿主配置对账与 host-profile

目标项目 `facts/project/host-profile.md`（`kind: adapter`，`lifecycle: Adapter`，入 `artifacts.yaml`）四列一行一宿主（宿主｜三档取值｜落地方式｜状态：`已写入`/`仅片段`/`降级 inherit＋原因`/`待实测`）；写没写都登记，同宿主更新原行；引擎 `scripts/host-config.sh`（dry-run 缺省；`--write --confirm`）。

## 用量存储契约（四宿主）

`../../../scripts/usage-report.sh` 为多宿主用量计量实现（只读、零写入、零网络、不输出正文）：dsh 用 zstd 解 `session.v4.jsonl.zstd` 的 `data.usage` 三键；opencode 复制 SQLite 库副本读 `message.data` JSON（源零写入，不可用即 unavailable）；claude 读 jsonl `message.usage` 按 message.id 去重；codex 取累计快照最终值。不可用一律 `status=unavailable` exit 0，参数错误 exit 2；`--json` schema_version=1 只增字段（`peak_*`、`host`、`mode`）；opencode 不新增 platform 登记。

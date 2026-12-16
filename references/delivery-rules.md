<!-- Input: delivery.rules 四节文法、共享解析库解析口径与版本事实。 -->
<!-- Output: 文法与版本权威说明：四节锚点、指令全集、fail-closed 六规则、版本单源。 -->
<!-- Pos: references/delivery-rules.md（不进口目标项目）；文法演进同步本说明与解析库。 -->

# delivery.rules 文法与版本说明

仓根 `delivery.rules` 为行式配置：四节锚点＋`dp_` 指令行。解析统一经同目录 `scripts/dp-load-rules.sh`（`dp_load_rules <repo-root> <错误前缀>`）。

## 消费者与消费节

| 消费者 | 消费节 | 读取字段 |
| --- | --- | --- |
| `dev/tools/export-payload.sh` | payload | `DP_ROOT`/`DP_REMOTE`/`DP_TARGET`/`DP_LOCAL_REF`（未声明拒跑） |
| 采纳仓 pre-push 安检 | boundary | `DP_FORBID` |
| `scripts/check-artifacts.sh` | calibration | `DP_EXEMPT` |
| `scripts/check-stale-claims.sh` | calibration | `DP_STALE_LIT` |
| `scripts/worktree-add.sh` | main-only | `DP_MAINONLY`/`DP_MAINONLY_DECLARED`（未声明拒跑） |

## 与按票备料的关系

`worktree-add.sh --manifest` 备料单＝票面范围＋直接依赖＋验证夹具＋运行依赖闭包（`facts/`、`rules/` 核心/评估/项目/README、roles/、references/、dir-readme.rules、discipline.md、`AGENTS.md`/`README.md`/`CLAUDE.md`、`delivery.rules`、`.githooks/`、`.zcode/`）；闭包只取 HEAD 跟踪面。

## 文法

行形态：指令顶格，每行一条，指令名与值以单空格分隔，恰一非空字段；`#` 为注释，空行跳过；不识别锚点即报解析破坏。

四节锚点：

```text
# ==== payload：导出形态（export-payload.sh 读）====
# ==== boundary：禁入名单（pre-push 安检读）====
# ==== calibration：校准豁免与点亮（check-artifacts/check-stale-claims 读）====
# ==== main-only：worktree 排除清单（worktree-add.sh 读）====
```

指令全集（恰 8）: dp_artifact_exempt dp_forbid dp_mainonly dp_payload_local_ref dp_payload_remote dp_payload_root dp_payload_target dp_stale_lit

| 指令 | 所属节 | 值形态 | 恰数 | 语义 |
| --- | --- | --- | --- | --- |
| `dp_payload_root` | payload | 仓根相对路径（禁前导 `/`、`..`） | 节存在时恰一行 | 公开包在仓内根 |
| `dp_payload_remote` | payload | 远端名 | 节存在时恰一行 | 公开仓远端 |
| `dp_payload_target` | payload | 分支名 | 节存在时恰一行 | 公开仓目标分支 |
| `dp_payload_local_ref` | payload | 分支名 | 节存在时恰一行 | 本地导出分支 |
| `dp_forbid` | boundary | 仓根相对路径（尾 `/` 整支） | 逐行一条 | 禁入名单（命中拒推） |
| `dp_artifact_exempt` | calibration | 仓根相对路径（尾 `/` 整支） | 逐行一条 | 机器投影对账豁免 |
| `dp_stale_lit` | calibration | 枚举 `S1`/`S2` | 逐行一条 | 易腐扫描点亮位 |
| `dp_mainonly` | main-only | 仓根相对路径（禁尾 `/`） | 逐行一条 | worktree 排除清单 |

fail-closed 六规则（命中即解析破坏返回 2，零部分结论）：未知指令；恰数违；枚举违；同指令值重复（按指令+值判重）；路径形态违；锚点重复或条目违属。文件缺失＝全默认未声明（返回 0）。

## 版本与单源

dp-parser 现行版本: 2

- 版本唯一来源＝`scripts/dp-load-rules.sh` 的 `DP_PARSER_VERSION`；本说明版本行、解析库变量、分发模板锚点表三方由 harness 核对一致。
- 消费件头部 `# dp-parser: N` 为最低要求版；缺件/版本低报「共享解析器缺失」「共享解析器版本漂移」exit 2。
- 落地拷贝遇未知锚点/指令/缺件/漂移按 `old-project.md` §3 整件同步。

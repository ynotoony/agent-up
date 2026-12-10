<!-- Input: `worker-profile.json` 的固定基线与阈值、`context-manifest.txt` 的启动读取集、`worker-prompt.md` 与 `toolset.txt` 的启动配置，以及 `measure-startup.sh` 的实测输出。 -->
<!-- Output: worker 启动底噪的成员登记、测量命令、基线/阈值口径、大输出指针契约与 N/A 纪律。 -->
<!-- Pos: `agent-up/scripts/worker-config/` 目录索引；一旦我被更新，务必更新我的开头注释，以及所属文件夹的 README.md。 -->

# worker 启动配置

本目录收拢 worker 首轮启动的固定配置与可执行测量。底噪来源可解释：提示（`worker-prompt.md`）、工具白名单（`toolset.txt`）、仓库启动读取集（`context-manifest.txt` 列出的 `AGENTS.md`、`rules/core.md` 与阶段角色合同）。

## 成员

| 名字 | 地位 | 功能 |
| --- | --- | --- |
| `README.md` | 目录索引 | 成员、测量命令、基线与阈值口径。 |
| `worker-profile.json` | 配置数据 | 每阶段固定基线 `baseline_chars`、机械阈值 `threshold_chars=15000`、历史底噪 46800 与 N/A 政策。 |
| `worker-prompt.md` | 启动提示 | 合同优先、最小读取、大输出指针、成本 N/A 与停手条件。 |
| `toolset.txt` | 工具白名单 | worker 允许的能力基元与零 Git 写限制。 |
| `context-manifest.txt` | 读取集清单 | 启动固定读取件（`package:`/`repo:`/`role:` 三类行）。 |
| `measure-startup.sh` | 测量入口 | 单行/JSON 输出 chars、baseline、delta、threshold 与 ok/over/unavailable。 |

## 测量

```sh
sh agent-up/scripts/worker-config/measure-startup.sh --phase implementation --repo-root . --json
```

- 口径与 `governance-size` 一致：逐件 `python3 len(UTF-8 文本)` 求和；单位是字符，不是字节。
- 固定基线写在 `worker-profile.json` 的 `baseline_chars`（implementation 13166／review 13064／commit 12397，2026-12-11 实测）；`delta＝baseline−chars`，正数表示比基线更小。
- 阈值 `threshold_chars=15000`（issue #6 建议的约 1.5 万量级）；`chars > 15000` 即 exit 1，套件按此机械判红。
- 历史底噪 46800 单独登记为 `historical_chars`，只作对照，不参与判红。
- 宿主或目标项目缺启动件、profile 损坏、python3 不可用：`status=unavailable` + `reason`，exit 0；不写 0 冒充可测。

## 大输出指针契约

worker 执行器输出超过 8 KiB 或 120 行时，只回一行摘要（轮次、字节数、行数）与仓外日志绝对路径；原文落 `$TMPDIR/agent-up-worker/`（缺省 `/tmp`），不贴回主会话。摘要须保留失败原因、退出码或首个错误行，避免「见附件」丢信息。

## 成本聚合

每票 billed input 从既有 run record 的 `usage.tokens_total` 聚合（`usage-report.sh --runs <dir>`）；任一 run 缺 usage 的票输出 N/A + reason（部分可用观测值另记，不计为每票成本）。仪表盘与计量器同源，不引入网络或写盘。

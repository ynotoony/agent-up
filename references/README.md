<!-- Input: 同级各参考资料成员与子目录 README 登记事实。 -->
<!-- Output: references 目录索引与直接成员登记。 -->
<!-- Pos: Skill 参考资料索引；更新同步本注释与目录 README。 -->

# Skill 参考资料

本目录提供旧项目协调、升级、delivery.rules 文法、模板、协议、平台适配、派发模板与机器 schema；本 README 只登记直接成员，子目录成员见各自 README。决策背景档案已移出公开包（源仓 reference/why/）。

## 目录清单

| 名字 | 地位 | 功能 |
| --- | --- | --- |
| `README.md` | 目录索引 | 说明用途并登记直接成员。 |
| `old-project.md` | 旧项目手册 | 已有代码或部分治理项目的盘点、补缺与交付。 |
| `rules-index.md` | 规则索引投影（Derived） | 规则块生成索引（ID/标题/文件/Level/机制），由源仓生成器独占写；`--check` 核对。 |
| `upgrade.md` | 升级手册 | 已治理项目同步包新版的升级主链与四态对账。 |
| `delivery-rules.md` | delivery.rules 文法与版本 | 四节文法、指令全集、fail-closed 六规则与解析版本单源。 |
| `templates/` | 模板目录 | 治理文件与角色合同模板（manifest 见 `templates/README.md`）。 |
| `protocol/` | 协议手册目录 | 治理格式/读取/复杂度手册（短码 `GF`/`RP`/`CP`）。 |
| `adapters/` | 平台适配目录 | 宿主能力契约与五宿主映射（platform `neutral`/`zcode`/`claude-code`/`codex`/`pi`/`dsh`；`pi`/`dsh`，成员见 `adapters/README.md`）。 |
| `prompts/` | 派发模板目录 | 三阶段派发 prompt 模板（占位符比对面）。 |
| `schemas/` | 机器 schema 目录 | run record/派发合同/票记录/索引 schema 与样例。 |

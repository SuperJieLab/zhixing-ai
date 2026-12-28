# AGENTS.md

<!-- dev-workflow:begin -->
## 开发工作流（本工作区）

本工作区按「轻量代码工作流」作业。节点 skill 装在 `.agents/skills/`：`workspace-status`、`spec-generation`、`plan-generation`、`tdd`、`code-review`、`code-slim-audit`、`spec-verify`、`research`、`grill-me`、`ui-ux-pro-max`（版本 1.0.4）。每个节点的说明是 `.agents/skills/<name>/SKILL.md`；当前平台没把它列进 skill 目录时，直接读这份文件照做。入口 skill 是 `dev-workflow`，初始化与升级都找它。**看不到节点 skill 时先跑 `dev-workflow`，不要凭印象自己编流程。**

### 先读哪份文档

| 路径 | 管什么 |
|---|---|
| `dev/README.md` | 工作区说明与格位表，从这份进 |
| `dev/PROJECT.md` | 项目现在什么样：整体目标、功能组织、怎么用 |
| `dev/RULES.md` | 工程规则、命名、目录承诺表；改代码前看这份 |
| `dev/ISSUES.md` | 不属于任何需求、但迟早要处理的事 |
| `dev/research/` | 调研报告，一个主题一份 |
| `dev/features/F<N>-<主题>/` | 一个需求一格：`spec.md` 是承诺、`plans/` 是方案、`checks/` 是复核快照 |

### 状态只有一个来源

`spec.md` 与 `plans/*.md` front-matter 里的 `status` 字段。不建索引表，不另记进度文件——两处状态迟早不一致，而不一致时没人知道该信哪份。

### 怎么进入流程

- **不知道下一步做什么**：读 `.agents/skills/workspace-status/SKILL.md`，它读状态、报矛盾、给出下一步；进哪个 skill 由你定。
- **有新需求**：说「我要做 X」，从 `spec-generation` 起，先把承诺定成可判定的，再谈方案。
- **随时可用的三个能力**：`research` 查外部事实与本仓库现状并出一份报告；`grill-me` 把没说出口的假设逼成明确决定；`ui-ux-pro-max` 只在新增或明显改动用户可见界面、且没有既有设计系统与用户指定风格时，给出可选设计方向交用户选。
<!-- dev-workflow:end -->

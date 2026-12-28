# 项目概览

> 本文档描述**这个项目现在是什么样**：当前目标、能力组织、使用方式、数据与技术底座。不记录演进过程、Feature 列表、进度或变更史。
> 唯一更新触发判据：**这个变更能否被项目外的观察者感知**（用户、调用方、运维）。能感知就更新对应段落，纯内部重构不更新。

## 一、这个项目是什么

**知行AI（zhixing-ai）** 是一个面向希望把人生目标落到行动上的中文 AI 助手：通过对话理清诉求、拆解目标与策略，再把结果汇入全局面板持续追踪，并由服务端在合适时机提醒。

它用 OKR 式的三层结构组织信息：

- **目标（Objective）**：用户想达成什么。AI 只能提议，用户确认后才成为目标。
- **策略（Key Results）**：支撑目标的可执行步骤，归属目标，可完成、可按优先级与时间进入执行路线。
- **洞察**：从多个对话中发现的性格矛盾、行为模式、价值观，面向自我认知而非行动。

核心闭环：**对话 → 结束后提取并逐条确认 → Dashboard 追踪 → 服务端推送提醒 → 据反馈继续对话调整**。

**完成形态**：用户不配置云端与服务器也能完成「对话 → 确认 → 目标/策略追踪」；AI 提议只有经用户确认才写入面板；目标/策略状态只由用户操作改变；服务端不运行不影响 App 使用，运行时通过站内横幅触达提醒。

## 二、功能组织

### 对话

- 负责：多轮流式对话（端侧或 BYOK 云端），assistant 输出区分「思考过程 / 正文」并分区展示；对话时注入已有目标，助手检测重叠并建议合并。
- 不含：提取落库、目标/策略状态修改、推送决策。
- 依赖：`ModelGateway.converse`、`ChatProvider` 消息列表、`ConversationStrategy` 人设。

### 提取与确认

- 负责：对话结束进入 Brief 页，提取 `new_goals / goal_updates / strategies / cross_patterns`；用户逐条确认才写库，忽略或未操作的不落库；提取结果缓存进 `conversations.extraction_json` 供再次进入继续确认。
- 不含：自动修改已有目标/策略状态（`goal_updates` 只是建议）；不直接生成 active 目标。
- 依赖：`ModelGateway.askJson`、`StrategistExtractor`、`matchGoal`、Dashboard 仓库。

### 全局面板

- 负责：Dashboard 是唯一主页，分三区：目标与策略（GoalCard）、执行路线（StrategyTimeline）、洞察（CrossPatternCard）。
- 不含：对话与提取确认。
- 依赖：本地 SQLite（目标 / 策略 / 洞察）；数据变更触发 `SyncService`（服务端可选）。

### 历史记录

- 负责：持久化对话历史列表，支持收藏与左滑删除。
- 不含：目标/策略数据。
- 依赖：`ConversationRepository`、`ConversationService`。

### 模型与偏好

- 负责：端侧模型下载（HuggingFace，断点续传）与活跃模型选择；设置项包括 GPU 加速（Metal，默认关 = 纯 CPU）、云端模型 API（地址 / Key / 模型名）、AI 优化推送开关及首次开启同意。
- 不含：云端 API Key 不经过本应用服务端，云端对话由 App 直连用户配置的端点。
- 依赖：`dio`、`shared_preferences`、`sqflite`、llama.cpp / `llama_cpp_dart`。

### 大模型门面与上下文

- 负责：`ModelGateway` 是业务唯一 LLM 门面；对话面编排「装配上下文 → 生成 → 溢出自愈（摘要 / 压缩）」，补全面透传 `ask / askJson / stop / readiness` 与 `truncateForAsk`；`LlmService` 解析模式与模型源、管生命周期并生成 Local / Cloud 两种 `ChatGeneration`。
- 不含：业务人设不进基建（留在 feature 的 `prompt/`）；业务不直接依赖 `Llm` 接口。
- 依赖：`lib/core/llm/`（端侧 llama.cpp 与云端 OpenAI 兼容 SSE）、`lib/core/context/`（上下文装配、预算、摘要提示词）。

### 推送与同步

- 负责：面板数据变更时把 active 目标与策略（`title / category / status / deadline / priority`、`description / goal_id / completed` 等结构化字段）`POST /api/sync`；服务端定时按规则模式（deadline 前 N 天）或 DeepSeek LLM 模式决策，经 WebSocket 下发；App 收到后在顶部 Overlay 展示站内横幅。
- 不含：不走系统推送 / APNs / FCM 通知；不传对话原文；服务端不持久化用户数据。
- 依赖：`server/`（Express + node-cron + ws，可选 DeepSeek Chat API）、`SyncService`、`PushSocketService`。

### 跨能力业务规则

- **状态只由用户操作变更**：Brief 页确认 / 忽略点击即生效；Dashboard 的目标状态切换、策略勾选需弹窗确认；AI 永远不自动改已有目标或策略。
- **级联**：Goal → paused 时下属未完成策略从执行路线隐藏（不删除）；Goal → completed 时下属策略全部置 completed；Goal 恢复 active 时未完成策略重新出现；Strategy → completed 从执行路线移除。
- **洞察与目标/策略同语义**：`cross_patterns` 确认后才入库；相同 `label` 合并来源会话（frequency / sourceConvIds 记来源会话数）。

## 三、怎么用

**App（Flutter）**

```bash
flutter pub get
flutter run
```

启动后在首页右上角「模型管理」下载 **Qwen3.5-2B Instruct（Q4_K_M，约 1.27GB）** 即可开始对话。主要路径：Dashboard「+」→ 对话 → 结束进入 Brief 确认页 → 回 Dashboard；历史、设置、模型管理分别从各自入口进入。目标是 iOS / Android。

**云端对话（可选，BYOK）**

在设置页「云端模型 API」填写 API 地址、API Key、模型名，再开启「云端对话模式」。云端请求由 App 直连用户配置的 OpenAI 兼容端点，不经过本应用服务端。

**服务端推送（可选）**

```bash
cd server && cp .env.example .env && npm install && npm start
```

服务端未启动时 App 照常工作，只是没有推送。规则模式默认开启；LLM 模式需在 App 设置页开启「AI 优化推送」（首次有同意弹窗），并在服务端配置 DeepSeek Key。

## 四、数据与技术底座

**技术栈**：Flutter 3.x + Provider（ChangeNotifier）；sqflite 本地存储；llama.cpp + `llama_cpp_dart`（Dart FFI）端侧推理；dio 下载；Node.js 22 + Express + node-cron + ws 服务端。端侧默认模型为 Qwen3.5-2B Instruct（Q4_K_M），GPU 加速默认关闭。

**本地数据（SQLite）**

- `conversations`：`id / topic / status(active|completed) / is_favorite / messages_json / extraction_json / created_at / updated_at`；`messages_json` 元素含 `role / content（正文） / round / 可选 thinking`。
- `goals`：`id / title / category(career|finance|relationship|health|growth|other) / status(proposed|active|completed|paused) / priority / source_conv_ids / deadline / notes / created_at / updated_at`。
- `strategies`：`id / goal_id / description / type(selfAction|aiAssist|externalDep) / next_step / completed / next_reminder / created_at`。
- `cross_patterns`：`id / label / description / source_conv_ids / frequency / detected_at`。
- `conversations` 的 `insight_json / graph_json` 是 v1 遗留列，当前未使用。

**服务端数据流**：端侧 `SyncService` 上报 `device_token / mode(rules|llm) / goals / strategies` → 服务端 cron 决策 → `wsHub` 按 token 找到在线 socket → App 顶部站内横幅。LLM 模式与规则模式上报字段完全相同，仅 `mode` 不同。

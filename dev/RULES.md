# 工程规则

> 越靠前的条目越常被违反。一条规则只写一处，写在这里就别在别处重复。

## 一、大模型与状态不变量（改动前先看）

- **业务唯一 LLM 门面是 `ModelGateway`**（`lib/core/model_gateway.dart`）。业务代码只依赖它；`Llm`（`lib/core/llm/llm.dart`）是基建接缝，业务不得直接 import `core/llm` 下的实现或单例。
- **对话消息唯一真相源是 `ChatProvider._messages`**。端侧每轮 `clear()` → `addSystem(人设)` → `[addSystem(摘要卡)]` → 按装配结果**全量重放** → `generate()`；生成层不持有权威消息列表，不得再引入依赖「引擎状态与我方索引对齐」的机制。
- **`ChatMessage.thinking` 只展示、永不参与重放**。重放只写正文 `content`；思考段喂回模型会让上下文 token 翻倍并诱发模仿。
- **模式与模型来源单点**：对话/补全的模式由 `LlmService.mode` 解析；活跃模型路径由 `ActiveModelManager.activeModelPath`（`ValueListenable<String?>`）注入，不新增全局可变常量。
- **AI 只提议，状态变更只能由用户操作触发**。未确认的提取结果只留在 `conversations.extraction_json` 缓存，不写 goals / strategies / cross_patterns；任何自动改状态都算破坏约定。
- **数据边界**：端侧对话原文不上传；推送只传结构化目标/策略摘要；服务端不持久化用户数据；BYOK Key 只留在设备上，不经过本应用服务端。
- **应用对本地/云端无模式分支**：业务只调 `ModelGateway` 的对话面/补全面；后端差异关在 `lib/core/llm/`。

## 二、命名与语言

- Dart 文件与目录 `snake_case`；类型 `UpperCamelCase`；成员 `lowerCamelCase`。
- 面向用户的文案与代码注释、项目文档用中文；代码标识符用英文。
- 提交信息：`<type>: <中文摘要>`，`type` 用 `feat / fix / refactor / docs / test`（与现有历史一致）。
- `dev/research/` 报告按内容命名、不带日期；过程快照（复核/检查）带日期。

## 三、目录承诺表

| 目录 | 只装什么 | 不该出现什么 |
|---|---|---|
| `lib/features/<feature>/widgets/` | 只放 Widget 组件（`StatelessWidget` / `StatefulWidget`） | 纯函数、mixin、常量 |
| `lib/features/<feature>/engine/` | 纯逻辑（无 UI / IO 依赖） | 碰 `BuildContext`、网络、数据库的代码；widgets 不得依赖它 |
| `lib/features/<feature>/providers/` | 状态与编排（`ChangeNotifier`） | 无状态纯函数 |
| `lib/features/<feature>/utils/` | 非 Widget 辅助件（非引擎逻辑、非状态、非组件） | 可归入上面三桶的东西 |
| `lib/features/<feature>/prompt/` | 业务人设与提示词构造 | 装配 / 压缩逻辑（归 core） |
| `lib/core/context/` | 上下文装配、预算、双端策略、摘要提示词；**零 llm 依赖** | LLM 传输 / 生成实现、业务人设 |
| `lib/core/llm/` | 大模型后端差异与生命周期：`llm_service`、`generation/`、`single_shot/`、`engine/` | 业务人设、feature 逻辑；业务不得 import 其内部 |
| `lib/core/data/` | 数据域：`models/`、`repository/`、`ConversationService` | UI、LLM 生成逻辑 |
| `lib/core/platform/` | 平台基建：推送 token、WS、数据同步 | UI 组件 |
| `lib/core/ui/` | 跨 feature UI 基建：主题、路由观察、站内横幅 | 某 feature 私有 widget |
| `server/` | 独立 Node.js 推送服务（Express、同步路由、规则/LLM 引擎、WS hub 与测试） | 客户端代码、对话原文持久化 |
| `test/` | 与 `lib/` 同构的测试；`support/` 放共享假件（FakeGateway / FakeLlm） | 生产逻辑 |
| `tool/` | 独立脚本（`dart run` 运行）：端侧推理集成测试、云端冒烟 | 运行时必需依赖 |
| `dev/` | 当前工作流：四份事实/索引文档、`features/`、`research/` | 历史归档、状态索引表、与代码重复的细节 |
| `docs/` | **仅本机**保留的历史设计与笔记档案（已在 `.gitignore` 排除） | 新的活文档、需要随仓库分发的内容；不要 `git add -f` |
| `.agents/skills/` | 项目级工作流节点 skill 的安装副本 | 手工改这些副本（`dev-workflow --sync` 会覆盖） |

**结构变更时同步更新本表；未更新视为变更未完成。**

## 四、文档二分

| 类别 | 判据 | 例子 |
|---|---|---|
| 事实文档 | 只描述当前事实，随事实变化而改写 | `dev/PROJECT.md`、`dev/RULES.md`、`dev/research/` |
| 过程文档 | 记录当时发生什么，写完即固定、不回填 | `dev/features/**/checks/`、结项综述、复核报告、本地 `docs/` 历史档案 |

过程文档**不写变更史**、不事后修补。想知道当时为什么这么判断，读过程文档；想知道现在是什么样，读事实文档。

## 五、引用纪律

- **引源码**：写 `文件:行号`，首次写全路径。**引用前打开那几行确认内容**，不凭笔记推断。
- **引外部资料**：给来源、链接、置信度；文档里的结论只是当时采样，重用时先确认仍成立。
- **引项目文档**：给文件名加章节标题原文，不给「第三节」这类位置。
- **`docs/` 不随仓库分发**：仓库内文件（README、代码注释等）不得依赖 `docs/` 路径；需要长期保留的结论搬进 `dev/PROJECT.md`、`dev/RULES.md` 或 `dev/research/`。

## 六、记忆层放什么

这套工作流是外挂在本项目之上的：agent 进项目时唯一会自动读到的入口是根目录 `AGENTS.md`。记忆层是指引层——放「怎么用这套东西」和「东西在哪」，不放文档副本。

- 放：使用方法、关键文件索引、没有固定读者的约定（状态只记在文件头、不建索引表）。
- 不放：能被某份文档完整承载的规则、待办、临时状态。

## 七、平台构建与验证

- **验收基线**：`flutter analyze` 0 issue + 全量 `flutter test` 绿；改动 `server/` 时另跑 `cd server && npm test`。
- **Flutter 测试代理坑**：回环测试若出现 `WebSocketException: Invalid WebSocket upgrade request`，先清 `HTTP_PROXY / HTTPS_PROXY / ALL_PROXY`（及小写）并设 `NO_PROXY='*'`，与断言无关。
- **iOS**：使用 Swift Package Manager（不要手写 Podfile）；`llama_cpp_dart` 是纯 Dart FFI 插件，`ios/Runner/llama.xcframework` 手动 vendored，必须在 pbxproj 中**链接并嵌入** Runner（Embed 带 `CodeSignOnCopy`）。不要改成运行时 `spawn(libraryPath:)` dlopen；改完检查 `Runner.app/Frameworks/` 与 `otool -L` 产物。
- **诊断日志**：端侧链路按阶段打 `AppLogger` 行（`首轮预热完成 / 装配 / 重放形状 / 摘要完成 / 本轮生成`），排查「不出字、半截、答非所问」时按顺序读；release 静默。

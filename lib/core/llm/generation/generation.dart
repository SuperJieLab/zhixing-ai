import 'package:zhixing_ai/core/context/context_assembly.dart';

/// 交付流的段落类型。
///
/// 模型的一次输出在语义上分两段：**思考**（模型的自述推理）与**正文**
/// （给用户看的内容）。此前端侧把思考整段丢弃、云端原样透传，两端都不对：
/// 端侧丢掉了唯一的现场证据（「模型到底吐了什么」只能靠读日志），云端则把
/// 思考糊进正文。现在统一为**两段都上抛、由展示层分区标注**。
enum ChatDeltaKind {
  /// 思考段（模型自述推理）。**仅用于展示**。
  think,

  /// 正文段（对用户可见的答复）。
  body,
}

/// 交付流的一段文本。
///
/// **边界不保证落在段内**：一次 [ChatDelta] 不会跨段（即不会同时含思考与
/// 正文），但同一个 token 可能被拆成两个 delta 上抛（如 `…</think>好的`）。
class ChatDelta {
  final ChatDeltaKind kind;

  /// 本段文本（非空；空段由产出方丢弃，不进入流）。
  final String text;

  const ChatDelta({required this.kind, required this.text});

  /// 正文段便捷构造（云端等无思考分段的实现直接用它）。
  const ChatDelta.body(this.text) : kind = ChatDeltaKind.body;

  bool get isThink => kind == ChatDeltaKind.think;

  @override
  String toString() => 'ChatDelta(${kind.name}: ${text.length} 字)';
}

/// 交付段（基建）：**把装配好的输入上下文交给模型执行的那一步**。
///
/// 这是双端唯一的形状差异：
/// - 云端 = 数据**进请求**（`messages: [...]` 一次性无状态）；
/// - 端侧 = 数据**进对象**（llama 没有「发送消息」API，只能把消息推进活着的
///   会话对象再 generate）。
///
/// 具体后端差异只允许出现在本接口的实现里（新增第三个后端只改基建文件）。
/// 交付实现**不持业务语义状态**：历史由服务每轮传入，人设由业务经
/// `systemPrompt` 提供。
abstract class ChatGeneration {
  /// 当前是否就绪（端侧=会话已创建；云端=恒 true）。
  bool get isReady;

  /// 确保就绪（幂等）：端侧创建推理会话并跑一次首轮预热（首次 decode 的
  /// 编译 / 分配开销在此前移，故端侧可能显著耗时；见 `LocalGeneration`），
  /// 云端无操作。失败抛带语义的异常，由服务/业务决定降级。
  Future<void> ensureReady();

  /// 交付并流式取回**分段文本流**（思考 / 正文的切分策略由各实现决定）。
  ///
  /// 端侧能从输出里识别 `<think>` 段落，故真的产出两段；云端是否分段取决于
  /// 厂商（独立字段 / 内联标签），当前实现一律按正文上抛（保持既有行为）。
  Stream<ChatDelta> deliver(
    AssembledContext assembled, {
    required String systemPrompt,
    bool nudgeTail = true,
  });

  /// **仅预置、不生成**：端侧把装配结果重放进会话（供溢出收缩后的下一轮直接
  /// 可用）；云端无会话态 → 空实现（契约对称）。
  void prime(
    AssembledContext assembled, {
    required String systemPrompt,
    bool nudgeTail = true,
  });

  /// 中断进行中的流。
  void stop();

  void dispose();
}

/// 端侧 `context full` 的类型化信号（本地交付抛出、服务承接）。
///
/// 抛出即代表「真实上下文先于估算撑爆」：服务收到后强制收缩 → 重新装配 →
/// 预置会话，使下一轮直接可用；本轮以 [kLlmFailureReply] 收尾。
class LlmContextOverflowException implements Exception {
  const LlmContextOverflowException();

  @override
  String toString() => 'LlmContextOverflowException（端侧上下文已撑爆）';
}

/// 生成彻底失败时的兜底文案（原 `LocalChatClient` 的固定提示，用户可见）。
const String kLlmFailureReply = '\n\n[助手暂时无法回应，请稍后再试]';

/// 引擎尚未就绪时的回退文案（原 `LocalChatClient` 行为）。
const String kLlmNotReadyReply = '助手尚在准备中，请稍后再来。';

/// 本轮生成正常结束但**无任何正文段**时的兜底文案。
///
/// 典型成因：模型把生成上限全部消耗在思考段里、或干脆吐了 EOG 就收口
/// （`2/2048 token` 那种）。思考段现已分区展示，故用户不会看到空气泡，
/// 但正文区仍然空——静默仍然比报错更伤体验，交付实现必须在此收口。
const String kLlmEmptyReply = '（本轮思考未能收敛为正文，请重试或换个问法）';

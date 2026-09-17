/// 对话消息角色
///
/// 替代原先的魔法字符串 'ai' / 'user'，
/// 提供编译期类型安全，防止拼写错误导致的静默 Bug。
enum MessageRole {
  /// AI 发出的消息（追问）
  ai,

  /// 用户发出的消息（回答）
  user,
}

/// 一条对话消息
///
/// 每条消息都有四个属性：
/// - [role]：谁说的？（ai 或 user）
/// - [content]：**正文**说了什么？（进模型上下文的就是它）
/// - [thinking]：AI 的思考段（可选，仅展示用）
/// - [round]：发生在第几轮对话中？
///
/// 使用 const 构造函数，创建后不可变（immutable）。
/// 这避免了消息内容被意外修改导致的 Bug。
class ChatMessage {
  /// 消息角色
  final MessageRole role;

  /// 消息**正文**内容
  final String content;

  /// AI 的思考段（模型自述推理），可为空。
  ///
  /// ⚠️ **仅用于界面展示，永不进入模型上下文**：装配（`ContextPolicy`）与
  /// 重放（`LocalGeneration._syncSession`）都只读 [content]。理由见
  /// `LocalGeneration` 类文档——喂回去会让上下文 token 随对话翻倍，而端侧
  /// prefill 只有约 180 tok/s，且模型会模仿自己的思考过程。
  ///
  /// 老数据（该字段引入前落库的消息）反序列化时回落为空串。
  final String thinking;

  /// 所属的对话轮次
  ///
  /// 欢迎消息为第 0 轮（序言），第一轮用户问答为第 1 轮，
  /// 以此类推。同一轮对话中，用户消息和 AI 回复共享相同的 round 值。
  final int round;

  /// 创建一个不可变的消息实例
  const ChatMessage({
    required this.role,
    required this.content,
    required this.round,
    this.thinking = '',
  });

  /// 落库 JSON 形态。
  ///
  /// 编解码成对放在本类里，避免「仓储写 key、模型读 key」两处各写一份而漂移。
  /// **空思考段不落 key**：该字段引入前的老行同样缺 key，解码侧统一回落空串
  /// （故无需 DB 版本迁移）。
  Map<String, dynamic> toJson() => {
        'role': role.name,
        'content': content,
        'round': round,
        if (thinking.isNotEmpty) 'thinking': thinking,
      };

  /// [toJson] 的逆；`thinking` 缺失即空串（老数据兼容）。
  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        role: MessageRole.values
            .firstWhere((r) => r.name == json['role'] as String),
        content: json['content'] as String,
        round: json['round'] as int,
        thinking: (json['thinking'] as String?) ?? '',
      );

  /// 思考段拷贝替换：流式累积时正文与思考各自独立增长。
  ChatMessage withThinking(String value) => ChatMessage(
        role: role,
        content: content,
        round: round,
        thinking: value,
      );

  /// 正文拷贝替换（保留既有思考段）。
  ChatMessage withContent(String value) => ChatMessage(
        role: role,
        content: value,
        round: round,
        thinking: thinking,
      );
}

import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/chat_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/chat/widgets/markdown_message_view.dart';
import 'package:zhixing_ai/features/chat/widgets/thinking_panel.dart';

/// 聊天气泡组件
///
/// 根据消息角色显示不同的对齐方式和颜色：
/// - **AI 消息**：左对齐，白色背景 + 灰色阴影，前面有头像标识
/// - **用户消息**：右对齐，鼠尾草绿背景 + 白色文字
///
/// 气泡的四个圆角会基于角色做差异化处理：
/// AI 的消息左下角更方（像对方在说话的视觉暗示），
/// 用户的消息右下角更方（像自己说话的视觉暗示）。
///
/// ## 设计参考
/// 类似微信、Telegram 等聊天应用的气泡样式，
/// 让用户一眼就能区分「谁说了什么」。
class ChatBubble extends StatelessWidget {
  /// 要显示的消息数据
  final ChatMessage message;

  /// 是否正处于流式生成中（仅最后一条 AI 消息可能为 true）
  final bool isStreaming;

  const ChatBubble({
    super.key,
    required this.message,
    this.isStreaming = false,
  });

  /// 判断这条消息是否是 AI 发出的
  ///
  /// bool get 是 Dart 的 getter 语法，调用时像属性一样：
  /// `widget._isAI` 而不是 `widget._isAI()`
  bool get _isAI => message.role == MessageRole.ai;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    // 仅空白思考块（如 `\n`）没有可展示内容：不作为面板存在，字数也只计有效内容。
    final thinking = message.thinking.trim();
    return Padding(
      // 气泡之间的间距：左右 16px，上下 6px
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),

      child: Row(
        // mainAxisAlignment 控制水平方向的对齐：
        // AI 消息 → 靠左（MainAxisAlignment.start）
        // 用户消息 → 靠右（MainAxisAlignment.end）
        mainAxisAlignment: _isAI ? MainAxisAlignment.start : MainAxisAlignment.end,

        // crossAxisAlignment: CrossAxisAlignment.end 让头像和气泡底部对齐
        crossAxisAlignment: CrossAxisAlignment.end,

        children: [
          // =========================================================
          // AI 消息左侧：头像标识
          // =========================================================
          // if (_isAI) ...[...] 是 Dart 的集合展开语法：
          // 条件为 true 时，[...] 里的内容才被展开到 children 列表中
          if (_isAI) ...[
            // CircleAvatar：圆形头像组件
            CircleAvatar(
              radius: 16, // 半径 16px → 直径 32px
              backgroundColor: tokens.deepSage,
              child: Text(
                'AI',
                style: AppTypography.label.copyWith(color: tokens.onDeepSage),
              ),
            ),

            // 头像和气泡之间的间距
            const SizedBox(width: AppSpacing.sm),
          ],

          // =========================================================
          // 消息气泡（AI 和用户共享）
          // =========================================================
          // Flexible 让气泡在空间不足时自动换行（防止长文本溢出屏幕）
          Flexible(
            child: Container(
              key: ValueKey('chat-bubble-${_isAI ? 'ai' : 'user'}'),
              // AI 用主要阅读宽度；用户消息仍保留受限气泡。
              constraints: BoxConstraints(
                maxWidth: _isAI ? double.infinity : 260,
              ),

              // 内边距：水平 16px，垂直 12px
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),

              decoration: BoxDecoration(
                color: _isAI ? tokens.card : tokens.sage,
                border: _isAI ? Border.all(color: tokens.line) : null,

                // 圆角：四个角分别控制
                // AI：左下角更方（4px 圆角），其他三角 16px
                // 用户：右下角更方（4px 圆角），其他三角 16px
                // 这种不对称设计是聊天 UI 的经典模式
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(AppRadius.md),
                  topRight: const Radius.circular(AppRadius.md),
                  bottomLeft: _isAI
                      ? const Radius.circular(AppRadius.sm)
                      : const Radius.circular(AppRadius.md),
                  bottomRight: _isAI
                      ? const Radius.circular(AppRadius.md)
                      : const Radius.circular(AppRadius.sm),
                ),

                // 轻微阴影，增加层次感
                boxShadow: [
                  BoxShadow(
                    color: tokens.ink.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),

              child: _isAI
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 思考段在正文之上分区展示：模型没吐正文时，这里是
                        // 「它到底做了什么」的唯一线索。
                        if (thinking.isNotEmpty)
                          ThinkingPanel(
                            text: thinking,
                            isStreaming: isStreaming,
                          ),
                        MarkdownMessageView(
                          content: message.content,
                          isComplete: !isStreaming,
                          baseStyle: AppTypography.bodyLarge.copyWith(
                            color: tokens.ink,
                            height: 1.5,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      message.content,
                      style: AppTypography.bodyLarge.copyWith(
                        color: tokens.onDeepSage,
                        height: 1.5,
                      ),
                    ),
            ),
          ),

          // =========================================================
          // 用户消息右侧：留白（与左侧头像形成视觉平衡）
          // =========================================================
          if (!_isAI) const SizedBox(width: AppSpacing.sm),
        ],
      ),
    );
  }
}

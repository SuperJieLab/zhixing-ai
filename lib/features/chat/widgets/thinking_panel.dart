import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';

/// 思考段展示区块（AI 气泡内、正文之上）。
///
/// 思考段是**模型自述推理**，只用于展示——它不参与后续对话（见
/// `ChatMessage.thinking` 与 `LocalGeneration` 类文档的约束）。存在的意义是
/// **可观测**：模型「不出字 / 半截 / 答非所问」时，这里是唯一的现场证据。
///
/// 交互照主流做法：
/// - 生成中默认**展开**，用户能看到模型在干什么，而不是干等白屏；
/// - 生成结束自动**收起**（正文才是交付物），用户可随时点开回看；
/// - 内容按**等宽字体 + 纯文本**呈现，不走 markdown 渲染——思考里常带半截
///   markdown 结构，渲染出来会很怪。
class ThinkingPanel extends StatefulWidget {
  /// 思考段全文（可随流式生成增长）。
  final String text;

  /// 是否仍在生成中（决定初始展开态与标题措辞）。
  final bool isStreaming;

  const ThinkingPanel({
    super.key,
    required this.text,
    this.isStreaming = false,
  });

  @override
  State<ThinkingPanel> createState() => _ThinkingPanelState();
}

class _ThinkingPanelState extends State<ThinkingPanel> {
  /// 展开态的最大高度：思考段可能远长于正文，不限高会把消息列表撑爆。
  static const double _maxHeight = 200;

  late bool _expanded = widget.isStreaming;

  @override
  void didUpdateWidget(covariant ThinkingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 生成结束 → 自动收起。重建已在流程中，直接改字段即可，无需 setState。
    if (oldWidget.isStreaming && !widget.isStreaming) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final label = widget.isStreaming
        ? '思考中…'
        : '思考过程 · ${widget.text.length} 字';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          label: label,
          excludeSemantics: true,
          onTap: () => setState(() => _expanded = !_expanded),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Icon(
                      _expanded ? Icons.expand_more : Icons.chevron_right,
                      size: 16,
                      color: tokens.clayInk,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        label,
                        style: AppTypography.meta.copyWith(color: tokens.clayInk),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_expanded)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: _maxHeight),
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(
                top: AppSpacing.xs,
                bottom: AppSpacing.sm,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: tokens.sageWash,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: tokens.line),
              ),
              child: SingleChildScrollView(
                child: Text(
                  widget.text,
                  style: AppTypography.meta.copyWith(
                    color: tokens.muted,
                    fontFamily: 'monospace',
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

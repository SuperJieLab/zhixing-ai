import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';

/// 历史对话卡片
///
/// 展示话题标题、轮次数、相对时间、洞察摘要。
/// 右侧有可读语义的收藏/删除按钮，同时保留左滑删除；两条删除路径共用同一确认。
class ConversationCard extends StatelessWidget {
  final Conversation conversation;
  final VoidCallback onTap;
  final VoidCallback onFavoriteToggle;
  final VoidCallback onDelete;

  const ConversationCard({
    super.key,
    required this.conversation,
    required this.onTap,
    required this.onFavoriteToggle,
    required this.onDelete,
  });

  Future<bool> _confirmDelete(BuildContext context) async {
    final tokens = AppTokens.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.card,
        title: Text(
          '删除对话',
          style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
        ),
        content: Text(
          '确定删除「${conversation.topic}」的对话记录吗？',
          style: AppTypography.body.copyWith(color: tokens.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: tokens.muted),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: tokens.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final conv = conversation;
    final tokens = AppTokens.of(context);
    final favoriteLabel = conv.isFavorite ? '取消收藏' : '收藏';

    return Dismissible(
      key: Key('conversation_${conv.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xl),
        color: tokens.clayWash,
        child: Icon(Icons.delete_outline, color: tokens.clayInk),
      ),
      child: Material(
        color: tokens.card,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: tokens.line, width: 0.5),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conv.topic.isNotEmpty ? conv.topic : '新对话',
                        style: AppTypography.bodyLarge.copyWith(
                          color: tokens.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${conv.totalRounds} 轮对话 · ${_formatTime(conv.updatedAt)}',
                        style: AppTypography.meta.copyWith(color: tokens.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: favoriteLabel,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    conv.isFavorite ? Icons.star : Icons.star_border,
                    color: conv.isFavorite ? tokens.clayInk : tokens.muted,
                    size: 22,
                  ),
                  onPressed: onFavoriteToggle,
                ),
                IconButton(
                  tooltip: '删除对话',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(Icons.delete_outline, color: tokens.muted, size: 22),
                  onPressed: () async {
                    final confirmed = await _confirmDelete(context);
                    if (confirmed && context.mounted) onDelete();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    return '${dt.month}/${dt.day}';
  }
}

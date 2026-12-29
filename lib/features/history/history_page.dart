import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/chat/chat_page.dart';
import 'package:zhixing_ai/features/history/providers/history_provider.dart';
import 'package:zhixing_ai/features/history/widgets/conversation_card.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_brief_page.dart';

/// 历史对话列表页
///
/// 展示所有已完成/进行中的会话记录。
/// 通过 [HistoryProvider] 管理状态（Provider → ConversationService → Repository）。
class HistoryPage extends StatefulWidget {
  /// 测试注入缝；不传时仍用真实 service + loadAll。
  final HistoryProvider? provider;

  /// 由上层显式传入，打开 Chat / Brief 时继续透传。
  final VoidCallback? onReturnToday;

  const HistoryPage({super.key, this.provider, this.onReturnToday});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return ChangeNotifierProvider(
      create: (_) => widget.provider ?? (HistoryProvider()..loadAll()),
      child: Consumer<HistoryProvider>(
        builder: (_, provider, _) {
          return Scaffold(
            backgroundColor: tokens.paper,
            appBar: AppBar(
              backgroundColor: tokens.paper,
              surfaceTintColor: Colors.transparent,
              title: Text(
                provider.conversations.isNotEmpty
                    ? '历史对话 (${provider.conversations.length})'
                    : '历史对话',
              ),
            ),
            body: _buildBody(provider),
          );
        },
      ),
    );
  }

  Widget _buildBody(HistoryProvider provider) {
    if (provider.isLoading) {
      return Center(
        child: CircularProgressIndicator(color: AppTokens.of(context).sage),
      );
    }

    if (provider.hasError) {
      return _buildErrorView(provider);
    }

    if (provider.conversations.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.builder(
      itemCount: provider.conversations.length,
      itemBuilder: (_, index) {
        final conv = provider.conversations[index];
        return ConversationCard(
          conversation: conv,
          onTap: () {
            if (conv.status == 'completed') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StrategyBriefPage(
                    conversation: conv,
                    onReturnToday: widget.onReturnToday,
                  ),
                ),
              ).then((_) => provider.loadAll());
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatPage(
                    topic: conv.topic,
                    conversation: conv,
                    onReturnToday: widget.onReturnToday,
                  ),
                ),
              ).then((_) => provider.loadAll());
            }
          },
          onFavoriteToggle: () => provider.toggleFavorite(conv.id!, conv.isFavorite),
          onDelete: () => provider.deleteConversation(conv.id!),
        );
      },
    );
  }

  Widget _buildErrorView(HistoryProvider provider) {
    final tokens = AppTokens.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: tokens.danger),
            const SizedBox(height: AppSpacing.lg),
            Text(
              provider.error ?? '加载失败',
              style: AppTypography.bodyLarge.copyWith(color: tokens.ink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              onPressed: () => provider.retry(),
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final tokens = AppTokens.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 48, color: tokens.muted),
          const SizedBox(height: AppSpacing.lg),
          Text(
            '还没有对话记录',
            style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '开始第一次探索吧',
            style: AppTypography.body.copyWith(color: tokens.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ChatPage(
                    topic: '',
                    onReturnToday: widget.onReturnToday,
                  ),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: tokens.sage,
              foregroundColor: tokens.onDeepSage,
              minimumSize: const Size(0, 48),
            ),
            child: const Text('开始第一次对话'),
          ),
        ],
      ),
    );
  }

}

import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/history/history_page.dart';

/// 「回看」一级入口：洞察列表 + 进入现有 HistoryPage。
///
/// 第 1 期只做入口层，不内嵌历史列表、不重排 HistoryPage（第 3 期）。
class ReviewPage extends StatelessWidget {
  const ReviewPage({
    super.key,
    required this.state,
    required this.onStartConversation,
    this.onReturnToday,
    this.onRetry,
  });

  final DashboardState state;
  final VoidCallback onStartConversation;

  /// 由 AppShell 传入；加载失败时重试同一 DashboardProvider。
  final VoidCallback? onRetry;

  /// AppShell 的「切回今天」回调；透传给 HistoryPage / Chat / Brief。
  final VoidCallback? onReturnToday;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    if (state.error != null) {
      return Scaffold(
        backgroundColor: tokens.paper,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xxxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, color: tokens.danger, size: 40),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '暂时无法读取回看',
                    style:
                        AppTypography.sectionTitle.copyWith(color: tokens.ink),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '请稍后重试。',
                    style: AppTypography.body.copyWith(color: tokens.muted),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton(
                    onPressed: onRetry,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.sage,
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('重试'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: tokens.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          children: [
            Text(
              '回看',
              style: AppTypography.pageTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '回头看看，你说过的话和你发现的自己。',
              style: AppTypography.body.copyWith(color: tokens.muted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Text(
              '洞察',
              style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (state.crossPatterns.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: tokens.card,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: tokens.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '还没有洞察',
                      style: AppTypography.sectionTitle
                          .copyWith(color: tokens.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '多聊几次，这里会留下你自己发现的模式。',
                      style: AppTypography.body.copyWith(color: tokens.muted),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: onStartConversation,
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.sage,
                        foregroundColor: tokens.onDeepSage,
                        minimumSize: const Size(0, 48),
                      ),
                      child: const Text('开始第一次对话'),
                    ),
                  ],
                ),
              )
            else
              ...state.crossPatterns.map(
                (pattern) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _InsightCard(pattern: pattern),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              '对话',
              style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            _HistoryEntry(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => HistoryPage(
                      onReturnToday: onReturnToday,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.pattern});

  final CrossPattern pattern;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tokens.clayWash,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(Icons.lightbulb_outline_rounded,
                size: 18, color: tokens.clayInk),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pattern.label,
                        style: AppTypography.bodyLarge.copyWith(
                          color: tokens.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (pattern.frequency > 1)
                      Text(
                        '${pattern.frequency} 次',
                        style: AppTypography.meta
                            .copyWith(color: tokens.clayInk),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  pattern.description,
                  style: AppTypography.body.copyWith(color: tokens.muted),
                ),
                if (pattern.sourceConvIds.length > 1) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '跨 ${pattern.sourceConvIds.length} 次对话发现',
                    style: AppTypography.meta.copyWith(color: tokens.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Material(
      color: tokens.card,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: tokens.line),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.sageWash,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(Icons.history_rounded,
                    size: 18, color: tokens.sage),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '历史对话',
                      style: AppTypography.label.copyWith(color: tokens.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '回看过去聊过的话',
                      style: AppTypography.meta.copyWith(color: tokens.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tokens.muted),
            ],
          ),
        ),
      ),
    );
  }
}

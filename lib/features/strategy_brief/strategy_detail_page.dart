import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';

class StrategyDetailPage extends StatelessWidget {
  final Goal goal;
  final List<Strategy> strategies;

  const StrategyDetailPage({
    super.key,
    required this.goal,
    required this.strategies,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(goal.title),
      ),
      body: strategies.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox_outlined, size: 48, color: tokens.muted),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    '暂无策略',
                    style: AppTypography.bodyLarge.copyWith(color: tokens.muted),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.sage,
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('返回上一页'),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (goal.notes != null && goal.notes!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: tokens.sageWash,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 16, color: tokens.sage),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            goal.notes!,
                            style: AppTypography.body.copyWith(color: tokens.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                Text(
                  '执行策略',
                  style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
                ),
                const SizedBox(height: AppSpacing.sm),
                ...strategies.map(
                  (s) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            s.completed
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: s.completed ? tokens.muted : tokens.sage,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.description,
                                  style: AppTypography.body.copyWith(
                                    color: s.completed ? tokens.muted : tokens.ink,
                                    decoration: s.completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                if (s.nextStep != null &&
                                    s.nextStep!.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.arrow_forward,
                                        size: 12,
                                        color: tokens.muted,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          '下一步: ${s.nextStep}',
                                          style: AppTypography.meta.copyWith(
                                            color: tokens.muted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
    );
  }
}

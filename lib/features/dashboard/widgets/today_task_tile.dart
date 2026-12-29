import 'package:material_ui/material_ui.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';

/// 今天页「接下来 / 已完成」中的一条策略。
///
/// 展示策略、所属目标、优先级、截止日期与下一步（有则显示）；完成按钮只转发，
/// 写库与确认由 TodayPage / provider 负责。
class TodayTaskTile extends StatelessWidget {
  const TodayTaskTile({
    super.key,
    required this.strategy,
    required this.goal,
    this.onTap,
    this.onToggle,
  });

  final Strategy strategy;
  final Goal goal;
  final VoidCallback? onTap;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final completed = strategy.completed;
    final deadline = goal.deadline;
    final parts = <String>[
      goal.title,
      '优先级 ${goal.priority ?? 3}',
      if (deadline != null && DateTime.tryParse(deadline) != null)
        '截止 $deadline',
    ];
    final meta = parts.join(' · ');
    final nextStep = strategy.nextStep?.trim();

    return Material(
      color: tokens.card,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: tokens.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                key: ValueKey('today-task-toggle-${strategy.id}'),
                onPressed: onToggle,
                tooltip: completed ? '取消完成' : '完成',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  completed
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: completed ? tokens.muted : tokens.sage,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strategy.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge.copyWith(
                        color: completed ? tokens.muted : tokens.ink,
                        height: 1.4,
                        decoration: completed ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      meta,
                      style: AppTypography.meta.copyWith(color: tokens.muted),
                    ),
                    if (nextStep != null && nextStep.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '下一步 · $nextStep',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.meta.copyWith(color: tokens.muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: tokens.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

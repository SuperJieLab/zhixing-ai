import 'package:flutter/material.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_focus_card.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_goal_tile.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_task_tile.dart';

/// 方向 A 的「今天」页：今日焦点 → 接下来 → 进行中的目标。
///
/// 只读由 AppShell 传入的 [DashboardState]；不建 provider、不查库、不选择焦点
/// （焦点由 `DashboardProvider.todayFocus` 委托纯函数得出）。
class TodayPage extends StatelessWidget {
  const TodayPage({
    super.key,
    required this.state,
    required this.focusGoal,
    required this.focusStrategy,
    required this.todayTasks,
    required this.todayCompletedTasks,
    required this.onToggleStrategy,
    required this.onOpenGoal,
    required this.onStartConversation,
    required this.onOpenGoals,
    this.onRetry,
    this.setupCard,
  });

  final DashboardState state;
  final Goal? focusGoal;
  final Strategy? focusStrategy;
  final List<Strategy> todayTasks;
  final List<Strategy> todayCompletedTasks;
  final ValueChanged<Strategy> onToggleStrategy;
  final ValueChanged<Goal> onOpenGoal;
  final VoidCallback onStartConversation;
  final VoidCallback onOpenGoals;
  final VoidCallback? onRetry;

  /// 由 AppShell 用 engine/today_setup 的判定结果构造的引导卡；无引导为 null。
  final Widget? setupCard;

  Future<void> _confirmToggle(BuildContext context, Strategy strategy) async {
    final completed = strategy.completed;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = AppTokens.of(dialogContext);
        return AlertDialog(
          backgroundColor: tokens.card,
          title: Text(
            completed ? '取消完成这条策略？' : '完成这条策略？',
            style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
          ),
          content: Text(
            strategy.description,
            style: AppTypography.body.copyWith(color: tokens.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: tokens.muted,
                minimumSize: const Size(0, 48),
              ),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.sage,
                foregroundColor: tokens.onDeepSage,
              ),
              child: Text(completed ? '取消完成' : '完成'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) onToggleStrategy(strategy);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);

    if (state.isLoading &&
        state.goals.isEmpty &&
        state.strategies.isEmpty &&
        state.crossPatterns.isEmpty) {
      return Scaffold(
        backgroundColor: tokens.paper,
        body: Center(
          child: CircularProgressIndicator(color: tokens.sage),
        ),
      );
    }

    if (state.error != null) {
      return Scaffold(
        backgroundColor: tokens.paper,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 40, color: tokens.danger),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '暂时无法读取目标',
                  style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
                ),
                const SizedBox(height: AppSpacing.sm),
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
      );
    }

    final activeGoals = state.goals
        .where((g) => g.status == GoalStatus.active)
        .toList();
    final strategiesByGoal = <int, List<Strategy>>{};
    for (final s in state.strategies) {
      strategiesByGoal.putIfAbsent(s.goalId, () => []).add(s);
    }
    final goalById = <int, Goal>{};
    for (final g in activeGoals) {
      if (g.id != null) goalById[g.id!] = g;
    }
    final pending = todayTasks;

    return Scaffold(
      backgroundColor: tokens.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          children: [
            _TodayHeader(onStartConversation: onStartConversation),
            const SizedBox(height: AppSpacing.xxl),
            if (setupCard != null) ...[
              setupCard!,
              const SizedBox(height: AppSpacing.lg),
            ],
            if (focusGoal != null && focusStrategy != null)
              TodayFocusCard(
                goal: focusGoal!,
                strategy: focusStrategy!,
                onTap: () => onOpenGoal(focusGoal!),
              )
            else
              _NoFocusCard(
                onStartConversation: onStartConversation,
                onOpenGoals: onOpenGoals,
              ),
            const SizedBox(height: AppSpacing.xxl),
            _SectionHeader(title: '接下来'),
            const SizedBox(height: AppSpacing.sm),
            if (pending.isEmpty)
              Text(
                '还没有待办策略。',
                style: AppTypography.meta.copyWith(color: tokens.muted),
              )
            else
              ...pending.map((strategy) {
                final goal = goalById[strategy.goalId];
                if (goal == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: TodayTaskTile(
                    strategy: strategy,
                    goal: goal,
                    onTap: () => onOpenGoal(goal),
                    onToggle: () => _confirmToggle(context, strategy),
                  ),
                );
              }),
            if (todayCompletedTasks.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              _SectionHeader(title: '已完成'),
              const SizedBox(height: AppSpacing.sm),
              ...todayCompletedTasks.map((strategy) {
                final goal = goalById[strategy.goalId];
                if (goal == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: TodayTaskTile(
                    strategy: strategy,
                    goal: goal,
                    onTap: () => onOpenGoal(goal),
                    onToggle: () => _confirmToggle(context, strategy),
                  ),
                );
              }),
            ],
            const SizedBox(height: AppSpacing.xl),
            _SectionHeader(
              title: '进行中的目标',
              trailing: TextButton(
                onPressed: onOpenGoals,
                style: TextButton.styleFrom(
                  foregroundColor: tokens.sage,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                ),
                child: Text(
                  '全部',
                  style: AppTypography.label.copyWith(color: tokens.sage),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (activeGoals.isEmpty)
              Text(
                '还没有进行中的目标。从一个问题开始，助手会帮你整理目标。',
                style: AppTypography.body.copyWith(color: tokens.muted),
              )
            else
              ...activeGoals.map(
                (goal) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: TodayGoalTile(
                    goal: goal,
                    strategies: strategiesByGoal[goal.id] ?? const [],
                    onTap: () => onOpenGoal(goal),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.onStartConversation});

  final VoidCallback onStartConversation;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _formatDate(DateTime.now()),
                style: AppTypography.eyebrow.copyWith(color: tokens.muted),
              ),
            ),
            TextButton.icon(
              onPressed: onStartConversation,
              icon: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 17,
                color: tokens.sage,
              ),
              label: Text(
                '聊聊',
                style: AppTypography.label.copyWith(color: tokens.sage),
              ),
              style: TextButton.styleFrom(
                foregroundColor: tokens.sage,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '今天，先走稳一步。',
          style: AppTypography.pageTitle.copyWith(color: tokens.ink),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '把注意力放回真正重要的一件事。',
          style: AppTypography.body.copyWith(color: tokens.muted),
        ),
      ],
    );
  }
}

class _NoFocusCard extends StatelessWidget {
  const _NoFocusCard({
    required this.onStartConversation,
    required this.onOpenGoals,
  });

  final VoidCallback onStartConversation;
  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今天想推进的事，还空着。',
            style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '从一个问题开始，或者先看看你的目标。',
            style: AppTypography.body.copyWith(color: tokens.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: onStartConversation,
            style: FilledButton.styleFrom(
              backgroundColor: tokens.sage,
              foregroundColor: tokens.onDeepSage,
              minimumSize: const Size(0, 48),
            ),
            child: const Text('开始第一次对话'),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            onPressed: onOpenGoals,
            style: TextButton.styleFrom(
              foregroundColor: tokens.sage,
              minimumSize: const Size(0, 48),
            ),
            child: const Text('看看我的目标'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

String _formatDate(DateTime date) {
  const weekdays = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];
  return '${date.month} 月 ${date.day} 日 · ${weekdays[date.weekday - 1]}';
}

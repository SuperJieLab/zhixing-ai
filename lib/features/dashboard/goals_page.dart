import 'package:flutter/material.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_goal_tile.dart';

/// 「目标」一级入口：所有目标按状态分组，点进现有 GoalDetailPage。
class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key, required this.state, required this.onOpenGoal});

  final DashboardState state;
  final ValueChanged<Goal> onOpenGoal;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);

    if (state.isLoading && state.goals.isEmpty) {
      return Scaffold(
        backgroundColor: tokens.paper,
        body: Center(child: CircularProgressIndicator(color: tokens.sage)),
      );
    }
    if (state.error != null) {
      return Scaffold(
        backgroundColor: tokens.paper,
        appBar: AppBar(title: const Text('目标')),
        body: Center(
          child: Text(
            '暂时无法读取目标',
            style: AppTypography.body.copyWith(color: tokens.muted),
          ),
        ),
      );
    }

    final strategiesByGoal = <int, List<Strategy>>{};
    for (final s in state.strategies) {
      strategiesByGoal.putIfAbsent(s.goalId, () => []).add(s);
    }
    final groups = <(GoalStatus, String)>[
      (GoalStatus.active, '进行中'),
      (GoalStatus.paused, '已暂停'),
      (GoalStatus.completed, '已完成'),
      (GoalStatus.proposed, '待确认'),
    ];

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
              '目标',
              style: AppTypography.pageTitle.copyWith(color: tokens.ink),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '所有你在意的事。',
              style: AppTypography.body.copyWith(color: tokens.muted),
            ),
            const SizedBox(height: AppSpacing.xxl),
            if (state.goals.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: tokens.card,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: tokens.line),
                ),
                child: Text(
                  '还没有目标',
                  style: AppTypography.body.copyWith(color: tokens.muted),
                ),
              ),
            for (final group in groups)
              if (state.goals
                  .any((g) => g.status == group.$1)) ...[
                _StatusHeader(title: group.$2),
                const SizedBox(height: AppSpacing.sm),
                ...state.goals
                    .where((g) => g.status == group.$1)
                    .map((goal) => Padding(
                          padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm),
                          child: TodayGoalTile(
                            goal: goal,
                            strategies:
                                strategiesByGoal[goal.id] ?? const [],
                            onTap: () => onOpenGoal(goal),
                          ),
                        )),
                const SizedBox(height: AppSpacing.lg),
              ],
          ],
        ),
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Text(
      title,
      style: AppTypography.sectionTitle.copyWith(color: tokens.ink),
    );
  }
}

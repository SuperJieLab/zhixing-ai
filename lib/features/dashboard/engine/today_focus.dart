import 'package:zhixing_ai/core/data/models/dashboard_models.dart';

/// 「今日焦点」：一个活跃目标下最值得先做的一条未完成策略。
class TodayFocus {
  const TodayFocus({required this.goal, required this.strategy});

  final Goal goal;
  final Strategy strategy;
}

/// 「接下来」与「今日焦点」共用的确定性排序。
///
/// 规则（与 F1 S3 对齐）：
/// 1. 目标优先级高者优先（null 按 3，与既有执行路线一致）；
/// 2. 目标截止日期近者优先，无日期/不可解析的排最后；
/// 3. 策略创建时间早者优先；
/// 4. 完全相同时按策略 id、再按描述做稳定 tie-breaker。
List<Strategy> pendingStrategiesForToday(
  List<Goal> goals,
  List<Strategy> strategies,
) {
  final activeGoals = <int, Goal>{};
  for (final goal in goals) {
    if (goal.status == GoalStatus.active && goal.id != null) {
      activeGoals[goal.id!] = goal;
    }
  }
  if (activeGoals.isEmpty) return const [];

  final pending = strategies
      .where((s) => !s.completed && activeGoals.containsKey(s.goalId))
      .toList();
  pending.sort((a, b) {
    final goalA = activeGoals[a.goalId]!;
    final goalB = activeGoals[b.goalId]!;

    final priority =
        (goalB.priority ?? 3).compareTo(goalA.priority ?? 3);
    if (priority != 0) return priority;

    final deadlineA = _deadlineOf(goalA);
    final deadlineB = _deadlineOf(goalB);
    if (deadlineA == null && deadlineB != null) return 1;
    if (deadlineA != null && deadlineB == null) return -1;
    if (deadlineA != null && deadlineB != null) {
      final byDeadline = deadlineA.compareTo(deadlineB);
      if (byDeadline != 0) return byDeadline;
    }

    final byCreated = a.createdAt.compareTo(b.createdAt);
    if (byCreated != 0) return byCreated;

    final byId = (a.id ?? 1 << 62).compareTo(b.id ?? 1 << 62);
    if (byId != 0) return byId;
    return a.description.compareTo(b.description);
  });
  return pending;
}

/// 从当前目标/策略中选出唯一今日焦点；无可用策略时返回 null。
TodayFocus? selectTodayFocus(
  List<Goal> goals,
  List<Strategy> strategies,
) {
  final pending = pendingStrategiesForToday(goals, strategies);
  if (pending.isEmpty) return null;
  final strategy = pending.first;
  final goal = goals.firstWhere(
    (g) => g.id == strategy.goalId && g.status == GoalStatus.active,
  );
  return TodayFocus(goal: goal, strategy: strategy);
}

DateTime? _deadlineOf(Goal goal) {
  final raw = goal.deadline;
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

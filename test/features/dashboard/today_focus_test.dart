import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/dashboard_repository.dart';
import 'package:zhixing_ai/core/platform/sync_service.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_focus.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';

Goal _goal(
  int id, {
  int priority = 3,
  String? deadline,
  GoalStatus status = GoalStatus.active,
  DateTime? createdAt,
}) =>
    Goal(
      id: id,
      title: '目标$id',
      category: GoalCategory.other,
      status: status,
      priority: priority,
      deadline: deadline,
      createdAt: createdAt ?? DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Strategy _strategy(
  int id, {
  int goalId = 1,
  bool completed = false,
  DateTime? createdAt,
  String description = '策略',
}) =>
    Strategy(
      id: id,
      goalId: goalId,
      description: description,
      completed: completed,
      createdAt: createdAt ?? DateTime(2026, 1, 1),
    );

void main() {
  group('selectTodayFocus', () {
    test('无活跃目标或无未完成策略时返回 null', () {
      expect(selectTodayFocus(const [], const []), isNull);
      expect(
        selectTodayFocus([_goal(1, status: GoalStatus.paused)], [_strategy(1)]),
        isNull,
      );
      expect(
        selectTodayFocus([_goal(1)], [_strategy(1, completed: true)]),
        isNull,
      );
    });

    test('目标优先级高者优先，其次截止日期更近者，无日期排最后', () {
      final goals = [
        _goal(1, priority: 5, deadline: '2027-02-01'),
        _goal(2, priority: 4, deadline: '2027-01-01'),
      ];
      final strategies = [_strategy(1, goalId: 1), _strategy(2, goalId: 2)];
      expect(selectTodayFocus(goals, strategies)!.goal.id, 1);

      final samePriority = [
        _goal(1, priority: 3, deadline: '2027-02-01'),
        _goal(2, priority: 3, deadline: '2027-01-15'),
      ];
      expect(selectTodayFocus(samePriority, strategies)!.goal.id, 2);

      final withNull = [
        _goal(1, priority: 3, deadline: null),
        _goal(2, priority: 3, deadline: '2027-03-01'),
      ];
      expect(selectTodayFocus(withNull, strategies)!.goal.id, 2);
    });

    test('同优先级与截止日时，先创建、再 id/文案稳定 tie-break', () {
      final goals = [
        _goal(1, priority: 3, deadline: '2027-01-15'),
        _goal(2, priority: 3, deadline: '2027-01-15'),
      ];
      expect(
        selectTodayFocus(goals, [
          _strategy(10, goalId: 1, createdAt: DateTime(2026, 2, 1)),
          _strategy(11, goalId: 2, createdAt: DateTime(2026, 1, 1)),
        ])!.strategy.id,
        11,
      );

      expect(
        selectTodayFocus([_goal(1)], [
          _strategy(9, description: '先写的'),
          _strategy(4, description: '后写的'),
        ])!.strategy.id,
        4,
      );
    });

    test('已完成、已暂停、待确认目标都不参与今日焦点', () {
      for (final status in [
        GoalStatus.completed,
        GoalStatus.paused,
        GoalStatus.proposed,
      ]) {
        expect(
          selectTodayFocus([_goal(1, status: status)], [_strategy(1)]),
          isNull,
          reason: status.name,
        );
      }
    });

    test('待办列表只含活跃目标的未完成策略，并保持同一排序', () {
      final goals = [
        _goal(1, priority: 2),
        _goal(2, priority: 5),
        _goal(3, status: GoalStatus.paused, priority: 9),
      ];
      final strategies = [
        _strategy(11, goalId: 1),
        _strategy(12, goalId: 2),
        _strategy(13, goalId: 3),
        _strategy(14, goalId: 2, completed: true),
      ];
      final queue = pendingStrategiesForToday(goals, strategies);
      expect(queue.map((s) => s.id), [12, 11]);
    });
  });

  test('DashboardProvider.todayFocus 是 state 的派生值（load 后立即重算）', () async {
    final repo = _ProviderRepo(
      [_goal(1, priority: 1)],
      [_strategy(11, goalId: 1, createdAt: DateTime(2026, 1, 2))],
    );
    final provider = DashboardProvider(repository: repo, syncService: _NoopSync());
    await provider.load();
    expect(provider.todayFocus!.strategy.id, 11);

    repo.strategies = [
      _strategy(12, goalId: 1, createdAt: DateTime(2026, 1, 1)),
    ];
    await provider.load();
    expect(provider.todayFocus!.strategy.id, 12);
  });

  test('DashboardProvider.todayCompletedTasks 只含 active 目标的已完成策略', () async {
    final repo = _ProviderRepo(
      [
        _goal(1, priority: 5),
        _goal(2, status: GoalStatus.paused),
        _goal(3, status: GoalStatus.completed),
      ],
      [
        _strategy(11, goalId: 1, completed: true),
        _strategy(12, goalId: 1),
        _strategy(13, goalId: 2, completed: true),
        _strategy(14, goalId: 3, completed: true),
      ],
    );
    final provider = DashboardProvider(repository: repo, syncService: _NoopSync());
    await provider.load();
    expect(provider.todayCompletedTasks.map((s) => s.id), [11]);

    repo.strategies = [
      _strategy(15, goalId: 1, completed: true),
    ];
    await provider.load();
    expect(provider.todayCompletedTasks.map((s) => s.id), [15]);
  });
}

class _ProviderRepo extends DashboardRepository {
  _ProviderRepo(this.goals, this.strategies);
  List<Goal> goals;
  List<Strategy> strategies;

  @override
  Future<List<Goal>> getAllGoals() async => goals;

  @override
  Future<List<Strategy>> getAllStrategies() async => strategies;

  @override
  Future<List<CrossPattern>> getAllCrossPatterns() async => const [];
}

class _NoopSync extends SyncService {
  @override
  Future<void> syncDashboard({
    required List<Goal> goals,
    required List<Strategy> strategies,
  }) async {}
}


import 'package:zhixing_ai/core/logger.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/dashboard_repository.dart';
import 'package:zhixing_ai/core/platform/sync_service.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_focus.dart';

/// Dashboard 状态管理
///
/// 管理首页面板的全部状态：目标(Goal)、策略(Strategy)、洞察(CrossPattern)。
/// 数据从 [DashboardRepository] 读取，通过 [load()] 从 DB 刷新。
/// 状态变更（完成/暂停/恢复）通过 [toggleGoalStatus] / [toggleStrategy] 写入 DB 后重新加载。
///
/// 分层：依赖 repository / models / core 与 engine 纯规则；不感知 UI / llm。
/// 消费方：AppShell（唯一持有者）；Today/Goals/Review 只读同一份 state。

class DashboardState {
  final List<Goal> goals;
  final List<Strategy> strategies;
  final List<CrossPattern> crossPatterns;
  final bool isLoading;
  final String? error;

  DashboardState({
    this.goals = const [],
    this.strategies = const [],
    this.crossPatterns = const [],
    this.isLoading = false,
    this.error,
  });

  DashboardState copyWith({
    List<Goal>? goals,
    List<Strategy>? strategies,
    List<CrossPattern>? crossPatterns,
    bool? isLoading,
    String? error,
  }) {
    return DashboardState(
      goals: goals ?? this.goals,
      strategies: strategies ?? this.strategies,
      crossPatterns: crossPatterns ?? this.crossPatterns,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class DashboardProvider {
  /// [repository] / [syncService] 缺省各自新建（页面侧一般从 Provider 树
  /// 取共享实例传入）；显式注入缝供测试替换。
  DashboardProvider({DashboardRepository? repository, SyncService? syncService})
      : _repo = repository ?? DashboardRepository(),
        _sync = syncService ?? SyncService();

  final DashboardRepository _repo;
  final SyncService _sync;

  DashboardState _state = DashboardState();
  DashboardState get state => _state;

  /// 由当前目标 / 策略派生，不落库；排序与选择规则见 today_focus.dart。
  TodayFocus? get todayFocus {
    return selectTodayFocus(_state.goals, _state.strategies);
  }

  /// 「接下来」的待办队列；与今日焦点共用 engine 的同一排序规则。
  List<Strategy> get todayTasks =>
      pendingStrategiesForToday(_state.goals, _state.strategies);

  /// 进行中目标里已完成的策略；供今天页的「已完成」组直接撤销。
  List<Strategy> get todayCompletedTasks {
    final activeGoalIds = _state.goals
        .where((g) => g.status == GoalStatus.active)
        .map((g) => g.id)
        .whereType<int>()
        .toSet();
    return _state.strategies
        .where((s) => s.completed && activeGoalIds.contains(s.goalId))
        .toList();
  }

  final List<void Function(DashboardState)> _listeners = [];

  void addListener(void Function(DashboardState) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(DashboardState) listener) {
    _listeners.remove(listener);
  }

  void _notify() {
    for (final listener in _listeners) {
      listener(_state);
    }
  }

  Future<void> load() async {
    _state = _state.copyWith(isLoading: true);
    _notify();

    try {
      final goals = await _repo.getAllGoals();
      final strategies = await _repo.getAllStrategies();
      final patterns = await _repo.getAllCrossPatterns();

      _state = _state.copyWith(
        goals: goals,
        strategies: strategies,
        crossPatterns: patterns,
        isLoading: false,
      );
    } catch (e) {
      AppLogger.error('DashboardProvider', '加载失败', e);
      _state = _state.copyWith(isLoading: false, error: e.toString());
    }
    _notify();

    // 数据加载完成后触发服务端同步（异步，不阻塞 UI）
    _syncToServer();
  }

  void _syncToServer() {
    _sync.syncDashboard(
      goals: _state.goals,
      strategies: _state.strategies,
    );
  }

  Future<void> toggleGoalStatus(int goalId, GoalStatus newStatus) async {
    if (newStatus == GoalStatus.completed) {
      await _repo.completeAllStrategiesForGoal(goalId);
    }
    await _repo.updateGoalStatus(goalId, newStatus);
    await load();
  }

  Future<void> toggleStrategy(int strategyId, bool completed) async {
    await _repo.updateStrategyCompleted(strategyId, completed);
    await load();
  }
}

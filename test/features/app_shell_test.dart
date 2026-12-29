import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/app_shell.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/dashboard_repository.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/model_gateway.dart' show LlmReadiness, ModelGateway;
import 'package:zhixing_ai/core/platform/sync_service.dart';
import 'package:zhixing_ai/core/ui/route_observer.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_focus_card.dart';

import '../support/fake_llm.dart';

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository({
    List<Goal>? goals,
    List<Strategy>? strategies,
    List<CrossPattern>? patterns,
  })  : goals = goals ?? const [],
        strategies = strategies ?? const [],
        patterns = patterns ?? const [];

  List<Goal> goals;
  List<Strategy> strategies;
  List<CrossPattern> patterns;

  @override
  Future<List<Goal>> getAllGoals() async => goals;

  @override
  Future<List<Strategy>> getAllStrategies() async => strategies;

  @override
  Future<List<CrossPattern>> getAllCrossPatterns() async => patterns;

  @override
  Future<void> updateStrategyCompleted(int strategyId, bool completed) async {
    final index = strategies.indexWhere((s) => s.id == strategyId);
    if (index >= 0) strategies[index].completed = completed;
  }

  @override
  Future<void> updateGoalStatus(int goalId, GoalStatus status) async {
    final index = goals.indexWhere((g) => g.id == goalId);
    if (index >= 0) goals[index].status = status;
  }

  @override
  Future<void> completeAllStrategiesForGoal(int goalId) async {
    for (final strategy in strategies.where((s) => s.goalId == goalId)) {
      strategy.completed = true;
    }
  }
}

class _NoopSyncService extends SyncService {
  @override
  Future<void> syncDashboard({
    required List<Goal> goals,
    required List<Strategy> strategies,
  }) async {}
}

class _TrackingDashboardProvider extends DashboardProvider {
  _TrackingDashboardProvider()
      : super(
          repository: _FakeDashboardRepository(
            goals: [
              Goal(
                id: 1,
                title: '职业转型',
                category: GoalCategory.career,
                status: GoalStatus.active,
                createdAt: DateTime(2026, 12, 1),
                updatedAt: DateTime(2026, 12, 2),
              ),
            ],
            strategies: [
              Strategy(
                id: 101,
                goalId: 1,
                description: '给做产品的朋友发消息',
                createdAt: DateTime(2026, 12, 1),
              ),
            ],
          ),
          syncService: _NoopSyncService(),
        );

  int loadCalls = 0;

  @override
  Future<void> load() {
    loadCalls++;
    return super.load();
  }
}

class _MutableDashboardProvider extends DashboardProvider {
  _MutableDashboardProvider(_FakeDashboardRepository repo)
      : super(repository: repo, syncService: _NoopSyncService());
}

class _FlakyDashboardRepository extends DashboardRepository {
  bool fail = true;

  @override
  Future<List<Goal>> getAllGoals() async {
    if (fail) throw StateError('boom');
    return [
      Goal(
        id: 2,
        title: '恢复后的目标',
        category: GoalCategory.career,
        status: GoalStatus.active,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 2),
      ),
    ];
  }

  @override
  Future<List<Strategy>> getAllStrategies() async {
    if (fail) return const [];
    return [
      Strategy(
        id: 301,
        goalId: 2,
        description: '恢复后的策略',
        createdAt: DateTime(2026, 12, 1),
      ),
    ];
  }

  @override
  Future<List<CrossPattern>> getAllCrossPatterns() async => const [];
}

class _FlakyDashboardProvider extends DashboardProvider {
  _FlakyDashboardProvider(this.repo)
      : super(repository: repo, syncService: _NoopSyncService());

  final _FlakyDashboardRepository repo;
}

class _RouteCounterObserver extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
    super.didPush(route, previousRoute);
  }
}

Widget _app(
  DashboardProvider provider, {
  ModelGateway? gateway,
  NavigatorObserver? observer,
}) {
  return MultiProvider(
    providers: [
      Provider<ModelGateway>.value(value: gateway ?? FakeGateway()),
      ChangeNotifierProvider<ActiveModelManager>.value(
        value: ActiveModelManager(),
      ),
    ],
    child: MaterialApp(
      navigatorObservers: [routeObserver, ?observer],
      home: AppShell(provider: provider),
    ),
  );
}

Goal _goal(int id, String title) => Goal(
      id: id,
      title: title,
      category: GoalCategory.other,
      status: GoalStatus.active,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 2),
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  testWidgets('AppShell：默认今天，四个一级入口都可切换且不新开 route',
      (tester) async {
    final provider = _TrackingDashboardProvider();
    final observer = _RouteCounterObserver();
    await tester.pumpWidget(_app(provider, observer: observer));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byKey(const ValueKey('shell-page-today')), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.text('职业转型'), findsWidgets);
    expect(provider.loadCalls, 1);
    final pushesAfterBoot = observer.pushes;

    await tester.tap(find.byKey(const ValueKey('nav-goals')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-goals')), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(observer.pushes, pushesAfterBoot, reason: '切 tab 不应新开 route');

    await tester.tap(find.byKey(const ValueKey('nav-goals')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(observer.pushes, pushesAfterBoot, reason: '重复点击已选 tab 应 no-op');

    await tester.tap(find.byKey(const ValueKey('nav-review')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-review')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-me')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-me')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-today')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-today')), findsOneWidget);
    expect(observer.pushes, pushesAfterBoot);
    expect(provider.loadCalls, 1, reason: '切 tab 不应重新创建或加载 provider');
  });

  testWidgets('AppShell：推入详情返回后 load 一次', (tester) async {
    final provider = _TrackingDashboardProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();
    expect(provider.loadCalls, 1);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('详情占位')),
    ));
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();

    expect(provider.loadCalls, 2);
  });

  testWidgets('AppShell：返回后同一 provider 的新数据同时出现在 Today/Goals/Review',
      (tester) async {
    final repo = _FakeDashboardRepository(
      goals: [_goal(1, '旧目标')],
      strategies: [
        Strategy(
          id: 201,
          goalId: 1,
          description: '旧策略',
          createdAt: DateTime(2026, 12, 1),
        ),
      ],
      patterns: [
        CrossPattern(
          id: 1,
          label: '旧洞察',
          description: '旧',
          detectedAt: DateTime(2026, 1, 1),
        ),
      ],
    );
    final provider = _MutableDashboardProvider(repo);
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();
    expect(find.text('旧目标'), findsWidgets);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('详情占位')),
    ));
    await tester.pumpAndSettle();
    repo.goals = [_goal(2, '新目标')];
    repo.strategies = [
      Strategy(
        id: 202,
        goalId: 2,
        description: '新策略',
        createdAt: DateTime(2026, 12, 2),
      ),
    ];
    repo.patterns = [
      CrossPattern(
        id: 2,
        label: '新洞察',
        description: '新',
        detectedAt: DateTime(2026, 1, 2),
      ),
    ];
    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.text('新目标'), findsWidgets);
    expect(find.text('旧目标'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-goals')));
    await tester.pumpAndSettle();
    expect(find.text('新目标'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-review')));
    await tester.pumpAndSettle();
    expect(find.text('新洞察'), findsOneWidget);
    expect(find.text('旧洞察'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-today')));
    await tester.pumpAndSettle();
    expect(find.text('新目标'), findsWidgets);
  });

  testWidgets('AppShell：本地模型 readiness failed 时 Today 显示去模型管理',
      (tester) async {
    final gateway = FakeGateway(
      llm: FakeLlm()..markReadiness(LlmReadiness.failed(StateError('missing'))),
    );
    await tester.pumpWidget(
      _app(_TrackingDashboardProvider(), gateway: gateway),
    );
    await tester.pumpAndSettle();

    expect(find.text('本地模型还没准备好'), findsOneWidget);
    expect(find.text('去模型管理'), findsOneWidget);
  });

  testWidgets('AppShell：Today 完成按钮确认后走 provider 并更新策略', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _FakeDashboardRepository(
      goals: [_goal(1, '职业转型')],
      strategies: [
        Strategy(
          id: 11,
          goalId: 1,
          description: '给做产品的朋友发消息',
          createdAt: DateTime(2026, 12, 1),
        ),
      ],
    );
    final provider = _MutableDashboardProvider(repo);
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('today-task-toggle-11'));
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '完成'));
    await tester.pumpAndSettle();

    expect(provider.state.strategies.single.completed, isTrue);

    final todayScroll = find
        .descendant(
          of: find.byKey(const ValueKey('shell-page-today')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('today-task-toggle-11')),
      200,
      scrollable: todayScroll,
    );
    await tester.tap(find.byKey(const ValueKey('today-task-toggle-11')));
    await tester.pumpAndSettle();
    expect(find.text('取消完成这条策略？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '取消完成'));
    await tester.pumpAndSettle();
    expect(provider.state.strategies.single.completed, isFalse);
  });

  testWidgets('AppShell：Today 焦点进入 GoalDetail，确认完成走 provider 级联', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _FakeDashboardRepository(
      goals: [_goal(1, '职业转型')],
      strategies: [
        Strategy(
          id: 11,
          goalId: 1,
          description: '给做产品的朋友发消息',
          createdAt: DateTime(2026, 12, 1),
        ),
      ],
    );
    final provider = _MutableDashboardProvider(repo);
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TodayFocusCard));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('goal-status-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();

    expect(provider.state.goals.single.status, GoalStatus.completed);
    expect(provider.state.strategies.single.completed, isTrue);
  });

  testWidgets('AppShell：Review→Chat→Brief 点回到今天后 selectedIndex 回 0', (tester) async {
    final repo = _FakeDashboardRepository();
    final provider = _MutableDashboardProvider(repo);
    final llm = FakeLlm()..ready = true;
    llm.markReadiness(const LlmReadiness.ready());
    await tester.pumpWidget(_app(provider, gateway: FakeGateway(llm: llm)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-review')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-review')), findsOneWidget);
    await tester.tap(find.text('开始第一次对话'));
    await tester.pumpAndSettle();
    expect(find.text('结束对话'), findsOneWidget);

    await tester.tap(find.text('结束对话'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('回到今天'), findsOneWidget);

    await tester.tap(find.text('回到今天'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.byKey(const ValueKey('shell-page-today')), findsOneWidget);
  });

  testWidgets('Today 失败 → 重试真正调用 load 并恢复', (tester) async {
    final repo = _FlakyDashboardRepository();
    final provider = _FlakyDashboardProvider(repo);
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('暂时无法读取目标'), findsOneWidget);
    expect(find.text('恢复后的目标'), findsNothing);

    repo.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('暂时无法读取目标'), findsNothing);
    expect(find.text('恢复后的目标'), findsWidgets);
  });
}

import 'package:flutter/material.dart';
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

import '../support/fake_llm.dart';

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository({
    List<Goal>? goals,
    List<Strategy>? strategies,
    List<CrossPattern>? patterns,
  })  : goals = goals ?? const [],
        strategies = strategies ?? const [],
        patterns = patterns ?? const [];

  final List<Goal> goals;
  final List<Strategy> strategies;
  final List<CrossPattern> patterns;

  @override
  Future<List<Goal>> getAllGoals() async => goals;

  @override
  Future<List<Strategy>> getAllStrategies() async => strategies;

  @override
  Future<List<CrossPattern>> getAllCrossPatterns() async => patterns;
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

Widget _app(_TrackingDashboardProvider provider, {ModelGateway? gateway}) {
  return MultiProvider(
    providers: [
      Provider<ModelGateway>.value(value: gateway ?? FakeGateway()),
      ChangeNotifierProvider<ActiveModelManager>.value(
        value: ActiveModelManager(),
      ),
    ],
    child: MaterialApp(
      navigatorObservers: [routeObserver],
      home: AppShell(provider: provider),
    ),
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  testWidgets('AppShell：默认今天，四个一级入口都可切换', (tester) async {
    final provider = _TrackingDashboardProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byKey(const ValueKey('shell-page-today')), findsOneWidget);
    expect(find.text('职业转型'), findsWidgets);
    expect(provider.loadCalls, 1);

    await tester.tap(find.byKey(const ValueKey('nav-goals')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-goals')), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );

    await tester.tap(find.byKey(const ValueKey('nav-review')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-review')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-me')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-me')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-today')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell-page-today')), findsOneWidget);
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
}

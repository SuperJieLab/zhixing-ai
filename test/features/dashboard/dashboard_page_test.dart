import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/platform/sync_service.dart';
import 'package:zhixing_ai/features/dashboard/dashboard_page.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';

/// DashboardPage 渲染测试
///
/// DashboardProvider 由 AppShell 持有，经构造参数注入页面。
/// 在测试环境中 sqflite 不可用，load() 会抛异常，页面应落到错误视图而非崩溃。
///
/// 只保留「失败路径不崩 + 落到错误视图」这一条：纯存在性断言（AppBar 标题、
/// FAB 文案）对回归没有保护力，交给人工/集成验证。
class _NoopSyncService extends SyncService {
  @override
  Future<void> syncDashboard({
    required List<Goal> goals,
    required List<Strategy> strategies,
  }) async {}
}

void main() {
  group('DashboardPage', () {
    testWidgets('DB 不可用：不崩溃并落到错误视图', (tester) async {
      final provider = DashboardProvider(syncService: _NoopSyncService());
      await provider.load();
      await tester.pumpWidget(
        MaterialApp(home: DashboardPage(provider: provider)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });
  });
}

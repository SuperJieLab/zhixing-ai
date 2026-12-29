import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/review_page.dart';
import 'package:zhixing_ai/features/history/history_page.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  testWidgets('显示洞察并可从历史入口进入 HistoryPage', (tester) async {
    final pattern = CrossPattern(
      id: 1,
      label: '想法很多，先做个小实验',
      description: '你多次提到想试试，但还没有最小的验证动作。',
      sourceConvIds: const [1, 2],
      frequency: 2,
      detectedAt: DateTime(2026, 1, 1),
    );
    var returned = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReviewPage(
        state: DashboardState(crossPatterns: [pattern]),
        onStartConversation: () {},
        onReturnToday: () => returned++,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('想法很多，先做个小实验'), findsOneWidget);
    expect(find.textContaining('还没有最小的验证动作'), findsOneWidget);
    expect(find.text('历史对话'), findsOneWidget);

    await tester.tap(find.text('历史对话'));
    await tester.pumpAndSettle();
    final history = tester.widget<HistoryPage>(find.byType(HistoryPage));
    expect(history.onReturnToday, isNotNull);
    history.onReturnToday!();
    expect(returned, 1);
  });

  testWidgets('回看加载失败时显示错误与重试，不显示假空态', (tester) async {
    var retried = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReviewPage(
        state: DashboardState(error: 'boom'),
        onStartConversation: () {},
        onRetry: () => retried++,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('还没有洞察'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(retried, 1);
  });

  testWidgets('无洞察时给出开始对话的主行动', (tester) async {
    var started = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReviewPage(
        state: DashboardState(),
        onStartConversation: () => started++,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('还没有洞察'), findsOneWidget);
    await tester.tap(find.text('开始第一次对话'));
    await tester.pump();
    expect(started, 1);
  });
}

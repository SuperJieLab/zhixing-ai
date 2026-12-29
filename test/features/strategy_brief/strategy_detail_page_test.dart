import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_detail_page.dart';

void main() {
  testWidgets('策略详情为空时说明并提供可点击返回', (tester) async {
    final goal = Goal(
      title: '职业转型',
      category: GoalCategory.career,
      status: GoalStatus.active,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: StrategyDetailPage(goal: goal, strategies: const []),
    ));
    await tester.pumpAndSettle();
    expect(find.text('暂无策略'), findsOneWidget);
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, '返回上一页'),
    );
    expect(button.onPressed, isNotNull);
    await tester.tap(find.text('返回上一页'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

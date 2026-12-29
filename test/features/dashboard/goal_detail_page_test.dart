import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/dashboard/goal_detail_page.dart';

Goal _goal(GoalStatus status) => Goal(
      id: 1,
      title: '职业转型',
      category: GoalCategory.career,
      status: status,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Strategy _strategy({bool completed = false}) => Strategy(
      id: 11,
      goalId: 1,
      description: '给做产品的朋友发消息',
      nextStep: '先约第一位',
      createdAt: DateTime(2026, 1, 2),
    )..completed = completed;

Widget _page(Goal goal, {Future<void> Function(GoalStatus)? onStatus}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalDetailPage(
        goal: goal,
        strategies: [_strategy()],
        onStrategyToggle: (_) {},
        onGoalStatusChange: onStatus,
      ),
    );

void main() {
  testWidgets('active 状态菜单只给暂停/完成，确认后才回调暂停', (tester) async {
    GoalStatus? changed;
    await tester.pumpWidget(_page(
      _goal(GoalStatus.active),
      onStatus: (status) async => changed = status,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('goal-status-menu')));
    await tester.pumpAndSettle();
    expect(find.text('暂停'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
    expect(find.text('恢复'), findsNothing);

    await tester.tap(find.text('暂停'));
    await tester.pumpAndSettle();
    expect(changed, isNull);
    expect(find.text('确认'), findsOneWidget);
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(changed, GoalStatus.paused);
  });

  testWidgets('paused 只给恢复；completed 不提供状态菜单', (tester) async {
    await tester.pumpWidget(_page(_goal(GoalStatus.paused), onStatus: (_) async {}));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('goal-status-menu')));
    await tester.pumpAndSettle();
    expect(find.text('恢复'), findsOneWidget);
    expect(find.text('暂停'), findsNothing);
    expect(find.text('完成'), findsNothing);

    await tester.pumpWidget(_page(_goal(GoalStatus.completed), onStatus: (_) async {}));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('goal-status-menu')), findsNothing);
  });

  testWidgets('无策略时显示说明与返回入口', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalDetailPage(
        goal: _goal(GoalStatus.active),
        strategies: const [],
        onStrategyToggle: (_) {},
        onGoalStatusChange: (_) async {},
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('还没有可执行的策略'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '返回上一页'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '返回上一页'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('已完成策略正文为不透明 muted，不能靠 alpha 降低对比', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalDetailPage(
        goal: _goal(GoalStatus.active),
        strategies: [_strategy(completed: true)],
        onStrategyToggle: (_) {},
        onGoalStatusChange: (_) async {},
      ),
    ));
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.text('给做产品的朋友发消息'));
    expect(text.style?.color, AppTokens.light.muted);
    expect(text.style?.color?.a, 1.0);
    expect(text.style?.decoration, TextDecoration.lineThrough);
  });

  testWidgets('未完成策略正文使用不透明 ink', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalDetailPage(
        goal: _goal(GoalStatus.active),
        strategies: [_strategy()],
        onStrategyToggle: (_) {},
        onGoalStatusChange: (_) async {},
      ),
    ));
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.text('给做产品的朋友发消息'));
    expect(text.style?.color, AppTokens.light.ink);
    expect(text.style?.color?.a, 1.0);
  });

  testWidgets('策略卡完成/取消先确认：取消不回调、确认才回调', (tester) async {
    var toggled = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalDetailPage(
        goal: _goal(GoalStatus.active),
        strategies: [_strategy()],
        onStrategyToggle: (_) => toggled++,
        onGoalStatusChange: (_) async {},
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('给做产品的朋友发消息'));
    await tester.pumpAndSettle();
    expect(find.text('确认完成'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(toggled, 0);

    await tester.tap(find.text('给做产品的朋友发消息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(toggled, 1);
  });
}

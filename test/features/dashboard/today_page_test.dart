import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_focus.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/today_page.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_focus_card.dart';

Goal _goal() => Goal(
      id: 1,
      title: '职业转型',
      category: GoalCategory.career,
      status: GoalStatus.active,
      priority: 5,
      deadline: '2027-01-31',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Strategy _strategy() => Strategy(
      id: 11,
      goalId: 1,
      description: '给做产品的朋友发消息，约一次咖啡',
      nextStep: '先约第一位，周四下班后',
      createdAt: DateTime(2026, 1, 2),
    );

void main() {
  group('TodayPage', () {
    testWidgets('首屏顺序为 今日焦点 → 接下来 → 进行中的目标，焦点含目标/截止日/下一步',
        (tester) async {
      final goal = _goal();
      final strategy = _strategy();
      final state = DashboardState(goals: [goal], strategies: [strategy]);
      final focus = selectTodayFocus(state.goals, state.strategies);
      Goal? opened;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: TodayPage(
          state: state,
          focusGoal: focus?.goal,
          focusStrategy: focus?.strategy,
          todayTasks: pendingStrategiesForToday(state.goals, state.strategies),
          onOpenGoal: (g) => opened = g,
          onStartConversation: () {},
          onOpenGoals: () {},
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('今日焦点'), findsOneWidget);
      expect(find.text('接下来'), findsOneWidget);
      expect(find.text('进行中的目标'), findsOneWidget);
      final focusY = tester.getTopLeft(find.text('今日焦点')).dy;
      final nextY = tester.getTopLeft(find.text('接下来')).dy;
      final goalsY = tester.getTopLeft(find.text('进行中的目标')).dy;
      expect(focusY, lessThan(nextY));
      expect(nextY, lessThan(goalsY));

      expect(find.textContaining('给做产品的朋友发消息'), findsWidgets);
      expect(find.textContaining('截止 2027-01-31'), findsWidgets);
      expect(find.textContaining('先约第一位'), findsWidgets);
      expect(find.text('活跃目标'), findsNothing);

      await tester.tap(find.byType(TodayFocusCard));
      await tester.pump();
      expect(opened?.id, 1);
    });

    testWidgets('加载失败时显示重试，点击触发 onRetry', (tester) async {
      var retried = 0;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: TodayPage(
          state: DashboardState(error: 'boom'),
          focusGoal: null,
          focusStrategy: null,
          todayTasks: const [],
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onOpenGoals: () {},
          onRetry: () => retried++,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('暂时无法读取目标'), findsOneWidget);
      await tester.tap(find.text('重试'));
      await tester.pump();
      expect(retried, 1);
    });

    testWidgets('非法截止日期不显示成“截止 …”', (tester) async {
      final goal = _goal()..deadline = 'not-a-date';
      final strategy = _strategy();
      final state = DashboardState(goals: [goal], strategies: [strategy]);
      final focus = selectTodayFocus(state.goals, state.strategies);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: TodayPage(
          state: state,
          focusGoal: focus?.goal,
          focusStrategy: focus?.strategy,
          todayTasks: pendingStrategiesForToday(state.goals, state.strategies),
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onOpenGoals: () {},
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('截止 not-a-date'), findsNothing);
      expect(find.text('职业转型'), findsWidgets);
    });

    testWidgets('无待办时给出开始第一次对话的主行动', (tester) async {
      var started = false;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: TodayPage(
          state: DashboardState(),
          focusGoal: null,
          focusStrategy: null,
          todayTasks: const [],
          onOpenGoal: (_) {},
          onStartConversation: () => started = true,
          onOpenGoals: () {},
        ),
      ));
      await tester.pumpAndSettle();

      final cta = find.text('开始第一次对话');
      expect(cta, findsOneWidget);
      await tester.tap(cta);
      await tester.pump();
      expect(started, isTrue);
    });
  });
}

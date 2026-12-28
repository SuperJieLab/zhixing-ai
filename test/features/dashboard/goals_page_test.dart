import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/dashboard/goals_page.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';

Goal _goal(int id, String title, GoalStatus status) => Goal(
      id: id,
      title: title,
      category: GoalCategory.other,
      status: status,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Strategy _strategy(int id, int goalId, {bool completed = false}) => Strategy(
      id: id,
      goalId: goalId,
      description: '策略$id',
      completed: completed,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  testWidgets('按状态展示全部目标，点击进入目标回调', (tester) async {
    final state = DashboardState(
      goals: [
        _goal(1, '职业转型', GoalStatus.active),
        _goal(2, '储蓄计划', GoalStatus.paused),
        _goal(3, '每周运动', GoalStatus.completed),
      ],
      strategies: [
        _strategy(11, 1),
        _strategy(12, 2),
        _strategy(13, 3, completed: true),
      ],
    );
    Goal? opened;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalsPage(state: state, onOpenGoal: (g) => opened = g),
    ));
    await tester.pumpAndSettle();

    expect(find.text('职业转型'), findsOneWidget);
    expect(find.text('储蓄计划'), findsOneWidget);
    expect(find.text('每周运动'), findsOneWidget);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);

    await tester.tap(find.text('职业转型'));
    await tester.pump();
    expect(opened?.id, 1);
  });

  testWidgets('无目标时显示空态', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: GoalsPage(state: DashboardState(), onOpenGoal: (_) {}),
    ));
    await tester.pumpAndSettle();
    expect(find.text('还没有目标'), findsOneWidget);
  });
}

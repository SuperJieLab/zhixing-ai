import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/features/strategy_brief/models/extraction_result.dart';
import 'package:zhixing_ai/features/strategy_brief/providers/strategy_brief_provider.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_brief_page.dart';

import '../../support/fake_llm.dart';

class _FakeBriefProvider extends StrategyBriefProvider {
  _FakeBriefProvider(this._current)
      : super(_conversation(), gateway: FakeGateway());

  StrategyBriefState _current;
  int extractCalls = 0;
  final List<void Function(StrategyBriefState)> _listeners = [];

  @override
  StrategyBriefState get state => _current;

  @override
  void addListener(void Function(StrategyBriefState) listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(void Function(StrategyBriefState) listener) {
    _listeners.remove(listener);
  }

  void _notify() {
    for (final listener in _listeners) {
      listener(_current);
    }
  }

  void setState(StrategyBriefState state) {
    _current = state;
    _notify();
  }

  @override
  Future<void> extract() async {
    extractCalls++;
  }

  @override
  void confirmNewGoal(int index) => setState(
      _current.copyWith(confirmedNewGoals: {..._current.confirmedNewGoals, index}));

  @override
  void ignoreNewGoal(int index) => setState(
      _current.copyWith(ignoredNewGoals: {..._current.ignoredNewGoals, index}));

  @override
  void confirmGoalUpdate(int index) => setState(_current.copyWith(
      confirmedGoalUpdates: {..._current.confirmedGoalUpdates, index}));

  @override
  void ignoreGoalUpdate(int index) => setState(_current.copyWith(
      ignoredGoalUpdates: {..._current.ignoredGoalUpdates, index}));

  @override
  void confirmInsight(int index) => setState(
      _current.copyWith(confirmedInsights: {..._current.confirmedInsights, index}));

  @override
  void ignoreInsight(int index) => setState(
      _current.copyWith(ignoredInsights: {..._current.ignoredInsights, index}));
}

Conversation _conversation() => Conversation(
      id: 1,
      topic: '测试',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

StrategyBriefState _fullState() {
  final now = DateTime(2026, 1, 1);
  return StrategyBriefState(
    status: BriefStatus.hasContent,
    extraction: ExtractionResult(
      newGoals: [
        Goal(
          title: '新目标 A',
          category: GoalCategory.career,
          status: GoalStatus.proposed,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      goalUpdates: [
        GoalUpdate(goalTitle: '旧目标 B', reason: '有新进展'),
      ],
      crossPatterns: [
        CrossPattern(label: '洞察 C', description: '一个模式', detectedAt: now),
      ],
    ),
    confirmedNewGoals: {0},
  );
}

Widget _page(StrategyBriefProvider provider, {VoidCallback? onReturnToday}) =>
    MaterialApp(
      home: StrategyBriefPage(
        conversation: _conversation(),
        provider: provider,
        onReturnToday: onReturnToday,
      ),
    );

void main() {
  testWidgets('有内容时显示进度；去 emoji 与不可点目标的 chevron；确认后进度重算',
      (tester) async {
    final provider = _FakeBriefProvider(_fullState());
    await tester.pumpWidget(_page(provider));
    await tester.pumpAndSettle();

    expect(find.text('已处理 1 / 3'), findsOneWidget);
    expect(find.textContaining('🎯'), findsNothing);
    expect(find.textContaining('🔄'), findsNothing);
    expect(find.textContaining('💡'), findsNothing);

    final newGoalCard = find.ancestor(
      of: find.text('新目标 A'),
      matching: find.byType(Card),
    );
    expect(newGoalCard, findsOneWidget);
    expect(
      find.descendant(
        of: newGoalCard,
        matching: find.byIcon(Icons.chevron_right),
      ),
      findsNothing,
    );

    await tester.tap(find.widgetWithText(FilledButton, '确认').first);
    await tester.pump();
    expect(find.text('已处理 2 / 3'), findsOneWidget);
  });

  testWidgets('错误态点重试调用 extract，并显示回到今天', (tester) async {
    final provider = _FakeBriefProvider(
      StrategyBriefState(status: BriefStatus.error, errorMessage: '分析失败了'),
    );
    await tester.pumpWidget(_page(provider));
    await tester.pumpAndSettle();
    expect(find.text('分析失败了'), findsOneWidget);
    expect(provider.extractCalls, 1);

    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(provider.extractCalls, 2);
    expect(find.text('回到今天'), findsOneWidget);
  });

  testWidgets('无内容时按钮是回到今天并调用 onReturnToday', (tester) async {
    final provider = _FakeBriefProvider(
      StrategyBriefState(status: BriefStatus.noContent),
    );
    var returned = 0;
    await tester.pumpWidget(_page(provider, onReturnToday: () => returned++));
    await tester.pumpAndSettle();
    expect(find.text('返回首页'), findsNothing);
    await tester.tap(find.text('回到今天'));
    await tester.pump();
    expect(returned, 1);
  });

  test('processedBriefCount 六个确认/忽略集合都计数且同索引不重复', () {
    final state = StrategyBriefState(
      confirmedNewGoals: {0},
      ignoredNewGoals: {1},
      confirmedGoalUpdates: {0},
      ignoredGoalUpdates: {2},
      confirmedInsights: {0},
      ignoredInsights: {3},
    );
    expect(processedBriefCount(state), 6);
    final overlap = StrategyBriefState(
      confirmedNewGoals: {0},
      ignoredNewGoals: {0},
    );
    expect(processedBriefCount(overlap), 1);
  });

  testWidgets('忽略新目标后进度重算，并计入已忽略的目标更新与洞察', (tester) async {
    final provider = _FakeBriefProvider(
      _fullState().copyWith(
        confirmedNewGoals: const {},
        ignoredGoalUpdates: {0},
        ignoredInsights: {0},
      ),
    );
    await tester.pumpWidget(_page(provider));
    await tester.pumpAndSettle();
    expect(find.text('已处理 2 / 3'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '忽略').first);
    await tester.pump();
    expect(find.text('已处理 3 / 3'), findsOneWidget);
  });
}

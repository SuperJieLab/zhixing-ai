import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/core/data/conversation_service.dart';
import 'package:zhixing_ai/core/data/models/chat_models.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/dashboard_repository.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/model_gateway.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/chat/chat_page.dart';
import 'package:zhixing_ai/features/chat/providers/chat_provider.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_focus.dart';
import 'package:zhixing_ai/features/dashboard/goal_detail_page.dart';
import 'package:zhixing_ai/features/dashboard/goals_page.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/review_page.dart';
import 'package:zhixing_ai/features/dashboard/today_page.dart';
import 'package:zhixing_ai/features/history/history_page.dart';
import 'package:zhixing_ai/features/history/providers/history_provider.dart';
import 'package:zhixing_ai/features/strategy_brief/models/extraction_result.dart';
import 'package:zhixing_ai/features/strategy_brief/providers/strategy_brief_provider.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_brief_page.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_detail_page.dart';

import '../support/fake_llm.dart';

const _sizes = [Size(390, 844), Size(375, 667)];

DateTime get _now => DateTime(2026, 1, 1);

Goal _goal(int id, String title, GoalStatus status) => Goal(
      id: id,
      title: title,
      category: GoalCategory.career,
      status: status,
      priority: 5,
      deadline: '2027-01-31',
      createdAt: _now,
      updatedAt: _now,
    );

Strategy _strategy(int id, int goalId, String description,
        {bool completed = false}) =>
    Strategy(
      id: id,
      goalId: goalId,
      description: description,
      nextStep: '先约第一位朋友，周四下班后聊十分钟',
      completed: completed,
      createdAt: _now,
    );

Widget _themed(Widget home) =>
    MaterialApp(theme: AppTheme.lightTheme, home: home);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _noLayoutError(WidgetTester tester) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '不应有未捕获异常或 RenderFlex overflow');
}

class _FailingConversationService extends ConversationService {
  @override
  Future<List<Conversation>> loadAll() async => throw StateError('no db');
}

class _EmptyConversationService extends ConversationService {
  @override
  Future<List<Conversation>> loadAll() async => const [];
}

class _EmptyDashboardRepo extends DashboardRepository {
  @override
  Future<List<Goal>> getAllGoals() async => const [];
  @override
  Future<List<Strategy>> getAllStrategies() async => const [];
  @override
  Future<List<CrossPattern>> getAllCrossPatterns() async => const [];
}

class _LayoutBriefProvider extends StrategyBriefProvider {
  _LayoutBriefProvider(this._current)
      : super(
          Conversation(id: 1, topic: '测试', createdAt: _now, updatedAt: _now),
          gateway: FakeGateway(),
        );

  StrategyBriefState _current;
  final List<void Function(StrategyBriefState)> _listeners = [];

  @override
  StrategyBriefState get state => _current;

  @override
  void addListener(void Function(StrategyBriefState) listener) =>
      _listeners.add(listener);

  @override
  void removeListener(void Function(StrategyBriefState) listener) =>
      _listeners.remove(listener);

  @override
  Future<void> extract() async {}

  @override
  void confirmNewGoal(int index) => _current = _current.copyWith(
        confirmedNewGoals: {..._current.confirmedNewGoals, index},
      );
}

FakeGateway _readyGateway() {
  final llm = FakeLlm()..ready = true;
  llm.markReadiness(const LlmReadiness.ready());
  return FakeGateway(llm: llm);
}

StrategyBriefState _briefState() => StrategyBriefState(
      status: BriefStatus.hasContent,
      extraction: ExtractionResult(
        newGoals: [
          Goal(
            title: '完成一个小的个人项目',
            category: GoalCategory.career,
            status: GoalStatus.proposed,
            createdAt: _now,
            updatedAt: _now,
          ),
        ],
        goalUpdates: [
          GoalUpdate(goalTitle: '每周运动', newStatus: GoalStatus.paused, reason: '最近忙'),
        ],
        crossPatterns: [
          CrossPattern(label: '想得多、动得少', description: '几次都提到想试试但没开始', detectedAt: _now),
        ],
        strategies: [
          Strategy(
            goalId: 0,
            description: '先写出最小可展示的一个页面并请朋友试用',
            nextStep: '今晚定一个 30 分钟的起步动作',
            createdAt: _now,
          ),
        ],
      ),
      confirmedNewGoals: {0},
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  for (final size in _sizes) {
    group('${size.width.toInt()}x${size.height.toInt()}', () {
      testWidgets('Today：pending+completed+长标题', (tester) async {
        _setSize(tester, size);
        final state = DashboardState(
          goals: [_goal(1, '把长期想做的职业转型拆成真正能开始的小步骤', GoalStatus.active)],
          strategies: [
            _strategy(11, 1, '给做产品的朋友发消息，约一次咖啡聊职业方向', completed: false),
            _strategy(12, 1, '整理已经做过的项目与可以展示的东西', completed: true),
          ],
        );
        final focus = selectTodayFocus(state.goals, state.strategies);
        await tester.pumpWidget(_themed(TodayPage(
          state: state,
          focusGoal: focus?.goal,
          focusStrategy: focus?.strategy,
          todayTasks: pendingStrategiesForToday(state.goals, state.strategies),
          todayCompletedTasks: state.strategies.where((s) => s.completed).toList(),
          onToggleStrategy: (_) {},
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onOpenGoals: () {},
        )));
        await _noLayoutError(tester);
      });

      testWidgets('GoalDetail：长标题+策略+打开状态菜单', (tester) async {
        _setSize(tester, size);
        final goal = _goal(1, '把长期想做的职业转型拆成真正能开始的小步骤', GoalStatus.active);
        await tester.pumpWidget(_themed(GoalDetailPage(
          goal: goal,
          strategies: [_strategy(11, 1, '给做产品的朋友发消息，约一次咖啡聊职业方向')],
          onStrategyToggle: (_) {},
          onGoalStatusChange: (_) async {},
        )));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('goal-status-menu')));
        await _noLayoutError(tester);
      });

      testWidgets('Goals：mixed states 与 empty', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_themed(GoalsPage(
          state: DashboardState(
            goals: [
              _goal(1, '职业转型', GoalStatus.active),
              _goal(2, '储蓄计划', GoalStatus.paused),
              _goal(3, '每周运动', GoalStatus.completed),
            ],
          ),
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('还没有目标'), findsNothing);

        await tester.pumpWidget(_themed(GoalsPage(
          state: DashboardState(),
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('还没有目标'), findsOneWidget);
        expect(find.text('开始第一次对话'), findsOneWidget);
      });

      testWidgets('Review：empty 与 error', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_themed(ReviewPage(
          state: DashboardState(),
          onStartConversation: () {},
          onReturnToday: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
        await tester.pumpWidget(_themed(ReviewPage(
          state: DashboardState(error: 'boom'),
          onStartConversation: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
      });

      testWidgets('History：empty 与 error', (tester) async {
        _setSize(tester, size);
        final empty = HistoryProvider(conversationService: _EmptyConversationService());
        await empty.loadAll();
        await tester.pumpWidget(_themed(HistoryPage(provider: empty)));
        await _noLayoutError(tester);

        final failing = HistoryProvider(conversationService: _FailingConversationService());
        await failing.loadAll();
        await tester.pumpWidget(_themed(HistoryPage(provider: failing)));
        await _noLayoutError(tester);
      });

      testWidgets('StrategyDetail：empty', (tester) async {
        _setSize(tester, size);
        final goal = _goal(1, '职业转型', GoalStatus.active);
        await tester.pumpWidget(_themed(StrategyDetailPage(
          goal: goal,
          strategies: const [],
        )));
        await _noLayoutError(tester);
      });

      testWidgets('Chat：长 Markdown 与失败视图', (tester) async {
        _setSize(tester, size);
        final gateway = _readyGateway();
        final history = Conversation(
          id: 1,
          topic: '布局检查',
          messages: [
            ChatMessage(
              role: MessageRole.ai,
              content: '## 长回答\n\n${'这是一段比较长的 Markdown 回答，用来检查聊天正文在窄屏上不溢出。\n\n' * 12}',
              round: 1,
            ),
          ],
          createdAt: _now,
          updatedAt: _now,
        );
        final provider = ChatProvider(
          topic: '布局检查',
          conversation: history,
          gateway: gateway,
          dashboardRepo: _EmptyDashboardRepo(),
        );
        await tester.pumpWidget(Provider<ModelGateway>.value(
          value: gateway,
          child: _themed(ChatPage(
            topic: '布局检查',
            providerFactory: ({required String topic, Conversation? conversation}) =>
                provider,
          )),
        ));
        await _noLayoutError(tester);

        final llm = FakeLlm()..throwOnEnsureReady = StateError('本地模型文件损坏');
        await tester.pumpWidget(Provider<ModelGateway>.value(
          value: FakeGateway(llm: llm),
          child: _themed(const ChatPage(topic: '失败检查')),
        ));
        await _noLayoutError(tester);
      });

      testWidgets('Brief：三区内容+部分已处理', (tester) async {
        _setSize(tester, size);
        final provider = _LayoutBriefProvider(_briefState());
        await tester.pumpWidget(_themed(StrategyBriefPage(
          conversation: Conversation(id: 1, topic: '测试', createdAt: _now, updatedAt: _now),
          provider: provider,
          onReturnToday: () {},
        )));
        await _noLayoutError(tester);
      });
    });
  }
}

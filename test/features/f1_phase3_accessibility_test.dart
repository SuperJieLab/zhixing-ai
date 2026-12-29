import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/core/data/conversation_service.dart';
import 'package:zhixing_ai/core/data/models/chat_models.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/data/models/available_model.dart';
import 'package:zhixing_ai/core/data/models/dashboard_models.dart';
import 'package:zhixing_ai/core/data/repository/dashboard_repository.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/model_gateway.dart';
import 'package:zhixing_ai/core/platform/sync_service.dart';
import 'package:zhixing_ai/core/ui/in_app_banner.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/app_shell.dart';
import 'package:zhixing_ai/features/chat/chat_page.dart';
import 'package:zhixing_ai/features/chat/providers/chat_provider.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_focus.dart';
import 'package:zhixing_ai/features/dashboard/goal_detail_page.dart';
import 'package:zhixing_ai/features/dashboard/goals_page.dart';
import 'package:zhixing_ai/features/dashboard/providers/dashboard_provider.dart';
import 'package:zhixing_ai/features/dashboard/review_page.dart';
import 'package:zhixing_ai/features/dashboard/today_page.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_setup_card.dart';
import 'package:zhixing_ai/features/history/history_page.dart';
import 'package:zhixing_ai/features/history/widgets/conversation_card.dart';
import 'package:zhixing_ai/features/history/providers/history_provider.dart';
import 'package:zhixing_ai/features/model_manager/engine/model_download_service.dart';
import 'package:zhixing_ai/features/model_manager/model_manage_page.dart';
import 'package:zhixing_ai/features/settings/me_page.dart';
import 'package:zhixing_ai/features/settings/settings_page.dart';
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

Widget _themed(Widget home) => MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2.0),
        ),
        child: child!,
      ),
      home: home,
    );

Widget _themedReduced(Widget home) => MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2.0),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: home,
    );

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _noLayoutError(WidgetTester tester) async {
  await tester.pumpAndSettle();
  _auditNow(tester);
}

void _auditNow(WidgetTester tester) {
  expect(tester.takeException(), isNull, reason: '不应有未捕获异常或 RenderFlex overflow');
  final handle = tester.ensureSemantics();
  try {
    _auditTapTargets(tester);
  } finally {
    handle.dispose();
  }
}

void _collectSemantics(SemanticsNode node, List<SemanticsNode> out) {
  out.add(node);
  final children = <SemanticsNode>[];
  node.visitChildren((child) {
    children.add(child);
    return true;
  });
  for (final child in children) {
    _collectSemantics(child, out);
  }
}

void _auditTapTargets(WidgetTester tester) {
  bool tappable(Widget widget) {
    if (widget is ButtonStyleButton) return widget.onPressed != null;
    if (widget is IconButton) return widget.onPressed != null;
    // InkWell 是 InkResponse 的子类；NavigationBar 的 _IndicatorInkWell
    // 直接继承 InkResponse，必须按基类匹配才能把底部导航纳入审计。
    if (widget is InkResponse) {
      return widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onLongPress != null;
    }
    if (widget is GestureDetector) {
      return widget.onTap != null ||
          widget.onDoubleTap != null ||
          widget.onLongPress != null;
    }
    if (widget is SwitchListTile) return widget.onChanged != null;
    if (widget is PopupMenuButton) return widget.enabled;
    return widget is TextField;
  }

  final candidates = find.byWidgetPredicate(tappable);
  for (final element in candidates.evaluate()) {
    // Switch 内部的 GestureDetector 只有视觉开关大小；整条 SwitchListTile
    // 才是保证 ≥48 的命中目标，所以不要把它当作独立目标重复判。
    var insideSwitchListTile = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is SwitchListTile) {
        insideSwitchListTile = true;
        return false;
      }
      return true;
    });
    if (insideSwitchListTile) continue;
    final renderObject = element.renderObject;
    if (renderObject is! RenderBox) continue;
    final size = renderObject.size;
    if (size.isEmpty) continue;
    expect(
      size.width,
      greaterThanOrEqualTo(48),
      reason: '可点目标宽度 <48: ${element.widget.runtimeType} $size',
    );
    expect(
      size.height,
      greaterThanOrEqualTo(48),
      reason: '可点目标高度 <48: ${element.widget.runtimeType} $size',
    );
  }

  // Tooltips are exposed as SemanticsData.tooltip and are valid labels for
  // icon-only buttons. A nested control may also inherit context from a
  // labelled parent (e.g. Switch inside its SwitchListTile).
  final root = tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) return;
  final nodes = <SemanticsNode>[];
  _collectSemantics(root, nodes);
  for (final node in nodes) {
    final data = node.getSemanticsData();
    if (!data.hasAction(SemanticsAction.tap)) continue;
    var hasLabel = data.label.trim().isNotEmpty || data.tooltip.trim().isNotEmpty;
    var current = node.parent;
    while (!hasLabel && current != null) {
      final parent = current.getSemanticsData();
      hasLabel =
          parent.label.trim().isNotEmpty || parent.tooltip.trim().isNotEmpty;
      current = current.parent;
    }
    expect(
      hasLabel,
      isTrue,
      reason: '可点目标缺语义 label/tooltip: rect=${node.rect}',
    );
  }
}

class _FailingConversationService extends ConversationService {
  @override
  Future<List<Conversation>> loadAll() async => throw StateError('no db');
}

class _EmptyConversationService extends ConversationService {
  @override
  Future<List<Conversation>> loadAll() async => const [];
}

class _OneConversationService extends ConversationService {
  @override
  Future<List<Conversation>> loadAll() async => [
        Conversation(
          id: 1,
          topic: '关于职业转型的对话',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
      ];
}

class _NoopConversationService extends ConversationService {
  @override
  Future<void> saveMessages(
      int conversationId, List<ChatMessage> messages) async {}
}

class _EmptyDashboardRepo extends DashboardRepository {
  @override
  Future<List<Goal>> getAllGoals() async => const [];
  @override
  Future<List<Strategy>> getAllStrategies() async => const [];
  @override
  Future<List<CrossPattern>> getAllCrossPatterns() async => const [];
}

class _NoopSyncService extends SyncService {
  @override
  Future<void> syncDashboard({
    required List<Goal> goals,
    required List<Strategy> strategies,
  }) async {}
}

class _Phase3FakeModelManager extends ActiveModelManager {
  String? _active;
  final Set<String> _downloaded = {};

  @override
  String? get activeModelId => _active;

  @override
  bool isDownloaded(String modelId) => _downloaded.contains(modelId);

  @override
  Future<String> savePath(AvailableModel model) async =>
      '/tmp/${model.fileName}';

  @override
  void setModelReady(String modelId, String savePath) {
    _downloaded.add(modelId);
    _active = modelId;
    notifyListeners();
  }
}

class _Phase3FakeDownloadService extends ModelDownloadService {
  int downloadCalls = 0;
  int cancelCalls = 0;
  DownloadProgress? _onProgress;
  Completer<bool>? _completer;
  Object? failure;

  @override
  Future<bool> download({
    required String url,
    required String savePath,
    DownloadProgress? onProgress,
  }) {
    downloadCalls++;
    _onProgress = onProgress;
    if (failure != null) return Future<bool>.error(failure!);
    _completer = Completer<bool>();
    return _completer!.future;
  }

  void progress(int received, int total) =>
      _onProgress?.call(received: received, total: total);

  void complete(bool success) => _completer?.complete(success);

  @override
  void cancel() => cancelCalls++;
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
        final toggle = find.byKey(const ValueKey('today-task-toggle-11'));
        await tester.scrollUntilVisible(
          toggle,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await _noLayoutError(tester);
        expect(find.text('完成这条策略？'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await _noLayoutError(tester);
      });

      testWidgets('TodaySetupCard：本地/云端修复卡在 200% 下可读可点',
          (tester) async {
        _setSize(tester, size);
        for (final local in [true, false]) {
          await tester.pumpWidget(_themed(TodayPage(
            state: DashboardState(),
            focusGoal: null,
            focusStrategy: null,
            todayTasks: const [],
            todayCompletedTasks: const [],
            onToggleStrategy: (_) {},
            onOpenGoal: (_) {},
            onStartConversation: () {},
            onOpenGoals: () {},
            setupCard: TodaySetupCard(
              localSetup: local,
              onOpenModelManager: () {},
              onOpenSettings: () {},
            ),
          )));
          await _noLayoutError(tester);
          expect(find.text(local ? '去模型管理' : '去设置'), findsOneWidget);
        }
      });

      testWidgets('Today：错误重试 200%', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_themed(TodayPage(
          state: DashboardState(error: 'boom'),
          focusGoal: null,
          focusStrategy: null,
          todayTasks: const [],
          todayCompletedTasks: const [],
          onToggleStrategy: (_) {},
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onOpenGoals: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('暂时无法读取目标'), findsOneWidget);
        expect(find.text('重试'), findsOneWidget);
      });

      testWidgets('GoalDetail：长标题+策略+打开状态菜单', (tester) async {
        _setSize(tester, size);
        final goal = _goal(1, '把长期想做的职业转型拆成真正能开始的小步骤', GoalStatus.active);
        await tester.pumpWidget(_themed(GoalDetailPage(
          key: UniqueKey(),
          goal: goal,
          strategies: [_strategy(11, 1, '给做产品的朋友发消息，约一次咖啡聊职业方向')],
          onStrategyToggle: (_) {},
          onGoalStatusChange: (_) async {},
        )));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('goal-status-menu')));
        await _noLayoutError(tester);
        await tester.tap(find.text('暂停'));
        await _noLayoutError(tester);
        await tester.tap(find.text('取消'));
        await _noLayoutError(tester);

        final strategyTitle = find.text('给做产品的朋友发消息，约一次咖啡聊职业方向');
        await tester.ensureVisible(strategyTitle);
        await tester.pumpAndSettle();
        await tester.tap(strategyTitle);
        await _noLayoutError(tester);
        expect(find.text('确认完成'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await _noLayoutError(tester);
      });

      testWidgets('GoalDetail：paused/completed/无策略 200%', (tester) async {
        _setSize(tester, size);
        for (final status in [GoalStatus.paused, GoalStatus.completed]) {
          await tester.pumpWidget(_themed(GoalDetailPage(
            key: UniqueKey(),
            goal: _goal(1, '职业转型', status),
            strategies: [
              _strategy(11, 1, '给做产品的朋友发消息，约一次咖啡聊职业方向',
                  completed: status == GoalStatus.completed),
            ],
            onStrategyToggle: (_) {},
            onGoalStatusChange: (_) async {},
          )));
          await _noLayoutError(tester);
        }
        await tester.pumpWidget(_themed(GoalDetailPage(
          key: UniqueKey(),
          goal: _goal(1, '职业转型', GoalStatus.active),
          strategies: const [],
          onStrategyToggle: (_) {},
          onGoalStatusChange: (_) async {},
        )));
        await _noLayoutError(tester);
        expect(find.text('还没有可执行的策略'), findsOneWidget);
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

        await tester.pumpWidget(_themed(GoalsPage(
          state: DashboardState(error: 'boom'),
          onOpenGoal: (_) {},
          onStartConversation: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('重试'), findsOneWidget);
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

        await tester.pumpWidget(_themed(ReviewPage(
          state: DashboardState(crossPatterns: [
            CrossPattern(
              id: 1,
              label: '想法很多，先做个小实验',
              description: '你多次提到想试试，但还没有最小的验证动作。',
              detectedAt: _now,
            ),
          ]),
          onStartConversation: () {},
          onReturnToday: () {},
          onRetry: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('想法很多，先做个小实验'), findsOneWidget);
      });

      testWidgets('History：empty 与 error', (tester) async {
        _setSize(tester, size);
        final empty = HistoryProvider(conversationService: _EmptyConversationService());
        await empty.loadAll();
        await tester.pumpWidget(_themed(HistoryPage(key: UniqueKey(), provider: empty)));
        await _noLayoutError(tester);

        final failing = HistoryProvider(conversationService: _FailingConversationService());
        await failing.loadAll();
        await tester.pumpWidget(_themed(HistoryPage(key: UniqueKey(), provider: failing)));
        await _noLayoutError(tester);

        final listed = HistoryProvider(conversationService: _OneConversationService());
        await listed.loadAll();
        await tester.pumpWidget(_themed(HistoryPage(key: UniqueKey(), provider: listed)));
        await _noLayoutError(tester);
        expect(find.text('关于职业转型的对话'), findsOneWidget);
        expect(find.byTooltip('收藏'), findsOneWidget);
      });

      testWidgets('History 卡片：删除确认 dialog 200% 下可读可点', (tester) async {
        _setSize(tester, size);
        var deleted = 0;
        await tester.pumpWidget(_themed(Scaffold(
          body: ConversationCard(
            conversation: Conversation(
              id: 1,
              topic: '关于职业转型的对话',
              createdAt: _now,
              updatedAt: _now,
            ),
            onTap: () {},
            onFavoriteToggle: () {},
            onDelete: () => deleted++,
          ),
        )));
        await _noLayoutError(tester);
        await tester.tap(find.byTooltip('删除对话'));
        await _noLayoutError(tester);
        expect(find.text('删除对话'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await _noLayoutError(tester);
        expect(deleted, 0);

        await tester.tap(find.byTooltip('删除对话'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, '删除'));
        await tester.pumpAndSettle();
        expect(deleted, 1);
      });

      testWidgets('StrategyDetail：empty', (tester) async {
        _setSize(tester, size);
        final goal = _goal(1, '职业转型', GoalStatus.active);
        await tester.pumpWidget(_themed(StrategyDetailPage(
          goal: goal,
          strategies: const [],
        )));
        await _noLayoutError(tester);

        await tester.pumpWidget(_themed(StrategyDetailPage(
          goal: goal,
          strategies: [_strategy(11, 1, '给做产品的朋友发消息，约一次咖啡聊职业方向')],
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
            key: UniqueKey(),
            topic: '布局检查',
            providerFactory: ({required String topic, Conversation? conversation}) =>
                provider,
          )),
        ));
        await _noLayoutError(tester);

        final llm = FakeLlm()..throwOnEnsureReady = StateError('本地模型文件损坏');
        await tester.pumpWidget(Provider<ModelGateway>.value(
          value: FakeGateway(llm: llm),
          child: _themed(ChatPage(key: UniqueKey(), topic: '失败检查')),
        ));
        await _noLayoutError(tester);
      });

      testWidgets('Chat：ThinkingPanel 展开与云端失败 200%', (tester) async {
        _setSize(tester, size);
        final gateway = _readyGateway();
        final history = Conversation(
          id: 1,
          topic: '思考面板',
          messages: [
            ChatMessage(
              role: MessageRole.ai,
              content: '这是一条已经完成的回答。',
              thinking: '先把问题拆成几个可以验证的小步骤，再逐一检查。',
              round: 1,
            ),
          ],
          createdAt: _now,
          updatedAt: _now,
        );
        final provider = ChatProvider(
          topic: '思考面板',
          conversation: history,
          gateway: gateway,
          dashboardRepo: _EmptyDashboardRepo(),
        );
        await tester.pumpWidget(Provider<ModelGateway>.value(
          value: gateway,
          child: _themed(ChatPage(
            key: UniqueKey(),
            topic: '思考面板',
            providerFactory: ({required String topic, Conversation? conversation}) =>
                provider,
          )),
        ));
        await _noLayoutError(tester);
        final header = find.textContaining('思考过程 ·');
        expect(header, findsOneWidget);
        await tester.tap(header);
        await _noLayoutError(tester);
        expect(find.textContaining('先把问题拆成几个可以验证的小步骤'), findsOneWidget);

        await SettingsRepository.instance.setChatCloudMode(true);
        addTearDown(() async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.clear();
        });
        final llm = FakeLlm()..throwOnEnsureReady = StateError('云端 API 未配置完整');
        await tester.pumpWidget(Provider<ModelGateway>.value(
          value: FakeGateway(llm: llm),
          child: _themed(ChatPage(key: UniqueKey(), topic: '云端失败')),
        ));
        await _noLayoutError(tester);
        expect(find.text('还不能开始对话'), findsOneWidget);
        expect(find.text('去设置'), findsOneWidget);
      });

      testWidgets('Chat：流式思考/正文与停止 200%', (tester) async {
        _setSize(tester, size);
        final llm = FakeLlm()..ready = true;
        llm.markReadiness(const LlmReadiness.ready());
        final gateway = FakeGateway(llm: llm);
        final deltas = StreamController<ChatDelta>();
        addTearDown(deltas.close);
        llm.onConverseDeltas = (_) => deltas.stream;
        final provider = ChatProvider(
          topic: '流式',
          conversation: Conversation(
            id: 1,
            topic: '流式',
            messages: [],
            createdAt: _now,
            updatedAt: _now,
          ),
          gateway: gateway,
          conversationService: _NoopConversationService(),
          dashboardRepo: _EmptyDashboardRepo(),
        );
        await tester.pumpWidget(Provider<ModelGateway>.value(
          value: gateway,
          child: _themedReduced(ChatPage(
            key: UniqueKey(),
            topic: '流式',
            providerFactory: ({required String topic, Conversation? conversation}) =>
                provider,
          )),
        ));
        await tester.pumpAndSettle();

        unawaited(provider.sendMessage('请给我一个可执行的下一步'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.byTooltip('停止生成'), findsOneWidget);
        expect(find.text('正在思考...'), findsOneWidget);

        deltas.add(const ChatDelta(kind: ChatDeltaKind.think, text: '先拆解问题，再给下一步。'));
        await tester.pump();
        deltas.add(const ChatDelta.body('今天先做一件十分钟能完成的小事。'));
        await tester.pump();
        await _noLayoutError(tester);
        expect(find.textContaining('今天先做一件十分钟能完成的小事'), findsOneWidget);

        await tester.tap(find.byTooltip('停止生成'));
        await _noLayoutError(tester);
        expect(find.byTooltip('发送消息'), findsOneWidget);
      });

      testWidgets('Brief：三区内容+部分已处理', (tester) async {
        _setSize(tester, size);
        final provider = _LayoutBriefProvider(_briefState());
        await tester.pumpWidget(_themed(StrategyBriefPage(
          key: UniqueKey(),
          conversation: Conversation(id: 1, topic: '测试', createdAt: _now, updatedAt: _now),
          provider: provider,
          onReturnToday: () {},
        )));
        await _noLayoutError(tester);

        final ignoredProvider = _LayoutBriefProvider(_briefState().copyWith(
          confirmedNewGoals: const {},
          ignoredNewGoals: {0},
          ignoredGoalUpdates: {0},
          ignoredInsights: {0},
        ));
        await tester.pumpWidget(_themed(StrategyBriefPage(
          key: UniqueKey(),
          conversation: Conversation(id: 1, topic: '测试', createdAt: _now, updatedAt: _now),
          provider: ignoredProvider,
          onReturnToday: () {},
        )));
        await _noLayoutError(tester);
        expect(find.textContaining('已忽略'), findsWidgets);
      });

      testWidgets('Brief：error 与 noContent 在 200% 下可读可点', (tester) async {
        _setSize(tester, size);
        final errorProvider = _LayoutBriefProvider(StrategyBriefState(
          status: BriefStatus.error,
          errorMessage: '分析失败了，请重试。',
        ));
        await tester.pumpWidget(_themed(StrategyBriefPage(
          key: UniqueKey(),
          conversation: Conversation(id: 1, topic: '测试', createdAt: _now, updatedAt: _now),
          provider: errorProvider,
          onReturnToday: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('重试'), findsOneWidget);
        expect(find.text('回到今天'), findsOneWidget);

        final emptyProvider = _LayoutBriefProvider(
          StrategyBriefState(status: BriefStatus.noContent),
        );
        await tester.pumpWidget(_themed(StrategyBriefPage(
          key: UniqueKey(),
          conversation: Conversation(id: 1, topic: '测试', createdAt: _now, updatedAt: _now),
          provider: emptyProvider,
          onReturnToday: () {},
        )));
        await _noLayoutError(tester);
        expect(find.text('回到今天'), findsOneWidget);
      });

      testWidgets('Me：设置与模型管理入口', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_themed(const MePage()));
        await _noLayoutError(tester);
        expect(find.text('设置'), findsOneWidget);
        expect(find.text('模型管理'), findsOneWidget);
      });

      testWidgets('Settings：三分组与缺项态', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_themed(const SettingsPage()));
        await _noLayoutError(tester);
        expect(find.text('设备与模型'), findsOneWidget);
        expect(find.text('云端对话'), findsOneWidget);
        expect(find.text('提醒'), findsOneWidget);
        expect(find.textContaining('还缺：'), findsOneWidget);
        final modeTile = find.widgetWithText(SwitchListTile, '云端对话模式');
        await tester.ensureVisible(modeTile);
        await tester.pumpAndSettle();
        await tester.tap(modeTile);
        await _noLayoutError(tester);
        expect(find.text('请先配置云端 API'), findsOneWidget);
        await tester.tap(find.text('知道了'));
        await _noLayoutError(tester);
      });

      testWidgets('Settings：完整配置、云端同意与 AI 推送同意 200%', (tester) async {
        _setSize(tester, size);
        final repo = SettingsRepository.instance;
        await repo.setCloudApiBaseUrl('https://api.deepseek.com');
        await repo.setCloudApiKey('sk-test');
        await repo.setCloudModelName('deepseek-chat');
        await repo.setChatCloudConsented(false);
        await repo.setAiPushConsented(false);
        await repo.setChatCloudMode(false);
        await repo.setUseAiOptimizedPush(false);
        addTearDown(() async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.clear();
        });

        await tester.pumpWidget(_themed(const SettingsPage()));
        await _noLayoutError(tester);
        expect(find.textContaining('还缺：'), findsNothing);

        final modeTile = find.widgetWithText(SwitchListTile, '云端对话模式');
        await tester.ensureVisible(modeTile);
        await tester.pumpAndSettle();
        await tester.tap(modeTile);
        await _noLayoutError(tester);
        expect(find.text('云端对话说明'), findsOneWidget);
        await tester.tap(find.text('同意并开启'));
        await _noLayoutError(tester);
        expect(repo.chatCloudMode, isTrue);

        final pushTile = find.widgetWithText(SwitchListTile, 'AI 优化推送');
        await tester.ensureVisible(pushTile);
        await tester.pumpAndSettle();
        await tester.tap(pushTile);
        await _noLayoutError(tester);
        expect(find.text('AI 优化推送说明'), findsOneWidget);
        await tester.tap(find.text('取消'));
        await _noLayoutError(tester);
      });

      testWidgets('InAppBanner：200% 下整体/关闭可访问', (tester) async {
        _setSize(tester, size);
        late BuildContext host;
        await tester.pumpWidget(_themed(Builder(builder: (context) {
          host = context;
          return const Scaffold(body: SizedBox.shrink());
        })));
        const title = '新提醒：本周目标还在等你迈出第一步';
        const body = '你上周写下的职业转型计划还停在第一步，今天可以先用十分钟和朋友聊一聊，再决定下一步。';
        InAppBanner.show(Overlay.of(host), title: title, body: body);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await _noLayoutError(tester);
        final titleParagraph = tester.renderObject<RenderParagraph>(find.text(title));
        expect(titleParagraph.didExceedMaxLines, isFalse);
        final bodyParagraph = tester.renderObject<RenderParagraph>(find.text(body));
        expect(bodyParagraph.didExceedMaxLines, isFalse);
        await tester.tap(find.byTooltip('关闭横幅'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsNothing);
      });

      testWidgets('ModelManage：模型列表', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(ChangeNotifierProvider<ActiveModelManager>.value(
          value: ActiveModelManager(),
          child: _themed(const ModelManagePage()),
        ));
        await _noLayoutError(tester);
        expect(find.text(AvailableModel.available.first.name), findsOneWidget);
      });

      testWidgets('ModelManage：进度/完成/取消/失败 200%', (tester) async {
        _setSize(tester, size);
        final manager = _Phase3FakeModelManager();
        final service = _Phase3FakeDownloadService();
        await tester.pumpWidget(ChangeNotifierProvider<ActiveModelManager>.value(
          value: manager,
          child: _themed(ModelManagePage(
            key: UniqueKey(),
            downloadService: service,
          )),
        ));
        await _noLayoutError(tester);

        await tester.tap(find.widgetWithText(OutlinedButton, '下载').first);
        await tester.pump();
        await tester.pump();
        expect(service.downloadCalls, 1);
        service.progress(50, 100);
        await tester.pump();
        expect(find.text('50%'), findsOneWidget);
        _auditNow(tester);

        service.complete(true);
        await _noLayoutError(tester);
        expect(manager.isDownloaded(AvailableModel.available.first.id), isTrue);

        final secondDownload =
            find.widgetWithText(OutlinedButton, '下载').first;
        await tester.scrollUntilVisible(
          secondDownload,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(secondDownload);
        await tester.pump();
        await tester.pump();
        final cancelButton =
            find.widgetWithText(TextButton, '取消').first;
        await tester.ensureVisible(cancelButton);
        await tester.pump();
        await tester.tap(cancelButton);
        await tester.pump();
        expect(service.cancelCalls, 1);
        service.complete(false);
        await tester.pump();
        await _noLayoutError(tester);

        final failingService = _Phase3FakeDownloadService()
          ..failure = StateError('网络下载失败');
        await tester.pumpWidget(ChangeNotifierProvider<ActiveModelManager>.value(
          value: manager,
          child: _themed(ModelManagePage(
            key: UniqueKey(),
            downloadService: failingService,
          )),
        ));
        await _noLayoutError(tester);
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, 1200),
        );
        await tester.pumpAndSettle();
        final failingDownload =
            find.widgetWithText(OutlinedButton, '下载').first;
        await tester.scrollUntilVisible(
          failingDownload,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(failingDownload);
        await tester.pump();
        await tester.pump();
        await _noLayoutError(tester);
        expect(find.textContaining('网络下载失败'), findsOneWidget);
      });

      testWidgets('AppShell：四项导航', (tester) async {
        _setSize(tester, size);
        final provider = DashboardProvider(
          repository: _EmptyDashboardRepo(),
          syncService: _NoopSyncService(),
        );
        await tester.pumpWidget(MultiProvider(
          providers: [
            Provider<ModelGateway>.value(value: FakeGateway()),
            ChangeNotifierProvider<ActiveModelManager>.value(
              value: ActiveModelManager(),
            ),
          ],
          child: _themed(AppShell(provider: provider)),
        ));
        await _noLayoutError(tester);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byKey(const ValueKey('nav-today')), findsOneWidget);
        for (final (key, index) in [
          ('nav-goals', 1),
          ('nav-review', 2),
          ('nav-me', 3),
          ('nav-today', 0),
        ]) {
          await tester.tap(find.byKey(ValueKey(key)));
          await _noLayoutError(tester);
          expect(
            tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
            index,
          );
        }
      });
    });
  }
}

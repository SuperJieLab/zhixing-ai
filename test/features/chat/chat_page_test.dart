import 'dart:async';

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
import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/model_gateway.dart';
import 'package:zhixing_ai/features/chat/chat_page.dart';
import 'package:zhixing_ai/features/chat/providers/chat_provider.dart';
import 'package:zhixing_ai/features/model_manager/model_manage_page.dart';
import 'package:zhixing_ai/features/settings/settings_page.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_brief_page.dart';

import '../../support/fake_llm.dart';

/// ChatPage 的 Widget 测试
///
/// 页面不再驱动加载（Task 4）：就绪态由服务（[LlmReadiness]，经
/// ModelGateway 透传）表达，页面据此切换 loading / 错误 / 正常视图。
/// 本文件把 [FakeGateway] 注入 Provider 树，走默认 provider 构造路径，
/// 分别构造「就绪 → 正常视图」与「ensure 失败 → 错误视图」两种场景。

class _NoopConversationService extends ConversationService {
  @override
  Future<void> saveMessages(
      int conversationId, List<ChatMessage> messages) async {}
}

class _EmptyDashboardRepo extends DashboardRepository {
  @override
  Future<List<Goal>> getActiveGoals() async => const [];
}

class _ExternalNotifyChatProvider extends ChatProvider {
  _ExternalNotifyChatProvider({
    required super.topic,
    required super.gateway,
    required super.conversation,
    required super.conversationService,
    required super.dashboardRepo,
  });

  void notifyChanged() => notifyListeners();
}

Conversation _emptyConversation() => Conversation(
      id: 1,
      topic: '滚动',
      messages: <ChatMessage>[],
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

void main() {
  // ChatPage 内部创建 ChatProvider，须先初始化 SettingsRepository
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  /// 测试树与生产一致：`MultiProvider` 包在 `MaterialApp` **外层**——
  /// 这样 `Navigator.pushReplacement` 推出的新路由（如分析页）仍是它的
  /// 后代，才能读到 ModelGateway。若把 Provider 放进 `home` 内部，新路由
  /// 会变成它的兄弟，读取必然抛 ProviderNotFound（真实 bug 的测试镜像）。
  Widget buildTestWidget({
    String topic = '职业发展',
    FakeLlm? llm,
    VoidCallback? onReturnToday,
  }) {
    return Provider<ModelGateway>.value(
      value: FakeGateway(llm: llm ?? FakeLlm()),
      child: MaterialApp(
        home: ChatPage(topic: topic, onReturnToday: onReturnToday),
      ),
    );
  }

  // ============================================================
  // 测试 1：就绪后展示正常对话视图（话题标题 + 输入框 + 结束对话）
  // ============================================================
  testWidgets('ChatPage 就绪后展示正常对话视图', (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text('职业发展'), findsWidgets); // AppBar 话题标题
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('结束对话'), findsOneWidget);
  });

  // ============================================================
  // 测试 3：就绪失败展示错误视图；重试成功回到正常视图
  // ============================================================
  testWidgets('ChatPage 就绪失败展示错误视图，重试走 gateway.ensureReady',
      (tester) async {
    final llm = FakeLlm()..throwOnEnsureReady = StateError('模型缺失');
    await tester.pumpWidget(buildTestWidget(llm: llm));
    await tester.pumpAndSettle();

    // 错误视图：图标 + 重试 + 返回
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('还不能开始对话'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('返回'), findsOneWidget);

    // 修复后重试成功 → 回到正常对话视图
    llm.throwOnEnsureReady = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('本地模式失败：显示真实原因并可去模型管理', (tester) async {
    await SettingsRepository.instance.setChatCloudMode(false);
    final llm = FakeLlm()
      ..throwOnEnsureReady = StateError('本地模型文件损坏');
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ModelGateway>.value(value: FakeGateway(llm: llm)),
        ChangeNotifierProvider<ActiveModelManager>.value(
          value: ActiveModelManager(),
        ),
      ],
      child: const MaterialApp(home: ChatPage(topic: '职业发展')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('还不能开始对话'), findsOneWidget);
    expect(find.textContaining('本地模型文件损坏'), findsOneWidget);
    expect(find.textContaining('存储空间'), findsNothing);
    expect(find.text('去模型管理'), findsOneWidget);
    expect(find.text('去设置'), findsNothing);

    await tester.tap(find.text('去模型管理'));
    await tester.pumpAndSettle();
    expect(find.byType(ModelManagePage), findsOneWidget);
  });

  testWidgets('云端模式配置缺失：显示真实原因并可去设置', (tester) async {
    await SettingsRepository.instance.setChatCloudMode(true);
    addTearDown(() async => SettingsRepository.instance.setChatCloudMode(false));
    final llm = FakeLlm()
      ..throwOnEnsureReady =
          StateError('云端模式未配置完整（地址 / Key / 模型名），请先在设置中补全');
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ModelGateway>.value(value: FakeGateway(llm: llm)),
        ChangeNotifierProvider<ActiveModelManager>.value(
          value: ActiveModelManager(),
        ),
      ],
      child: const MaterialApp(home: ChatPage(topic: '职业发展')),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('云端模式未配置完整'), findsOneWidget);
    expect(find.text('去设置'), findsOneWidget);
    expect(find.text('去模型管理'), findsNothing);

    await tester.tap(find.text('去设置'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  // ============================================================
  // 测试 4：结束对话 → 跳转分析页
  //
  // 回归用例：`_endConversation` 曾在 State.context 上
  // `read<ChatProvider>()`——而该 Provider 由 ChatPage.build 创建、位于
  // 本元素**后代**，查找必抛 ProviderNotFoundException（真机点击即崩）。
  // ============================================================
  testWidgets('点击「结束对话」跳转 StrategyBriefPage，不抛 Provider 异常',
      (tester) async {
    await tester.pumpWidget(buildTestWidget());
    await tester.pumpAndSettle();
    expect(find.text('结束对话'), findsOneWidget);

    await tester.tap(find.text('结束对话'));
    // 前两帧：处理点击（pushReplacement）+ 路由转场。不用 pumpAndSettle：
    // 分析页会异步读 DB（测试环境 sqflite 不可用）并转入错误态，用固定
    // 帧数推进即可，避免等待settle带来的不确定性。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.byType(StrategyBriefPage), findsOneWidget);
  });

  testWidgets('结束对话把 onReturnToday 传给 StrategyBriefPage', (tester) async {
    var returned = 0;
    await tester.pumpWidget(buildTestWidget(onReturnToday: () => returned++));
    await tester.pumpAndSettle();
    await tester.tap(find.text('结束对话'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final brief = tester.widget<StrategyBriefPage>(
      find.byType(StrategyBriefPage),
    );
    expect(brief.onReturnToday, isNotNull);
    brief.onReturnToday!();
    expect(returned, 1);
  });

  testWidgets('ChatPage 流式增长时贴底跟随，上滑不被拉回，回底后恢复', (tester) async {
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final llm = FakeLlm()..ready = true;
    llm.markReadiness(const LlmReadiness.ready());
    final gateway = FakeGateway(llm: llm);
    final controller = StreamController<String>();
    addTearDown(controller.close);
    llm.onConverse = (_) => controller.stream;
    final provider = ChatProvider(
      topic: '滚动',
      conversation: _emptyConversation(),
      conversationService: _NoopConversationService(),
      dashboardRepo: _EmptyDashboardRepo(),
      gateway: gateway,
    );
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: gateway,
      child: MaterialApp(
        home: ChatPage(
          topic: '滚动',
          providerFactory: ({required String topic, Conversation? conversation}) =>
              provider,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '开始');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 20));

    ScrollableState scrollState() => tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );

    for (var i = 0; i < 16; i++) {
      controller.add('第 $i 段：这是一段较长的流式回答，用它来撑出可滚动的高度。\n');
      await tester.pump(const Duration(milliseconds: 15));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    final position = scrollState().position;
    expect(position.maxScrollExtent, greaterThan(100));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));

    await tester.drag(find.byType(ListView), const Offset(0, 220));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    final afterDrag = position.pixels;
    expect(afterDrag, lessThan(position.maxScrollExtent - 30));

    for (var i = 0; i < 8; i++) {
      controller.add('更多流式内容，不应把正在上滑阅读的用户拉回底部。\n');
      await tester.pump(const Duration(milliseconds: 15));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(position.pixels, closeTo(afterDrag, 2));

    await tester.drag(find.byType(ListView), const Offset(0, -10000));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    controller.add('最后一段内容。\n');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));
  });

  testWidgets('上滑后发送新消息恢复贴底跟随', (tester) async {
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final llm = FakeLlm()..ready = true;
    llm.markReadiness(const LlmReadiness.ready());
    final gateway = FakeGateway(llm: llm);
    final response = StreamController<String>();
    addTearDown(response.close);
    llm.onConverse = (_) => response.stream;

    final conversation = Conversation(
      id: 1,
      topic: '滚动',
      messages: List.generate(
        10,
        (i) => ChatMessage(
          role: i.isEven ? MessageRole.ai : MessageRole.user,
          content: '历史消息 $i：${'这是用于撑开滚动区域的长文本。' * 6}',
          round: 1,
        ),
      ),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final provider = ChatProvider(
      topic: '滚动',
      conversation: conversation,
      conversationService: _NoopConversationService(),
      dashboardRepo: _EmptyDashboardRepo(),
      gateway: gateway,
    );
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: gateway,
      child: MaterialApp(
        home: ChatPage(
          topic: '滚动',
          providerFactory: ({required String topic, Conversation? conversation}) =>
              provider,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    ScrollableState scrollState() => tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
    final position = scrollState().position;
    expect(position.maxScrollExtent, greaterThan(100));
    expect(position.pixels, greaterThanOrEqualTo(position.maxScrollExtent - 40));

    await tester.drag(find.byType(ListView), const Offset(0, 220));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(position.pixels, lessThan(position.maxScrollExtent - 30));

    await tester.enterText(find.byType(TextField), '再开始一次');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    response.add('新回复的一段内容。\n');
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));
  });

  testWidgets('尾条内容替换（长度不变）也触发贴底跟随', (tester) async {
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final llm = FakeLlm()..ready = true;
    llm.markReadiness(const LlmReadiness.ready());
    final gateway = FakeGateway(llm: llm);
    final original = '字' * 400;
    final conversation = Conversation(
      id: 2,
      topic: '替换',
      messages: [
        ChatMessage(role: MessageRole.ai, content: original, round: 1),
      ],
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final provider = _ExternalNotifyChatProvider(
      topic: '替换',
      gateway: gateway,
      conversation: conversation,
      conversationService: _NoopConversationService(),
      dashboardRepo: _EmptyDashboardRepo(),
    );
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: gateway,
      child: MaterialApp(
        home: ChatPage(
          topic: '替换',
          providerFactory: ({required String topic, Conversation? conversation}) =>
              provider,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    ScrollableState scrollState() => tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
    final position = scrollState().position;
    expect(position.maxScrollExtent, greaterThan(100));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));
    final oldMax = position.maxScrollExtent;

    final replacement = '字\n' * 200;
    expect(replacement.length, original.length);
    conversation.messages[conversation.messages.length - 1] =
        ChatMessage(role: MessageRole.ai, content: replacement, round: 1);
    provider.notifyChanged();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(position.maxScrollExtent, greaterThan(oldMax));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));
  });

  testWidgets('减弱动态效果时发送消息直接贴底、不等滚动动画', (tester) async {
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final llm = FakeLlm()..ready = true;
    llm.markReadiness(const LlmReadiness.ready());
    final gateway = FakeGateway(llm: llm);
    final response = StreamController<String>();
    addTearDown(response.close);
    llm.onConverse = (_) => response.stream;
    final provider = ChatProvider(
      topic: '滚动',
      conversation: _emptyConversation(),
      conversationService: _NoopConversationService(),
      dashboardRepo: _EmptyDashboardRepo(),
      gateway: gateway,
    );
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: gateway,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: ChatPage(
          topic: '滚动',
          providerFactory: ({required String topic, Conversation? conversation}) =>
              provider,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '开始');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 20));
    final indicator = find.byKey(const ValueKey('thinking-indicator'));
    expect(indicator, findsOneWidget);
    List<double> dotScales() => tester
        .widgetList<Transform>(find.descendant(
          of: indicator,
          matching: find.byType(Transform),
        ))
        .map((transform) => transform.transform.getMaxScaleOnAxis())
        .toList();
    final before = dotScales();
    expect(before, isNotEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(dotScales(), before, reason: '减弱动效时思考指示器不应继续动画');

    response.add('一段会撑出滚动区域的长流式内容${'内容' * 200}');
    await tester.pump(const Duration(milliseconds: 10));

    ScrollableState scrollState() => tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
    final position = scrollState().position;
    expect(position.maxScrollExtent, greaterThan(100));
    expect(position.pixels, closeTo(position.maxScrollExtent, 2));
  });
}

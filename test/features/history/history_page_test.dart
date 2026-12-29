import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/core/data/conversation_service.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/model_gateway.dart';
import 'package:zhixing_ai/features/chat/chat_page.dart';
import 'package:zhixing_ai/features/history/history_page.dart';
import 'package:zhixing_ai/features/history/providers/history_provider.dart';
import 'package:zhixing_ai/features/strategy_brief/strategy_brief_page.dart';

import '../../support/fake_llm.dart';

class _FakeConversationService extends ConversationService {
  _FakeConversationService(this.conversations);

  final List<Conversation> conversations;

  @override
  Future<List<Conversation>> loadAll() async => conversations;
}

Conversation _conv(int id, String topic, String status) => Conversation(
      id: id,
      topic: topic,
      status: status,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

FakeGateway _gateway() {
  final llm = FakeLlm()..ready = true;
  llm.markReadiness(const LlmReadiness.ready());
  return FakeGateway(llm: llm);
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  testWidgets('HistoryPage 打开已完成对话时把 onReturnToday 传给 Brief',
      (tester) async {
    final provider = HistoryProvider(
      conversationService: _FakeConversationService(
        [_conv(1, '已完成对话', 'completed')],
      ),
    );
    await provider.loadAll();
    var returned = 0;
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: _gateway(),
      child: MaterialApp(
        home: HistoryPage(
          provider: provider,
          onReturnToday: () => returned++,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已完成对话'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final brief = tester.widget<StrategyBriefPage>(
      find.byType(StrategyBriefPage),
    );
    expect(brief.onReturnToday, isNotNull);
    brief.onReturnToday!();
    expect(returned, 1);
  });

  testWidgets('HistoryPage 打开进行中对话时把 onReturnToday 传给 ChatPage',
      (tester) async {
    final provider = HistoryProvider(
      conversationService: _FakeConversationService(
        [_conv(2, '正在对话', 'active')],
      ),
    );
    await provider.loadAll();
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: _gateway(),
      child: MaterialApp(
        home: HistoryPage(
          provider: provider,
          onReturnToday: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('正在对话'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final chat = tester.widget<ChatPage>(find.byType(ChatPage));
    expect(chat.onReturnToday, isNotNull);
  });

  testWidgets('HistoryPage 空态 CTA 打开 ChatPage 并透传 onReturnToday', (tester) async {
    final provider = HistoryProvider(
      conversationService: _FakeConversationService(const []),
    );
    await provider.loadAll();
    await tester.pumpWidget(Provider<ModelGateway>.value(
      value: _gateway(),
      child: MaterialApp(
        home: HistoryPage(provider: provider, onReturnToday: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('还没有对话记录'), findsOneWidget);
    await tester.tap(find.text('开始第一次对话'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final chat = tester.widget<ChatPage>(find.byType(ChatPage));
    expect(chat.onReturnToday, isNotNull);
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/data/models/conversation.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/history/widgets/conversation_card.dart';

Conversation _conv() => Conversation(
      id: 1,
      topic: '关于职业转型的对话',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Widget _card({
  VoidCallback? onFavorite,
  VoidCallback? onDelete,
  VoidCallback? onTap,
}) =>
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: ConversationCard(
          conversation: _conv(),
          onTap: onTap ?? () {},
          onFavoriteToggle: onFavorite ?? () {},
          onDelete: onDelete ?? () {},
        ),
      ),
    );

void main() {
  testWidgets('收藏/删除有带语义标签的 ≥48 按钮；删除确认后才回调',
      (tester) async {
    var favorite = 0;
    var deleted = 0;
    await tester.pumpWidget(_card(
      onFavorite: () => favorite++,
      onDelete: () => deleted++,
    ));
    await tester.pumpAndSettle();

    final topic = tester.widget<Text>(find.text('关于职业转型的对话'));
    expect(topic.style?.color, AppTokens.light.ink);
    final meta = tester.widget<Text>(find.textContaining('轮对话'));
    expect(meta.style?.color, AppTokens.light.muted);

    final favoriteButton = find.byTooltip('收藏');
    expect(favoriteButton, findsOneWidget);
    expect(tester.getSize(favoriteButton).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(favoriteButton).height, greaterThanOrEqualTo(48));
    await tester.tap(favoriteButton);
    await tester.pump();
    expect(favorite, 1);

    final deleteButton = find.byTooltip('删除对话');
    expect(deleteButton, findsOneWidget);
    expect(tester.getSize(deleteButton).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(deleteButton).height, greaterThanOrEqualTo(48));
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.text('确定删除「关于职业转型的对话」的对话记录吗？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(deleted, 0);

    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '删除'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('左滑删除与显式按钮走同一确认', (tester) async {
    var deleted = 0;
    await tester.pumpWidget(_card(onDelete: () => deleted++));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Dismissible), const Offset(-800, 0));
    await tester.pumpAndSettle();
    expect(find.text('确定删除「关于职业转型的对话」的对话记录吗？'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '删除'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });
}

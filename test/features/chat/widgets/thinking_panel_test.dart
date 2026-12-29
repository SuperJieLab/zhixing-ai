import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/features/chat/widgets/thinking_panel.dart';

/// [ThinkingPanel] 的 Widget 测试。
///
/// 交互约定（照主流做法）：生成中默认展开；生成结束自动收起，点标题可回看。
/// 这条状态迁移由 `didUpdateWidget` 承担，是最容易写错、也最影响观感的一环。
Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

Finder _thinkingButton() => find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label ?? '').startsWith('思考'),
    );

void main() {
  testWidgets('生成中默认展开：思考内容直接可见', (tester) async {
    await tester.pumpWidget(_host(const ThinkingPanel(
      text: '先回忆用户目标，再决定怎么回答',
      isStreaming: true,
    )));

    expect(find.text('思考中…'), findsOneWidget);
    expect(find.text('先回忆用户目标，再决定怎么回答'), findsOneWidget);
    expect(find.textContaining('思考过程 ·'), findsNothing);
  });

  testWidgets('生成结束自动收起，标题带字数，点开可回看', (tester) async {
    const text = '推理内容';
    await tester.pumpWidget(_host(const ThinkingPanel(
      text: text,
      isStreaming: true,
    )));
    expect(find.text(text), findsOneWidget);

    // 生成结束 → 自动收起
    await tester.pumpWidget(_host(const ThinkingPanel(
      text: text,
      isStreaming: false,
    )));
    expect(find.text(text), findsNothing);
    expect(find.text('思考过程 · ${text.length} 字'), findsOneWidget);

    // 点标题 → 展开回看
    await tester.tap(find.text('思考过程 · ${text.length} 字'));
    await tester.pump();
    expect(find.text(text), findsOneWidget);
  });

  testWidgets('收起状态再点一次 → 重新收起', (tester) async {
    await tester.pumpWidget(_host(const ThinkingPanel(text: '推理')));

    await tester.tap(find.textContaining('思考过程'));
    await tester.pump();
    expect(find.text('推理'), findsOneWidget);

    await tester.tap(find.textContaining('思考过程'));
    await tester.pump();
    expect(find.text('推理'), findsNothing);
  });

  testWidgets('展开/收起暴露可读语义与展开状态', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const ThinkingPanel(
      text: '推理内容',
      isStreaming: true,
    )));

    expect(
      tester.getSemantics(_thinkingButton()),
      isSemantics(isButton: true, isExpanded: true),
    );
    final toggle = _thinkingButton();
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('思考中…'));
    await tester.pump();
    expect(
      tester.getSemantics(_thinkingButton()),
      isSemantics(isButton: true, isExpanded: false),
    );
    handle.dispose();
  });

  testWidgets('展开行整行可点，不只是文字命中', (tester) async {
    await tester.pumpWidget(_host(const ThinkingPanel(text: '推理内容')));
    final rect = tester.getRect(_thinkingButton());
    expect(rect.width, greaterThan(300));
    expect(rect.height, greaterThanOrEqualTo(48));
    await tester.tapAt(Offset(rect.right - 8, rect.center.dy));
    await tester.pump();
    expect(find.text('推理内容'), findsOneWidget);
  });
}

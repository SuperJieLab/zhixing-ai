import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/features/chat/widgets/chat_input.dart';

/// ChatInput 组件的 Widget 测试
///
/// ChatInput 是对话页面底部的输入栏，包含：
/// - 圆角输入框（暖白底色）
/// - 圆形发送按钮（鼠尾草绿底色）
///
/// ## StatefulWidget 的特殊测试技巧
/// ChatInput 内部管理了一个 TextEditingController（有状态），
/// 所以需要用 tester.enterText() 模拟输入，
/// tester.testTextInput.receiveAction() 模拟按回车。
void main() {
  // ============================================================
  // 测试 1：输入文字后按回车，onSend 回调被触发
  // ============================================================
  testWidgets('输入文字后按回车，onSend 收到正确内容', (tester) async {
    String? submitted;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatInput(
            // 模拟发送回调：把消息存到 submitted 变量
            onSend: (msg) => submitted = msg,
          ),
        ),
      ),
    );

    // 模拟用户输入 '测试消息'
    await tester.enterText(find.byType(TextField), '测试消息');

    // 模拟用户按键盘上的「发送/完成」键
    await tester.testTextInput.receiveAction(TextInputAction.done);

    // 断言：onSend 被调用，且收到的消息内容正确
    expect(submitted, '测试消息');
  });

  // ============================================================
  // 测试 2：发送后输入框被清空
  // ============================================================
  testWidgets('发送消息后输入框被清空', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ChatInput()),
      ),
    );

    // 输入文字
    await tester.enterText(find.byType(TextField), '测试');

    // 按回车发送
    await tester.testTextInput.receiveAction(TextInputAction.done);

    // 等待一帧让状态生效
    await tester.pump();

    // 断言：输入框里已经没有 '测试' 了
    expect(find.text('测试'), findsNothing);
  });

  // ============================================================
  // 测试 3：空消息不会触发 onSend
  // ============================================================
  testWidgets('空消息不会触发 onSend 回调', (tester) async {
    bool wasCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatInput(
            onSend: (_) => wasCalled = true,
          ),
        ),
      ),
    );

    // 直接按回车（没有输入内容）
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    // 断言：onSend 没有被调用
    expect(wasCalled, false);
  });

  testWidgets('空白输入发送按钮 disabled，输入后启用，发送后清空并再次 disabled', (tester) async {
    String? sent;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChatInput(onSend: (message) => sent = message)),
    ));
    IconButton sendButton() => tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.send_rounded),
            matching: find.byType(IconButton),
          ),
        );

    expect(sendButton().onPressed, isNull);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(sendButton().onPressed, isNull);

    await tester.enterText(find.byType(TextField), '你好');
    await tester.pump();
    expect(sendButton().onPressed, isNotNull);

    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    expect(sent, '你好');
    expect(sendButton().onPressed, isNull);
  });

  testWidgets('isThinking 时显示停止按钮且调用 onStop', (tester) async {
    var stopped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChatInput(isThinking: true, onStop: () => stopped++)),
    ));
    expect(find.byIcon(Icons.send_rounded), findsNothing);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.stop_rounded));
    await tester.pump();
    expect(stopped, 1);
  });

  testWidgets('发送/停止图标按钮有可读语义且命中 ≥48', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChatInput(onSend: (_) {})),
    ));
    final send = find.byTooltip('发送消息');
    expect(send, findsOneWidget);
    final sendSize = tester.getSize(send);
    expect(sendSize.width, greaterThanOrEqualTo(48));
    expect(sendSize.height, greaterThanOrEqualTo(48));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChatInput(isThinking: true, onStop: () {})),
    ));
    final stop = find.byTooltip('停止生成');
    expect(stop, findsOneWidget);
    final stopSize = tester.getSize(stop);
    expect(stopSize.width, greaterThanOrEqualTo(48));
    expect(stopSize.height, greaterThanOrEqualTo(48));
  });
}

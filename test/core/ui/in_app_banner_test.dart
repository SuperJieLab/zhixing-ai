import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/ui/in_app_banner.dart';
import 'package:zhixing_ai/core/ui/theme.dart';

Future<BuildContext> _pumpHost(
  WidgetTester tester, {
  bool disableAnimations = false,
}) async {
  late BuildContext hostContext;
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
      child: child!,
    ),
    home: Builder(builder: (context) {
      hostContext = context;
      return const Scaffold(body: Text('home'));
    }),
  ));
  await tester.pumpAndSettle();
  return hostContext;
}

Finder _bannerSemantics(String title) => find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label ?? '').contains(title) &&
          widget.properties.button == true,
    );

void main() {
  testWidgets('应用内横幅有整体标签、关闭按钮 tooltip/48，关闭后消失', (tester) async {
    final context = await _pumpHost(tester);
    InAppBanner.show(
      Overlay.of(context),
      title: '新提醒',
      body: '该回来看看你的目标了。',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('新提醒'), findsOneWidget);
    final semantics = _bannerSemantics('新提醒');
    expect(semantics, findsOneWidget);
    expect(tester.getSemantics(semantics).label, contains('新提醒'));

    final close = find.byTooltip('关闭横幅');
    expect(close, findsOneWidget);
    expect(tester.getSize(close).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('新提醒'), findsNothing);
  });

  testWidgets('disableAnimations 时横幅直接显示、关闭不需等待动画',
      (tester) async {
    final context = await _pumpHost(tester, disableAnimations: true);
    InAppBanner.show(Overlay.of(context), title: '即时提醒', body: '内容');
    await tester.pump();
    expect(find.text('即时提醒'), findsOneWidget);

    await tester.tap(find.byTooltip('关闭横幅'));
    await tester.pump();
    expect(find.text('即时提醒'), findsNothing);
  });
}

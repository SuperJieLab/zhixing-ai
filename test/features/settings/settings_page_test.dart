import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/settings/settings_page.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    home: const SettingsPage(),
  ));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  setUp(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  });

  testWidgets('设置按设备与模型 / 云端对话 / 提醒分组，云端配置先于开关',
      (tester) async {
    await _pump(tester);

    expect(
      tester.widget<Text>(find.text('设备与模型')).style?.color,
      AppTokens.light.ink,
    );
    expect(
      tester
          .widget<Text>(find.text('修改后下次加载模型时生效，当前对话不受影响。'))
          .style
          ?.color,
      AppTokens.light.muted,
    );

    expect(find.text('设备与模型'), findsOneWidget);
    expect(find.text('云端对话'), findsOneWidget);
    expect(find.text('提醒'), findsOneWidget);
    final deviceY = tester.getTopLeft(find.text('设备与模型')).dy;
    final cloudY = tester.getTopLeft(find.text('云端对话')).dy;
    final reminderY = tester.getTopLeft(find.text('提醒')).dy;
    expect(deviceY, lessThan(cloudY));
    expect(cloudY, lessThan(reminderY));

    final configY = tester.getTopLeft(find.text('云端模型 API')).dy;
    final modeY = tester.getTopLeft(find.text('云端对话模式')).dy;
    expect(configY, lessThan(modeY));

    expect(find.text('修改后下次加载模型时生效，当前对话不受影响。'), findsOneWidget);
    expect(find.text('云端配置即时保存；切换后下一次新对话生效。'), findsOneWidget);
    expect(find.text('修改后下次同步即生效。'), findsOneWidget);
    expect(find.text('修改后将在下次加载模型时生效，当前对话不受影响。'), findsNothing);
  });

  testWidgets('云端缺 API Key 在开关附近提示并可聚焦到该字段，配齐后可同意并开启',
      (tester) async {
    await SettingsRepository.instance
        .setCloudApiBaseUrl('https://api.deepseek.com');
    await SettingsRepository.instance.setCloudModelName('deepseek-chat');
    await _pump(tester);

    expect(find.text('还缺：API Key'), findsOneWidget);
    expect(find.text('去补全'), findsOneWidget);

    final modeTile = find.widgetWithText(SwitchListTile, '云端对话模式');
    await tester.ensureVisible(modeTile);
    await tester.tap(modeTile);
    await tester.pumpAndSettle();
    expect(find.text('请先配置云端 API'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('去补全'));
    await tester.tap(find.text('去补全'));
    await tester.pumpAndSettle();
    final editable = tester.widget<EditableText>(find.descendant(
      of: _field('API Key'),
      matching: find.byType(EditableText),
    ));
    expect(editable.focusNode.hasFocus, isTrue);

    await tester.enterText(_field('API Key'), 'sk-test');
    await tester.pump();
    expect(find.textContaining('还缺：'), findsNothing);

    await tester.ensureVisible(modeTile);
    await tester.tap(modeTile);
    await tester.pumpAndSettle();
    expect(find.text('云端对话说明'), findsOneWidget);
    await tester.tap(find.text('同意并开启'));
    await tester.pumpAndSettle();
    expect(SettingsRepository.instance.chatCloudMode, isTrue);
    expect(SettingsRepository.instance.chatCloudConsented, isTrue);
  });
}

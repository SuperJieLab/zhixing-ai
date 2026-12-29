import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/model_gateway.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/dashboard/engine/today_setup.dart';
import 'package:zhixing_ai/features/dashboard/widgets/today_setup_card.dart';

void main() {
  group('todaySetupKindFor', () {
    test('仅当前模式 failed 时给出：本地缺模型 / 云端缺配置', () {
      expect(
        todaySetupKindFor(
          readiness: LlmReadiness.failed(StateError('no model')),
          chatCloudMode: false,
        ),
        TodaySetupKind.localModel,
      );
      expect(
        todaySetupKindFor(
          readiness: LlmReadiness.failed(StateError('no key')),
          chatCloudMode: true,
        ),
        TodaySetupKind.cloudConfig,
      );
      expect(
        todaySetupKindFor(
          readiness: const LlmReadiness.ready(),
          chatCloudMode: false,
        ),
        TodaySetupKind.none,
      );
      expect(
        todaySetupKindFor(
          readiness: const LlmReadiness.loading(),
          chatCloudMode: true,
        ),
        TodaySetupKind.none,
      );
    });

    test('云端 ready + 无本地模型不产生任何引导（ready 两种模式均 none）', () {
      expect(
        todaySetupKindFor(
          readiness: const LlmReadiness.ready(),
          chatCloudMode: true,
        ),
        TodaySetupKind.none,
      );
      expect(
        todaySetupKindFor(
          readiness: const LlmReadiness.ready(),
          chatCloudMode: false,
        ),
        TodaySetupKind.none,
      );
    });
  });

  Widget card({
    required bool localSetup,
    VoidCallback? onOpenModelManager,
    VoidCallback? onOpenSettings,
  }) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: TodaySetupCard(
          localSetup: localSetup,
          onOpenModelManager: onOpenModelManager,
          onOpenSettings: onOpenSettings,
        ),
      ),
    );
  }

  testWidgets('本地缺模型：去模型管理；云端缺配置：去设置', (tester) async {
    var modelManager = 0;
    await tester.pumpWidget(card(
      localSetup: true,
      onOpenModelManager: () => modelManager++,
    ));
    await tester.pumpAndSettle();
    expect(find.text('去模型管理'), findsOneWidget);
    await tester.tap(find.text('去模型管理'));
    await tester.pump();
    expect(modelManager, 1);
    expect(find.text('去设置'), findsNothing);

    var settings = 0;
    await tester.pumpWidget(card(
      localSetup: false,
      onOpenSettings: () => settings++,
    ));
    await tester.pumpAndSettle();
    expect(find.text('去设置'), findsOneWidget);
    await tester.tap(find.text('去设置'));
    await tester.pump();
    expect(settings, 1);
  });
}

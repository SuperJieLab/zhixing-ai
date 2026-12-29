import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zhixing_ai/core/data/repository/settings_repository.dart';
import 'package:zhixing_ai/core/llm/engine/active_model_manager.dart';
import 'package:zhixing_ai/core/ui/theme.dart';
import 'package:zhixing_ai/features/model_manager/model_manage_page.dart';
import 'package:zhixing_ai/features/settings/me_page.dart';
import 'package:zhixing_ai/features/settings/settings_page.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsRepository.instance.initialize();
  });

  testWidgets('我的页两个入口可进入设置与模型管理', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<ActiveModelManager>.value(
        value: ActiveModelManager(),
        child: MaterialApp(theme: AppTheme.lightTheme, home: const MePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    expect(find.text('模型管理'), findsOneWidget);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('模型管理'));
    await tester.pumpAndSettle();
    expect(find.byType(ModelManagePage), findsOneWidget);
  });
}

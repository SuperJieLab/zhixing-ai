import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhixing_ai/core/ui/app_tokens.dart';
import 'package:zhixing_ai/core/ui/theme.dart';

double _channel(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color color) =>
    0.2126 * _channel(color.r) + 0.7152 * _channel(color.g) + 0.0722 * _channel(color.b);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('AppTokens (方向 A)', () {
    test('正文与主要语义色达到 WCAG AA', () {
      const t = AppTokens.light;
      expect(_contrast(t.ink, t.paper), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.ink, t.card), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.muted, t.paper), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.muted, t.card), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.sage, t.paper), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.clayInk, t.paper), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.clayInk, t.card), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.clayInk, t.clayWash), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.danger, t.card), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.danger, t.paper), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.onDeepSage, t.deepSage), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.onDeepSage, t.sage), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.ink, t.sageWash), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.ink, t.clayWash), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.sage, t.sageWash), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.muted, t.sageWash), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.muted, t.clayWash), greaterThanOrEqualTo(4.5));
    });

    test('ThemeData 注册 AppTokens 扩展', () {
      final theme = AppTheme.lightTheme;
      final tokens = theme.extension<AppTokens>();
      expect(tokens, isNotNull);
      expect(tokens!.paper, AppTokens.light.paper);
    });

    testWidgets('AppTokens.of 从 Theme 读取', (tester) async {
      late AppTokens tokens;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(builder: (context) {
          tokens = AppTokens.of(context);
          return const SizedBox();
        }),
      ));
      expect(tokens.paper, AppTokens.light.paper);
    });

    testWidgets('标题衬线字体资产随包可加载', (tester) async {
      final data = await rootBundle.load('assets/fonts/NotoSerifSC-SemiBold.ttf');
      expect(data.lengthInBytes, greaterThan(1000000));
      final loader = FontLoader('NotoSerifSC')
        ..addFont(Future.value(data));
      await loader.load();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Text('今天', style: AppTypography.pageTitle),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    test('A 的排版 token：标题用随包衬线，正文用系统无衬线', () {
      expect(AppTypography.serifFamily, 'NotoSerifSC');
      expect(AppTypography.pageTitle.fontFamily, 'NotoSerifSC');
      expect(AppTypography.pageTitle.fontSize, 28);
      expect(AppTypography.sectionTitle.fontFamily, 'NotoSerifSC');
      expect(AppTypography.sectionTitle.fontSize, 18);
      expect(AppTypography.body.fontSize, 14);
      expect(AppTypography.meta.fontSize, 12);
    });

    test('间距与圆角使用 4/8 阶梯', () {
      expect(AppSpacing.xs, 4);
      expect(AppSpacing.sm, 8);
      expect(AppSpacing.md, 12);
      expect(AppSpacing.lg, 16);
      expect(AppSpacing.xl, 24);
      expect(AppRadius.md, 16);
    });

    test('ThemeData 的 ColorScheme UI 角色来自 AppTokens（不依赖 fromSeed 派生）', () {
      const t = AppTokens.light;
      final scheme = AppTheme.lightTheme.colorScheme;
      expect(scheme.primary, t.sage);
      expect(scheme.onPrimary, t.onDeepSage);
      expect(scheme.primaryContainer, t.sageWash);
      expect(scheme.onPrimaryContainer, t.ink);
      expect(scheme.secondary, t.clayInk);
      expect(scheme.onSecondary, t.onDeepSage);
      expect(scheme.secondaryContainer, t.clayWash);
      expect(scheme.onSecondaryContainer, t.ink);
      expect(scheme.tertiary, t.sage);
      expect(scheme.onTertiary, t.onDeepSage);
      expect(scheme.tertiaryContainer, t.sageWash);
      expect(scheme.onTertiaryContainer, t.ink);
      expect(scheme.error, t.danger);
      expect(scheme.onError, t.onDeepSage);
      expect(scheme.errorContainer, t.clayWash);
      expect(scheme.onErrorContainer, t.ink);
      expect(scheme.surface, t.paper);
      expect(scheme.onSurface, t.ink);
      expect(scheme.onSurfaceVariant, t.muted);
      expect(scheme.outline, t.muted);
      expect(scheme.outlineVariant, t.line);
      expect(scheme.surfaceDim, t.paper);
      expect(scheme.surfaceBright, t.card);
      expect(scheme.surfaceContainerLowest, t.card);
      expect(scheme.surfaceContainerLow, t.paper);
      expect(scheme.surfaceContainer, t.card);
      expect(scheme.surfaceContainerHigh, t.card);
      expect(scheme.surfaceContainerHighest, t.sageWash);
      expect(scheme.inverseSurface, t.deepSage);
      expect(scheme.onInverseSurface, t.onDeepSage);
      expect(scheme.inversePrimary, t.sageWash);
      expect(scheme.surfaceTint, t.sage);
    });

    test('组件主题使用 token 色与统一步进/48 命中', () {
      const t = AppTokens.light;
      final theme = AppTheme.lightTheme;
      final noStates = <WidgetState>{};

      expect(theme.scaffoldBackgroundColor, t.paper);
      expect(theme.cardTheme.color, t.card);
      expect(theme.cardTheme.elevation, 0);
      expect(theme.dividerTheme.color, t.line);

      expect(theme.filledButtonTheme.style!.backgroundColor!.resolve(noStates), t.sage);
      expect(theme.filledButtonTheme.style!.foregroundColor!.resolve(noStates), t.onDeepSage);
      expect(theme.filledButtonTheme.style!.minimumSize!.resolve(noStates), const Size(0, 48));
      expect(theme.outlinedButtonTheme.style!.minimumSize!.resolve(noStates), const Size(0, 48));
      expect(theme.textButtonTheme.style!.minimumSize!.resolve(noStates), const Size(0, 48));
      expect(theme.iconButtonTheme.style!.minimumSize!.resolve(noStates), const Size(48, 48));
      expect(theme.elevatedButtonTheme.style!.backgroundColor!.resolve(noStates), t.sage);

      expect(theme.navigationBarTheme.backgroundColor, t.paper);
      expect(theme.navigationBarTheme.indicatorColor, t.sageWash);
      expect(
        theme.navigationBarTheme.labelTextStyle!.resolve({WidgetState.selected})?.color,
        t.sage,
      );
      expect(
        theme.navigationBarTheme.iconTheme!.resolve({WidgetState.selected})?.color,
        t.sage,
      );
      expect(theme.inputDecorationTheme.filled, isTrue);
      expect(theme.inputDecorationTheme.fillColor, t.card);
      expect(theme.inputDecorationTheme.hintStyle?.color, t.muted);
      expect(theme.snackBarTheme.backgroundColor, t.deepSage);
      expect(theme.snackBarTheme.contentTextStyle?.color, t.onDeepSage);
      expect(theme.popupMenuTheme.color, t.card);
      expect(theme.dialogTheme.backgroundColor, t.card);
      expect(theme.switchTheme.thumbColor!.resolve({WidgetState.selected}), t.card);
      expect(theme.switchTheme.trackColor!.resolve({WidgetState.selected}), t.sage);
      expect(theme.textTheme.bodyLarge?.color, t.ink);
      expect(theme.textTheme.bodyMedium?.color, t.muted);
      expect(theme.textTheme.headlineLarge?.fontFamily, AppTypography.serifFamily);
      expect(theme.appBarTheme.titleTextStyle?.color, t.ink);
    });
  });
}

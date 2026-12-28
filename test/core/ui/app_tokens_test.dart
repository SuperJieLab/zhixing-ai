import 'dart:math' as math;

import 'package:flutter/material.dart';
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
      expect(_contrast(t.danger, t.card), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.onDeepSage, t.deepSage), greaterThanOrEqualTo(4.5));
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
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Text('今天', style: AppTypography.pageTitle),
        ),
      ));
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
  });
}

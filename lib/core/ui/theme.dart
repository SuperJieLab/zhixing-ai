import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// 应用主题配置类。
///
/// 方向 A 的唯一全局主题入口：颜色、字体、按钮/导航/输入/浮层等组件主题
/// 都由 [AppTokens] / [AppTypography] 生成；页面不再各自重设一套色。
/// 下方静态色常量是第 1/2 期遗留给未迁移页面的过渡别名，第 3 期收口时
/// 会随页面迁移退出；新代码不得引用它们。
///
/// 使用方式：在 MaterialApp 中传入 [AppTheme.lightTheme]。
class AppTheme {
  /// @deprecated 第 3 期收口后移除；改用 `AppTokens.of(context).sage`。
  static const Color primary = Color(0xFF5B6D5B);
  static const Color secondary = Color(0xFF8B7355);
  static const Color surface = Color(0xFFF5F0EB);
  static const Color background = Color(0xFFFAFAF8);
  static const Color accent = Color(0xFFD4A574);
  static const Color error = Color(0xFFC44E4E);
  static const Color warning = Color(0xFFD4A060);
  static const Color textPrimary = Color(0xFF2C2C2C);
  static const Color textSecondary = Color(0xFF6B6B6B);

  static ColorScheme _colorScheme(AppTokens t) {
    // fromSeed 只提供基础；页面上实际会用到的每个 UI 角色都显式覆盖成
    // A token，避免 tonalSpot 派生的绿/灰绕开视觉系统。
    return ColorScheme.fromSeed(
      seedColor: t.sage,
      brightness: Brightness.light,
      surface: t.paper,
    ).copyWith(
      primary: t.sage,
      onPrimary: t.onDeepSage,
      primaryContainer: t.sageWash,
      onPrimaryContainer: t.ink,
      secondary: t.clayInk,
      onSecondary: t.onDeepSage,
      secondaryContainer: t.clayWash,
      onSecondaryContainer: t.ink,
      tertiary: t.sage,
      onTertiary: t.onDeepSage,
      tertiaryContainer: t.sageWash,
      onTertiaryContainer: t.ink,
      error: t.danger,
      onError: t.onDeepSage,
      errorContainer: t.clayWash,
      onErrorContainer: t.ink,
      surface: t.paper,
      onSurface: t.ink,
      onSurfaceVariant: t.muted,
      outline: t.muted,
      outlineVariant: t.line,
      surfaceDim: t.paper,
      surfaceBright: t.card,
      surfaceContainerLowest: t.card,
      surfaceContainerLow: t.paper,
      surfaceContainer: t.card,
      surfaceContainerHigh: t.card,
      surfaceContainerHighest: t.sageWash,
      shadow: t.ink.withValues(alpha: 0.24),
      scrim: t.ink.withValues(alpha: 0.50),
      inverseSurface: t.deepSage,
      onInverseSurface: t.onDeepSage,
      inversePrimary: t.sageWash,
      surfaceTint: t.sage,
    );
  }

  static TextTheme _textTheme(AppTokens t) {
    final base = ThemeData.light(useMaterial3: true).textTheme;
    return base.copyWith(
      headlineLarge: AppTypography.pageTitle.copyWith(color: t.ink),
      headlineMedium: AppTypography.sectionTitle.copyWith(color: t.ink),
      headlineSmall: AppTypography.sectionTitle.copyWith(color: t.ink),
      titleLarge: AppTypography.sectionTitle.copyWith(color: t.ink),
      titleMedium: AppTypography.bodyLarge.copyWith(color: t.ink),
      titleSmall: AppTypography.label.copyWith(color: t.ink),
      bodyLarge: AppTypography.bodyLarge.copyWith(color: t.ink),
      bodyMedium: AppTypography.body.copyWith(color: t.muted),
      bodySmall: AppTypography.meta.copyWith(color: t.muted),
      labelLarge: AppTypography.label.copyWith(color: t.ink),
      labelMedium: AppTypography.label.copyWith(color: t.muted),
      labelSmall: AppTypography.meta.copyWith(color: t.muted),
    );
  }

  static ThemeData get lightTheme {
    const t = AppTokens.light;
    final scheme = _colorScheme(t);
    final text = _textTheme(t);
    final roundedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: t.paper,
      canvasColor: t.paper,
      textTheme: text,
      primaryTextTheme: text,
      primaryColor: t.sage,
      iconTheme: IconThemeData(color: t.sage),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.sectionTitle.copyWith(color: t.ink),
        iconTheme: IconThemeData(color: t.ink),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: roundedShape,
        color: t.card,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: AppTypography.sectionTitle.copyWith(color: t.ink),
        contentTextStyle: AppTypography.body.copyWith(color: t.muted),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.card,
        surfaceTintColor: Colors.transparent,
        textStyle: AppTypography.bodyLarge.copyWith(color: t.ink),
      ),
      dividerTheme: DividerThemeData(color: t.line, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: t.deepSage,
        contentTextStyle: AppTypography.body.copyWith(color: t.onDeepSage),
        behavior: SnackBarBehavior.floating,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.paper,
        surfaceTintColor: Colors.transparent,
        indicatorColor: t.sageWash,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
          final selected = states.contains(WidgetState.selected);
          return AppTypography.label.copyWith(
            color: selected ? t.sage : t.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? t.sage : t.muted);
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.card,
        hintStyle: AppTypography.body.copyWith(color: t.muted),
        labelStyle: AppTypography.body.copyWith(color: t.muted),
        errorStyle: AppTypography.meta.copyWith(color: t.danger),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.sage, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: t.danger),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          return states.contains(WidgetState.selected) ? t.card : t.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          return states.contains(WidgetState.selected) ? t.sage : t.line;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
          return states.contains(WidgetState.selected) ? t.sage : t.muted;
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.sage,
          foregroundColor: t.onDeepSage,
          minimumSize: const Size(0, 48),
          textStyle: AppTypography.label.copyWith(color: t.onDeepSage),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.sage,
          foregroundColor: t.onDeepSage,
          minimumSize: const Size(0, 48),
          elevation: 0,
          textStyle: AppTypography.label.copyWith(color: t.onDeepSage),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.sage,
          minimumSize: const Size(0, 48),
          side: BorderSide(color: t.sage),
          textStyle: AppTypography.label.copyWith(color: t.sage),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.sage,
          minimumSize: const Size(0, 48),
          textStyle: AppTypography.label.copyWith(color: t.sage),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll<Color>(t.sage),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 48)),
        ),
      ),
      extensions: const [AppTokens.light],
    );
  }
}

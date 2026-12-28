import 'package:flutter/material.dart';

/// 方向 A「安静的计划簿」的语义 token。
///
/// 新页面只从这里取颜色、字号、间距与圆角；旧 `AppTheme` 的静态常量在
/// 第 1 期保留给尚未迁移的页面，第 3 期再清理。浅色主题：`AppTheme.lightTheme`
/// 通过 `extensions` 挂载本对象，页面用 [AppTokens.of] 读取。
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    this.paper = const Color(0xFFF5F0E6),
    this.card = const Color(0xFFFFFCF6),
    this.ink = const Color(0xFF223129),
    this.muted = const Color(0xFF5F6A61),
    this.sage = const Color(0xFF3E5A48),
    this.deepSage = const Color(0xFF294435),
    this.clay = const Color(0xFFB36A4C),
    this.clayInk = const Color(0xFF8F4F36),
    this.line = const Color(0xFFE8DFD0),
    this.danger = const Color(0xFFB23A3A),
    this.onDeepSage = const Color(0xFFFFF8EC),
    this.sageWash = const Color(0xFFE8EEE5),
    this.clayWash = const Color(0xFFF4E7DD),
  });

  /// 页面底色：暖纸。
  final Color paper;

  /// 卡片/浮层底色：比纸底更亮。
  final Color card;

  /// 主文字：深墨。
  final Color ink;

  /// 次要文字（对 paper 对比度 >= 4.5）。
  final Color muted;

  /// 主色：鼠尾草绿；用于主行动/选中态。
  final Color sage;

  /// 深绿：深色焦点块与深色底。
  final Color deepSage;

  /// 陶土：装饰与色块，不用作白底/纸底上的小正文。
  final Color clay;

  /// 陶土文字专用：对 paper/card >= 4.5。
  final Color clayInk;

  /// 边框与分隔线。
  final Color line;

  /// 错误/危险文字。
  final Color danger;

  /// 深绿底上的浅色文字。
  final Color onDeepSage;

  /// 鼠尾草绿的浅色底。
  final Color sageWash;

  /// 陶土的浅色底。
  final Color clayWash;

  /// 默认浅色 token 实例。
  static const AppTokens light = AppTokens();

  /// 从当前主题读取；没有挂载扩展时回落默认值。
  static AppTokens of(BuildContext context) =>
      Theme.of(context).extension<AppTokens>() ?? light;

  @override
  AppTokens copyWith({
    Color? paper,
    Color? card,
    Color? ink,
    Color? muted,
    Color? sage,
    Color? deepSage,
    Color? clay,
    Color? clayInk,
    Color? line,
    Color? danger,
    Color? onDeepSage,
    Color? sageWash,
    Color? clayWash,
  }) {
    return AppTokens(
      paper: paper ?? this.paper,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      sage: sage ?? this.sage,
      deepSage: deepSage ?? this.deepSage,
      clay: clay ?? this.clay,
      clayInk: clayInk ?? this.clayInk,
      line: line ?? this.line,
      danger: danger ?? this.danger,
      onDeepSage: onDeepSage ?? this.onDeepSage,
      sageWash: sageWash ?? this.sageWash,
      clayWash: clayWash ?? this.clayWash,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      paper: Color.lerp(paper, other.paper, t)!,
      card: Color.lerp(card, other.card, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      deepSage: Color.lerp(deepSage, other.deepSage, t)!,
      clay: Color.lerp(clay, other.clay, t)!,
      clayInk: Color.lerp(clayInk, other.clayInk, t)!,
      line: Color.lerp(line, other.line, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDeepSage: Color.lerp(onDeepSage, other.onDeepSage, t)!,
      sageWash: Color.lerp(sageWash, other.sageWash, t)!,
      clayWash: Color.lerp(clayWash, other.clayWash, t)!,
    );
  }
}

/// A 的排版 token：宋体感衬线标题 + 无衬线正文。
///
/// 标题用随包的 [serifFamily]（Noto Serif SC 600，OFL）；正文沿用系统
/// 中文无衬线。颜色不写在这里，调用方用 `copyWith(color: tokens.ink)`。
abstract final class AppTypography {
  static const String serifFamily = 'NotoSerifSC';

  static const List<String> serifFallback = <String>[
    'Songti SC',
    'Noto Serif CJK SC',
  ];

  static const TextStyle pageTitle = TextStyle(
    fontFamily: serifFamily,
    fontFamilyFallback: serifFallback,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: -0.3,
  );

  /// 今日焦点主句：比页面标题略小，仍是衬线主句。
  static const TextStyle focusTitle = TextStyle(
    fontFamily: serifFamily,
    fontFamilyFallback: serifFallback,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.36,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: serifFamily,
    fontFamilyFallback: serifFallback,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    height: 1.55,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 15,
    height: 1.6,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle meta = TextStyle(
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle label = TextStyle(
    fontSize: 12,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle eyebrow = TextStyle(
    fontSize: 12,
    height: 1.1,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.0,
  );
}

/// 4/8 间距阶梯；新页面不写裸数字间隔。
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
}

/// 圆角阶梯。
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double pill = 999;
}

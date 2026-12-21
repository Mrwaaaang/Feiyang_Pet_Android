import 'package:material_ui/material_ui.dart';

import 'fy/fy.dart';

/// 与桌面版飞扬娘一致的暖橙 + 深色纸面视觉。
abstract final class FyColors {
  static const paper = Color(0xFF0D0D0F);
  static const panel = Color(0xFF17181C);
  static const panel2 = Color(0xFF1C1E23);
  static const panel3 = Color(0xFF23252B);
  static const rule = Color(0xFF2A2C33);
  static const dim = Color(0xFF7B7B84);
  static const gray = Color(0xFF9B9BA2);
  static const ink = Color(0xFFF2F1EC);
  static const ink2 = Color(0xFFE9E6DC);
  static const accent = Color(0xFFFF5340);
  static const accentInk = Color(0xFFFF5340);
  static const accentWarm = Color(0xFFFF7A5C);
  static const accentSoft = Color(0x24FF5340);
  static const ok = Color(0xFF3ECF8E);
  static const okSoft = Color(0x243ECF8E);
  static const info = Color(0xFF7FB2EA);
  static const work = Color(0xFFF0A84A);
  static const warn = Color(0xFFE5C24A);
  static const danger = Color(0xFFFF6B6B);
  static const onAccent = Color(0xFF17181C);
}

abstract final class FyType {
  static const _mono = 'IBMPlexMono';
  static const _display = 'ChakraPetch';
  static const _body = 'FyBody';
  // 自定义英文字体缺中文字形时，显式回退到加载的中文字体/系统字体。
  static const _fallback = <String>[
    'FyBody',
    'Noto Sans CJK SC',
    'Noto Sans SC',
    'sans-serif',
  ];

  static TextStyle display(
    double size, {
    Color color = FyColors.ink,
    FontWeight weight = FontWeight.w700,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: _display,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );

  static TextStyle mono(
    double size, {
    Color color = FyColors.dim,
    FontWeight weight = FontWeight.w400,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: _mono,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );

  static TextStyle body(
    double size, {
    Color color = FyColors.ink2,
    FontWeight weight = FontWeight.w400,
    double? height,
  }) => TextStyle(
    fontFamily: _body,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );
}

/// 飞扬工业风主题（fy-ui），深色纸面为随身版的主场景。
ThemeData buildFyTheme() => FyTheme.dark();

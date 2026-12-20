import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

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

ThemeData buildFyTheme() {
  const scheme = ColorScheme.dark(
    primary: FyColors.accent,
    onPrimary: FyColors.onAccent,
    primaryContainer: FyColors.accentSoft,
    onPrimaryContainer: FyColors.accentWarm,
    secondary: FyColors.ok,
    onSecondary: FyColors.paper,
    surface: FyColors.panel,
    onSurface: FyColors.ink,
    onSurfaceVariant: FyColors.gray,
    outline: FyColors.rule,
    outlineVariant: FyColors.rule,
    error: FyColors.accent,
    onError: FyColors.onAccent,
    shadow: Colors.black,
    scrim: Colors.black,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: FyColors.paper,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: FyColors.ink2,
      displayColor: FyColors.ink,
    ),
    dividerTheme: const DividerThemeData(color: FyColors.rule, thickness: 1),
    iconTheme: const IconThemeData(color: FyColors.ink2, size: 22),
    appBarTheme: const AppBarTheme(
      backgroundColor: FyColors.paper,
      foregroundColor: FyColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: FyColors.panel,
      surfaceTintColor: Colors.transparent,
      indicatorColor: FyColors.accentSoft,
      elevation: 0,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w400,
          color: states.contains(WidgetState.selected)
              ? FyColors.accentWarm
              : FyColors.dim,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 23,
          color: states.contains(WidgetState.selected)
              ? FyColors.accent
              : FyColors.dim,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: FyColors.accent,
        foregroundColor: FyColors.onAccent,
        disabledBackgroundColor: FyColors.rule,
        disabledForegroundColor: FyColors.dim,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'FyBody',
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: FyColors.ink,
        side: const BorderSide(color: FyColors.rule),
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'FyBody',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: FyColors.accentWarm,
        textStyle: const TextStyle(
          fontFamily: 'FyBody',
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: FyColors.panel2,
      hintStyle: FyType.body(14.5, color: FyColors.dim),
      labelStyle: FyType.body(14, color: FyColors.gray),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: FyColors.rule),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: FyColors.rule),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: FyColors.accent, width: 1.4),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: FyColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: FyType.body(
        18,
        color: FyColors.ink,
        weight: FontWeight.w700,
      ),
      contentTextStyle: FyType.body(14, color: FyColors.ink2, height: 1.55),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: FyColors.panel,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: FyColors.panel,
      showDragHandle: true,
      dragHandleColor: FyColors.rule,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: FyColors.panel3,
      contentTextStyle: FyType.body(13.5, color: FyColors.ink),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: FyColors.accent,
      linearTrackColor: FyColors.rule,
      circularTrackColor: FyColors.rule,
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: FyColors.accent,
      inactiveTrackColor: FyColors.rule,
      thumbColor: FyColors.accentWarm,
      overlayColor: FyColors.accentSoft,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? FyColors.onAccent
            : FyColors.gray,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? FyColors.accent
            : FyColors.rule,
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: FyColors.panel2,
      selectedColor: FyColors.accentSoft,
      labelStyle: FyType.body(12.5, color: FyColors.ink2),
      side: const BorderSide(color: FyColors.rule),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

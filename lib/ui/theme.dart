import 'package:flutter/material.dart';

import 'widgets/currency.dart';

/// 앱 전체 화풍: 도트 방 그림과 맞춘 굵은 선·평면색·크림 바탕.
/// 기본 머티리얼 부품(초록 스위치, 둥근 칩 등)도 모두 이 모양으로 맞춘다.
class HaruColors {
  static const cream = Color(0xFFFFFAF2);
  static const paper = Color(0xFFFFFBF2);
  static const yellow = Color(0xFFFFD24A);
  static const yellowSoft = Color(0xFFFFF1B8);
  static const green = Color(0xFF7BC47F);
  static const brown = Color(0xFF8A7A6A);
  static const line = Color(0xFFEADFCB);
  static const stamp = Color(0xFFE05A4E);
}

ThemeData haruTheme() {
  const ink = inkColor;
  final scheme = ColorScheme.fromSeed(seedColor: HaruColors.green).copyWith(
    primary: ink,
    onPrimary: Colors.white,
    secondary: HaruColors.yellow,
    onSecondary: ink,
    surface: HaruColors.cream,
    onSurface: ink,
    primaryContainer: HaruColors.yellowSoft,
    onPrimaryContainer: ink,
    secondaryContainer: HaruColors.yellow,
    onSecondaryContainer: ink,
    outline: ink,
  );
  const r14 = BorderRadius.all(Radius.circular(14));
  const inkSide = BorderSide(color: ink, width: 2);
  OutlinedBorder pill() => const RoundedRectangleBorder(borderRadius: r14, side: inkSide);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'GowunDodum',
    scaffoldBackgroundColor: HaruColors.cream,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: HaruColors.cream,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'GowunDodum', fontSize: 20, color: ink, fontWeight: FontWeight.bold),
      shape: Border(bottom: inkSide),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: HaruColors.yellow,
        foregroundColor: ink,
        disabledBackgroundColor: const Color(0xFFEDE6D8),
        disabledForegroundColor: const Color(0xFFB0A595),
        shape: pill(),
        elevation: 0,
        textStyle: const TextStyle(fontFamily: 'GowunDodum', fontSize: 15, fontWeight: FontWeight.bold),
      ).copyWith(
        side: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? const BorderSide(color: Color(0xFFD5CBB8), width: 2) : inkSide),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        side: inkSide,
        shape: pill(),
        textStyle: const TextStyle(fontFamily: 'GowunDodum', fontSize: 14, fontWeight: FontWeight.bold),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF5B7A3A),
        textStyle: const TextStyle(fontFamily: 'GowunDodum', fontSize: 14, fontWeight: FontWeight.bold),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: ink)),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: HaruColors.yellow,
      foregroundColor: ink,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18)), side: inkSide),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: HaruColors.yellow,
      disabledColor: const Color(0xFFEDE6D8),
      showCheckmark: false,
      side: inkSide,
      shape: const StadiumBorder(side: inkSide),
      labelStyle: const TextStyle(fontFamily: 'GowunDodum', fontSize: 14, color: ink),
      secondaryLabelStyle: const TextStyle(fontFamily: 'GowunDodum', fontSize: 14, color: ink, fontWeight: FontWeight.bold),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : ink),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? HaruColors.yellow : const Color(0xFFEDE6D8)),
      trackOutlineColor: WidgetStateProperty.all(ink),
      trackOutlineWidth: WidgetStateProperty.all(2),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? HaruColors.yellow : Colors.white),
      checkColor: WidgetStateProperty.all(ink),
      side: inkSide,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: HaruColors.cream,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: ink,
      dragHandleSize: Size(44, 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: ink, width: 3),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: HaruColors.cream,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: ink, width: 3),
      ),
      titleTextStyle: TextStyle(fontFamily: 'GowunDodum', fontSize: 20, color: ink, fontWeight: FontWeight.bold),
      contentTextStyle: TextStyle(fontFamily: 'GowunDodum', fontSize: 15, color: ink),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: HaruColors.paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: HaruColors.yellow,
      indicatorShape: const StadiumBorder(side: inkSide),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: 'GowunDodum',
            fontSize: 12,
            color: ink,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.bold : FontWeight.normal,
          )),
      iconTheme: WidgetStateProperty.all(const IconThemeData(color: ink)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: inkSide),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: inkSide),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)), borderSide: BorderSide(color: ink, width: 3)),
      hintStyle: TextStyle(color: HaruColors.brown),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: TextStyle(fontFamily: 'GowunDodum', fontSize: 14, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
    cardTheme: const CardThemeData(
      color: HaruColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: r14, side: inkSide),
    ),
    dividerTheme: const DividerThemeData(color: HaruColors.line, thickness: 2),
    listTileTheme: const ListTileThemeData(iconColor: ink, textColor: ink),
    timePickerTheme: const TimePickerThemeData(backgroundColor: HaruColors.cream),
    dropdownMenuTheme: const DropdownMenuThemeData(textStyle: TextStyle(fontFamily: 'GowunDodum', color: ink)),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: HaruColors.yellow),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.all(Radius.circular(8))),
      textStyle: TextStyle(fontFamily: 'GowunDodum', color: Colors.white, fontSize: 12),
    ),
  );
}

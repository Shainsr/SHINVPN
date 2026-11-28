import 'package:flutter/material.dart';

const Color kAccent = Color(0xFF4F46E5);

/// ساخت تم روشن/تاریک برنامه با فونت Vazirmatn.
ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final bg = isDark ? const Color(0xFF121212) : const Color(0xFFF2F2F2);
  final card = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  final text = isDark ? const Color(0xFFF5F5F5) : const Color(0xFF111111);
  final accent = isDark ? const Color(0xFF818CF8) : kAccent;

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: bg,
    textTheme: ThemeData(brightness: brightness, fontFamily: 'Vazirmatn')
        .textTheme
        .apply(
          bodyColor: text,
          displayColor: text,
          fontFamily: 'Vazirmatn',
        ),
    cardColor: card,
    dividerColor:
        isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE0E0E0),
    colorScheme: isDark
        ? ColorScheme.dark(primary: accent, secondary: accent, surface: card)
        : ColorScheme.light(primary: accent, secondary: accent, surface: card),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: text,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE0E0E0),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE0E0E0),
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(visualDensity: VisualDensity.compact),
    ),
  );

  return base.copyWith(
    textTheme: base.textTheme
        .apply(fontFamily: 'Vazirmatn', bodyColor: text, displayColor: text),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Vazirmatn'),
  );
}

/// رنگ‌های مشترک کارت‌ها و سرفصل‌ها.
const Color kMutedText = Color(0xFF9CA3AF);
const Color kSuccessGreen = Color(0xFF10B981);

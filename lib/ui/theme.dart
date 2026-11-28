import 'package:flutter/material.dart';

/// رنگ accent پیش‌فرض (بنفش) — رنگ لحظه‌ای برنامه از تم خوانده می‌شود.
const Color kAccent = Color(0xFF4F46E5);

/// ساخت تم روشن/تاریک/AMOLED برنامه با فونت Vazirmatn و accent قابل انتخاب.
ThemeData buildAppTheme(
  Brightness brightness, {
  required Color accent,
  bool amoled = false,
}) {
  final isDark = brightness == Brightness.dark;
  final bg = !isDark
      ? const Color(0xFFF2F2F2)
      : (amoled ? Colors.black : const Color(0xFF121212));
  final card = !isDark
      ? const Color(0xFFFFFFFF)
      : (amoled ? const Color(0xFF0A0A0A) : const Color(0xFF1C1C1E));
  final text = isDark ? const Color(0xFFF5F5F5) : const Color(0xFF111111);
  final divider = !isDark
      ? const Color(0xFFE0E0E0)
      : (amoled ? const Color(0xFF1F1F1F) : const Color(0xFF2C2C2E));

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
    dividerColor: divider,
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
        borderSide: BorderSide(color: divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: divider),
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
const Color kWarnAmber = Color(0xFFF59E0B);
const Color kBadRed = Color(0xFFEF4444);

// ---------------------------------------------------------------------------
// رنگ‌های صفحهٔ اصلی — متناسب با accent انتخابی و حالت AMOLED
// ---------------------------------------------------------------------------

Color homeBgTop(BuildContext context, {required bool amoled}) {
  final primary = Theme.of(context).colorScheme.primary;
  if (Theme.of(context).brightness == Brightness.light) {
    return const Color(0xFFF4F5F8);
  }
  if (amoled) return Colors.black;
  return Color.alphaBlend(primary.withValues(alpha: 0.28), const Color(0xFF0B1020));
}

Color homeBgBottom(BuildContext context, {required bool amoled}) {
  final primary = Theme.of(context).colorScheme.primary;
  if (Theme.of(context).brightness == Brightness.light) {
    return const Color(0xFFE9ECF2);
  }
  if (amoled) return const Color(0xFF050505);
  return Color.alphaBlend(primary.withValues(alpha: 0.20), const Color(0xFF0B1020));
}

Color homeCardSurface(BuildContext context, {required bool amoled}) {
  final primary = Theme.of(context).colorScheme.primary;
  if (Theme.of(context).brightness == Brightness.light) {
    return Colors.white;
  }
  if (amoled) {
    return Color.alphaBlend(primary.withValues(alpha: 0.10), Colors.black);
  }
  return Color.alphaBlend(
      primary.withValues(alpha: 0.15), const Color(0xFF161B27));
}

Color homeCardBorder(BuildContext context) {
  if (Theme.of(context).brightness == Brightness.light) {
    return const Color(0xFFE2E5EC);
  }
  return Colors.white.withValues(alpha: 0.08);
}

import 'package:flutter/material.dart';

const Color kBrand = Color(0xFF0B63CE);
const Color kBrandDark = Color(0xFF0A4EA3);
const Color kInk = Color(0xFF101828);
const Color kMuted = Color(0xFF667085);
const Color kLine = Color(0xFFE4E7EC);
const Color kBg = Color(0xFFF4F6F8);
const Color kOk = Color(0xFF12B76A);
const Color kWarn = Color(0xFFF79009);
const Color kBad = Color(0xFFD92D20);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kBrand,
    brightness: Brightness.light,
  ).copyWith(
    primary: kBrand,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFEAF2FD),
    onPrimaryContainer: kBrandDark,
    surface: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    visualDensity: VisualDensity.standard,
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
          fontSize: 24, fontWeight: FontWeight.w800, color: kInk, letterSpacing: -0.4),
      titleLarge: TextStyle(
          fontSize: 19, fontWeight: FontWeight.w700, color: kInk, letterSpacing: -0.2),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: kInk),
      bodyMedium: TextStyle(fontSize: 14.5, color: kInk, height: 1.35),
      bodySmall: TextStyle(fontSize: 12.5, color: kMuted, height: 1.35),
      labelLarge: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: kBrand,
        side: const BorderSide(color: kLine),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: kBrand.withValues(alpha: 0.12),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? kBrand : kMuted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? kBrand : kMuted,
          )),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

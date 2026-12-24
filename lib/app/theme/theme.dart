import 'package:flutter/material.dart';

/// Graphite, white, light grey and an accent blue.
ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? const Color(0xFF17191D) : const Color(0xFFF4F5F7);
  final card = dark ? const Color(0xFF23262C) : Colors.white;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2563EB),
    brightness: brightness,
  ).copyWith(surface: surface);
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: surface,
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(color: card, elevation: 0, shape: round),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: card),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: round,
        minimumSize: const Size(48, 52),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: round,
        minimumSize: const Size(48, 52),
      ),
    ),
  );
}

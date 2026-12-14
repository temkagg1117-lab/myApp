import 'package:flutter/material.dart';

abstract final class VFColors {
  static const background = Color(0xFF0D1020);
  static const surface = Color(0xFF191D32);
  static const elevated = Color(0xFF242840);
  static const primary = Color(0xFF7965F9);
  static const lavender = Color(0xFFA99CFF);
  static const mint = Color(0xFF36D6C0);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? VFColors.background : const Color(0xFFF6F7FC);
  final surface = dark ? VFColors.surface : Colors.white;
  final scheme = ColorScheme.fromSeed(seedColor: VFColors.primary, brightness: brightness,
      surface: surface, primary: VFColors.primary);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(backgroundColor: bg, centerTitle: false, elevation: 0),
    cardTheme: CardThemeData(color: surface, elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      backgroundColor: VFColors.primary, foregroundColor: Colors.white,
      minimumSize: const Size(48, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: surface,
      indicatorColor: VFColors.primary.withValues(alpha: .2)),
  );
}

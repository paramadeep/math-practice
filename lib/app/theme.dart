import 'package:flutter/material.dart';

/// Deep teal for progress, warm saffron for targets and highlights.
const teal = Color(0xFF0E6E6B);
const saffron = Color(0xFFE8930C);
const paper = Color(0xFFFBF8F3);
const ink = Color(0xFF1D2B2A);
const right = Color(0xFF2E9E5B);
const slow = Color(0xFFE5B92E);
const wrong = Color(0xFFD9534F);

/// Colour of a level (0 = not yet).
Color levelColor(int level) => const [
      Color(0xFFE3E0D8),
      Color(0xFFB8E0D5),
      Color(0xFF7CC5B5),
      Color(0xFF3FA191),
      Color(0xFF13786F),
      Color(0xFF0A4E4A),
    ][level.clamp(0, 5)];

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: teal, primary: teal, secondary: saffron, surface: paper);
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, scaffoldBackgroundColor: paper);
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(backgroundColor: paper, foregroundColor: ink, elevation: 0, centerTitle: false, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE8E2D6))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: teal.withValues(alpha: 0.14)),
    chipTheme: base.chipTheme.copyWith(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
  );
}

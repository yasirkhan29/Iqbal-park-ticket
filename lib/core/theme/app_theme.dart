import 'package:flutter/material.dart';

/// Minimal flat theme — solid surfaces, thin borders, no glass/blur.
class AppTheme {
  static const Color accent = Color(0xFF168E68);
  static const Color accentDark = Color(0xFF1E9F72);
  static const Color danger = Color(0xFFE5484D);

  static const Color _inkLight = Color(0xFF121A18);
  static const Color _mutedLight = Color(0xFF5B6B66);
  static const Color _bgLight = Color(0xFFF4F5F4);
  static const Color _surfaceLight = Color(0xFFFFFFFF);

  static const Color _inkDark = Color(0xFFF3F5F4);
  static const Color _mutedDark = Color(0xFF9AA6A2);
  static const Color _bgDark = Color(0xFF101413);
  static const Color _surfaceDark = Color(0xFF1A1F1D);

  static ThemeData light() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
      primary: accent,
      secondary: const Color(0xFF2E9CCB),
      surface: _surfaceLight,
      error: danger,
    );

    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      scaffoldBackgroundColor: _bgLight,
      colorScheme: scheme,
      cardColor: _surfaceLight,
      dividerColor: const Color(0xFFE3E8E6),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 42,
          height: 1,
          fontWeight: FontWeight.w600,
          color: _inkLight,
        ),
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: _inkLight,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: _inkLight,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: _mutedLight,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: _mutedLight,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _bgLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE3E8E6)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE3E8E6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: accent, width: 1.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return accent;
          }
          return const Color(0xFFEAF4F5);
        }),
      ),
    );
  }

  static ThemeData dark() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: accentDark,
      brightness: Brightness.dark,
      primary: accentDark,
      secondary: const Color(0xFF86C7E7),
      surface: _surfaceDark,
      error: danger,
    );

    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: _bgDark,
      colorScheme: scheme,
      cardColor: _surfaceDark,
      dividerColor: const Color(0xFF2C3532),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 42,
          height: 1,
          fontWeight: FontWeight.w600,
          color: _inkDark,
        ),
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: _inkDark,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: _inkDark,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: _mutedDark,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: _mutedDark,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF141918),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF2C3532)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF2C3532)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: accentDark, width: 1.5),
        ),
      ),
    );
  }
}

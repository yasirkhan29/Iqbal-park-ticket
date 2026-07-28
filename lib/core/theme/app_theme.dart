import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData light() {
    const Color accent = Color(0xFF168E68);
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
      primary: accent,
      secondary: const Color(0xFF2E9CCB),
      surface: const Color(0xFFF4FBFC),
    );

    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFE7F7F8),
      colorScheme: scheme,
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 42,
          height: 1,
          fontWeight: FontWeight.w600,
          color: Color(0xFF15363A),
        ),
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: Color(0xFF15363A),
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Color(0xFF15363A),
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: Color(0xFF35595D),
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: Color(0xFF4D6B70),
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
    const Color accent = Color(0xFF1E9F72);
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.dark,
      primary: accent,
      secondary: const Color(0xFF86C7E7),
      surface: const Color(0x26FFFFFF),
    );

    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFF8BC8D1),
      colorScheme: scheme,
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 42,
          height: 1,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: Color(0xE6FFFFFF),
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: Color(0xCCFFFFFF),
        ),
      ),
    );
  }
}

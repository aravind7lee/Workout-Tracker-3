import 'package:flutter/material.dart';

class GrindColors {
  static const Color red = Color(0xFFDC2626);
  static const Color redDark = Color(0xFFB91C1C);
  static const Color amber = Color(0xFFF59E0B);
  static const Color emerald = Color(0xFF10B981);
  static const Color blue = Color(0xFF3B82F6);

  // Dark palette
  static const Color darkBg = Color(0xFF09090B);
  static const Color darkSurface = Color(0xFF121216);
  static const Color darkCard = Color(0xFF18181B);
  static const Color darkBorder = Color(0xFF27272A);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkMuted = Color(0xFFA1A1AA);

  // Light palette
  static const Color lightBg = Color(0xFFF4F6F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF09090B);
  static const Color lightMuted = Color(0xFF52525B);
}

class AppTheme {
  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      secondary: GrindColors.redDark,
      onSecondary: Colors.white,
      surface: GrindColors.darkSurface,
      onSurface: GrindColors.darkText,
      error: Color(0xFFEF4444),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: GrindColors.darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: GrindColors.darkBg,
        foregroundColor: GrindColors.darkText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: GrindColors.darkText,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: GrindColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GrindColors.darkCard,
        hintStyle: const TextStyle(color: GrindColors.darkMuted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GrindColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GrindColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GrindColors.red, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: GrindColors.darkSurface,
        indicatorColor: GrindColors.red.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? Colors.white : GrindColors.darkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? GrindColors.red : GrindColors.darkMuted,
            size: 22,
          );
        }),
      ),
      dividerColor: GrindColors.darkBorder,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.darkCard,
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get lightTheme {
    const scheme = ColorScheme.light(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      secondary: GrindColors.redDark,
      onSecondary: Colors.white,
      surface: GrindColors.lightSurface,
      onSurface: GrindColors.lightText,
      error: Color(0xFFDC2626),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: GrindColors.lightBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: GrindColors.lightSurface,
        foregroundColor: GrindColors.lightText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: GrindColors.lightText,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: GrindColors.lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GrindColors.lightSurface,
        hintStyle: const TextStyle(color: GrindColors.lightMuted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GrindColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GrindColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GrindColors.red, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: GrindColors.lightSurface,
        indicatorColor: GrindColors.red.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? GrindColors.red : GrindColors.lightMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? GrindColors.red : GrindColors.lightMuted,
            size: 22,
          );
        }),
      ),
      dividerColor: GrindColors.lightBorder,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.lightText,
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

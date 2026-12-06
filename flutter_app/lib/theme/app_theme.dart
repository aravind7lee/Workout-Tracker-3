import 'package:flutter/material.dart';

/// Core athlete-first color palette for GRIND-X (Obsidian Dark & Studio Light).
class GrindColors {
  // High-energy accents
  static const Color red = Color(0xFFDC2626);
  static const Color redBright = Color(0xFFEF4444);
  static const Color redDark = Color(0xFFB91C1C);
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberDeep = Color(0xFFB45309);
  static const Color orange = Color(0xFFF97316);
  static const Color rose = Color(0xFFF43F5E);
  static const Color emerald = Color(0xFF10B981);
  static const Color forest = Color(0xFF14532D);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color sky = Color(0xFF38BDF8);
  static const Color blue = Color(0xFF3B82F6);
  static const Color violet = Color(0xFF8B5CF6);
  static const Color purple = Color(0xFFA855F7);
  static const Color bronze = Color(0xFFCD7F32);
  static const Color brandTeal = Color(0xFF4F8A94);

  // Obsidian dark palette
  static const Color darkBg = Color(0xFF07080B);
  static const Color darkSurface = Color(0xFF101218);
  static const Color darkCard = Color(0xFF151821);
  static const Color darkCardElevated = Color(0xFF1C202B);
  static const Color darkBorder = Color(0xFF252A36);
  static const Color darkText = Color(0xFFF8FAFC);
  static const Color darkMuted = Color(0xFF94A3B8);
  static const Color darkTextSecondary = Color(0xFFD4D4D8);
  static const Color darkHeroCrimson = Color(0xFF1F1115);
  static const Color darkHeroSlate = Color(0xFF11131B);
  static const Color darkHeroCyan = Color(0xFF0E1821);
  static const Color darkDrawerBg = Color(0xFF0A0A0D);
  static const Color darkDrawerCard = Color(0xFF141418);
  static const Color darkDrawerBorder = Color(0xFF232329);
  static const Color darkDrawerActive = Color(0xFF1C1C22);
  static const Color darkDrawerIcon = Color(0xFF1F1F26);
  static const Color darkDrawerQuote = Color(0xFF0E0E11);
  static const Color darkSurfaceDeep = Color(0xFF111114);

  // Studio crisp light palette
  static const Color lightBg = Color(0xFFF3F5F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardElevated = Color(0xFFF8FAFC);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0B0F17);
  static const Color lightMuted = Color(0xFF64748B);
  static const Color lightHeroSlate = Color(0xFF232836);
  static const Color lightHeroCyan = Color(0xFFF0FAFD);

  static Color bgOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBg : lightBg;

  static Color surfaceOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkSurface : lightSurface;

  static Color cardOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCard : lightCard;

  static Color cardElevatedOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCardElevated : lightCardElevated;

  static Color borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBorder : lightBorder;

  static Color textOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkText : lightText;

  static Color mutedOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkMuted : lightMuted;
}

/// 8px base rhythm spacing scale matching DESIGN.md & responsive mobile/tablet gutters.
class GrindSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Consistent shape tokens across cards, panels, pills, and controls.
class GrindRadii {
  static const double sm = 10;
  static const double md = 12;
  static const double card = 16;
  static const double panel = 20;
  static const double hero = 24;
  static const double pill = 999;
}

/// Responsive layout helpers ensuring clean phone & tablet proportions without overflow.
class GrindLayout {
  static bool isTablet(BuildContext context) => MediaQuery.sizeOf(context).width >= 680;

  static bool isWideTablet(BuildContext context) => MediaQuery.sizeOf(context).width >= 920;

  static double gutter(BuildContext context) => isTablet(context) ? 24 : 16;

  static double maxContentWidth(BuildContext context) => isTablet(context) ? 920 : double.infinity;

  static int gridColumns(BuildContext context, {int phone = 2, int tablet = 4}) =>
      isTablet(context) ? tablet : phone;
}

/// Reusable typography helpers with tabular figures for crisp telemetry/metrics.
class GrindText {
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle heroDisplay(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.4,
        height: 1.12,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle pageTitle(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.2,
        height: 1.2,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle sectionTitle(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.1,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle eyebrow(Color color) => TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.1,
        color: color,
      );

  static TextStyle metric(BuildContext context, {double size = 22, Color? color}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        height: 1.1,
        letterSpacing: -0.3,
        fontFeatures: tabular,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle body(BuildContext context, {double size = 14, Color? color}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle caption(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: color ?? GrindColors.mutedOf(context),
      );
}

class AppTheme {
  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      secondary: GrindColors.cyan,
      onSecondary: Colors.white,
      tertiary: GrindColors.emerald,
      surface: GrindColors.darkSurface,
      onSurface: GrindColors.darkText,
      error: Color(0xFFEF4444),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: GrindColors.darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: GrindColors.darkBg,
        foregroundColor: GrindColors.darkText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: GrindColors.darkText,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GrindColors.darkCardElevated,
        hintStyle: const TextStyle(color: GrindColors.darkMuted, fontSize: 14),
        labelStyle: const TextStyle(color: GrindColors.darkMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.red, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 46),
          side: const BorderSide(color: GrindColors.darkBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        backgroundColor: GrindColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: GrindColors.red.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? Colors.white : GrindColors.darkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? GrindColors.redBright : GrindColors.darkMuted,
            size: 22,
          );
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: GrindColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(GrindRadii.hero)),
        ),
      ),
      dividerColor: GrindColors.darkBorder,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.darkCardElevated,
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get lightTheme {
    const scheme = ColorScheme.light(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      secondary: GrindColors.cyan,
      onSecondary: Colors.white,
      tertiary: GrindColors.emerald,
      surface: GrindColors.lightSurface,
      onSurface: GrindColors.lightText,
      error: Color(0xFFDC2626),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: GrindColors.lightBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: GrindColors.lightSurface,
        foregroundColor: GrindColors.lightText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: GrindColors.lightText,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.lightCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GrindColors.lightCardElevated,
        hintStyle: const TextStyle(color: GrindColors.lightMuted, fontSize: 14),
        labelStyle: const TextStyle(color: GrindColors.lightMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.red, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 46),
          side: const BorderSide(color: GrindColors.lightBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        backgroundColor: GrindColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: GrindColors.red.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: GrindColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(GrindRadii.hero)),
        ),
      ),
      dividerColor: GrindColors.lightBorder,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.lightText,
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

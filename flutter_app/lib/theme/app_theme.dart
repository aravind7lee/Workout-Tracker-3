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

  // True Black OLED dark palette (modern athletic high-contrast)
  static const Color darkBg = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF07080B);
  static const Color darkCard = Color(0xFF0C0D12);
  static const Color darkCardElevated = Color(0xFF14161F);
  static const Color darkBorder = Color(0xFF1D202A);
  static const Color darkBorderBright = Color(0xFF2B303E);
  static const Color darkText = Color(0xFFFAFAFC);
  static const Color darkMuted = Color(0xFFA0A8B8);
  static const Color darkTextSecondary = Color(0xFFE4E6EE);
  static const Color darkHeroCrimson = Color(0xFF1A060A);
  static const Color darkHeroSlate = Color(0xFF07080D);
  static const Color darkHeroCyan = Color(0xFF041218);
  static const Color darkDrawerBg = Color(0xFF000000);
  static const Color darkDrawerCard = Color(0xFF0C0D12);
  static const Color darkDrawerBorder = Color(0xFF1D202A);
  static const Color darkDrawerActive = Color(0xFF1A080C);
  static const Color darkDrawerIcon = Color(0xFF151720);
  static const Color darkDrawerQuote = Color(0xFF08090D);
  static const Color darkSurfaceDeep = Color(0xFF040507);

  // Studio crisp light palette
  static const Color lightBg = Color(0xFFF3F5F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardElevated = Color(0xFFF8FAFC);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0B0F17);
  static const Color lightMuted = Color(0xFF475569);
  static const Color lightHeroSlate = Color(0xFF232836);
  static const Color lightHeroCyan = Color(0xFFF0FAFD);

  // High-contrast light-mode semantic text accents (WCAG AA on light surfaces)
  static const Color cyanDeep = Color(0xFF0E7490);
  static const Color emeraldDeep = Color(0xFF047857);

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

  static Color redTextOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? redBright : redDark;

  static Color cyanTextOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? cyan : cyanDeep;

  static Color amberTextOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? amber : amberDeep;

  static Color emeraldTextOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? emerald : emeraldDeep;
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

/// Responsive layout & motion helpers ensuring clean phone & tablet proportions without overflow.
class GrindLayout {
  static bool isTablet(BuildContext context) => MediaQuery.sizeOf(context).width >= 600;

  static bool isWideTablet(BuildContext context) => MediaQuery.sizeOf(context).width >= 920;

  static double gutter(BuildContext context) => isTablet(context) ? 24 : 16;

  static double maxContentWidth(BuildContext context) => isTablet(context) ? 920 : double.infinity;

  static int gridColumns(BuildContext context, {int phone = 2, int tablet = 4}) =>
      isTablet(context) ? tablet : phone;

  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration motionDuration(
    BuildContext context, [
    Duration normal = const Duration(milliseconds: 280),
  ]) =>
      reduceMotion(context) ? Duration.zero : normal;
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
  static TextTheme _buildTextTheme(Color primary, Color muted) => TextTheme(
        displayLarge: TextStyle(color: primary, fontWeight: FontWeight.w900, letterSpacing: -0.6),
        displayMedium: TextStyle(color: primary, fontWeight: FontWeight.w900, letterSpacing: -0.4),
        headlineLarge: TextStyle(color: primary, fontWeight: FontWeight.w900, letterSpacing: -0.3),
        headlineMedium: TextStyle(color: primary, fontWeight: FontWeight.w800, letterSpacing: -0.2),
        titleLarge: TextStyle(color: primary, fontWeight: FontWeight.w800, letterSpacing: -0.1),
        titleMedium: TextStyle(color: primary, fontWeight: FontWeight.w700),
        titleSmall: TextStyle(color: primary, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: primary, fontWeight: FontWeight.w500, height: 1.4),
        bodyMedium: TextStyle(color: primary, fontWeight: FontWeight.w500, height: 1.4),
        bodySmall: TextStyle(color: muted, fontWeight: FontWeight.w500, height: 1.35),
        labelLarge: TextStyle(color: primary, fontWeight: FontWeight.w800),
        labelMedium: TextStyle(color: muted, fontWeight: FontWeight.w700),
        labelSmall: TextStyle(color: muted, fontWeight: FontWeight.w600),
      );

  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF2B0A0E),
      onPrimaryContainer: Color(0xFFFCA5A5),
      secondary: GrindColors.cyan,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFF072129),
      onSecondaryContainer: Color(0xFF67E8F9),
      tertiary: GrindColors.emerald,
      onTertiary: Colors.white,
      surface: GrindColors.darkSurface,
      onSurface: GrindColors.darkText,
      surfaceContainerLowest: GrindColors.darkBg,
      surfaceContainerLow: GrindColors.darkSurface,
      surfaceContainer: GrindColors.darkCard,
      surfaceContainerHigh: GrindColors.darkCardElevated,
      surfaceContainerHighest: Color(0xFF1B1E29),
      onSurfaceVariant: GrindColors.darkMuted,
      outline: GrindColors.darkBorderBright,
      outlineVariant: GrindColors.darkBorder,
      error: Color(0xFFEF4444),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: GrindColors.darkBg,
      canvasColor: GrindColors.darkSurface,
      textTheme: _buildTextTheme(GrindColors.darkText, GrindColors.darkMuted),
      iconTheme: const IconThemeData(color: GrindColors.darkText),
      appBarTheme: const AppBarTheme(
        backgroundColor: GrindColors.darkBg,
        foregroundColor: GrindColors.darkText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: GrindColors.darkText,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.darkCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.darkBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: GrindColors.darkCard,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          color: GrindColors.darkText,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
        contentTextStyle: const TextStyle(
          color: GrindColors.darkTextSecondary,
          fontSize: 14,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.hero),
          side: const BorderSide(color: GrindColors.darkBorderBright),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: GrindColors.darkCardElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: const TextStyle(color: GrindColors.darkText, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.darkBorderBright),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(GrindColors.darkCardElevated),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(GrindRadii.md),
              side: const BorderSide(color: GrindColors.darkBorderBright),
            ),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: GrindColors.darkCardElevated,
        selectedColor: GrindColors.red,
        disabledColor: GrindColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        labelStyle: const TextStyle(
          color: GrindColors.darkText,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
        side: const BorderSide(color: GrindColors.darkBorder),
        shape: const StadiumBorder(),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: GrindColors.darkText,
        unselectedLabelColor: GrindColors.darkMuted,
        indicatorColor: GrindColors.redBright,
        dividerColor: GrindColors.darkBorder,
        labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      listTileTheme: const ListTileThemeData(
        textColor: GrindColors.darkText,
        iconColor: GrindColors.darkMuted,
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: GrindColors.darkBg,
        surfaceTintColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : GrindColors.darkMuted),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? GrindColors.red : GrindColors.darkCardElevated),
        trackOutlineColor: const WidgetStatePropertyAll(GrindColors.darkBorderBright),
      ),
      checkboxTheme: CheckboxThemeData(
        side: const BorderSide(color: GrindColors.darkMuted, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: GrindColors.red,
        inactiveTrackColor: GrindColors.darkBorderBright,
        thumbColor: GrindColors.redBright,
        overlayColor: GrindColors.red.withValues(alpha: 0.16),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: GrindColors.red,
        linearTrackColor: GrindColors.darkBorder,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GrindColors.darkCardElevated,
        hintStyle: const TextStyle(color: GrindColors.darkMuted, fontSize: 14),
        labelStyle: const TextStyle(color: GrindColors.darkMuted, fontSize: 13),
        prefixIconColor: GrindColors.darkMuted,
        suffixIconColor: GrindColors.darkMuted,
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
          borderSide: const BorderSide(color: GrindColors.redBright, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: GrindColors.darkText,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: GrindColors.darkBorderBright),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: GrindColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: GrindColors.red.withValues(alpha: 0.2),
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
      dividerTheme: const DividerThemeData(color: GrindColors.darkBorder, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.darkCardElevated,
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          side: const BorderSide(color: GrindColors.darkBorderBright),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get lightTheme {
    const scheme = ColorScheme.light(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFFEE2E2),
      onPrimaryContainer: GrindColors.redDark,
      secondary: GrindColors.cyan,
      onSecondary: Colors.white,
      tertiary: GrindColors.emerald,
      onTertiary: Colors.white,
      surface: GrindColors.lightSurface,
      onSurface: GrindColors.lightText,
      surfaceContainerLowest: GrindColors.lightSurface,
      surfaceContainerLow: GrindColors.lightBg,
      surfaceContainer: GrindColors.lightCard,
      surfaceContainerHigh: GrindColors.lightCardElevated,
      surfaceContainerHighest: Color(0xFFE2E8F0),
      onSurfaceVariant: GrindColors.lightMuted,
      outline: GrindColors.lightBorder,
      outlineVariant: GrindColors.lightBorder,
      error: Color(0xFFDC2626),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      splashFactory: InkRipple.splashFactory,
      scaffoldBackgroundColor: GrindColors.lightBg,
      textTheme: _buildTextTheme(GrindColors.lightText, GrindColors.lightMuted),
      iconTheme: const IconThemeData(color: GrindColors.lightText),
      appBarTheme: const AppBarTheme(
        backgroundColor: GrindColors.lightSurface,
        foregroundColor: GrindColors.lightText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: GrindColors.lightText,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.lightCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.lightBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: GrindColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.hero),
          side: const BorderSide(color: GrindColors.lightBorder),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: GrindColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.lightBorder),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: GrindColors.lightCardElevated,
        selectedColor: GrindColors.red,
        surfaceTintColor: Colors.transparent,
        labelStyle: const TextStyle(
          color: GrindColors.lightText,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
        side: const BorderSide(color: GrindColors.lightBorder),
        shape: const StadiumBorder(),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: GrindColors.lightText,
        unselectedLabelColor: GrindColors.lightMuted,
        indicatorColor: GrindColors.red,
        dividerColor: GrindColors.lightBorder,
        labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: GrindColors.lightBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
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
      dividerTheme: const DividerThemeData(color: GrindColors.lightBorder, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.lightText,
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(GrindRadii.md)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

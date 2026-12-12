import 'package:flutter/material.dart';

/// Core athlete-first color palette for GRIND-X (Obsidian Dark & Studio Light).
class GrindColors {
  // High-energy accents
  static const Color red = Color(0xFFE23B2E);
  static const Color redBright = Color(0xFFFF674F);
  static const Color redDark = Color(0xFFB32317);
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
  static const Color darkSurface = Color(0xFF0A0A0A);
  static const Color darkCard = Color(0xFF1A1A1A);
  static const Color darkCardElevated = Color(0xFF242424);
  static const Color darkBorder = Color(0xFF262626);
  static const Color darkBorderBright = Color(0xFF363636);
  static const Color darkText = Color(0xFFFFFFFF);
  static const Color darkMuted = Color(0xFF9A9A9A);
  static const Color darkTextSecondary = Color(0xFFD9D9D9);
  static const Color darkHeroCrimson = Color(0xFF310F09);
  static const Color darkHeroSlate = Color(0xFF111010);
  static const Color darkHeroCyan = Color(0xFF102126);
  static const Color darkDrawerBg = Color(0xFF000000);
  static const Color darkDrawerCard = Color(0xFF191717);
  static const Color darkDrawerBorder = Color(0xFF2A2625);
  static const Color darkDrawerActive = Color(0xFF321611);
  static const Color darkDrawerIcon = Color(0xFF262221);
  static const Color darkDrawerQuote = Color(0xFF171513);
  static const Color darkSurfaceDeep = Color(0xFF0D0C0C);

  // Studio crisp light palette
  static const Color lightBg = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF1F0EE);
  static const Color lightCardElevated = Color(0xFFE6E4E1);
  static const Color lightBorder = Color(0xFFE2E0DD);
  static const Color lightText = Color(0xFF111111);
  static const Color lightMuted = Color(0xFF6B6966);
  static const Color lightHeroSlate = Color(0xFF231F1D);
  static const Color lightHeroCyan = Color(0xFFEBF2F1);

  // High-contrast light-mode semantic text accents (WCAG AA on light surfaces)
  static const Color cyanDeep = Color(0xFF0E7490);
  static const Color emeraldDeep = Color(0xFF047857);

  /// Signature ember gradient used for primary actions, progress and hero accents.
  static const LinearGradient ember = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6A4D), Color(0xFFD73523), Color(0xFFA81D12)],
  );

  /// Soft layered elevation for cards in both themes.
  static List<BoxShadow> cardShadow(BuildContext context, {Color? glow}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.45 : 0.06),
        blurRadius: dark ? 22 : 18,
        offset: const Offset(0, 8),
      ),
      if (glow != null)
        BoxShadow(
          color: glow.withValues(alpha: dark ? 0.16 : 0.10),
          blurRadius: 26,
          spreadRadius: -4,
          offset: const Offset(0, 10),
        ),
    ];
  }

  static Color actionOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkText : lightText;

  static Color onActionOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? lightText
          : lightSurface;

  static Color bgOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBg : lightBg;

  static Color surfaceOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSurface
          : lightSurface;

  static Color cardOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCard : lightCard;

  static Color cardElevatedOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkCardElevated
          : lightCardElevated;

  static Color borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBorder
          : lightBorder;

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
  static const double card = 14;
  static const double panel = 18;
  static const double hero = 24;
  static const double pill = 999;
}

/// Responsive layout & motion helpers ensuring clean phone & tablet proportions without overflow.
class GrindLayout {
  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 600;

  static bool isWideTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 920;

  static double gutter(BuildContext context) => isTablet(context) ? 24 : 16;

  static double maxContentWidth(BuildContext context) =>
      isTablet(context) ? 920 : double.infinity;

  static int gridColumns(BuildContext context,
          {int phone = 2, int tablet = 4}) =>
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

  static TextStyle heroDisplay(BuildContext context, {Color? color}) =>
      TextStyle(
        fontSize: 38,
        fontWeight: FontWeight.w900,
        letterSpacing: -1.5,
        height: 1.12,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle pageTitle(BuildContext context, {Color? color}) => TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.9,
        height: 1.2,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle sectionTitle(BuildContext context, {Color? color}) =>
      TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle eyebrow(Color color) => TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Roboto Mono', 'Menlo', 'Courier'],
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: color,
      );

  static TextStyle metric(BuildContext context,
          {double size = 22, Color? color}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        height: 1.1,
        letterSpacing: -0.3,
        fontFeatures: tabular,
        color: color ?? GrindColors.textOf(context),
      );

  static TextStyle body(BuildContext context,
          {double size = 14, Color? color}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: color ?? GrindColors.textOf(context),
      );

  /// Monospaced metadata line ("4 exercises | 52 min") under titles and metrics.
  static TextStyle mono(BuildContext context,
          {double size = 11.5,
          Color? color,
          FontWeight weight = FontWeight.w500}) =>
      TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Roboto Mono', 'Menlo', 'Courier'],
        fontSize: size,
        fontWeight: weight,
        height: 1.35,
        letterSpacing: 0.2,
        fontFeatures: tabular,
        color: color ?? GrindColors.mutedOf(context),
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
        displayLarge: TextStyle(
            color: primary, fontWeight: FontWeight.w900, letterSpacing: -0.6),
        displayMedium: TextStyle(
            color: primary, fontWeight: FontWeight.w900, letterSpacing: -0.4),
        headlineLarge: TextStyle(
            color: primary, fontWeight: FontWeight.w900, letterSpacing: -0.3),
        headlineMedium: TextStyle(
            color: primary, fontWeight: FontWeight.w800, letterSpacing: -0.2),
        titleLarge: TextStyle(
            color: primary, fontWeight: FontWeight.w800, letterSpacing: -0.1),
        titleMedium: TextStyle(color: primary, fontWeight: FontWeight.w700),
        titleSmall: TextStyle(color: primary, fontWeight: FontWeight.w700),
        bodyLarge:
            TextStyle(color: primary, fontWeight: FontWeight.w500, height: 1.4),
        bodyMedium:
            TextStyle(color: primary, fontWeight: FontWeight.w500, height: 1.4),
        bodySmall:
            TextStyle(color: muted, fontWeight: FontWeight.w500, height: 1.35),
        labelLarge: TextStyle(color: primary, fontWeight: FontWeight.w800),
        labelMedium: TextStyle(color: muted, fontWeight: FontWeight.w700),
        labelSmall: TextStyle(color: muted, fontWeight: FontWeight.w600),
      );

  static final _textButtonTheme = TextButtonThemeData(
    style: TextButton.styleFrom(
      minimumSize: const Size(48, 44),
      textStyle: const TextStyle(
        fontFamily: 'Inter',
        fontWeight: FontWeight.w700,
        fontSize: 13.5,
      ),
    ),
  );

  // Built once: recreating ThemeData on every app rebuild is expensive.
  static final ThemeData darkTheme = _buildDarkTheme();
  static final ThemeData lightTheme = _buildLightTheme();

  static DatePickerThemeData _datePickerTheme(bool dark) {
    final text = dark ? GrindColors.darkText : GrindColors.lightText;
    final muted = dark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final bg = dark ? GrindColors.darkBg : GrindColors.lightSurface;
    final surface = dark ? GrindColors.darkSurface : GrindColors.lightSurface;
    const headline = TextStyle(
        fontFamily: 'Inter', fontSize: 28, fontWeight: FontWeight.w800);
    return DatePickerThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: surface,
      headerForegroundColor: text,
      headerHeadlineStyle: headline,
      headerHelpStyle: const TextStyle(
          fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700),
      rangePickerBackgroundColor: bg,
      rangePickerSurfaceTintColor: Colors.transparent,
      rangePickerHeaderBackgroundColor: bg,
      rangePickerHeaderForegroundColor: text,
      rangePickerHeaderHeadlineStyle: headline,
      rangePickerHeaderHelpStyle: const TextStyle(
          fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700),
      rangeSelectionBackgroundColor:
          GrindColors.red.withValues(alpha: dark ? .28 : .16),
      rangeSelectionOverlayColor: WidgetStatePropertyAll(
          GrindColors.red.withValues(alpha: .12)),
      weekdayStyle: TextStyle(
          fontFamily: 'Inter', fontWeight: FontWeight.w700, color: muted),
      dayStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.white;
        if (states.contains(WidgetState.disabled)) {
          return muted.withValues(alpha: .45);
        }
        return text;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? GrindColors.red : null),
      todayForegroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? Colors.white
              : GrindColors.red),
      todayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? GrindColors.red : null),
      todayBorder: const BorderSide(color: GrindColors.red, width: 1.4),
      yearForegroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? Colors.white : text),
      yearBackgroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? GrindColors.red : null),
      dividerColor: dark ? GrindColors.darkBorder : GrindColors.lightBorder,
      confirmButtonStyle: TextButton.styleFrom(
          foregroundColor: GrindColors.red,
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w800, fontSize: 15)),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: text),
    );
  }

  static ThemeData _buildDarkTheme() {
    const scheme = ColorScheme.dark(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF2B0A0E),
      onPrimaryContainer: Color(0xFFFCA5A5),
      secondary: GrindColors.darkMuted,
      onSecondary: GrindColors.lightText,
      secondaryContainer: GrindColors.darkText,
      onSecondaryContainer: GrindColors.lightText,
      tertiary: GrindColors.emerald,
      onTertiary: Colors.white,
      surface: GrindColors.darkSurface,
      onSurface: GrindColors.darkText,
      surfaceContainerLowest: GrindColors.darkBg,
      surfaceContainerLow: GrindColors.darkSurface,
      surfaceContainer: GrindColors.darkCard,
      surfaceContainerHigh: GrindColors.darkCardElevated,
      surfaceContainerHighest: GrindColors.darkBorderBright,
      onSurfaceVariant: GrindColors.darkMuted,
      outline: GrindColors.darkBorderBright,
      outlineVariant: GrindColors.darkBorder,
      error: Color(0xFFEF4444),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      brightness: Brightness.dark,
      colorScheme: scheme,
      datePickerTheme: _datePickerTheme(true),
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
          fontSize: 22,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w800,
          letterSpacing: -0.55,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.darkCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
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
        textStyle: const TextStyle(
            color: GrindColors.darkText, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          side: const BorderSide(color: GrindColors.darkBorderBright),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor:
              const WidgetStatePropertyAll(GrindColors.darkCardElevated),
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
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
        side: const BorderSide(color: GrindColors.darkBorder),
        shape: const StadiumBorder(),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: GrindColors.darkText,
        unselectedLabelColor: GrindColors.darkMuted,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: GrindColors.darkCardElevated,
          borderRadius: BorderRadius.all(Radius.circular(999)),
        ),
        splashBorderRadius: BorderRadius.all(Radius.circular(999)),
        dividerColor: Colors.transparent,
        labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle:
            TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
            s.contains(WidgetState.selected)
                ? Colors.white
                : GrindColors.darkMuted),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? GrindColors.red
                : GrindColors.darkCardElevated),
        trackOutlineColor:
            const WidgetStatePropertyAll(GrindColors.darkBorderBright),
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
        linearMinHeight: 6,
        borderRadius: BorderRadius.all(Radius.circular(99)),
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
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide:
              const BorderSide(color: GrindColors.redBright, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: GrindColors.darkText,
          foregroundColor: GrindColors.lightText,
          minimumSize: const Size(48, 52),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w800,
              fontSize: 15,
              letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: GrindColors.darkText,
          minimumSize: const Size(48, 52),
          side: const BorderSide(color: GrindColors.darkBorderBright),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? GrindColors.darkCardElevated : GrindColors.darkCard),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? GrindColors.darkText : GrindColors.darkMuted),
          side: const WidgetStatePropertyAll(
              BorderSide(color: GrindColors.darkCard, width: 3)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: const WidgetStatePropertyAll(TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
      textButtonTheme: _textButtonTheme,
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: GrindColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: GrindColors.darkCardElevated,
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
            color: selected ? GrindColors.darkText : GrindColors.darkMuted,
            size: 22,
          );
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: GrindColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(GrindRadii.hero)),
        ),
      ),
      dividerColor: GrindColors.darkBorder,
      dividerTheme:
          const DividerThemeData(color: GrindColors.darkBorder, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.darkCardElevated,
        contentTextStyle:
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          side: const BorderSide(color: GrindColors.darkBorderBright),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData _buildLightTheme() {
    const scheme = ColorScheme.light(
      primary: GrindColors.red,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFFEE2E2),
      onPrimaryContainer: GrindColors.redDark,
      secondary: GrindColors.lightMuted,
      onSecondary: GrindColors.lightSurface,
      secondaryContainer: GrindColors.lightText,
      onSecondaryContainer: GrindColors.lightSurface,
      tertiary: GrindColors.emerald,
      onTertiary: Colors.white,
      surface: GrindColors.lightSurface,
      onSurface: GrindColors.lightText,
      surfaceContainerLowest: GrindColors.lightSurface,
      surfaceContainerLow: GrindColors.lightBg,
      surfaceContainer: GrindColors.lightCard,
      surfaceContainerHigh: GrindColors.lightCardElevated,
      surfaceContainerHighest: GrindColors.lightCardElevated,
      onSurfaceVariant: GrindColors.lightMuted,
      outline: GrindColors.lightBorder,
      outlineVariant: GrindColors.lightBorder,
      error: Color(0xFFDC2626),
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      brightness: Brightness.light,
      colorScheme: scheme,
      datePickerTheme: _datePickerTheme(false),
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
          fontSize: 22,
          fontFamily: 'Inter',
          fontWeight: FontWeight.w800,
          letterSpacing: -0.55,
        ),
      ),
      cardTheme: CardThemeData(
        color: GrindColors.lightCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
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
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
        side: const BorderSide(color: GrindColors.lightBorder),
        shape: const StadiumBorder(),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: GrindColors.lightText,
        unselectedLabelColor: GrindColors.lightMuted,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: GrindColors.lightCard,
          borderRadius: BorderRadius.all(Radius.circular(999)),
        ),
        splashBorderRadius: BorderRadius.all(Radius.circular(999)),
        dividerColor: Colors.transparent,
        labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        unselectedLabelStyle:
            TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: GrindColors.lightCardElevated,
        hintStyle: const TextStyle(color: GrindColors.lightMuted, fontSize: 14),
        labelStyle:
            const TextStyle(color: GrindColors.lightMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(GrindRadii.md),
          borderSide: const BorderSide(color: GrindColors.red, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: GrindColors.lightText,
          foregroundColor: GrindColors.lightSurface,
          minimumSize: const Size(48, 52),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w800,
              fontSize: 15,
              letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          side: const BorderSide(color: GrindColors.lightBorder),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? GrindColors.lightSurface : GrindColors.lightCard),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected) ? GrindColors.lightText : GrindColors.lightMuted),
          side: const WidgetStatePropertyAll(
              BorderSide(color: GrindColors.lightCard, width: 3)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: const WidgetStatePropertyAll(TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
      textButtonTheme: _textButtonTheme,
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: GrindColors.red,
        linearTrackColor: GrindColors.lightBorder,
        linearMinHeight: 6,
        borderRadius: BorderRadius.all(Radius.circular(99)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: GrindColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: GrindColors.lightCardElevated,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? GrindColors.lightText : GrindColors.lightMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? GrindColors.lightText : GrindColors.lightMuted,
            size: 22,
          );
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: GrindColors.lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(GrindRadii.hero)),
        ),
      ),
      dividerColor: GrindColors.lightBorder,
      dividerTheme:
          const DividerThemeData(color: GrindColors.lightBorder, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GrindColors.lightText,
        contentTextStyle:
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GrindRadii.md)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:animations/animations.dart'
    show SharedAxisTransition, SharedAxisTransitionType;

@immutable
class GrindGlassTheme extends ThemeExtension<GrindGlassTheme> {
  const GrindGlassTheme({this.reduceTransparency = false});
  static const lightOpacity = .89;
  static const darkOpacity = .90;
  static const darkAmbientOpacity = .73;
  static const darkGlassGlow = Color(0xFFDE4A37);
  static const blurSigma = 20.0;
  static const lightGlassBase = Color(0xFFFAF9F7);
  static const darkGlassBase = Color(0xFF0C0C0C);
  final bool reduceTransparency;

  @override
  GrindGlassTheme copyWith({bool? reduceTransparency}) => GrindGlassTheme(
      reduceTransparency: reduceTransparency ?? this.reduceTransparency);

  @override
  GrindGlassTheme lerp(GrindGlassTheme? other, double t) =>
      t < .5 ? this : other ?? this;
}

/// Core athlete-first color palette for GRIND-X (Obsidian Dark & Studio Light).
class GrindColors {
  static const red = Color(0xFFD03323);
  static const redBright = Color(0xFFFF7563);
  static const redDark = Color(0xFFA62A1E);
  static const lightAccentTint = Color(0xFFF9E8E6);
  static const darkAccentTint = Color(0xFF2E1411);
  static const darkEmberCorner = Color(0xFF261310);

  static const darkBg = Color(0xFF0C0C0C);
  static const darkSurface = Color(0xFF1C1B1A);
  static const darkCard = Color(0xFF171616);
  static const darkCardElevated = Color(0xFF232221);
  static const darkBorder = Color(0x14FFFFFF);
  static const darkBorderBright = Color(0xFF494644);
  static const darkText = Color(0xFFF7F7F7);
  static const darkMuted = Color(0xFFA6A29D);
  static const darkTextSecondary = Color(0xFFD9D6D2);
  static const darkSurfaceDeep = darkBg;

  static const lightBg = Color(0xFFFAF9F7);
  static const lightSurface = Colors.white;
  static const lightCard = Color(0xFFEFECE8);
  static const lightCardElevated = Color(0xFFE5E1DC);
  static const lightBorder = Color(0xFFD9D4CE);
  static const lightText = Color(0xFF111111);
  static const lightMuted = Color(0xFF615D58);
  static const neutralMark = Color(0xFF77736D);

  static const lightDelta = Color(0xFF216853);
  static const darkDelta = Color(0xFF65B99E);

  static Color fuelFatOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFDDB26C)
          : const Color(0xFFA66A1C);

  static Color deltaOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkDelta : lightDelta;

  static Color accentTintOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkAccentTint
          : lightAccentTint;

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
  static const double card = 18;
  static const double panel = 18;
  static const double hero = 28;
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
        fontFamily: 'Inter',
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

  /// Tabular metadata line ("4 exercises | 52 min") under titles and metrics.
  static TextStyle mono(BuildContext context,
          {double size = 11.5,
          Color? color,
          FontWeight weight = FontWeight.w500}) =>
      TextStyle(
        fontFamily: 'Inter',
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

class _GrindPageTransition extends PageTransitionsBuilder {
  const _GrindPageTransition();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    // iOS keeps the native slide because it carries the swipe-back gesture.
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return const CupertinoPageTransitionsBuilder().buildTransitions(
          route, context, animation, secondaryAnimation, child);
    }
    // Everywhere else: one shared-axis slide and fade for every screen.
    return SharedAxisTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      transitionType: SharedAxisTransitionType.horizontal,
      fillColor: Colors.transparent,
      child: child,
    );
  }
}

const _grindPageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: _GrindPageTransition(),
  TargetPlatform.iOS: _GrindPageTransition(),
  TargetPlatform.macOS: _GrindPageTransition(),
  TargetPlatform.linux: _GrindPageTransition(),
  TargetPlatform.windows: _GrindPageTransition(),
  TargetPlatform.fuchsia: _GrindPageTransition(),
});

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

  static TextButtonThemeData _textButtonTheme(Color foreground) =>
      TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          minimumSize: const Size(48, 48),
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
      rangeSelectionOverlayColor:
          WidgetStatePropertyAll(GrindColors.red.withValues(alpha: .12)),
      weekdayStyle: TextStyle(
          fontFamily: 'Inter', fontWeight: FontWeight.w700, color: muted),
      dayStyle:
          const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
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
      primaryContainer: GrindColors.darkAccentTint,
      onPrimaryContainer: GrindColors.redBright,
      secondary: GrindColors.darkMuted,
      onSecondary: GrindColors.lightText,
      secondaryContainer: GrindColors.darkText,
      onSecondaryContainer: GrindColors.lightText,
      tertiary: GrindColors.darkMuted,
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
      error: GrindColors.redBright,
      onError: GrindColors.lightText,
    );

    return ThemeData(
      pageTransitionsTheme: _grindPageTransitions,
      materialTapTargetSize: MaterialTapTargetSize.padded,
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
          minimumSize: const Size(48, 48),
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
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: GrindColors.darkBorderBright),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? GrindColors.darkCardElevated
                  : GrindColors.darkCard),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? GrindColors.darkText
                  : GrindColors.darkMuted),
          side: const WidgetStatePropertyAll(
              BorderSide(color: GrindColors.darkCard, width: 3)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: const WidgetStatePropertyAll(TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
      textButtonTheme: _textButtonTheme(GrindColors.darkText),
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
      primaryContainer: GrindColors.lightAccentTint,
      onPrimaryContainer: GrindColors.redDark,
      secondary: GrindColors.lightMuted,
      onSecondary: GrindColors.lightSurface,
      secondaryContainer: GrindColors.lightText,
      onSecondaryContainer: GrindColors.lightSurface,
      tertiary: GrindColors.lightMuted,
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
      error: GrindColors.redDark,
      onError: Colors.white,
    );

    return ThemeData(
      pageTransitionsTheme: _grindPageTransitions,
      materialTapTargetSize: MaterialTapTargetSize.padded,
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
        backgroundColor: GrindColors.lightBg,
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
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? GrindColors.red
                : GrindColors.lightCardElevated),
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? Colors.white
                : GrindColors.lightMuted),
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
          minimumSize: const Size(48, 48),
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
          foregroundColor: GrindColors.lightText,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: GrindColors.lightBorder),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? GrindColors.lightSurface
                  : GrindColors.lightCard),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? GrindColors.lightText
                  : GrindColors.lightMuted),
          side: const WidgetStatePropertyAll(
              BorderSide(color: GrindColors.lightCard, width: 3)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: const WidgetStatePropertyAll(TextStyle(
              fontFamily: 'Inter', fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
      textButtonTheme: _textButtonTheme(GrindColors.lightText),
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

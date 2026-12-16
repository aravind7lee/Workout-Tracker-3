import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWebNoWebWorker;

import 'screens/splash_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // sqflite has no web backend; use the wasm one (web only).
  if (kIsWeb) databaseFactory = databaseFactoryFfiWebNoWebWorker;
  // Keep decoded photos/avatars around so screens don't re-decode them.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 160 << 20;
  runApp(const GrindXApp());
}

/// Same physics on every platform: iOS-style bouncing feels smoother on
/// Android too, and avoids the stretch overscroll repainting whole lists.
class _GrindScrollBehavior extends MaterialScrollBehavior {
  const _GrindScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}

class GrindXApp extends StatefulWidget {
  const GrindXApp({super.key});

  @override
  State<GrindXApp> createState() => _GrindXAppState();
}

class _GrindXAppState extends State<GrindXApp> with WidgetsBindingObserver {
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appState = AppState();
    _appState.bootstrap();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_appState.handleAppResumed());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(_appState.handleAppPaused());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: _appState,
      // Rebuild the app shell only when theme or clock format change, not on
      // every state update.
      child: Selector<AppState, (ThemeMode, bool, bool, bool?)>(
        selector: (_, state) => (
          state.themeMode,
          state.settings.timeFormat == '24h',
          state.reduceTransparency,
          state.reduceMotionOverride,
        ),
        builder: (context, prefs, _) {
          return MaterialApp(
            title: 'GRIND-X Workout Tracker',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme.copyWith(
                extensions: [GrindGlassTheme(reduceTransparency: prefs.$3)]),
            darkTheme: AppTheme.darkTheme.copyWith(
                extensions: [GrindGlassTheme(reduceTransparency: prefs.$3)]),
            themeMode: prefs.$1,
            scrollBehavior: const _GrindScrollBehavior(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                alwaysUse24HourFormat: prefs.$2,
                // Settings › Reduce motion can override the system choice.
                disableAnimations:
                    prefs.$4 ?? MediaQuery.of(context).disableAnimations,
              ),
              child: child ?? const SizedBox.shrink(),
            ),
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}

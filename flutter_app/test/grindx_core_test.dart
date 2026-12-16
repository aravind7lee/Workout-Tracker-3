import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/activity_history_screen.dart';
import 'package:grindx_app/screens/analytics_profile_screen.dart';
import 'package:grindx_app/screens/auth_screen.dart';
import 'package:grindx_app/screens/body_fat_guide_screen.dart';
import 'package:grindx_app/screens/cardio_steps_screen.dart';
import 'package:grindx_app/screens/explore_extras_screens.dart';
import 'package:grindx_app/screens/fitness_hub_screens.dart';
import 'package:grindx_app/screens/form_check_screen.dart';
import 'package:grindx_app/screens/home_dashboard_screen.dart';
import 'package:grindx_app/screens/library_screen.dart';
import 'package:grindx_app/screens/main_shell.dart';
import 'package:grindx_app/screens/splash_screen.dart';
import 'package:grindx_app/screens/my_profile_screen.dart';
import 'package:grindx_app/screens/nutrition_screen.dart';
import 'package:grindx_app/screens/onboarding_screen.dart';
import 'package:grindx_app/screens/plans_splits_screen.dart';
import 'package:grindx_app/screens/pr_celebration_screen.dart';
import 'package:grindx_app/screens/privacy_legal_screen.dart';
import 'package:grindx_app/screens/profile_settings_screen.dart';
import 'package:grindx_app/screens/progress_tools_screens.dart';
import 'package:grindx_app/screens/workouts_history_details_screen.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/services/fcm_service.dart';
import 'package:grindx_app/services/step_tracker_service.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/grindx_widgets.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Body fat guide is reachable from the menu and Home',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _SignedInAppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        home: const MainShell(),
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(BodyFatGuideScreen.title).hitTestable());
    await tester.pumpAndSettle();
    expect(find.byType(BodyFatGuideScreen), findsOneWidget);
    expect(find.text('45% example'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('40% example'), findsOneWidget);
    for (final percent in [30, 20, 15, 12, 10, 8, 5]) {
      await tester.tap(find.byTooltip('Next example'));
      await tester.pumpAndSettle();
      expect(find.text('$percent% example'), findsOneWidget);
    }
    expect(
        tester
            .widget<IconButton>(find.byWidgetPredicate((widget) =>
                widget is IconButton && widget.tooltip == 'Next example'))
            .onPressed,
        isNull);
    await tester.tap(find.byTooltip('Previous example'));
    await tester.pumpAndSettle();
    expect(find.text('8% example'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final shortcut = find.text(BodyFatGuideScreen.title);
    await tester.scrollUntilVisible(shortcut, 240,
        scrollable: find
            .descendant(
                of: find.byType(HomeDashboardScreen),
                matching: find.byType(Scrollable))
            .first);
    await Scrollable.ensureVisible(tester.element(shortcut), alignment: .55);
    await tester.pumpAndSettle();
    expect(shortcut.hitTestable(), findsOneWidget);
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(find.byType(BodyFatGuideScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('Barbell plate breakdown is greedy per side for kg and lb', () {
    expect(GrindBarbell.platesPerSide(20), isEmpty);
    expect(GrindBarbell.platesPerSide(100), [25.0, 15.0]);
    expect(GrindBarbell.platesPerSide(62.5), [20.0, 1.25]);
    expect(GrindBarbell.platesPerSide(225, isImperial: true), [45.0, 45.0]);
    expect(GrindBarbell.platesPerSide(135, isImperial: true), [45.0]);
  });

  test('Epley 1RM estimate', () {
    expect(estimateOneRepMax(100, 1), 100);
    expect(estimateOneRepMax(80, 10), closeTo(106.67, 0.01));
  });

  testWidgets('1RM calculator and records screens render', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = AppState();
    addTearDown(state.dispose);
    for (final screen in [const OneRepMaxScreen(), const RecordsScreen()]) {
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: AppTheme.darkTheme, home: screen),
      ));
      await tester.pump();
    }
    expect(find.text('No records yet'), findsOneWidget);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
          theme: AppTheme.lightTheme, home: const OneRepMaxScreen()),
    ));
    expect(find.text('ESTIMATED 1RM'), findsOneWidget);
    expect(find.text('101'), findsNothing);
    expect(find.text('101.3'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets(
        'Workout complete and form check screens render in ${dark ? 'dark' : 'light'} mode',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final state = AppState();
      addTearDown(state.dispose);
      Widget host(Widget child) => ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: child,
            ),
          );

      await tester.pumpWidget(host(WorkoutCompleteScreen(
        session: WorkoutSessionRecord(
          localId: 'w1',
          title: 'Push Day A',
          durationMinutes: 58,
          calories: 410,
          totalVolume: 14200,
          exercises: const [],
          completedAt: DateTime(2026, 11, 24),
        ),
        completedSets: 18,
        streakDays: 5,
        isCloudSynced: false,
        isCloudUser: false,
        unlockedPrs: [
          PersonalRecord(
            exerciseName: 'Barbell Bench Press',
            maxWeight: 100,
            maxReps: 5,
            achievedAt: DateTime(2026, 11, 24),
          ),
        ],
      )));
      await tester.pump();
      expect(find.text('Workout complete'), findsOneWidget);
      expect(find.text('58 min'), findsOneWidget);
      expect(find.text('14.2k kg'), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
      expect(find.text('NEW PR'), findsOneWidget);
      expect(find.byType(GrindBarbell), findsOneWidget);
      expect(find.text('Share summary'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(host(const FormCheckScreen(
        exercise: ExerciseItem(
          id: 'bench',
          name: 'Barbell Bench Press',
          muscleGroup: 'Chest',
          muscleKey: 'chest',
          sets: '4x6',
          type: 'Strength',
          difficulty: 'Intermediate',
          equipment: 'Barbell',
          videoUrl: '',
          formTips: ['Pin shoulder blades back', 'Touch the lower chest'],
          commonMistakes: ['Flaring elbows'],
          breathingTip: 'Inhale on the way down',
          restPeriodTip: '',
        ),
        setLabel: 'SET 2 OF 4',
      )));
      await tester.pump();
      expect(find.text('Form check'), findsOneWidget);
      expect(find.text('Coach cues'), findsOneWidget);
      expect(find.text('Pin shoulder blades back'), findsOneWidget);
      expect(find.text('Flaring elbows'), findsOneWidget);
      expect(find.text('No sets logged for this lift yet'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(host(PrCelebrationScreen(
        record: PersonalRecord(
          exerciseName: 'Barbell Bench Press',
          maxWeight: 102.5,
          maxReps: 3,
          achievedAt: DateTime(2026, 11, 24),
        ),
        previousWeight: 100,
      )));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('NEW PERSONAL RECORD'), findsOneWidget);
      expect(find.text('+2.5 kg over your last PR'), findsOneWidget);
      expect(find.text('25 + 15 + 1.25 PER SIDE'), findsOneWidget);
      expect(find.text('Share PR'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Light and dark theme transitions keep controls usable',
      (tester) async {
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (context, selected, _) => MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: selected,
          home: Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => mode.value = ThemeMode.dark,
                child: const Text('Switch theme'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Switch theme'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(TextButton))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('Nutrition is reachable from the five-tab navigation',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _SignedInAppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: AppTheme.darkTheme, home: const MainShell()),
    ));
    final nutrition = find.text('Nutrition').hitTestable();
    expect(nutrition, findsOneWidget);
    await tester.tap(nutrition);
    await tester.pump();
    expect(find.byType(NutritionScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, dark, scale) in [
    (const Size(320, 700), false, 1.7),
    (const Size(430, 910), true, 1.0),
    (const Size(1024, 768), true, 1.5),
    (const Size(1024, 768), false, 1.0),
  ]) {
    testWidgets('Redesigned screens stay reachable at $size, dark=$dark',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final state = _SignedInAppState();
      addTearDown(state.dispose);

      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(bottom: 24),
              viewPadding: const EdgeInsets.only(bottom: 24),
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: const MainShell(),
        ),
      ));
      await tester.pumpAndSettle();

      final usesRail = size.width >= 920;
      final shell = find.byType(MainShell);
      final scaffold = tester.widget<Scaffold>(
        find.descendant(of: shell, matching: find.byType(Scaffold)).first,
      );
      expect(scaffold.extendBody, isTrue);
      final nav = usesRail
          ? find.byType(NavigationRail)
          : find.byWidget(scaffold.bottomNavigationBar!);
      final scrollLimit = usesRail ? size.height : tester.getTopLeft(nav).dy;

      Future<void> showLast(Type screen, Finder last) async {
        final scrollable = find
            .descendant(
              of: find.byType(screen),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(last, 220, scrollable: scrollable);
        final position = tester.state<ScrollableState>(scrollable).position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        final pageHasNav = find.byType(MainShell).evaluate().isNotEmpty;
        expect(tester.getBottomRight(last).dy,
            lessThan(pageHasNav ? scrollLimit : size.height - 24));
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      if (!usesRail) {
        final home = find.byType(HomeDashboardScreen);
        final list = find.descendant(of: home, matching: find.byType(ListView));
        expect(tester.getBottomRight(list).dy, size.height);
        final progress = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Progress',
        );
        // Exercise the center destination inside the flat floating dock.
        await tester
            .tapAt(tester.getRect(progress).topCenter + const Offset(0, 6));
        await tester.pumpAndSettle();
        expect(find.byType(AnalyticsProfileScreen), findsOneWidget);
        await tester.tap(find.text('Home').hitTestable());
        await tester.pumpAndSettle();
      }

      await showLast(HomeDashboardScreen, find.text('No workouts logged yet'));
      await tester.tap(find.text('Nutrition').hitTestable().last);
      await tester.pumpAndSettle();
      await showLast(
          NutritionScreen, find.byKey(const ValueKey('nutrition-quick-add')));

      await tester.tap(find.text('Profile').hitTestable().last);
      await tester.pumpAndSettle();
      await showLast(MyProfileScreen, find.text('Delete account'));
      final profileSettings = find.text('App Settings & Notifications');
      await tester.scrollUntilVisible(
        profileSettings,
        -140,
        scrollable: find
            .descendant(
              of: find.byType(MyProfileScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(tester.element(profileSettings),
          alignment: .4);
      await tester.pumpAndSettle();
      expect(profileSettings.hitTestable(), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      if (size.width == 320) {
        await tester.tap(find.text('Edit profile'));
        await tester.pumpAndSettle();
        final name = find.byWidgetPredicate(
          (widget) =>
              widget is TextFormField &&
              widget.controller?.text == state.currentUser.name,
        );
        final settingsScroll = find
            .descendant(
              of: find.byType(AppSettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(name, 120, scrollable: settingsScroll);
        await tester.enterText(name, 'Athlete');
        tester.view.viewInsets = FakeViewPadding(
          bottom: 260 * tester.view.devicePixelRatio,
        );
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        final editedName = find.byWidgetPredicate(
          (widget) =>
              widget is EditableText && widget.controller.text == 'Athlete',
        );
        expect(editedName.hitTestable(), findsOneWidget);
        FocusManager.instance.primaryFocus?.unfocus();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Sync and account data'));
      await tester.pumpAndSettle();
      await showLast(AppSettingsScreen,
          find.text('Privacy Policy, Safety & Health Notice'));
      expect(find.text('Delete account'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await showLast(AppSettingsScreen, find.text('Delete account'));

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Activity calendar'));
      await tester.pumpAndSettle();

      void checkSelected(String label) {
        final text = find.text(label);
        final ink = tester.widget<Ink>(
          find.ancestor(of: text, matching: find.byType(Ink)).first,
        );
        final background = (ink.decoration! as BoxDecoration).color!;
        final foreground = tester.widget<Text>(text).style!.color!;
        final lighter = dark ? background : foreground;
        final darker = dark ? foreground : background;
        expect(
          (lighter.computeLuminance() + .05) /
              (darker.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
        );
        expect(
            find
                .ancestor(of: text, matching: find.byType(Ink))
                .first
                .hitTestable(),
            findsOneWidget);
      }

      checkSelected('Day');
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      checkSelected('Week');
      await showLast(ActivityHistoryScreen, find.text('Body weight'));
      final historyScroll = find.descendant(
        of: find.byType(ActivityHistoryScreen),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
        ),
      );
      tester.state<ScrollableState>(historyScroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      final activityFilter = find.descendant(
        of: find.byType(ActivityHistoryScreen),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              axisDirectionToAxis(widget.axisDirection) == Axis.horizontal,
        ),
      );
      final workouts = find.text('Workouts');
      await tester.scrollUntilVisible(workouts, 120,
          scrollable: activityFilter);
      await tester.pumpAndSettle();
      await tester.tap(workouts.hitTestable());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Nothing logged'), 140,
          scrollable: historyScroll);
      expect(find.text('Nothing logged').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Splash routes once with reduced motion enabled', (tester) async {
    final state = _InitializedAppState();
    addTearDown(state.dispose);
    var finishes = 0;
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: SplashScreen(onFinished: () => finishes++),
      ),
    ));
    await tester.pump();
    expect(finishes, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(finishes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Searching for a cardio sport updates the idle recorder',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
          theme: AppTheme.lightTheme, home: const CardioStepsScreen()),
    ));
    await tester.tap(find.text('More sports'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cycle');
    await tester.pump();
    expect(find.text('No matching sports'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'cycl');
    await tester.pump();
    await tester.tap(find.text('Cycling'));
    await tester.pumpAndSettle();
    expect(state.cardioActivityType, 'Cycling');
    expect(state.cardioHasActiveSession, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cardio keeps recording actions reachable at large text',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _RecordingCardioState();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(1.6),
            ),
            child: child!,
          ),
          home: const CardioStepsScreen(),
        ),
      ),
    );
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('321'), findsOneWidget);
    final pause = find.text('Pause');
    expect(pause.hitTestable(), findsOneWidget);
    await tester.tap(pause);
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('Resume').hitTestable(), findsOneWidget);
    expect(find.text('Finish').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Step counter excludes paused movement and establishes a fresh baseline',
      () {
    final counter = StepCounterDelta();
    expect(counter.add(1000), 0);
    expect(counter.add(1003), 3);
    expect(counter.add(1003), 0);
    counter.reset();
    expect(counter.add(1040), 0);
    expect(counter.add(1042), 2);
    expect(counter.add(3), 0);
    expect(counter.add(8), 5);
  });

  test('Cardio keeps exact recording time and GPS segment breaks in storage',
      () {
    final payload = <String, dynamic>{
      'localId': 'cardio-test',
      'durationMinutes': 2,
      'durationSeconds': 65,
      'steps': 103,
      'distanceKm': 0.2,
      'distanceSource': 'gps_measured',
      'routePoints': [
        {'lat': 12.0, 'lng': 80.0},
        {'lat': 12.01, 'lng': 80.0, 'startsSegment': true},
      ],
    };
    final record = CardioSessionRecord.fromJson(payload);
    final restored =
        CardioSessionRecord.fromJson(record.copyWith(synced: true).toJson());
    expect(restored.durationSeconds, 65);
    expect(restored.steps, 103);
    expect(restored.routePoints.last.startsSegment, isTrue);
    payload.remove('durationSeconds');
    expect(CardioSessionRecord.fromJson(payload).durationSeconds, 120);
  });

  testWidgets('Workout timer waits for an explicit start after exercise setup',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = AppState();
    addTearDown(state.dispose);
    Widget workout({ExerciseItem? exercise}) =>
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: WorkoutSessionScreen(
              key: ValueKey(exercise?.id),
              initialExercise: exercise,
            ),
          ),
        );

    final start = find.widgetWithText(FilledButton, 'Start workout');
    await tester.pumpWidget(workout());
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    expect(find.text('00:00'), findsNothing);

    await tester.pumpWidget(workout(
        exercise: const ExerciseItem(
      id: 'timer-squat',
      name: 'Squat',
      muscleGroup: 'Legs',
      muscleKey: 'legs',
      sets: '3x5',
      type: 'Strength',
      difficulty: 'Intermediate',
      equipment: 'Barbell',
      videoUrl: '',
      formTips: [],
      commonMistakes: [],
      breathingTip: '',
      restPeriodTip: '',
    )));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('00:00'), findsNothing);
    expect(find.text('Finish & save workout'), findsNothing);

    await tester.tap(start);
    await tester.pump();
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('Finish & save workout'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '01:00'));
    await tester.pumpAndSettle();
    expect(find.text('Skip rest'), findsOneWidget);
    await tester.tap(find.text('+15'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('01:15'), findsWidgets);
    await tester.tap(find.text('Skip rest'));
    await tester.pumpAndSettle();
    expect(find.text('Skip rest'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Workout history opens the calendar and changes month in light mode',
      (tester) async {
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const WorkoutsHistoryScreen(),
        ),
      ),
    );
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final localizations = MaterialLocalizations.of(
      tester.element(find.byType(WorkoutsHistoryScreen)),
    );
    expect(find.text(localizations.formatMonthYear(now)), findsOneWidget);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(
        find.text(
            localizations.formatMonthYear(DateTime(now.year, now.month - 1))),
        findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('No workouts were logged on this day.'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('No workouts were logged on this day.'), findsOneWidget);
  });

  group('ChatMessageRecord parsing & state', () {
    test('unwraps nested Socket.IO {room, data, message} payload cleanly', () {
      final rawSocketPayload = <String, dynamic>{
        'room': 'prs',
        'data': {
          '_id': '67a1234567890abcdef12345',
          'room': 'prs',
          'clientMessageId': 'msg-1234',
          'sender': {'_id': 'u1', 'name': 'Aravind'},
          'message': 'New Bench PR 100kg x 5!',
          'messageType': 'pr',
          'createdAt': '2026-12-06T10:15:00.000Z',
        },
        'message': {
          '_id': '67a1234567890abcdef12345',
          'room': 'prs',
          'message': 'New Bench PR 100kg x 5!',
        },
      };

      final msg = ChatMessageRecord.fromJson(rawSocketPayload);
      expect(msg.localId, 'msg-1234');
      expect(msg.remoteId, '67a1234567890abcdef12345');
      expect(msg.room, 'prs');
      expect(msg.senderId, 'u1');
      expect(msg.senderName, 'Aravind');
      expect(msg.message, 'New Bench PR 100kg x 5!');
      expect(msg.messageType, 'pr');
      expect(msg.sendStatus, ChatSendStatus.sent);
      expect(msg.pending, isFalse);
    });

    test(
        'preserves failed sendStatus & errorMessage across copyWith and JSON roundtrip',
        () {
      final failed = ChatMessageRecord(
        localId: 'msg-err-1',
        room: 'general',
        senderId: 'u1',
        senderName: 'Athlete',
        message: 'Check form',
        createdAt: DateTime.utc(2026, 12, 6, 9, 0),
        pending: true,
        sendStatus: ChatSendStatus.failed,
        errorMessage: 'Offline — queued for sync',
      );

      final json = failed.toJson();
      final decoded = ChatMessageRecord.fromJson(json);
      expect(decoded.sendStatus, ChatSendStatus.failed);
      expect(decoded.errorMessage, 'Offline — queued for sync');

      final retried = decoded.copyWith(
        pending: false,
        sendStatus: ChatSendStatus.sent,
        clearError: true,
      );
      expect(retried.sendStatus, ChatSendStatus.sent);
      expect(retried.errorMessage, isNull);
    });
  });

  group('Cardio & Step Tracking models', () {
    test('separates measured hardware steps from manual steps truthfully', () {
      final rec = DailyStepRecord(
        dateKey: '2026-12-06',
        measuredSteps: 5400,
        manualSteps: 1600,
        goalSteps: 8000,
        source: 'hybrid',
        updatedAt: DateTime.utc(2026, 12, 6, 12, 0),
      );

      expect(rec.totalSteps, 7000);
      expect(rec.progress, closeTo(0.875, 0.0001));
      final roundtrip = DailyStepRecord.fromJson(rec.toJson());
      expect(roundtrip.measuredSteps, 5400);
      expect(roundtrip.manualSteps, 1600);
      expect(roundtrip.totalSteps, 7000);
      expect(roundtrip.source, 'hybrid');
    });

    test('distinguishes GPS-measured routes from manual cardio sessions', () {
      final gpsRun = CardioSessionRecord(
        localId: 'c1',
        activityType: 'Running',
        title: 'Evening 5K',
        durationMinutes: 25,
        distanceKm: 5.0,
        distanceSource: 'gps_measured',
        routePoints: const [
          CardioRoutePoint(lat: 13.0827, lng: 80.2707),
          CardioRoutePoint(lat: 13.0850, lng: 80.2750),
        ],
        source: 'measured_timer',
        completedAt: DateTime.utc(2026, 12, 6, 18, 0),
      );

      expect(gpsRun.hasGpsRoute, isTrue);
      expect(gpsRun.paceMinPerKm, closeTo(5.0, 0.001));

      final roundtrip = CardioSessionRecord.fromJson(gpsRun.toJson());
      expect(roundtrip.distanceSource, 'gps_measured');
      expect(roundtrip.routePoints.length, 2);
      expect(roundtrip.hasGpsRoute, isTrue);

      final manualBike = CardioSessionRecord.fromJson({
        'localId': 'c2',
        'activityType': 'Cycling',
        'title': 'Stationary Spin',
        'durationMinutes': 40,
        'distanceKm': 14.5,
        'source': 'manual',
      });
      expect(manualBike.distanceSource, 'manual');
      expect(manualBike.hasGpsRoute, isFalse);
      expect(manualBike.routePoints, isEmpty);
    });

    test('StepTrackerService.dateKeyFor formats YYYY-MM-DD deterministically',
        () {
      final dt = DateTime(2026, 3, 5, 23, 59);
      expect(StepTrackerService.dateKeyFor(dt), '2026-03-05');
    });
  });

  group('Strength set logs & TDEE fitness planner', () {
    test('ExerciseSetLog preserves setType and RPE fields', () {
      const setLog = ExerciseSetLog(
        reps: 8,
        weight: 100.0,
        restSeconds: 120,
        completed: true,
        setType: 'failure',
        rpe: 9.5,
      );

      final decoded = ExerciseSetLog.fromJson(setLog.toJson());
      expect(decoded.reps, 8);
      expect(decoded.weight, 100.0);
      expect(decoded.setType, 'failure');
      expect(decoded.rpe, 9.5);
    });

    test('AppState.calculateFitnessPlan returns valid BMR/TDEE/macros', () {
      final calc = AppState.calculateFitnessPlan(
        weightKg: 75,
        heightCm: 178,
        age: 26,
        gender: 'male',
        activityLevel: 'moderate',
        goal: 'bulk',
        trainingFrequency: 5,
      );

      expect(calc.bmr, greaterThan(1500));
      expect(calc.tdee, greaterThan(calc.bmr));
      expect(calc.targets.calories, greaterThan(calc.tdee));
      expect(calc.targets.protein, greaterThan(120));
    });
  });

  group(
      'Design System widgets & screen rendering (phone & tablet, dark & light)',
      () {
    testWidgets('renders core GrindX components cleanly across viewport sizes',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ListView(
              children: const [
                GrindSectionHeader(
                  title: 'Today Movement',
                  subtitle: 'Device sensor',
                ),
                GrindRadialGauge(
                  progress: 0.65,
                  center: Text('5,200'),
                ),
                GrindMetricTile(
                  icon: Icons.directions_walk_rounded,
                  accent: GrindColors.neutralMark,
                  label: 'Steps',
                  value: '5,200',
                  sublabel: 'Goal 8,000',
                ),
                GrindStatusBadge(
                  label: 'Hardware Live',
                  icon: Icons.sensors_rounded,
                  color: GrindColors.neutralMark,
                ),
                GrindEmptyState(
                  icon: Icons.fitness_center_rounded,
                  title: 'No workouts',
                  subtitle: 'Tap Start to begin',
                ),
                GrindErrorState(message: 'Network unavailable'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Today Movement'), findsOneWidget);
      expect(find.text('5,200'), findsNWidgets(2));
      expect(find.text('Hardware Live'), findsOneWidget);
      expect(find.text('No workouts'), findsOneWidget);
      expect(find.text('Network unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'HomeDashboardScreen, CardioStepsScreen, and AnalyticsProfileScreen render without overflow',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      for (final size in const [Size(390, 844), Size(1024, 768)]) {
        await tester.binding.setSurfaceSize(size);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: HomeDashboardScreen(
                  onNavigateTab: (_) {},
                  onOpenPlans: () {},
                  onOpenAnalytics: () {},
                  onOpenCardioSteps: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CardioStepsScreen(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Cardio & steps'), findsOneWidget);
        expect(find.text('Start tracking steps'), findsOneWidget);
        expect(find.text('Log Manual Steps'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const AnalyticsProfileScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('16-WEEK ACTIVITY HEATMAP'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('16-WEEK ACTIVITY HEATMAP'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'WorkoutSessionScreen supports set types, RPE, plate calc, and clean disposal',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const WorkoutSessionScreen(
              initialExercise: ExerciseItem(
                id: 'ex-bench',
                name: 'Barbell Bench Press',
                muscleGroup: 'Chest',
                muscleKey: 'chest',
                sets: '3x8',
                type: 'Strength',
                difficulty: 'Intermediate',
                equipment: 'Barbell',
                videoUrl: '',
                formTips: [],
                commonMistakes: [],
                breathingTip: '',
                restPeriodTip: '',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Barbell Bench Press'), findsOneWidget);
      expect(find.text('AUTO'), findsNothing);
      await tester.tap(find.text('Start workout'));
      await tester.pump();
      expect(find.text('AUTO'), findsOneWidget);
      expect(find.text('PREVIOUS'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Set \d type normal')),
          findsNWidgets(3));

      // Tap cycles the set type; long press opens set options with RPE.
      final set1 = find.bySemanticsLabel(RegExp(r'^Set 1 type'));
      await tester.ensureVisible(set1);
      await tester.pumpAndSettle();
      await tester.tap(set1);
      await tester.pump();
      expect(find.text('W1'), findsOneWidget);

      await tester.longPress(find.bySemanticsLabel(RegExp(r'^Set 2 type')));
      await tester.pumpAndSettle();
      expect(find.text('Warm-up set'), findsOneWidget);
      await tester.tap(find.text('RPE 8'));
      await tester.pump();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('@8'), findsOneWidget);

      // Weight cell opens the number pad.
      await tester.tap(find.bySemanticsLabel(RegExp(r'^Set 3 weight')));
      await tester.pumpAndSettle();
      expect(find.text('Set 3 weight'), findsOneWidget);
      await tester.tap(find.text('2').last);
      await tester.tap(find.text('5').last);
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp(r'^Set 3 weight, 25 kg')),
          findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Plate calculator'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Plate calculator'));
      await tester.pumpAndSettle();
      expect(find.text('Barbell Plate Calculator'), findsOneWidget);
      expect(find.textContaining('Loaded Total: 25 kg'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets(
        'Library, Plans, Nutrition, Onboarding, Profile, Settings & Auth render cleanly on phone & tablet',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      for (final size in const [Size(390, 844), Size(1024, 768)]) {
        await tester.binding.setSurfaceSize(size);
        for (final screen in const [
          LibraryScreen(),
          PlansSplitsScreen(),
          NutritionScreen(),
          OnboardingScreen(forceWizard: true),
          MyProfileScreen(),
          AppSettingsScreen(),
          AuthScreen(),
        ]) {
          await tester.pumpWidget(
            ChangeNotifierProvider<AppState>.value(
              value: state,
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                home: screen,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: 'Unexpected error on $screen at $size');
        }
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('FCM notification payload validation & deduplication', () {
    test('NotificationPayloadParser validates routes and rejects unsafe IDs',
        () {
      final workoutTarget = NotificationPayloadParser.parseDataMap({
        'type': 'workout_completed',
        'route': 'workout_details',
        'workoutId': '67a1234567890abcdef12345',
        'clientLocalId': 'w-local-1',
      });
      expect(workoutTarget, isNotNull);
      expect(
          workoutTarget!.destination, NotificationDestination.workoutDetails);
      expect(workoutTarget.workoutId, '67a1234567890abcdef12345');
      expect(workoutTarget.clientLocalId, 'w-local-1');

      final roundtrip = NotificationPayloadParser.parseJsonString(
          workoutTarget.toPayloadJson());
      expect(roundtrip?.destination, NotificationDestination.workoutDetails);

      // Unsafe path-like IDs are stripped while route stays valid
      final unsafeTarget = NotificationPayloadParser.parseDataMap({
        'route': 'achievements',
        'workoutId': '../secret/path',
      });
      expect(unsafeTarget?.destination, NotificationDestination.achievements);
      expect(unsafeTarget?.workoutId, isNull);

      // Completely unknown external routes are ignored cleanly
      expect(
        NotificationPayloadParser.parseDataMap({'route': 'https://evil.com'}),
        isNull,
      );
      expect(NotificationPayloadParser.parseJsonString('{bad-json'), isNull);
    });

    test('NotificationDeduplicator suppresses duplicate keys with bounded LRU',
        () {
      final dedup = NotificationDeduplicator(maxEntries: 2);
      expect(dedup.markIfUnseen('msg-1'), isTrue);
      expect(dedup.markIfUnseen('msg-1'), isFalse);
      expect(dedup.markIfUnseen('msg-2'), isTrue);
      expect(dedup.markIfUnseen('msg-3'), isTrue); // evicts msg-1
      expect(dedup.markIfUnseen('msg-1'), isTrue);
    });
  });

  group('Responsive, Accessibility & Reduced-Motion verification', () {
    testWidgets(
        'Home, WorkoutSession & Library render cleanly at narrow 320dp + 1.6x text scale and tablet 768dp',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      for (final cfg in [
        (size: const Size(320, 640), scale: 1.6),
        (size: const Size(768, 1024), scale: 1.3),
      ]) {
        await tester.binding.setSurfaceSize(cfg.size);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(cfg.scale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: HomeDashboardScreen(
                  onNavigateTab: (_) {},
                  onOpenPlans: () {},
                  onOpenAnalytics: () {},
                  onOpenCardioSteps: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason: 'Home overflow at ${cfg.size} scale ${cfg.scale}');

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(cfg.scale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: const WorkoutSessionScreen(
                initialExercise: ExerciseItem(
                  id: 'ex-squat',
                  name: 'Barbell Back Squat',
                  muscleGroup: 'Legs',
                  muscleKey: 'legs',
                  sets: '3x5',
                  type: 'Strength',
                  difficulty: 'Intermediate',
                  equipment: 'Barbell',
                  videoUrl: '',
                  formTips: [],
                  commonMistakes: [],
                  breathingTip: '',
                  restPeriodTip: '',
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason:
                'WorkoutSession overflow at ${cfg.size} scale ${cfg.scale}');

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(cfg.scale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: const LibraryScreen(),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason: 'Library overflow at ${cfg.size} scale ${cfg.scale}');

        for (final extra in const [
          AuthScreen(),
          PlansSplitsScreen(),
          WorkoutsHistoryScreen(),
          CardioStepsScreen(),
        ]) {
          await tester.pumpWidget(
            ChangeNotifierProvider<AppState>.value(
              value: state,
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(cfg.scale),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: extra,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: '$extra overflow at ${cfg.size} scale ${cfg.scale}');
        }
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets(
        'GrindRadialGauge, GrindStatusBadge & WorkoutSessionScreen expose semantics and >=48dp interactive hitboxes',
        (WidgetTester tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Column(
                  children: [
                    const GrindRadialGauge(
                      progress: 0.5,
                      semanticsLabel: 'Daily steps',
                      semanticsValue: '5,000 of 10,000 steps',
                      center: Text('5,000'),
                    ),
                    GrindStatusBadge(
                      label: 'Streak',
                      icon: Icons.local_fire_department_rounded,
                      color: GrindColors.neutralMark,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Daily steps'), findsOneWidget);
        final badgeSize = tester.getSize(find.byType(GrindStatusBadge));
        expect(badgeSize.height, greaterThanOrEqualTo(48));
        expect(badgeSize.width, greaterThanOrEqualTo(48));

        final state = AppState();
        addTearDown(state.dispose);
        state.setSettingsForTest(
          state.settings.copyWith(units: 'imperial'),
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const WorkoutSessionScreen(
                initialExercise: ExerciseItem(
                  id: 'ex-deadlift',
                  name: 'Deadlift',
                  muscleGroup: 'Back',
                  muscleKey: 'back',
                  sets: '2x5',
                  type: 'Strength',
                  difficulty: 'Intermediate',
                  equipment: 'Barbell',
                  videoUrl: '',
                  formTips: [],
                  commonMistakes: [],
                  breathingTip: '',
                  restPeriodTip: '',
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('LB'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp(r'^Set \d weight, .* lb')),
            findsNWidgets(2));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets(
        'Obsidian dark theme applies #0C0C0C canvas and renders redesigned screens cleanly',
        (WidgetTester tester) async {
      expect(GrindColors.darkBg, const Color(0xFF0C0C0C));
      expect(AppTheme.darkTheme.scaffoldBackgroundColor, GrindColors.darkBg);
      expect(AppTheme.darkTheme.colorScheme.surface, GrindColors.darkSurface);
      expect(AppTheme.darkTheme.cardTheme.color, GrindColors.darkCard);

      final state = AppState();
      addTearDown(state.dispose);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      final screens = <Widget>[
        Scaffold(
          body: HomeDashboardScreen(
            onNavigateTab: (_) {},
            onOpenPlans: () {},
            onOpenAnalytics: () {},
            onOpenCardioSteps: () {},
          ),
        ),
        const WorkoutSessionScreen(),
        const AuthScreen(),
        const CardioStepsScreen(),
        const LibraryScreen(),
        const NutritionScreen(),
        const AnalyticsProfileScreen(),
        const MyProfileScreen(),
        const OnboardingScreen(),
        const PlansSplitsScreen(),
        const WorkoutsHistoryScreen(),
        AppSettingsScreen(onOpenOnboarding: () {}),
        const StreakHistoryScreen(),
        const AchievementsScreen(),
        const ProgressReportScreen(),
        const LegendsScreen(),
        const ContactSupportScreen(),
        const PrivacyLegalScreen(),
      ];

      for (final screen in screens) {
        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: ThemeMode.dark,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
              home: screen,
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Dark theme exception in ${screen.runtimeType}',
        );
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}

class _RecordingCardioState extends AppState {
  bool _running = true;

  @override
  bool get cardioHasActiveSession => true;

  @override
  bool get cardioRunning => _running;

  @override
  int get cardioElapsedSeconds => 65;

  @override
  int get cardioSteps => 321;

  @override
  Future<bool> toggleCardioTimer() async {
    _running = !_running;
    notifyListeners();
    return true;
  }
}

class _InitializedAppState extends AppState {
  @override
  bool get initialized => true;
}

class _SignedInAppState extends AppState {
  @override
  Future<void> loadCommunityPosts() async {}

  @override
  List<BodyMetricRecord> get bodyMetrics => [
        BodyMetricRecord(
            localId: 'weight',
            weight: 63,
            bodyFatPercentage: 18,
            date: DateTime.now()),
      ];

  @override
  Future<
      ({
        List<CardioSessionRecord> sessions,
        List<DailyStepRecord> steps,
        List<HydrationRecord> water,
      })> loadActivityHistory() async => (
        sessions: <CardioSessionRecord>[],
        steps: <DailyStepRecord>[],
        water: <HydrationRecord>[],
      );

  @override
  bool get isLoggedIn => true;

  @override
  UserProfile get currentUser => const UserProfile(
        id: 'nutrition-nav-test',
        name: 'GrindX',
        email: '',
        isOfflineGuest: true,
        onboardingCompleted: true,
      );
}

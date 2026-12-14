import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/activity_history_screen.dart';
import 'package:grindx_app/screens/analytics_profile_screen.dart';
import 'package:grindx_app/screens/data_export_screen.dart';
import 'package:grindx_app/screens/profile_settings_screen.dart';
import 'package:grindx_app/screens/privacy_legal_screen.dart';
import 'package:grindx_app/screens/fitness_hub_screens.dart';
import 'package:grindx_app/screens/gym_arrival_settings.dart';
import 'package:grindx_app/screens/main_shell.dart';
import 'package:grindx_app/screens/my_profile_screen.dart';
import 'package:grindx_app/screens/today_workout_card.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/screens/workouts_history_details_screen.dart';
import 'package:grindx_app/services/grind_haptics.dart';
import 'package:grindx_app/services/gym_arrival.dart';
import 'package:grindx_app/services/workout_platform.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/state/comeback_workout.dart';
import 'package:grindx_app/state/workout_start.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/grindx_widgets.dart';
import 'package:grindx_app/widgets/trained_areas_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _captureDirectory = Platform.environment['GRINDX_PREMIUM_CAPTURES'];
var _loadedFonts = false;

class _CaptureBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

class _State extends AppState {
  final saved = <WorkoutSessionRecord>[];
  final cardio = <CardioSessionRecord>[];
  final routines = <WorkoutPlanRecord>[];
  bool guest = false;
  bool darkTheme = true;
  @override
  bool get isDark => darkTheme;
  bool cardioActive = false;
  int authExits = 0;

  final loadingAchievements = Completer<void>();
  WorkoutPlanRecord? scheduled;
  Map<String, dynamic>? draft;
  bool ready = true;

  @override
  bool get initialized => ready;
  @override
  bool get isLoggedIn => true;
  @override
  UserProfile get currentUser => UserProfile(
      isOfflineGuest: guest,
      id: 'athlete',
      name: 'A very long athlete name for the Profile and Settings layouts',
      email: 'athlete@example.com',
      onboardingCompleted: true);
  @override
  List<WorkoutSessionRecord> get workouts => saved;
  @override
  List<CardioSessionRecord> get cardioSessions => cardio;
  @override
  bool get cardioHasActiveSession => cardioActive;
  @override
  List<WorkoutPlanRecord> get plans => routines;
  @override
  Future<void> logout() async => authExits++;
  @override
  Future<
          ({
            List<CardioSessionRecord> sessions,
            List<DailyStepRecord> steps,
            List<HydrationRecord> water,
          })>
      loadActivityHistory() async => (
            sessions: cardio,
            steps: <DailyStepRecord>[],
            water: <HydrationRecord>[]
          );

  @override
  Future<Map<String, dynamic>?> loadStrengthDraft() async => draft;
  @override
  Future<void> saveStrengthDraft(
      String? owner, Map<String, dynamic>? next) async {
    draft = next;
    liveWorkout.draft = next;
    liveWorkout.hasDraftCache = true;
  }

  @override
  Future<WorkoutPlanRecord?> workoutPlanForDay(int weekday) async => scheduled;
  @override
  Future<void> loadAchievements() => loadingAchievements.future;
}

class _Location extends GeolocatorPlatform {
  var permission = LocationPermission.denied;
  bool enabled = true;
  double accuracy = 10;
  int requests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission = LocationPermission.whileInUse;
  }

  @override
  Future<Position> getCurrentPosition(
          {LocationSettings? locationSettings}) async =>
      Position(
          latitude: 51.5,
          longitude: -.12,
          timestamp: DateTime.now(),
          accuracy: accuracy,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0);
}

WorkoutSessionRecord _workout(DateTime date) => WorkoutSessionRecord(
      localId: 'last-session',
      title: 'Last strength session',
      completedAt: date,
      durationMinutes: 40,
      calories: 100,
      totalVolume: 900,
      exercises: const [
        WorkoutExerciseLog(exerciseName: 'Bench press', sets: [
          ExerciseSetLog(reps: 8, weight: 62.5),
          ExerciseSetLog(reps: 8, weight: 60),
          ExerciseSetLog(reps: 8, weight: 55),
        ]),
      ],
    );

CardioSessionRecord _cardio(DateTime date) => CardioSessionRecord(
      localId: 'last-run',
      activityType: 'Running',
      title: 'Evening run',
      durationMinutes: 35,
      completedAt: date,
    );

WorkoutPlanRecord _plan() => WorkoutPlanRecord(
      localId: 'routine',
      name: 'Upper strength',
      updatedAt: DateTime.now(),
      exercises: const [
        PlanExerciseItem(name: 'Bench press', weight: 60, sets: 3, reps: '8'),
      ],
    );

Future<GlobalKey> _show(
    WidgetTester tester, AppState state, Widget screen, bool dark,
    {double width = 390, bool reduced = false}) async {
  if (state is _State) state.darkTheme = dark;
  await tester.binding.setSurfaceSize(Size(width, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final key = GlobalKey();
  if (!_loadedFonts || _captureDirectory != null) {
    await tester.runAsync(() async {
      if (!_loadedFonts) {
        final fonts = FontLoader('Inter')
          ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await Future.wait([fonts.load(), icons.load()]);
        _loadedFonts = true;
      }
      if (_captureDirectory case final directory?) {
        await Directory(directory).create(recursive: true);
      }
    });
  }
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: screen,
      ),
    ),
  ));
  await tester.pump();
  return key;
}

Future<void> _capture(
    WidgetTester tester, GlobalKey key, bool dark, String name) async {
  if (_captureDirectory == null) return;
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = (await image.toByteData(format: ImageByteFormat.png))!;
    image.dispose();
    await File(
            '$_captureDirectory/${boundary.size.width.round()}-${dark ? 'dark' : 'light'}-$name.png')
        .writeAsBytes(data.buffer.asUint8List());
  });
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  if (_captureDirectory != null) _CaptureBinding();
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    final locations = <String, String>{};
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      WorkoutPlatform.channel,
      (_) async => null,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      GymArrival.locationChannel,
      (call) async {
        final key = call.arguments['key'] as String;
        switch (call.method) {
          case 'read':
            return locations[key];
          case 'write':
            locations[key] = call.arguments['location'] as String;
          case 'remove':
            locations.remove(key);
        }
        return null;
      },
    );
  });
  tearDown(() {
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(WorkoutPlatform.channel, null);
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(GymArrival.locationChannel, null);
  });

  test('Today chooses draft, then schedule, then previous workout, then empty',
      () async {
    final state = _State();
    addTearDown(state.dispose);
    final now = DateTime.now();
    expect((await state.workoutStartFor(now)).kind, WorkoutStartKind.empty);
    state.saved.add(_workout(now));
    expect((await state.workoutStartFor(now)).kind, WorkoutStartKind.repeat);
    state.scheduled = _plan();
    expect((await state.workoutStartFor(now)).kind, WorkoutStartKind.scheduled);
    state.draft = {
      ..._workout(now).toApiPayload(),
      'localId': 'unfinished',
      'title': 'Unfinished upper session',
    };
    final start = await state.workoutStartFor(now);
    expect(start.kind, WorkoutStartKind.resume);
    expect(start.title, 'Unfinished upper session');
    state.draft = {
      ...state.saved.single.toApiPayload(),
      'localId': state.saved.single.localId,
    };
    expect((await state.workoutStartFor(now)).kind, WorkoutStartKind.scheduled);
  });

  test('Comeback waits ten local dates and rounds down in the chosen unit', () {
    final now = DateTime(2026, 12, 14, 8);
    expect(ComebackWorkout.eligible(null, now), isFalse);
    expect(ComebackWorkout.eligible(DateTime(2026, 12, 5), now), isFalse);
    expect(ComebackWorkout.eligible(DateTime(2026, 12, 4, 22), now), isTrue);
    expect(ComebackWorkout.lighterWeight(62, imperial: false), 47.5);
    expect(
        ComebackWorkout.lighterWeight(100 / 2.20462, imperial: true) * 2.20462,
        closeTo(80, 1e-8));
    final last = _workout(now);
    final light = ComebackWorkout.lighten(WorkoutStart(previous: last),
        imperial: false, catalog: []);
    expect(
        light.previous!.exercises.single.sets.map((s) => s.weight), [50, 47.5]);
    expect(last.exercises.single.sets, hasLength(3));
  });

  test('Comeback tracks the most recent saved activity in either history', () {
    final now = DateTime(2026, 12, 14, 12);
    final strength = _workout(DateTime(2026, 12, 1));
    expect(
      ComebackWorkout.breakId(
        workouts: [strength],
        cardio: [_cardio(DateTime(2026, 12, 13))],
        now: now,
      ),
      isNull,
    );
    expect(
      ComebackWorkout.breakId(
        workouts: [strength],
        cardio: [_cardio(DateTime(2026, 12, 4, 23))],
        now: now,
      ),
      'cardio:last-run',
    );
    expect(
      ComebackWorkout.breakId(workouts: [], cardio: [], now: now),
      isNull,
    );
  });

  test('Gym distance, local day latch, account isolation and deletion',
      () async {
    SharedPreferences.setMockInitialValues({});
    const a = GymArrival('athlete');
    const b = GymArrival('another-account');
    const gym = (latitude: 0.0, longitude: 0.0);
    expect(await a.enabled(), isFalse);
    expect(GymArrival.withinGym(gym, (latitude: 0, longitude: .0013)), isTrue);
    expect(GymArrival.withinGym(gym, (latitude: 0, longitude: .0014)), isFalse);
    final today = DateTime(2026, 12, 14);
    await a.setEnabled(true);
    await a.savePoint(gym);
    await a.markShown(today);
    expect(await a.shownToday(today), isTrue);
    expect(await a.shownToday(DateTime(2026, 12, 15)), isFalse);
    expect(await b.savedPoint(), isNull);
    expect(await b.shownToday(today), isFalse);
    await a.deleteAccountData();
    expect(await a.savedPoint(), isNull);
    expect(await a.enabled(), isFalse);
    expect(await a.shownToday(today), isFalse);
  });

  test('Gym distinguishes denied, blocked, disabled and imprecise readings',
      () async {
    final old = GeolocatorPlatform.instance;
    final originalTarget = debugDefaultTargetPlatformOverride;
    final location = _Location();
    GeolocatorPlatform.instance = location;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      const gym = GymArrival('athlete');
      expect(await gym.access(), GymLocationProblem.denied);
      expect(location.requests, 0);
      location.permission = LocationPermission.deniedForever;
      expect(await gym.access(request: true), GymLocationProblem.blocked);
      expect(location.requests, 0);
      location.enabled = false;
      expect(await gym.access(), GymLocationProblem.disabled);
      location.enabled = true;
      location.permission = LocationPermission.whileInUse;
      location.accuracy = 80;
      await expectLater(
          gym.currentPoint(), throwsA(GymLocationProblem.inaccurate));
    } finally {
      GeolocatorPlatform.instance = old;
      debugDefaultTargetPlatformOverride = originalTarget;
    }
  });

  for (final width in [360.0, 1024.0]) {
    testWidgets('Live barbell, gym settings and Today fit $width dp at 1.3x',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = _State()..scheduled = _plan();
      addTearDown(state.dispose);
      await _show(tester, state, const MainShell(), width > 600, width: width);
      await tester.pumpAndSettle();
      expect(find.text('Upper strength'), findsOneWidget);
      await _show(
        tester,
        state,
        Scaffold(
            body: GrindLiveBarbell(
          sets: {for (var i = 0; i < 11; i++) 'set $i': i * 10.0},
        )),
        width > 600,
        width: width,
      );
      expect(find.text('+3 sets'), findsOneWidget);
      await _show(tester, state, const GymArrivalSettings(), width > 600,
          width: width);
      await tester.pumpAndSettle();
      expect(find.text('Use my current location as my gym'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
      'Tabs, radios and exclusive chips pulse only on selection changes',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await _show(tester, state, const MainShell(initialIndex: 7), false);
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);
    await tester.tap(find.text('Programs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Programs'));
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    await _show(
        tester,
        state,
        const Scaffold(
          body: TrainedAreasCard(workouts: [], catalog: []),
        ),
        false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('This week'));
    await tester.pumpAndSettle();
    expect(haptics, hasLength(1));
    await tester.tap(find.text('Last week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last week'));
    await tester.pumpAndSettle();
    expect(haptics, hasLength(2));

    await _show(tester, state, const DataExportScreen(), false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('JSON'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();
    expect(haptics, List.filled(3, 'HapticFeedbackType.selectionClick'));
  });

  testWidgets(
      'A restored session paints completed working sets without a slide',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    final saved = _workout(DateTime.now());
    final exercise = saved.exercises.single;
    state.draft = saved.copyWith(exercises: [
      WorkoutExerciseLog(exerciseName: exercise.exerciseName, sets: [
        exercise.sets[0].copyWith(setType: 'warmup'),
        exercise.sets[1],
        exercise.sets[2].copyWith(completed: false),
      ]),
    ]).toApiPayload()
      ..['localId'] = 'restored';
    await _show(tester, state,
        const WorkoutSessionScreen(todayStart: WorkoutStart()), false);
    await tester.pumpAndSettle();
    final bar = find.byType(GrindLiveBarbell);
    final live = tester.widget<GrindLiveBarbell>(bar);
    expect(live.sets.values, [60]);
    expect(live.addedSet, isNull);
    final builder = tester.widget<AnimatedBuilder>(find.descendant(
      of: bar,
      matching: find.byType(AnimatedBuilder),
    ));
    expect((builder.listenable as Animation<double>).value, 1);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [360.0, 1024.0]) {
    for (final dark in [false, true]) {
      testWidgets('Settings, Activity and Comeback at $width dark=$dark',
          (tester) async {
        SharedPreferences.setMockInitialValues({});
        final now = DateTime.now();
        final state = _State()..cardio.add(_cardio(now));
        addTearDown(state.dispose);
        var key = await _show(tester, state, const AppSettingsScreen(), dark,
            width: width);
        final delete = find.text('Delete account');
        await tester.scrollUntilVisible(delete, 170);
        await Scrollable.ensureVisible(tester.element(delete), alignment: .82);
        await tester.pumpAndSettle();
        expect(find.text('Log out').hitTestable(), findsOneWidget);
        expect(delete.hitTestable(), findsOneWidget);
        await _capture(tester, key, dark, 'settings-account-actions');
        key = await _show(tester, state, const ActivityHistoryScreen(), dark,
            width: width);
        await tester.pumpAndSettle();
        expect(find.text('Evening run'), findsOneWidget);
        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Previous week').hitTestable(), findsOneWidget);
        await _capture(tester, key, dark, 'activity-history');
        state.cardio[0] = _cardio(now.subtract(const Duration(days: 10)));
        await tester.pumpWidget(const SizedBox());
        key = await _show(tester, state, const MainShell(), dark, width: width);
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.text('Set up workout'), findsWidgets);
        expect(find.text('Not now').hitTestable(), findsOneWidget);
        await _capture(tester, key, dark, 'cardio-only-comeback');
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final dark in [false, true]) {
    testWidgets(
        'Account actions are exclusive and guests can sign in dark=$dark',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      for (final guest in [false, true]) {
        state.guest = guest;
        final key = await _show(tester, state, const MainShell(), dark);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        final drawer = find.byType(GrindSideMenuDrawer);
        await tester.drag(
          find.descendant(of: drawer, matching: find.byType(Scrollable)).first,
          const Offset(0, -1800),
        );
        await tester.pumpAndSettle();
        expect(find.text('Log out'), findsNothing);
        expect(find.text('Sign in'), guest ? findsOneWidget : findsNothing);
        await _capture(tester, key, dark,
            'account-drawer-${guest ? 'guest' : 'signed-in'}');
        if (guest) {
          await tester.tap(find.text('Sign in'));
          await tester.pumpAndSettle();
          expect(state.authExits, 1);
        }
        await _show(tester, state, const AppSettingsScreen(), dark);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sync and account data'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Privacy Policy, Safety & Health Notice'),
          150,
        );
        expect(
            find.textContaining(
                RegExp('log out|sign out', caseSensitive: false)),
            findsNothing);
        expect(find.text('Sign in'), guest ? findsOneWidget : findsNothing);
        await tester.tap(find.text('Privacy Policy, Safety & Health Notice'));
        await tester.pumpAndSettle();
        expect(find.byType(PrivacyLegalScreen), findsOneWidget);
        await tester.scrollUntilVisible(
            find.text('ACCOUNT & DATA DELETION'), 300);
        expect(find.text('Delete Account & All Data'), findsNothing);
        final progress =
            await _show(tester, state, const AnalyticsProfileScreen(), dark);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Clear Local Cache'), 300,
            scrollable: find.byType(Scrollable).first);
        expect(
            find.textContaining(
                RegExp('log out|sign out', caseSensitive: false)),
            findsNothing);
        expect(find.text('Sign in'), guest ? findsOneWidget : findsNothing);
        await _capture(tester, progress, dark,
            'account-progress-${guest ? 'guest' : 'signed-in'}');
        if (guest) {
          await _tapVisible(tester, find.text('Sign in'));
          expect(state.authExits, 2);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets(
        'Activity History pulses once for each real selection dark=$dark',
        (tester) async {
      final now = DateTime.now();
      final middle = DateTime(now.year, now.month - 1, 12);
      final monday = DateTime(middle.year, middle.month,
          middle.day - middle.weekday + DateTime.monday);
      DateTime day(int offset) =>
          DateTime(monday.year, monday.month, monday.day + offset);
      final state = _State()..cardio.add(_cardio(monday));
      addTearDown(state.dispose);
      final key = await _show(
          tester, state, ActivityHistoryScreen(initialDate: monday), dark);
      final localizations = MaterialLocalizations.of(
          tester.element(find.byType(ActivityHistoryScreen)));
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      Future<void> tap(Finder finder, int count) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
        expect(
            haptics, List.filled(count, 'HapticFeedbackType.selectionClick'));
      }

      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
      await tap(find.text('Day'), 0);
      await tap(find.text('Week'), 1);
      await tap(find.text('Week'), 1);
      await tap(find.byTooltip('Previous week'), 2);
      await tap(find.byTooltip('Next week'), 3);
      final nextDay =
          find.bySemanticsLabel(localizations.formatFullDate(day(1)));
      await tap(nextDay, 4);
      await tap(nextDay, 4);
      await tap(find.byTooltip('Previous day'), 5);
      await tap(find.byTooltip('Next day'), 6);
      await tap(find.text('Workouts'), 7);
      await tap(find.text('Workouts'), 7);
      await _capture(tester, key, dark, 'activity-history');
      await tap(find.bySemanticsLabel(RegExp(r'Choose date$')), 7);
      await tap(find.text('OK'), 7);
      await tap(find.bySemanticsLabel(RegExp(r'Choose date$')), 7);
      await tester.tap(find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('${day(3).day}'),
      ));
      await tester.pumpAndSettle();
      expect(haptics, hasLength(7));
      await tap(find.text('OK'), 8);
      expect(find.bySemanticsLabel(localizations.formatFullDate(day(3))),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final width in [360.0, 390.0, 1024.0]) {
      testWidgets('Today and full barbell fit at ${width.toInt()} dark=$dark',
          (tester) async {
        final state = _State()
          ..scheduled = _plan()
          ..routines.add(_plan());
        addTearDown(state.dispose);
        final key =
            await _show(tester, state, const MainShell(), dark, width: width);
        await tester.pumpAndSettle();
        expect(find.text('Start workout').hitTestable(), findsOneWidget);
        expect(find.text('Start workout'), findsOneWidget);
        expect(find.text('Other options').hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(find.byType(TodayWorkoutCard)).dy,
            lessThan(710));
        await _capture(tester, key, dark, 'home-today');
        await tester.tap(find.text('Other options'));
        await tester.pumpAndSettle();
        expect(find.text('Start a workout'), findsOneWidget);
        expect(find.text('Empty workout'), findsOneWidget);
        expect(find.text('From a routine'), findsOneWidget);
        expect(find.text('Upper strength').hitTestable(), findsOneWidget);
        await _capture(tester, key, dark, 'other-start-options');

        final barbell = await _show(
          tester,
          state,
          Scaffold(
            appBar: AppBar(title: const Text('Workout session')),
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: GrindLiveBarbell(
                sets: {for (var i = 1; i <= 11; i++) 'set $i': i * 10.0},
              ),
            ),
          ),
          dark,
          width: width,
          reduced: true,
        );
        final live = find.byType(GrindLiveBarbell);
        final painting =
            find.descendant(of: live, matching: find.byType(CustomPaint));
        expect(tester.getSize(painting).height, 56);
        expect(find.text('+3 sets').hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(find.text('+3 sets')).dy,
            lessThan(tester.getBottomLeft(painting).dy));
        expect(
            find.bySemanticsLabel('11 completed working sets'), findsOneWidget);
        await _capture(tester, barbell, dark, 'barbell-eight-pairs');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets(
        'Recent cardio suppresses Comeback, an old break shows once dark=$dark',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime.now();
      final state = _State()
        ..scheduled = _plan()
        ..saved.add(_workout(now.subtract(const Duration(days: 15))))
        ..cardio.add(_cardio(now.subtract(const Duration(days: 1))));
      addTearDown(state.dispose);
      await SharedPreferences.getInstance();
      Future<GlobalKey> launch() async {
        await tester.pumpWidget(const SizedBox());
        final key = await _show(tester, state, const MainShell(), dark);
        await tester.pumpAndSettle();
        return key;
      }

      await launch();
      expect(find.text('Welcome back'), findsNothing);
      state.cardio[0] = _cardio(now.subtract(const Duration(days: 10)));
      state.cardioActive = true;
      await launch();
      expect(find.text('Welcome back'), findsNothing);
      state.cardioActive = false;
      final key = await launch();
      expect(find.text('Welcome back'), findsOneWidget);
      await _capture(tester, key, dark, 'cardio-comeback');
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(await const GymArrival('athlete').lastComeback, 'cardio:last-run');
      await launch();
      expect(find.text('Welcome back'), findsNothing);
    });
  }

  for (final dark in [false, true]) {
    testWidgets('Profile and Settings account actions dark=$dark',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      final key = await _show(tester, state, const MyProfileScreen(), dark);
      expect(find.text('Body metrics'), findsOneWidget);
      expect(find.text('Log out').hitTestable(), findsNothing);
      expect(find.text('Delete account').hitTestable(), findsNothing);
      final profileDelete = find.text('Delete account');
      await tester.scrollUntilVisible(profileDelete, 230);
      await tester.ensureVisible(profileDelete);
      await tester.pumpAndSettle();
      expect(profileDelete.hitTestable(), findsOneWidget);
      expect(
          tester.getTopLeft(find.text('Account actions')).dy,
          greaterThan(
              tester.getTopLeft(find.text('App Settings & Notifications')).dy));
      await _capture(tester, key, dark, 'profile');
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      final delete = find.text('Delete account');
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.text('Log out').hitTestable(), findsOneWidget);
      expect(delete.hitTestable(), findsOneWidget);
      await _capture(tester, key, dark, 'settings-account-actions');
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(delete, findsOneWidget);
    });

    testWidgets('Achievements use a skeleton only while loading dark=$dark',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      final key = await _show(tester, state, const AchievementsScreen(), dark);
      expect(find.byType(GrindSkeletonState), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await _capture(tester, key, dark, 'achievements-loading');
      state.loadingAchievements.complete();
      await tester.pumpAndSettle();
      expect(find.byType(GrindSkeletonState), findsNothing);
    });

    testWidgets(
        'Today card starts one workout and morphs back to Resume dark=$dark',
        (tester) async {
      final state = _State()..ready = false;
      addTearDown(state.dispose);
      state.saved.add(_workout(DateTime.now()));
      final key = await _show(
          tester, state, const Scaffold(body: TodayWorkoutCard()), dark);
      expect(find.text('Last strength session'), findsOneWidget);
      await _capture(tester, key, dark, 'today');
      await tester.tap(find.text('Start workout'));
      await tester.pumpAndSettle();
      final id = state.liveWorkout.value?.id;
      expect(id, isNotNull);
      expect(find.text('Finish & save workout'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Resume'), findsOneWidget);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      expect(state.liveWorkout.value?.id, id);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'History morph returns to the same workout and list offset dark=$dark',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      state.saved.addAll([
        for (var index = 0; index < 8; index++)
          _workout(DateTime.now().subtract(Duration(days: index))).copyWith(
            localId: 'history-$index',
            title: 'Strength session $index',
          ),
      ]);
      final key =
          await _show(tester, state, const WorkoutsHistoryScreen(), dark);
      final list = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .last;
      final row = find.text('Strength session 6');
      await tester.scrollUntilVisible(row, 180, scrollable: list);
      await Scrollable.ensureVisible(tester.element(row), alignment: .55);
      await tester.pumpAndSettle();
      final offset = tester.state<ScrollableState>(list).position.pixels;
      expect(offset, greaterThan(0));
      await tester.tap(row.hitTestable());
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<WorkoutDetailsScreen>(find.byType(WorkoutDetailsScreen))
              .workoutLocalId,
          'history-6');
      await _capture(tester, key, dark, 'history-detail');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(list).position.pixels,
          closeTo(offset, .5));
      expect(row.hitTestable(), findsOneWidget);
    });

    testWidgets(
        'Live bar tracks drag, cancels a short pull and opens on a long pull dark=$dark',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = _State()..scheduled = _plan();
      addTearDown(state.dispose);
      final key = await _show(tester, state, const MainShell(), dark);
      await tester.pumpAndSettle();
      final startCard = find.descendant(
          of: find.byType(TodayWorkoutCard),
          matching: find.text('Start workout'));
      await _tapVisible(tester, startCard);
      final id = state.liveWorkout.value!.id;
      await tester.pageBack();
      await tester.pumpAndSettle();
      final bar = find.widgetWithText(ListTile, 'Bench press');
      final original = tester.getCenter(bar);
      final shortPull = await tester.startGesture(original);
      await shortPull.moveBy(const Offset(0, -28));
      await tester.pump();
      await shortPull.moveBy(const Offset(0, -15));
      await tester.pump(const Duration(milliseconds: 140));
      expect(tester.getCenter(bar).dy, lessThan(original.dy));
      await shortPull.cancel();
      await tester.pumpAndSettle();
      expect(tester.getCenter(bar), original);
      await _capture(tester, key, dark, 'live-bar');
      await tester.drag(bar, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(state.liveWorkout.value?.id, id);
      expect(find.text('Finish & save workout'), findsOneWidget);
      await _capture(tester, key, dark, 'workout-morph');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'Live barbell follows set completion, deletion and undo dark=$dark',
        (tester) async {
      final state = _State()..ready = false;
      addTearDown(state.dispose);
      final key = await _show(
          tester, state, WorkoutSessionScreen(initialPlan: _plan()), dark,
          reduced: !dark);
      await tester.tap(find.text('Start workout'));
      await tester.pumpAndSettle();
      await _tapVisible(
          tester,
          find.bySemanticsLabel(
              'Auto rest timer enabled. Tap to switch to manual'));
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final bar = find.byType(GrindLiveBarbell);
      expect(tester.widget<GrindLiveBarbell>(bar).sets, isEmpty);
      final complete = find.bySemanticsLabel('Mark set 1 complete').first;
      await _tapVisible(tester, complete);
      expect(tester.widget<GrindLiveBarbell>(bar).sets.values, [60]);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(bar, findsNothing);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.widget<GrindLiveBarbell>(bar).sets.values, [60]);
      await _capture(tester, key, dark, 'live-barbell');
      final rows = find.byWidgetPredicate(
          (w) => w is Dismissible && w.secondaryBackground != null);
      await Scrollable.ensureVisible(tester.element(rows.first),
          alignment: .45);
      await tester.pump();
      await tester.drag(rows.first, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<GrindLiveBarbell>(bar).sets, isEmpty);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(tester.widget<GrindLiveBarbell>(bar).sets.values, [60]);
      expect(haptics.where((kind) => kind == 'HapticFeedbackType.mediumImpact'),
          hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Comeback can start light and is shown only once dark=$dark',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = _State()
        ..scheduled = _plan()
        ..saved
            .add(_workout(DateTime.now().subtract(const Duration(days: 12))));
      addTearDown(state.dispose);
      await SharedPreferences.getInstance();
      final key = await _show(tester, state, const MainShell(), dark);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      await _capture(tester, key, dark, 'comeback');
      await tester.tap(find.text('Start light'));
      await tester.pumpAndSettle();
      expect(state.liveWorkout.value?.exercise, 'Bench press');
      final draft = WorkoutSessionRecord.fromJson(state.draft!);
      expect(draft.exercises.single.sets, hasLength(2));
      expect(draft.exercises.single.sets.first.weight, 47.5);
      expect(await const GymArrival('athlete').lastComeback, 'last-session');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
        'Gym opt-in and arrival use a single foreground prompt dark=$dark',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final location = _Location();
      final originalTarget = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final original = GeolocatorPlatform.instance;
        GeolocatorPlatform.instance = location;
        addTearDown(() => GeolocatorPlatform.instance = original);
        final state = _State()..scheduled = _plan();
        addTearDown(state.dispose);
        await SharedPreferences.getInstance();
        final key =
            await _show(tester, state, const GymArrivalSettings(), dark);
        await tester.pumpAndSettle();
        expect(location.requests, 0);
        await tester.tap(find.byType(Switch));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(location.requests, 1);
        await tester.tap(find.text('Use my current location as my gym'));
        await tester.pumpAndSettle();
        expect(find.text('Gym location saved on this device.'), findsOneWidget);
        await _capture(tester, key, dark, 'gym-settings');
        final shell = await _show(tester, state, const MainShell(), dark);
        await tester.pumpAndSettle();
        expect(find.text('You’re at the gym'), findsOneWidget);
        await _capture(tester, shell, dark, 'gym-arrival');
        await tester.tap(find.text('Not now'));
        await tester.pumpAndSettle();
        await _show(
            tester, state, const MainShell(key: ValueKey('reopen')), dark);
        await tester.pumpAndSettle();
        expect(find.text('You’re at the gym'), findsNothing);
        expect(location.requests, 1);
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = originalTarget;
      }
    });
  }

  testWidgets('Haptics use the expected platform feedback types',
      (tester) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await GrindHaptics.selection();
    await GrindHaptics.light();
    await GrindHaptics.medium();
    await GrindHaptics.heavy();
    expect(calls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.heavyImpact',
    ]);
  });
}

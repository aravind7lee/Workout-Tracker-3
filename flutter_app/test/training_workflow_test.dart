import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/models/pr_capsule.dart';
import 'package:grindx_app/screens/coach_readiness_screen.dart';
import 'package:grindx_app/screens/custom_exercise_screen.dart';
import 'package:grindx_app/screens/data_export_screen.dart';
import 'package:grindx_app/screens/plan_week_calendar_screen.dart';
import 'package:grindx_app/screens/strength_trend_screen.dart';
import 'package:grindx_app/screens/reminder_setup_screen.dart';
import 'package:grindx_app/screens/training_settings_screens.dart';
import 'package:grindx_app/screens/warmup_screen.dart';
import 'package:grindx_app/screens/workout_feedback_screen.dart';
import 'package:grindx_app/screens/workout_reminders_screen.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/services/workout_reminders.dart';
import 'package:grindx_app/services/fcm_service.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/glass.dart';
import 'package:grindx_app/widgets/grindx_widgets.dart';
import 'package:grindx_app/widgets/share_card.dart';
import 'package:provider/provider.dart';

class _TrainingState extends AppState {
  WorkoutSessionRecord? savedWorkout;
  WorkoutReminderSchedule? savedReminder;
  UserSettingsRecord? savedSettings;
  final inbox = Completer<List<TrainingNotificationRecord>>();
  Map<int, Set<String>> planCalendar = {};
  final List<WorkoutSessionRecord> history = [];

  @override
  List<WorkoutSessionRecord> get workouts => history;

  @override
  List<WorkoutPlanRecord> get plans => [
        WorkoutPlanRecord(
            localId: 'routine',
            name: 'Upper body',
            updatedAt: DateTime.now(),
            exercises: const [
              PlanExerciseItem(name: 'Bench press', sets: 1, weight: 50),
              PlanExerciseItem(name: 'Overhead press', sets: 1, weight: 25),
            ]),
      ];

  @override
  List<ExerciseItem> get exercises => const [
        ExerciseItem(
            id: 'squat',
            name: 'Barbell squat',
            muscleGroup: 'Legs',
            muscleKey: 'legs',
            sets: '3x8',
            type: 'compound',
            difficulty: 'beginner',
            equipment: 'Barbell',
            videoUrl: '',
            formTips: [],
            commonMistakes: [],
            breathingTip: '',
            restPeriodTip: ''),
      ];

  @override
  Future<Map<int, Set<String>>> loadPlanCalendar() async => planCalendar;

  @override
  Future<void> savePlanCalendar(Map<int, Set<String>> schedule) async =>
      planCalendar = schedule;

  ExerciseItem? createdExercise;
  Map<String, dynamic>? strengthDraft;
  bool recoverDraft = false;

  @override
  bool get initialized => recoverDraft;

  @override
  Future<void> createCustomExercise(ExerciseItem exercise) async =>
      createdExercise = exercise;

  @override
  Future<Map<String, dynamic>?> loadStrengthDraft() async => strengthDraft;

  @override
  Future<void> saveStrengthDraft(
          String? ownerId, Map<String, dynamic>? draft) async =>
      strengthDraft = draft;

  final bool offline;

  _TrainingState({this.offline = false});

  @override
  bool get isOnline => !offline;

  @override
  Future<List<PrCapsule>> logWorkout(WorkoutSessionRecord session) async {
    savedWorkout = session;
    return const [];
  }

  @override
  Future<Map<String, Object?>> loadFeatureData() async => {
        'homeLayout': {
          'order': ['today', 'energy']
        },
      };

  @override
  Future<({List<CardioSessionRecord> sessions, List<DailyStepRecord> steps})>
      loadCardioBackup() async => (
            sessions: [
              CardioSessionRecord(
                localId: 'saved-run',
                activityType: 'Running',
                title: 'Morning run',
                durationMinutes: 2,
                recordedSeconds: 73,
                distanceSource: 'gps_measured',
                routePoints: const [
                  CardioRoutePoint(lat: 13.08, lng: 80.27),
                  CardioRoutePoint(lat: 13.09, lng: 80.28, startsSegment: true),
                ],
                completedAt: DateTime(2020, 1, 1),
              ),
            ],
            steps: [
              DailyStepRecord(
                dateKey: '2020-01-01',
                measuredSteps: 730,
                updatedAt: DateTime(2020, 1, 1),
              ),
            ],
          );

  @override
  Future<List<TrainingNotificationRecord>> loadTrainingNotifications() =>
      inbox.future;

  @override
  Future<WorkoutReminderSchedule> loadWorkoutReminderSchedule() async =>
      savedReminder ?? const WorkoutReminderSchedule();

  @override
  Future<void> saveWorkoutReminderSchedule(
          WorkoutReminderSchedule next) async =>
      savedReminder = next;

  @override
  Future<void> updateUserSettings(UserSettingsRecord next) async =>
      savedSettings = next;
}

Widget _app(_TrainingState state, ThemeData theme, Widget screen) =>
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: theme, home: screen),
    );

void main() {
  testWidgets('Skeleton loops, pauses out of view and honors reduced motion',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    bool reduceMotion = false;
    late StateSetter update;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, setState) {
        update = setState;
        return MediaQuery(
          data:
              MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: const Column(children: [
                GrindSkeletonState(
                    label: 'Loading workouts',
                    layout: GrindSkeletonLayout.history),
                SizedBox(height: 1600),
              ]),
            ),
          ),
        );
      }),
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.binding.transientCallbackCount, 1);

    scroll.jumpTo(800);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    scroll.jumpTo(0);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 1);

    update(() => reduceMotion = true);
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    update(() => reduceMotion = false);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets(
      'Glass uses a solid surface with high contrast or reduced transparency',
      (tester) async {
    for (final (contrast, transparency) in [
      (false, false),
      (true, false),
      (false, true)
    ]) {
      await tester.pumpWidget(MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: AppTheme.lightTheme.copyWith(extensions: [
          GrindGlassTheme(reduceTransparency: transparency),
        ]),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(highContrast: contrast),
          child: child!,
        ),
        home: const Scaffold(body: GlassSurface(child: Text('Contrast check'))),
      ));
      // Live backdrop blur was removed for scroll performance in every mode.
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Contrast check'), findsOneWidget);
    }
  });

  testWidgets('Share card sends a PNG with an origin to the system sheet',
      (tester) async {
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final temp = Directory.systemTemp.createTempSync('grindx-share-test-');
    MethodCall? request;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(share, (call) async {
      request = call;
      return 'success';
    });
    messenger.setMockMethodCallHandler(pathProvider, (_) async => temp.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(share, null);
      messenger.setMockMethodCallHandler(pathProvider, null);
      temp.deleteSync(recursive: true);
    });
    const card = GrindShareCard(
        heading: 'Personal record',
        value: 'Bench press',
        caption: '100 kg × 5 reps');
    late BuildContext source;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(
        child: Builder(builder: (context) {
          source = context;
          return const SizedBox(width: 240, child: card);
        }),
      )),
    ));
    await tester.runAsync(() async {
      await card.share(source);
      expect(request?.method, 'shareFiles');
      final params = request!.arguments as Map<Object?, Object?>;
      final paths = (params['paths'] as List).cast<String>();
      final file = File(paths.single);
      final bytes = await file.readAsBytes();
      expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(params['originWidth'], greaterThan(0));
    });
  });

  testWidgets('Rest alerts replace the same OS alarm and handle exact denial',
      (tester) async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    const system = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];
    var exact = false;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(system, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' ||
        'requestNotificationsPermission' ||
        'areNotificationsEnabled' =>
          true,
        'canScheduleExactNotifications' ||
        'requestExactAlarmsPermission' =>
          exact,
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(system, null));
    const native = MethodChannel('grindx/workout');
    final voiceCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(native, (call) async {
      voiceCalls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));

    final service = FcmService.instance;
    final end = DateTime.now().add(const Duration(seconds: 90));
    expect(await service.updateRestAlert(end), RestAlertStatus.delayed);
    exact = true;
    expect(await service.updateRestAlert(end.add(const Duration(seconds: 15))),
        RestAlertStatus.exact);
    final alarms =
        calls.where((call) => call.method == 'zonedSchedule').toList();
    expect(alarms.length, 2);
    expect(alarms.first.arguments['id'], alarms.last.arguments['id']);
    expect(alarms.first.arguments['platformSpecifics']['scheduleMode'],
        'inexactAllowWhileIdle');
    expect(alarms.last.arguments['platformSpecifics']['scheduleMode'],
        'exactAllowWhileIdle');
    await service.updateRestAlert(null);
    expect(calls.last.method, 'cancel');
    expect(calls.last.arguments['id'], alarms.last.arguments['id']);

    voiceCalls.clear();
    calls.clear();
    expect(await service.updateRestAlert(end, cue: RestCue.voice),
        RestAlertStatus.exact);
    expect(voiceCalls.where((call) => call.arguments != null).single.arguments,
        end.millisecondsSinceEpoch);
    final scheduled =
        calls.singleWhere((call) => call.method == 'zonedSchedule');
    expect(scheduled.arguments['platformSpecifics']['playSound'], isFalse);
    await service.updateRestAlert(null);
    expect(voiceCalls.last.arguments, isNull);
  });

  testWidgets('Swipe right marks a set done and Undo restores a deleted row',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _TrainingState();
    addTearDown(state.dispose);
    await tester.pumpWidget(_app(
        state,
        AppTheme.darkTheme,
        WorkoutSessionScreen(
            initialPlan: WorkoutPlanRecord(
          localId: 'test-routine',
          name: 'Single lift',
          updatedAt: DateTime.now(),
          exercises: const [
            PlanExerciseItem(name: 'Bench press', sets: 1, weight: 50)
          ],
        ))));
    final rows = find.byWidgetPredicate((widget) =>
        widget is Dismissible && widget.secondaryBackground != null);
    await Scrollable.ensureVisible(tester.element(rows.first), alignment: .45);
    await tester.pump();
    final before = rows.evaluate().length;
    final check = find.bySemanticsLabel('Mark set 1 complete').first;
    final semantics = tester.ensureSemantics();
    expect(tester.getSemantics(check), containsSemantics(isChecked: false));
    await tester.drag(rows.first, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(rows.evaluate().length, before);
    expect(tester.getSemantics(check), containsSemantics(isChecked: true));
    await tester.drag(rows.first, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(check), containsSemantics(isChecked: false));
    semantics.dispose();
    await Scrollable.ensureVisible(tester.element(rows.last), alignment: .45);
    await tester.pump();
    await tester.drag(rows.last, const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(rows.evaluate().length, before - 1);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(rows.evaluate().length, before);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Removing and undoing restores the original exercise and sets',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _TrainingState();
    addTearDown(state.dispose);
    await tester.pumpWidget(_app(state, AppTheme.darkTheme,
        WorkoutSessionScreen(initialPlan: state.plans.first)));
    final remove = find.byTooltip('Remove exercise').first;
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Removed Bench press'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('50'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Load coach applies progression to the next working set',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _TrainingState();
    addTearDown(state.dispose);
    for (final daysAgo in [2, 5]) {
      state.history.add(WorkoutSessionRecord(
        localId: 'bench-$daysAgo',
        title: 'Bench day',
        durationMinutes: 30,
        calories: 0,
        totalVolume: 500,
        completedAt: DateTime.now().subtract(Duration(days: daysAgo)),
        exercises: const [
          WorkoutExerciseLog(
            exerciseName: 'Bench press',
            muscle: 'Chest',
            sets: [ExerciseSetLog(reps: 10, weight: 50, rpe: 8)],
          ),
        ],
      ));
    }
    await tester.pumpWidget(_app(state, AppTheme.darkTheme,
        WorkoutSessionScreen(initialPlan: state.plans.first)));
    await tester.tap(find.text('Start workout'));
    await tester.pump();
    final coach = find.text('Load coach').first;
    await Scrollable.ensureVisible(tester.element(coach), alignment: .35);
    await tester.pump();
    await tester.tap(coach.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Coach suggests'), findsOneWidget);
    await tester.tap(find.text('Use 52.5 kg'));
    await tester.pumpAndSettle();
    expect(find.text('52.5 kg'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Reminders use local recurrence and cancel unused weekdays',
      (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const clock = MethodChannel('grindx/device_clock');
    const system = MethodChannel('dexterous.com/flutter/local_notifications');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(clock, (_) async => 'Asia/Kolkata');
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(system, (call) async {
      calls.add(call);
      return call.method == 'requestNotificationsPermission' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(clock, null));
    addTearDown(() => messenger.setMockMethodCallHandler(system, null));
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final service = FlutterLocalNotificationsPlugin();
    await WorkoutReminderScheduler.apply(
        service, const WorkoutReminderSchedule(enabled: true, weekdays: {1, 3}),
        payload: '{}');
    final schedules =
        calls.where((call) => call.method == 'zonedSchedule').toList();
    expect(schedules, hasLength(2));
    for (final call in schedules) {
      expect(call.arguments['timeZoneName'], 'Asia/Kolkata');
      expect(call.arguments['scheduledDateTime'], contains('T18:00:00'));
    }
    expect(calls.where((call) => call.method == 'cancel'), hasLength(5));
    calls.clear();
    await WorkoutReminderScheduler.apply(
        service, const WorkoutReminderSchedule(),
        payload: '{}');
    expect(calls.where((call) => call.method == 'cancel'), hasLength(7));
  });

  test('Warm-up ramps round down in the selected units and close duplicates',
      () {
    expect(warmupRamp(0, imperial: false), isEmpty);
    expect(warmupRamp(double.nan, imperial: true), isEmpty);
    expect(warmupRamp(100, imperial: false).map((set) => set.weight),
        [40, 60, 80]);
    expect(
        warmupRamp(100 / 2.20462, imperial: true)
            .map((set) => (set.weight * 2.20462).round()),
        [40, 60, 80]);
    expect(warmupRamp(5, imperial: false).map((set) => set.weight), [2.5]);
  });

  test('Workout rating remains backward compatible and rejects invalid input',
      () {
    expect(WorkoutSessionRecord.fromJson({}).rating, isNull);
    expect(WorkoutSessionRecord.fromJson({'rating': 6}).rating, isNull);
    final record =
        WorkoutSessionRecord.fromJson({'rating': 4, 'notes': 'Felt strong'});
    expect(record.copyWith(synced: true).rating, 4);
    expect(record.toApiPayload()['notes'], 'Felt strong');
  });

  test('Strength trends use complete weeks and completed working sets', () {
    final date = DateTime(2026, 12, 12);
    final workouts = [
      for (final day in [16, 23, 30])
        WorkoutSessionRecord(
          localId: '$day',
          title: 'Strength',
          durationMinutes: 20,
          calories: 0,
          totalVolume: 245,
          completedAt: DateTime(2026, 11, day),
          exercises: const [
            WorkoutExerciseLog(exerciseName: 'Bench', sets: [
              ExerciseSetLog(reps: 3, weight: 50),
              ExerciseSetLog(reps: 3, weight: 200, setType: 'warmup'),
              ExerciseSetLog(reps: 3, weight: 300, completed: false),
            ]),
          ],
        ),
    ];
    final trends = strengthTrends(workouts, date);
    expect(trends.single.exercise, 'Bench');
    expect(trends.single.weeklyPeaks, everyElement(closeTo(55, .001)));
    expect(strengthTrends(workouts.take(2).toList(), date), isEmpty);
  });

  testWidgets(
      'New screens keep controls reachable at 1.6x text on a narrow phone',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final state = _TrainingState(offline: true);
    addTearDown(state.dispose);
    for (final (screen, expected) in <(Widget, String)>[
      (const TrainingPreferencesScreen(), 'Save preferences'),
      (const DataExportScreen(), 'Copy JSON'),
      (const WorkoutRemindersScreen(), 'Save reminder schedule'),
      (const CustomExerciseScreen(), 'Save exercise'),
      (const CoachReadinessScreen(), 'No recent training logged'),
      (
        const WorkoutFeedbackScreen(
            title: 'Heavy strength session',
            summary: '24:52 / 10 sets',
            initial: (rating: null, notes: '')),
        'Save workout'
      ),
    ]) {
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: screen,
        ),
      ));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(expected), 150,
          scrollable: find.byType(Scrollable).first);
      expect(find.text(expected).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  for (final (theme, width) in [
    (AppTheme.lightTheme, 360.0),
    (AppTheme.darkTheme, 390.0),
    (AppTheme.darkTheme, 800.0),
  ]) {
    void viewport(WidgetTester tester) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('Reorder, swap and routine assignment at $width',
        (tester) async {
      viewport(tester);
      final state = _TrainingState();
      addTearDown(state.dispose);
      await tester
          .pumpWidget(_app(state, theme, const PlanWeekCalendarScreen()));
      await tester.pumpAndSettle();
      expect(find.text('No workout scheduled'), findsOneWidget);
      await tester.tap(find.text('Assign routines'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upper body'));
      await tester.tap(find.text('Save assignments'));
      await tester.pumpAndSettle();
      expect(state.planCalendar[DateTime.now().weekday], {'routine'});
      await tester.ensureVisible(find.text('Open workout'));
      await tester.tap(find.text('Open workout'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Reorder'));
      await tester.tap(find.text('Reorder'));
      await tester.pumpAndSettle();
      final over = find.widgetWithText(ListTile, 'Overhead press');
      final bench = find.widgetWithText(ListTile, 'Bench press');
      expect(
          tester.getTopLeft(over).dy, greaterThan(tester.getTopLeft(bench).dy));
      await tester.tap(find.byTooltip('Move Overhead press earlier'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(over).dy, lessThan(tester.getTopLeft(bench).dy));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      final swap = find.byTooltip('Swap exercise').first;
      await tester.scrollUntilVisible(
        swap,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(swap);
      await tester.pumpAndSettle();
      final search = find.byType(TextField).last;
      await tester.enterText(search, 'Missing lift');
      await tester.pumpAndSettle();
      expect(find.text('No matching exercises'), findsOneWidget);
      await tester.enterText(search, 'squat');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Barbell squat'));
      await tester.pumpAndSettle();
      expect(find.text('Barbell squat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Strength draft restores paused with rest settings at $width',
        (tester) async {
      viewport(tester);
      final state = _TrainingState()..recoverDraft = true;
      addTearDown(state.dispose);
      state.strengthDraft = {
        'localId': 'draft',
        'title': 'Restored strength',
        'elapsedSeconds': 80,
        'restPreset': 75,
        'notes': 'Keep the same setup',
        'exercises': [
          const WorkoutExerciseLog(exerciseName: 'Bench press', sets: [
            ExerciseSetLog(reps: 3, weight: 50),
          ]).toJson(),
        ],
      };
      await tester.pumpWidget(
          _app(state, theme, const WorkoutSessionScreen(recoverDraft: true)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Session restored'), findsOneWidget);
      expect(find.text('01:20'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('01:20'), findsOneWidget);
      final settings = find.byTooltip('Session settings');
      await tester.ensureVisible(settings);
      await tester.tap(settings);
      await tester.pumpAndSettle();
      await tester.tap(find.text('90 s'));
      await tester.tap(find.text('Start rest automatically'));
      await tester.tap(find.text('Apply to this session'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.strengthDraft?['restPreset'], 90);
      expect(state.strengthDraft?['autoRest'], false);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Create an exercise from required fields at $width',
        (tester) async {
      viewport(tester);
      final state = _TrainingState();
      addTearDown(state.dispose);
      await tester.pumpWidget(_app(state, theme, const CustomExerciseScreen()));
      await tester.tap(find.text('Save exercise'));
      await tester.pump();
      expect(find.text('Enter an exercise name.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'Incline cable press');
      final menu = find.byType(DropdownButtonFormField<String>);
      await tester.tap(menu.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chest').last);
      await tester.pumpAndSettle();
      await tester.tap(menu.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cable').last);
      await tester.pumpAndSettle();
      final save = find.text('Save exercise');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(state.createdExercise?.name, 'Incline cable press');
      expect(state.createdExercise?.muscleKey, 'chest');
      expect(state.createdExercise?.equipment, 'Cable');
      expect(tester.takeException(), isNull);
    });

    testWidgets('First-run reminders require a saved schedule at $width',
        (tester) async {
      viewport(tester);
      final state = _TrainingState();
      addTearDown(state.dispose);
      await tester.pumpWidget(_app(state, theme, Builder(builder: (context) {
        return Scaffold(
            body: TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const ReminderSetupScreen(),
          )),
          child: const Text('Open setup'),
        ));
      })));
      await tester.tap(find.text('Open setup'));
      await tester.pumpAndSettle();
      expect(find.text('Make time to train'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(state.savedReminder, isNull);

      await tester.tap(find.text('Open setup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a schedule'));
      await tester.pumpAndSettle();
      expect(state.savedReminder, isNull);
      final save = find.text('Save reminder schedule');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(state.savedReminder?.enabled, isTrue);
      expect(find.text('Open setup'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Workout pause and feedback save at $width', (tester) async {
      viewport(tester);
      final state = _TrainingState();
      addTearDown(state.dispose);
      await tester.pumpWidget(_app(
          state,
          theme,
          WorkoutSessionScreen(
            initialPlan: WorkoutPlanRecord(
              localId: 'routine',
              name: 'Upper body',
              updatedAt: DateTime.now(),
              exercises: const [
                PlanExerciseItem(name: 'Bench press', sets: 1, weight: 50)
              ],
            ),
          )));
      await tester.tap(find.text('Start workout'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(RegExp('running. Tap to pause')));
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutPausedScreen), findsOneWidget);
      await tester.tap(find.text('Resume workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finish & save workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark All & Save'));
      await tester.pumpAndSettle();
      expect(find.text('How was it?'), findsOneWidget);
      await tester.tap(find.text('Great'));
      await tester.enterText(find.byType(TextField).last, 'Steady setup');
      final save = find.text('Save workout');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      expect(state.savedWorkout?.notes, 'Steady setup');
      expect(state.savedWorkout?.rating, 5);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets('Warm-up preview has a zero-weight state at $width',
        (tester) async {
      viewport(tester);
      final state = _TrainingState();
      addTearDown(state.dispose);
      for (final weight in [0.0, 100.0]) {
        await tester.pumpWidget(_app(
            state,
            theme,
            WarmupScreen(
              exercise: 'Bench press',
              workingKg: weight,
              imperial: false,
            )));
        expect(
            find.text(weight == 0 ? 'No weighted ramp available' : 'Warm-up 3'),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Settings, export, reminders and inbox at $width',
        (tester) async {
      viewport(tester);
      final state = _TrainingState(offline: true);
      addTearDown(state.dispose);
      await tester
          .pumpWidget(_app(state, theme, const TrainingNotificationsScreen()));
      expect(find.text('Loading notifications'), findsOneWidget);
      state.inbox.complete([]);
      await tester.pumpAndSettle();
      expect(find.text('You’re all caught up'), findsOneWidget);
      expect(find.textContaining('Offline'), findsOneWidget);

      await tester
          .pumpWidget(_app(state, theme, const TrainingPreferencesScreen()));
      await tester.tap(find.text('lb'));
      final save = find.text('Save preferences');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(state.savedSettings?.units, 'imperial');

      await tester
          .pumpWidget(_app(state, theme, const WorkoutRemindersScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Workout reminders'));
      await tester.pumpAndSettle();
      final schedule = find.text('Save reminder schedule');
      await tester.ensureVisible(schedule);
      await tester.tap(schedule);
      await tester.pumpAndSettle();
      expect(state.savedReminder?.enabled, isTrue);
      expect(state.savedReminder?.weekdays, {1, 3, 5});

      String? clipboard;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(() =>
          messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(_app(state, theme, const DataExportScreen()));
      await tester.tap(find.text('Copy JSON'));
      await tester.pumpAndSettle();
      final backup = jsonDecode(clipboard!) as Map<String, dynamic>;
      expect(backup['workouts'], isEmpty);
      expect(
          backup['localFeatures']['homeLayout']['order'], ['today', 'energy']);
      final run = CardioSessionRecord.fromJson(
          (backup['cardioSessions'] as List).single as Map<String, dynamic>);
      final day = DailyStepRecord.fromJson(
          (backup['dailySteps'] as List).single as Map<String, dynamic>);
      expect(run.durationSeconds, 73);
      expect(run.routePoints.last.startsSegment, isTrue);
      expect(run.synced, isFalse);
      expect(day.measuredSteps, 730);
      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy CSV'));
      await tester.pumpAndSettle();
      expect(clipboard, startsWith('collection,index,json'));
      expect(clipboard, contains('"cardioSessions",0,'));
      expect(clipboard, contains('"dailySteps",0,'));
      expect(clipboard, contains('"localFeatures",0,'));
      expect(tester.takeException(), isNull);
    });
  }
}

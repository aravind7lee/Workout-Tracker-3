import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/data_export_screen.dart';
import 'package:grindx_app/screens/plan_week_calendar_screen.dart';
import 'package:grindx_app/screens/training_settings_screens.dart';
import 'package:grindx_app/screens/warmup_screen.dart';
import 'package:grindx_app/screens/workout_feedback_screen.dart';
import 'package:grindx_app/screens/workout_reminders_screen.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/services/workout_reminders.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:provider/provider.dart';

class _TrainingState extends AppState {
  WorkoutSessionRecord? savedWorkout;
  WorkoutReminderSchedule? savedReminder;
  UserSettingsRecord? savedSettings;
  final inbox = Completer<List<TrainingNotificationRecord>>();
  Map<int, Set<String>> planCalendar = {};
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

  final bool offline;

  _TrainingState({this.offline = false});

  @override
  bool get isOnline => !offline;

  @override
  Future<void> logWorkout(WorkoutSessionRecord session) async =>
      savedWorkout = session;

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
      expect(clipboard, contains('"workouts": []'));
      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy CSV'));
      await tester.pumpAndSettle();
      expect(clipboard, startsWith('collection,index,json'));
      expect(tester.takeException(), isNull);
    });
  }
}

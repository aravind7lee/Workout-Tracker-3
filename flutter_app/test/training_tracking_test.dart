import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/data/muscle_focus.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/services/gps_tracker_service.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/trained_areas_card.dart';
import 'package:provider/provider.dart';

class _WorkoutState extends AppState {
  _WorkoutState(this.exercises);

  @override
  final List<ExerciseItem> exercises;
}

const _incline = ExerciseItem(
  id: 'chest-2',
  name: 'Incline Dumbbell Press',
  muscleGroup: 'Chest',
  muscleKey: 'chest',
  sets: '3x8-10',
  type: 'compound',
  difficulty: 'beginner',
  equipment: 'Dumbbell',
  videoUrl: '',
  formTips: [],
  commonMistakes: [],
  breathingTip: '',
  restPeriodTip: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Every bundled exercise has explicit primary muscle targets', () async {
    final data = await rootBundle.loadString('assets/data/exercises.json');
    final items = (jsonDecode(data) as List).map((item) =>
        ExerciseItem.fromJson(Map<String, dynamic>.from(item as Map)));
    expect(items.length, greaterThanOrEqualTo(170));
    for (final item in items) {
      expect(MuscleFocus.catalogTargets(item.id), isNotEmpty,
          reason: item.name);
    }
    expect(MuscleFocus.catalogTargets('chest-2'), {MuscleRegion.upperChest});
    expect(MuscleFocus.catalogTargets('shoulders-2'), {MuscleRegion.sideDelts});
  });

  test(
      'Check-ins retain yesterday, increment today, and break after a missed day',
      () {
    final days = {'2026-12-10', '2026-12-11'};
    expect(AppState.streakDaysOn(DateTime(2026, 12, 11), days), 2);
    expect(AppState.streakDaysOn(DateTime(2026, 12, 12), days), 2);
    expect(AppState.streakDaysOn(DateTime(2026, 12, 13), days), 0);
    expect(
        AppState.streakDaysOn(DateTime(2026, 12, 13), {...days, '2026-12-13'}),
        1);
  });

  test('GPS rejects stationary drift, long gaps, and speed outliers', () {
    bool accept(double meters, double seconds, double? speed) =>
        GpsTrackerService.acceptMovement(
          meters: meters,
          seconds: seconds,
          maxSpeed: 16,
          accuracy: 6,
          previousAccuracy: 6,
          reportedSpeed: speed,
        );
    expect(accept(12, 6, .1), isFalse);
    expect(accept(25, 50, 3), isFalse);
    expect(accept(100, 2, 4), isFalse);
    expect(accept(10, 4, 2.5), isTrue);
    expect(accept(15, 0, 2.5), isFalse);
  });

  test(
      'Route telemetry and splits round-trip without using old unmeasured routes',
      () {
    final data = CardioSessionRecord(
      localId: 'activity-split',
      activityType: 'Running',
      title: 'Morning run',
      durationMinutes: 12,
      completedAt: DateTime(2026, 12, 12, 7, 13),
      startedAt: DateTime(2026, 12, 12, 7),
      routePoints: [
        CardioRoutePoint(
            lat: 1,
            lng: 2,
            cumulativeMeters: 0,
            movingSeconds: 0,
            timestamp: DateTime.utc(2026, 12, 12),
            startsSegment: true),
        const CardioRoutePoint(
            lat: 1,
            lng: 2.02,
            cumulativeMeters: 2200,
            movingSeconds: 660,
            altitudeMeters: 16,
            endsLap: true),
      ],
    );
    final restored = CardioSessionRecord.fromJson(data.toJson());
    expect(restored.kilometerSplits, [300, 300]);
    expect(restored.movingSeconds, 660);
    expect(restored.totalSeconds, 780);
    expect(restored.laps.single, (seconds: 660, meters: 2200.0));
    expect(restored.routePoints.first.timestamp, DateTime.utc(2026, 12, 12));
    expect(restored.routePoints.last.altitudeMeters, 16);

    final steps = DailyStepRecord(
      dateKey: '2026-12-12',
      updatedAt: data.completedAt,
      measuredSteps: 12,
      hourlyMeasuredSteps: const {9: 3, 17: 9},
    );
    expect(DailyStepRecord.fromJson(steps.toJson()).hourlyMeasuredSteps,
        {9: 3, 17: 9});
  });

  testWidgets(
      'Add exercise configures each set, and edit reopens the saved values',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _WorkoutState([_incline]);
    addTearDown(state.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
          theme: AppTheme.darkTheme, home: const WorkoutSessionScreen()),
    ));
    final add = find.text('Add Exercise').first;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_incline.name));
    await tester.pumpAndSettle();
    expect(find.text('Upper chest'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Weight (kg)').first, '17.5');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Reps').first, '12');
    await tester.tap(find.widgetWithText(FilledButton, 'Add exercise'));
    await tester.pumpAndSettle();
    final edit = find.byTooltip('Edit exercise sets');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '17.5'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '12'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save sets'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Trained areas uses working sets in the selected date range',
      (tester) async {
    final now = DateTime.now();
    final prior = DateTime(now.year, now.month, now.day - now.weekday);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
          body: ListView(children: [
        TrainedAreasCard(catalog: const [
          _incline
        ], workouts: [
          WorkoutSessionRecord(
            localId: 'old-workout',
            title: 'Push',
            durationMinutes: 20,
            calories: 0,
            totalVolume: 0,
            completedAt: prior,
            exercises: const [
              WorkoutExerciseLog(
                  exerciseName: 'Incline Dumbbell Press',
                  muscle: 'Chest',
                  sets: [
                    ExerciseSetLog(reps: 10, weight: 16),
                    ExerciseSetLog(reps: 10, weight: 16, completed: false),
                    ExerciseSetLog(reps: 10, weight: 5, setType: 'warmup'),
                  ]),
            ],
          ),
        ]),
      ])),
    ));
    expect(
        find.text('No completed working sets in this period.'), findsOneWidget);
    await tester.tap(find.text('Last week'));
    await tester.pumpAndSettle();
    expect(find.text('Upper chest · 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Choose date range'));
    await tester.pumpAndSettle();
    expect(find.text('Select training dates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/body_weight_screen.dart';
import 'package:grindx_app/screens/training_insights_screen.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:provider/provider.dart';

class _ProgressState extends AppState {
  _ProgressState(this.hasWorkout);
  final bool hasWorkout;
  BodyMetricRecord? logged;

  @override
  List<WorkoutSessionRecord> get workouts => hasWorkout
      ? [
          WorkoutSessionRecord(
            localId: 'local',
            title: 'Bench',
            durationMinutes: 10,
            calories: 0,
            totalVolume: 100,
            completedAt: DateTime.now(),
            exercises: const [
              WorkoutExerciseLog(exerciseName: 'Bench', muscle: 'Chest', sets: [
                ExerciseSetLog(reps: 5, weight: 20),
                ExerciseSetLog(reps: 5, weight: 320, completed: false),
              ]),
            ],
          ),
        ]
      : [];

  @override
  UserSettingsRecord get settings =>
      const UserSettingsRecord(units: 'imperial');

  @override
  Future<void> logBodyMetric(BodyMetricRecord metric) async => logged = metric;
}

void main() {
  for (final (theme, width) in [
    (AppTheme.lightTheme, 360.0),
    (AppTheme.darkTheme, 390.0),
    (AppTheme.darkTheme, 800.0),
  ]) {
    for (final map in [true, false]) {
      testWidgets('Volume map=$map at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        for (final hasWorkout in [false, true]) {
          final state = _ProgressState(hasWorkout);
          addTearDown(state.dispose);
          await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: theme,
              home:
                  TrainingVolumeScreen(key: ValueKey(hasWorkout), showMap: map),
            ),
          ));
          await tester.pump();
          expect(
              find.text(
                  hasWorkout ? 'Volume by muscle' : 'No lifting volume yet'),
              findsOneWidget);
          if (hasWorkout) expect(find.text('220 lb'), findsNWidgets(2));
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('Body-weight ruler saves kg from lb at $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = _ProgressState(false);
      addTearDown(state.dispose);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(theme: theme, home: const BodyWeightScreen()),
      ));
      expect(find.text('Set your weight'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '220.5');
      final save = find.text('Save weight');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(state.logged?.weight, closeTo(100.02, .01));
      expect(tester.takeException(), isNull);
    });
  }
}

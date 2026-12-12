import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/body_weight_screen.dart';
import 'package:grindx_app/screens/coach_readiness_screen.dart';
import 'package:grindx_app/screens/program_schedule_screen.dart';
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
    for (final suggestions in [false, true]) {
      testWidgets('Coach suggestions=$suggestions at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        for (final hasWorkout in [false, true]) {
          final state = _ProgressState(hasWorkout);
          addTearDown(state.dispose);
          await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
                theme: theme,
                home: CoachReadinessScreen(suggestionsOnly: suggestions)),
          ));
          expect(
              find.text(!hasWorkout
                  ? 'No recent training logged'
                  : suggestions
                      ? 'Follow your usual plan'
                      : '97'),
              findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }

    for (final program in [false, true]) {
      testWidgets('Week view program=$program at $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        var opened = false;
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: ProgramScheduleScreen(
              title: 'Strength',
              program: program,
              sessions: [
                (
                  weekday: DateTime.now().weekday,
                  name: 'Bench',
                  detail: '',
                  exercises: ['Bench press'],
                  actionLabel: 'Open workout',
                  onOpen: () => opened = true
                ),
              ]),
        ));
        expect(find.text('Bench press'), findsOneWidget);
        await tester.tap(find.byTooltip('Next week'));
        await tester.pump();
        if (program) expect(find.text('Week 2'), findsOneWidget);
        final open = find.text('Open workout');
        await tester.ensureVisible(open);
        await tester.tap(open);
        expect(opened, isTrue);
        final l10n = MaterialLocalizations.of(
            tester.element(find.byType(ProgramScheduleScreen)));
        final now = DateTime.now();
        final next = DateTime(
            now.year, now.month, now.day - now.weekday + 8 + (now.weekday % 7));
        await tester.tap(find.byTooltip(l10n.formatFullDate(next)));
        await tester.pump();
        expect(find.text('No workout scheduled'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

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
          if (map) {
            expect(find.text('Load map'), findsOneWidget);
            expect(
                find.text(hasWorkout
                    ? '220 lb total volume'
                    : 'No lifting volume yet'),
                findsOneWidget);
            final chest = find.text('Chest').first;
            await tester.ensureVisible(chest);
            await tester.tap(chest);
            await tester.pump();
            final list = find.byType(Scrollable).first;
            tester.state<ScrollableState>(list).position.jumpTo(0);
            await tester.pump();
            expect(
                find.text(
                    hasWorkout ? 'Chest · 220 lb' : 'No lifting volume yet'),
                findsOneWidget);
          } else if (hasWorkout) {
            expect(find.text('Volume by muscle'), findsOneWidget);
            expect(find.text('220 lb'), findsNWidgets(2));
          } else {
            expect(find.text('No lifting volume yet'), findsOneWidget);
          }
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

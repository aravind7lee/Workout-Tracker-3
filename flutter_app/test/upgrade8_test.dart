import 'package:grindx_app/screens/workouts_history_details_screen.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/data/on_this_day.dart';
import 'package:grindx_app/data/weight_format.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/models/pr_capsule.dart';
import 'package:grindx_app/screens/analytics_profile_screen.dart';
import 'package:grindx_app/screens/fitness_hub_screens.dart';
import 'package:grindx_app/screens/library_screen.dart';
import 'package:grindx_app/screens/strength_trend_screen.dart';
import 'package:grindx_app/screens/my_profile_screen.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/screens/workout_sound_settings.dart';
import 'package:grindx_app/services/workout_sounds.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/glass.dart';
import 'package:grindx_app/widgets/grind_scrub_chart.dart';
import 'package:grindx_app/widgets/on_this_day_card.dart';
import 'package:grindx_app/widgets/set_value_ruler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _lift = ExerciseItem.fromJson({'name': 'Bench press', 'sets': '3x8'});

WorkoutSessionRecord _workout(DateTime date, double weight,
        {String name = 'Bench press', bool warmUp = true}) =>
    WorkoutSessionRecord(
      localId: '$name-$date',
      title: 'Strength session',
      durationMinutes: 30,
      calories: 100,
      totalVolume: weight * 5,
      completedAt: date,
      exercises: [
        WorkoutExerciseLog(exerciseName: name, sets: [
          ExerciseSetLog(weight: weight, reps: 5),
          if (warmUp)
            const ExerciseSetLog(weight: 999, reps: 5, setType: 'warmup'),
        ]),
      ],
    );

class _App extends AppState {
  _App({this.imperial = false});

  final bool imperial;
  final storage = <String, Object?>{};
  List<WorkoutSessionRecord> history = [];
  List<BodyMetricRecord> metrics = [];
  Map<String, dynamic>? draft;
  @override
  List<BodyMetricRecord> get bodyMetrics => metrics;

  @override
  List<({DateTime date, double bestWeight, double volume, int reps})>
      exerciseHistoryFor(String exerciseName) => [
            for (final workout in history)
              for (final exercise in workout.exercises)
                if (exercise.exerciseName == exerciseName)
                  (
                    date: workout.completedAt,
                    bestWeight: exercise.sets.first.weight,
                    volume: workout.totalVolume,
                    reps: exercise.sets.first.reps,
                  ),
          ];
  final sounds = <WorkoutSound>[];

  @override
  bool get initialized => true;
  @override
  bool get isOnline => false;
  @override
  UserProfile get currentUser => UserProfile(
      id: 'athlete', name: 'Test lifter', email: 'athlete@example.com');
  @override
  List<ExerciseItem> get exercises => [_lift];
  @override
  List<WorkoutSessionRecord> get workouts => history;
  @override
  UserSettingsRecord get settings =>
      UserSettingsRecord(units: imperial ? 'imperial' : 'metric');
  @override
  Future<void> loadExerciseReviews(String exerciseId) async {}
  @override
  Future<Map<String, Object?>> loadFeatureData() async => Map.of(storage);
  @override
  Future<Object?> updateFeatureData(
      String feature, Object? Function(Object?) update) async {
    final value = storage[feature] = update(storage[feature]);
    notifyListeners();
    return value;
  }

  @override
  Future<List<PrCapsule>> logWorkout(WorkoutSessionRecord session) async {
    history = [session, ...history];
    notifyListeners();
    return [];
  }

  @override
  Future<void> saveStrengthDraft(
      String? ownerId, Map<String, dynamic>? value) async {
    draft = value;
  }

  @override
  Future<bool> playWorkoutSound(WorkoutSound sound,
      {bool preview = false}) async {
    if (preview || storage[WorkoutSounds.key] == true) sounds.add(sound);
    return true;
  }
}

final _captures = Platform.environment['GRINDX_UPGRADE8_CAPTURES'];
final _fixCaptures = Platform.environment['GRINDX_UPGRADE8_FIX_CAPTURES'];
final _captureKey = GlobalKey();

Future<void> _mount(
  WidgetTester tester,
  _App state,
  Widget screen, {
  double width = 390,
  double scale = 1,
  bool dark = true,
  bool reduced = false,
  double height = 900,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.binding.setSurfaceSize(Size(width, height));
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: RepaintBoundary(
      key: _captureKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: Size(width, height),
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: screen,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String file,
    {bool fix = false}) async {
  final folder = fix ? _fixCaptures : _captures;
  if (folder == null) return;
  await tester.runAsync(() async {
    final boundary = _captureKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage();
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory(folder).create(recursive: true);
      await File('$folder/$file.png').writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Widget _chart() => Scaffold(
      appBar: AppBar(title: const Text('Volume')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GrindScrubChart(
            label: 'Session volume',
            unit: 'lb',
            bars: true,
            points: [
              (date: DateTime(2026, 8, 1), value: 400, display: '400 lb'),
              (date: DateTime(2026, 8, 2), value: 500, display: '500 lb'),
              (date: DateTime(2026, 8, 3), value: 415, display: '415 lb'),
            ],
          ),
          const SizedBox(height: 1000),
        ],
      ),
    );

WorkoutSessionScreen _session({int sets = 3, bool twoExercises = false}) =>
    WorkoutSessionScreen(
      initialPlan: WorkoutPlanRecord(
        localId: 'bench',
        name: 'Push workout',
        updatedAt: DateTime.now(),
        exercises: [
          PlanExerciseItem(
              name: 'Bench press', sets: sets, weight: 60, reps: '5'),
          if (twoExercises)
            PlanExerciseItem(
                name: 'Overhead press', sets: 2, weight: 35, reps: '8'),
        ],
      ),
    );

Future<void> _showVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  setUpAll(() async {
    // Use the shipping font metrics for the high text-scale layout tests.
    final fonts = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([fonts.load(), icons.load()]);
  });

  test('Comparison uses matching completed working sets in calendar windows',
      () {
    final now = DateTime(2026, 12, 14);
    final press = ExerciseItem.fromJson({'name': 'Overhead press'});
    final history = [
      _workout(DateTime(2026, 9, 14), 60),
      _workout(DateTime(2026, 9, 29), 100),
      _workout(DateTime(2026, 12, 12), 75),
      _workout(DateTime(2026, 9, 14), 45, name: press.name),
      _workout(DateTime(2026, 12, 13), 48, name: press.name),
    ];
    final result = onThisDay(history, [_lift, press], now)!;
    expect(result.exercise.name, _lift.name);
    expect(result.then.set.weight, 60);
    expect(result.now.set.weight, 75);
    expect(onThisDay(history.take(1), [_lift], now), isNull);
    expect(onThisDay([history.first, _workout(now, 55)], [_lift], now)!.gain,
        lessThan(0));
  });

  test('Ruler quantizes kg, lb and reps with upper and lower limits', () {
    expect(setRulerStep(61.4, 2.5, 999), 62.5);
    expect(setRulerStep(137.9, 5, 2200), 140);
    expect(setRulerStep(4.7, 1, 300), 5);
    expect(setRulerStep(-6, 2.5, 999), 0);
    expect(setRulerStep(1001, 2.5, 999), 999);
  });

  test(
      'Workout weight rounds consistently in kg and lb without changing inputs',
      () {
    expect(formatWorkoutWeight(60), '60');
    expect(formatWorkoutWeight(62.5), '62.5');
    expect(formatWorkoutWeight(60 * 2.20462), '132.3');
    expect(formatWorkoutWeight(75 * 2.20462), '165.3');
    expect(formatWorkoutWeight(0), '0');
  });

  testWidgets('One-hand navigation, markers, skip and finish remain reachable',
      (tester) async {
    final state = _App()..storage['oneHandWorkout'] = true;
    addTearDown(state.dispose);
    await _mount(tester, state, _session(twoExercises: true),
        reduced: true, width: 320, height: 645, scale: 2);
    await _showVisible(tester, find.text('Start workout'));
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();

    Future<void> tap(String label) async {
      final button = find.text(label);
      await _showVisible(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    final first = find.text('Previous set');
    await _showVisible(tester, first);
    expect(
        tester
            .widget<OutlinedButton>(
                find.ancestor(of: first, matching: find.byType(OutlinedButton)))
            .onPressed,
        isNull);
    expect(find.bySemanticsLabel('Set 1: current'), findsOneWidget);
    await tap('Next set');
    expect(find.text('Set 2 of 3'), findsOneWidget);
    await tap('Previous set');
    expect(find.text('Set 1 of 3'), findsOneWidget);
    await tap('Next exercise');
    expect(find.text('Set 1 of 2'), findsOneWidget);
    await tap('Previous exercise');
    expect(find.text('Set 1 of 3'), findsOneWidget);
    await tap('Skip set');
    expect(find.text('Set 2 of 3'), findsOneWidget);
    await tap('Done');
    expect(find.bySemanticsLabel('Set 2: done'), findsOneWidget);
    expect(find.text('Set 3 of 3'), findsOneWidget);
    expect(find.text('Set completed').hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tap('Finish & save workout');
    expect(find.text('Finish workout?'), findsOneWidget);
    await tap('Finish workout');
    expect(find.text('How was it?'), findsOneWidget);
    await tap('Save workout');
    final saved = state.history.single;
    expect(saved.exercises.single.exerciseName, 'Bench press');
    expect(saved.exercises.single.sets.single.weight, 60);
    expect(saved.exercises.single.sets.single.reps, 5);
    expect(saved.exercises.single.sets.single.completed, isTrue);
    expect(state.draft, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Chart scale handles zero, single, equal, narrow and large ranges cleanly',
      (tester) async {
    final haptics = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final state = _App();
    addTearDown(state.dispose);
    Future<void> show(List<double> values, {bool bars = false}) => _mount(
        tester,
        state,
        Scaffold(
            body: Padding(
          padding: const EdgeInsets.all(16),
          child: GrindScrubChart(
            label: 'Test weight chart',
            unit: 'kg',
            bars: bars,
            points: [
              for (final (index, value) in values.indexed)
                (
                  date: DateTime(2026, 4, 1 + index),
                  value: value,
                  display: '${formatWorkoutWeight(value)} kg'
                ),
            ],
          ),
        )),
        width: 320,
        scale: 2);

    await show([]);
    expect(find.text('No data in this period'), findsOneWidget);
    for (final values in [
      [0.0],
      [0.0, 0.0]
    ]) {
      await show(values, bars: true);
      expect(find.text('0 kg'), findsOneWidget);
      expect(find.text('1 kg'), findsOneWidget);
    }
    for (final values in [
      [72.0],
      [72.0, 72.0],
      [72.0, 72.01]
    ]) {
      await show(values);
      expect(find.text('68 kg'), findsOneWidget);
      expect(find.text('76 kg'), findsOneWidget);
      expect(find.text('0 kg'), findsNothing);
    }
    await show([1800, 10000, 47000], bars: true);
    final labels = find.byWidgetPredicate((widget) =>
        widget is Text && RegExp(r'^[\d.]+k? kg$').hasMatch(widget.data ?? ''));
    final names =
        tester.widgetList<Text>(labels).map((text) => text.data).toList();
    expect(names, ['50k kg', '37.5k kg', '25k kg', '12.5k kg', '0 kg']);
    final rectangles = labels
        .evaluate()
        .map((element) => tester.getRect(find.byWidget(element.widget)))
        .toList();
    for (var i = 0; i < rectangles.length; i++) {
      expect(rectangles[i].left, greaterThanOrEqualTo(16));
      if (i > 0) {
        expect(rectangles[i].top, greaterThan(rectangles[i - 1].bottom));
      }
    }
    final hit = find.descendant(
        of: find.byType(GrindScrubChart),
        matching: find.byType(GestureDetector));
    final box = tester.getRect(hit);
    await tester.tapAt(Offset(box.left + 1, box.center.dy));
    await tester.pump();
    await tester.tapAt(Offset(box.left + 1, box.center.dy));
    await tester.pump();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    expect(find.textContaining('· 1800 kg'), findsOneWidget);
    final semanticSlider = tester.widget<Semantics>(find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Test weight chart'));
    semanticSlider.properties.onIncrease!();
    await tester.pump();
    expect(find.textContaining('· 10000 kg'), findsOneWidget);
    await tester.tapAt(Offset(box.right - 1, box.center.dy));
    await tester.pump();
    expect(find.textContaining('· 47000 kg'), findsOneWidget);
    expect(haptics, List.filled(3, 'HapticFeedbackType.lightImpact'));
    expect(tester.takeException(), isNull);
  });

  test('Sound guard leaves room for both rest cues', () {
    final now = DateTime(2026);
    expect(WorkoutSounds.nearRestCue(now.add(const Duration(seconds: 10)), now),
        isTrue);
    expect(
        WorkoutSounds.nearRestCue(
            now.subtract(const Duration(milliseconds: 200)), now),
        isTrue);
    expect(WorkoutSounds.nearRestCue(now.add(const Duration(seconds: 8)), now),
        isFalse);
  });

  for (final width in [320.0, 390.0, 840.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final dark in [false, true]) {
        final tag =
            '${width.round()}-${dark ? 'dark' : 'light'}-${(scale * 100).round()}';
        if (width <= 390) {
          testWidgets('Refined workout, all charts and weight precision $tag',
              (tester) async {
            final state = _App(imperial: dark)
              ..storage['oneHandWorkout'] = true;
            addTearDown(state.dispose);
            final now = DateTime.now();
            final monday =
                DateTime(now.year, now.month, now.day - now.weekday + 1);
            state.history = [
              _workout(DateTime(now.year, now.month - 3, now.day), 60),
              for (var week = 3; week >= 1; week--)
                _workout(
                    DateTime(
                        monday.year, monday.month, monday.day - week * 7 + 3),
                    65 + (3 - week) * 2.5),
              _workout(DateTime(now.year, now.month, now.day - 1), 72.5),
              _workout(now, 75, warmUp: false),
            ];
            state.metrics = [
              for (var i = 3; i >= 0; i--)
                BodyMetricRecord(
                    localId: '$i',
                    weight: 73 - i * .15,
                    date: now.subtract(Duration(days: i))),
            ];

            Future<void> show(Widget screen) => _mount(tester, state, screen,
                width: width, scale: scale, dark: dark, reduced: true);
            Future<void> capture(String name) =>
                _capture(tester, '$name-$tag', fix: true);

            await show(_session());
            await _showVisible(tester, find.text('Start workout'));
            await tester.tap(find.text('Start workout'));
            await tester.pumpAndSettle();
            final expected = dark ? '132.3 lb × 5' : '60 kg × 5';
            expect(find.text(expected), findsOneWidget);
            final sessionScroll =
                find.byKey(const PageStorageKey('one-hand-set-list'));
            final position = tester
                .state<ScrollableState>(find
                    .descendant(
                        of: sessionScroll, matching: find.byType(Scrollable))
                    .first)
                .position;
            for (var set = 1; set <= 3; set++) {
              expect(find.text('Set $set of 3'), findsOneWidget);
              position.jumpTo(0);
              await tester.pumpAndSettle();
              expect(find.text('Done').hitTestable(), findsOneWidget);
              await capture('one-hand-set-$set');
              if (set < 3) {
                await tester.tap(find.text('Done'));
                await tester.pumpAndSettle();
                ScaffoldMessenger.of(tester.element(find.text('Done')))
                    .removeCurrentSnackBar();
                await tester.pumpAndSettle();
                expect(find.bySemanticsLabel('Set $set: done'), findsOneWidget);
              }
            }
            await _showVisible(tester, find.text('Finish & save workout'));
            if (scale == 2) await capture('one-hand-actions');

            await show(Scaffold(
              appBar: AppBar(title: const Text('Home')),
              body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [OnThisDayCard(state: state)]),
            ));
            expect(find.textContaining(expected), findsOneWidget);
            expect(find.textContaining(dark ? '165.3 lb × 5' : '75 kg × 5'),
                findsOneWidget);
            await capture('on-this-day');

            Future<void> chart(
              String label,
              String file, {
              double? expectedValue,
            }) async {
              final finder = find.byWidgetPredicate((widget) =>
                  widget is GrindScrubChart && widget.label == label);
              await _showVisible(tester, finder);
              await Scrollable.ensureVisible(tester.element(finder),
                  alignment: .4);
              await tester.pumpAndSettle();
              final renderedChart = tester.widget<GrindScrubChart>(finder);
              expect(renderedChart.unit, dark ? 'lb' : 'kg');
              if (expectedValue != null) {
                expect(renderedChart.points.last.value,
                    closeTo(expectedValue, .001));
              }
              final plot = find.descendant(
                  of: finder, matching: find.byKey(GrindScrubChart.plotKey));
              expect(plot.hitTestable(), findsOneWidget);
              final axis = find.descendant(
                  of: finder,
                  matching: find.byWidgetPredicate((widget) =>
                      widget is Semantics &&
                      (widget.properties.label?.startsWith('Scale: ') ??
                          false)));
              expect(axis, findsOneWidget);
              await capture(file);
              expect(tester.takeException(), isNull);
            }

            await show(const AnalyticsProfileScreen());
            await chart('Volume lifted', 'volume-chart');
            await chart('Body weight', 'body-weight-chart');
            await show(ExerciseDetailScreen(exercise: _lift));
            await chart('Strength progression', 'exercise-chart');
            await show(const StrengthTrendScreen());
            final peak =
                strengthTrends(state.workouts, now).single.weeklyPeaks.last;
            await chart(
                'Bench press estimated one-rep max', 'strength-trends-chart',
                expectedValue: peak * (dark ? 2.20462 : 1));
            await show(const ProgressReportScreen());
            await chart('Daily lifting volume', 'daily-volume-chart');
            await tester.pumpWidget(const SizedBox.shrink());
          });
        }
        testWidgets('Upgrade surfaces reflow $tag', (tester) async {
          final state = _App(imperial: dark);
          addTearDown(state.dispose);
          final now = DateTime.now();
          state.history = [
            _workout(DateTime(now.year, now.month - 3, now.day), 60),
            _workout(now, 75),
          ];
          Future<void> show(Widget screen) => _mount(tester, state, screen,
              width: width, scale: scale, dark: dark);
          Future<void> capture(String name) =>
              width > 390 ? Future.value() : _capture(tester, '$name-$tag');

          await show(ExerciseDetailScreen(exercise: _lift));
          for (final label in ['+ Plan', 'Form', 'Log Set']) {
            final labelWidget = find.text(label);
            expect(labelWidget, findsOneWidget);
            expect(tester.widget<Text>(labelWidget).overflow, isNull);
            expect(
                tester
                    .getSize(find
                        .ancestor(
                            of: labelWidget,
                            matching: find.byType(OutlinedButton))
                        .first)
                    .height,
                greaterThanOrEqualTo(48));
          }
          await _showVisible(tester, find.text('+ Plan'));
          await capture('exercise-actions');

          await show(const MyProfileScreen());
          await tester.scrollUntilVisible(find.text('Delete account'), 260);
          await _showVisible(tester, find.text('Delete account'));
          expect(find.text('Log out'), findsOneWidget);
          expect(find.text('Delete account').hitTestable(), findsOneWidget);
          await capture('profile');

          await show(_chart());
          expect(find.textContaining('415 lb'), findsOneWidget);
          final plot = find
              .descendant(
                of: find.byType(GrindScrubChart),
                matching: find.byType(GestureDetector),
              )
              .first;
          final rect = tester.getRect(plot);
          await tester.tapAt(Offset(rect.left + 15, rect.center.dy));
          await tester.pump();
          expect(find.textContaining('· 400 lb'), findsOneWidget);
          await capture('chart');

          await show(_session());
          final weight = find.bySemanticsLabel(RegExp(r'^Set 1 weight,'));
          await _showVisible(tester, weight);
          await tester.tap(weight);
          await tester.pumpAndSettle();
          expect(find.byType(SetValueRuler), findsOneWidget);
          await capture('ruler');
          await _showVisible(tester, find.text('Cancel'));
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          await _showVisible(tester, find.text('Start workout'));
          await tester.tap(find.text('Start workout').hitTestable());
          await tester.pumpAndSettle();
          expect(find.text('Finish & save workout'), findsOneWidget);
          final hand = find.byKey(const ValueKey('one-hand-workout'));
          await _showVisible(tester, hand);
          await tester.tap(hand);
          await tester.pumpAndSettle();
          expect(find.text('Done'), findsOneWidget);
          await capture('one-hand');
          await tester.pumpWidget(const SizedBox.shrink());

          await show(const WorkoutsHistoryScreen());
          final historyCard = find.text('Strength session').hitTestable().first;
          await tester.tap(historyCard);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 140));
          await capture('motion');
          await tester.pumpAndSettle();

          await show(const WorkoutSoundSettings());
          expect(
              tester
                  .widget<SwitchListTile>(find.byType(SwitchListTile).first)
                  .value,
              false);
          await tester.tap(find.text('Sounds'));
          await tester.pumpAndSettle();
          expect(state.storage[WorkoutSounds.key], true);
          expect(
              tester
                  .widget<SwitchListTile>(find.byType(SwitchListTile).first)
                  .value,
              true);
          expect(find.text('Could not save Sounds. Try again.'), findsNothing);
          await tester.ensureVisible(
              find.byTooltip('Preview set completed sound'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Preview set completed sound'));
          await tester.pumpAndSettle();
          expect(state.sounds, [WorkoutSound.set]);
          await capture('sounds');

          await show(Scaffold(
            appBar: AppBar(title: const Text('Home')),
            body: ListView(
                padding: const EdgeInsets.all(16),
                children: [OnThisDayCard(state: state)]),
          ));
          expect(find.text('On this day'), findsOneWidget);
          await capture('on-this-day');
          await tester.tap(find.byTooltip('Dismiss comparison for today'));
          await tester.pumpAndSettle();
          expect(find.text('On this day'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  }

  testWidgets('One-hand set completion shares draft, records feedback and Undo',
      (tester) async {
    final state = _App()..storage[WorkoutSounds.key] = true;
    addTearDown(state.dispose);
    await _mount(tester, state, _session(), reduced: true);
    await _showVisible(tester, find.text('Start workout'));
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    final hand = find.byKey(const ValueKey('one-hand-workout'));
    await _showVisible(tester, hand);
    await tester.tap(hand);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Increase weight'));
    await tester.tap(find.byTooltip('Increase reps'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 450));
    final workout =
        (state.draft!['exercises'] as List).first as Map<String, dynamic>;
    final first = (workout['sets'] as List).first as Map<String, dynamic>;
    expect(first['completed'], true);
    expect(first['weight'], 62.5);
    expect(first['reps'], 6);
    expect(state.sounds, [WorkoutSound.record]);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Set 1 of 3'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(state.sounds, [WorkoutSound.record]);
    expect(state.storage['oneHandWorkout'], true);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Last one-hand set opens the normal finish flow', (tester) async {
    final state = _App()..storage['oneHandWorkout'] = true;
    addTearDown(state.dispose);
    await _mount(tester, state, _session(sets: 1), reduced: true);
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<SwitchListTile>(
                find.byKey(const ValueKey('one-hand-workout')))
            .value,
        true);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('How was it?'), findsOneWidget);
    expect(find.text('Save workout'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Undo completion'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Ruler drag, exact entry and cancel work with an active editor',
      (tester) async {
    final state = _App(imperial: true);
    addTearDown(state.dispose);
    await _mount(tester, state, _session(), reduced: true);
    final weight = find.bySemanticsLabel(RegExp(r'^Set 1 weight,'));
    await _showVisible(tester, weight);
    await tester.tap(weight);
    await tester.pumpAndSettle();
    final ruler = find.byType(SetValueRuler);
    final before = tester.widget<SetValueRuler>(ruler).value;
    await tester.drag(ruler, const Offset(-95, 0));
    await tester.pumpAndSettle();
    final dragged = tester.widget<SetValueRuler>(ruler).value;
    expect(dragged, isNot(before));
    expect(dragged % 5, 0);
    await _showVisible(tester, find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await _showVisible(tester, weight);
    await tester.tap(weight);
    await tester.pumpAndSettle();
    expect(tester.widget<SetValueRuler>(ruler).value, before);
    await tester.tap(find.text('8').last);
    await tester.tap(find.text('.').last);
    await tester.tap(find.text('5').last);
    await tester.pump();
    expect(tester.widget<SetValueRuler>(ruler).value, 8.5);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Chart horizontal scrub selects a point and vertical drag scrolls',
      (tester) async {
    final state = _App();
    addTearDown(state.dispose);
    await _mount(tester, state, _chart(), reduced: true);
    final hit = find
        .descendant(
            of: find.byType(GrindScrubChart),
            matching: find.byType(GestureDetector))
        .first;
    final bounds = tester.getRect(hit);
    await tester.dragFrom(Offset(bounds.right - 20, bounds.center.dy),
        Offset(-bounds.width / 2, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('· 500 lb'), findsOneWidget);
    await tester.drag(hit, const Offset(0, -240));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.pixels, greaterThan(0));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Glass sheets still remove motion under reduced motion',
      (tester) async {
    final state = _App();
    addTearDown(state.dispose);
    await _mount(tester, state, Scaffold(body: Builder(builder: (context) {
      return TextButton(
        onPressed: () => showGlassSheet<void>(
            context: context,
            builder: (_) =>
                const SizedBox(height: 80, child: Text('Sheet content'))),
        child: const Text('Open sheet'),
      );
    })), reduced: true);
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Sheet content').hitTestable(), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });
}

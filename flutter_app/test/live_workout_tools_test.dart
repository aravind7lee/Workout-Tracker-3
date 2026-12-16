import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/state/live_workout.dart';
import 'package:grindx_app/widgets/muscle_focus_diagram.dart';

import 'package:grindx_app/screens/iron_forge_screen.dart';
import 'package:grindx_app/services/barcode_food_lookup.dart';
import 'package:grindx_app/widgets/ghost_lifter.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/glass.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:grindx_app/models/workout_tip.dart';
import 'package:grindx_app/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Exercise equipment symbols have an accessible text label',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: ExerciseMuscleThumbnail(
        exercise: ExerciseItem.fromJson({
          'name': 'Incline Dumbbell Press',
          'equipment': 'Dumbbell',
        }),
      ),
    ));
    expect(find.bySemanticsLabel('Equipment: Dumbbell'), findsOneWidget);
    expect(find.text('DB'), findsNothing);
    semantics.dispose();
  });

  for (final dark in [false, true]) {
    testWidgets(
        'Glass text keeps AA contrast against the worst backdrop dark=$dark',
        (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: Scaffold(
            body: Center(
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: dark ? Colors.white : Colors.black,
              child: const GlassSurface(
                ambient: true,
                child: SizedBox(width: 320, height: 140),
              ),
            ),
          ),
        )),
      ));
      final text = GrindColors.mutedOf(key.currentContext!).computeLuminance();
      // Sample the finished glass so backdrop filtering and the sheen are both included.
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final contrast = await tester.runAsync(() async {
        final rendered = await boundary.toImage();
        try {
          final rgba = (await rendered.toByteData())!;
          var minimum = double.infinity;
          for (var y = 16; y < 124; y += 2) {
            for (var x = 24; x < 296; x += 2) {
              final pixel = (y * rendered.width + x) * 4;
              final background = Color.fromARGB(255, rgba.getUint8(pixel),
                      rgba.getUint8(pixel + 1), rgba.getUint8(pixel + 2))
                  .computeLuminance();
              final ratio = dark
                  ? (text + .05) / (background + .05)
                  : (background + .05) / (text + .05);
              if (ratio < minimum) minimum = ratio;
            }
          }
          return minimum;
        } finally {
          rendered.dispose();
        }
      });
      expect(contrast, greaterThanOrEqualTo(4.5));
    });
  }

  test('Only one editor owns the workout and countdown uses the deadline', () {
    final live = LiveWorkout();
    addTearDown(live.dispose);
    final editor = Object();
    final other = Object();
    final now = DateTime(2026);
    final snapshot = LiveWorkoutSnapshot(
      id: 'training',
      exercise: 'Press',
      setNumber: 2,
      paused: false,
      restDeadline: now.add(const Duration(milliseconds: 1100)),
    );
    final clock = WorkoutSessionClock()..carriedSeconds = 120;
    expect(live.claim(editor, clock: clock), isTrue);
    expect(live.claim(other), isFalse);
    live.publish(editor, snapshot);
    expect(live.value?.remainingAt(now), 2);
    expect(live.value?.remainingAt(now.add(const Duration(seconds: 2))), 0);
    live.release(editor);
    expect(live.value, snapshot);
    expect(live.claim(other), isTrue);
    expect(live.clock, same(clock));
    expect(live.clock?.elapsedSeconds, 120);
    live.clear();
    expect(live.value, isNull);
  });
  test('Returning from a pushed workout waits for the old editor to release',
      () async {
    final live = LiveWorkout();
    addTearDown(live.dispose);
    final editor = Object();
    expect(live.claim(editor), isTrue);
    var released = false;
    final release = live.editorReleased.then((_) => released = true);
    await Future<void>.delayed(Duration.zero);
    expect(released, isFalse);
    live.release(editor);
    await release;
    expect(released, isTrue);
    expect(live.claim(Object()), isTrue);
  });

  test('Ghost history skips warm-ups and unfinished sets', () {
    const history = [
      ExerciseSetLog(reps: 5, weight: 40, setType: 'warmup'),
      ExerciseSetLog(reps: 3, weight: 100, completed: false),
      ExerciseSetLog(reps: 8, weight: 80),
    ];
    expect(ghostSetAt(history, 0)?.weight, 80);
    expect(ghostSetAt(history, 1), isNull);
  });

  test(
      'Forge combines historic milestones and existing records without duplicates',
      () {
    WorkoutSessionRecord workout(int day, double weight) =>
        WorkoutSessionRecord(
          localId: '$day',
          title: 'Push',
          durationMinutes: 10,
          calories: 20,
          totalVolume: 100,
          completedAt: DateTime(2026, 10, day),
          exercises: [
            WorkoutExerciseLog(exerciseName: 'Bench press', sets: [
              const ExerciseSetLog(reps: 1, weight: 100, setType: 'warmup'),
              ExerciseSetLog(reps: 5, weight: weight),
            ]),
          ],
        );
    final rack = forgedRecords(
      [workout(4, 80), workout(3, 75), workout(2, 70), workout(1, 72)],
      [
        PersonalRecord(
            exerciseName: 'BENCH PRESS',
            maxWeight: 80,
            maxReps: 5,
            achievedAt: DateTime(2026, 10, 4))
      ],
    );
    expect(rack.map((record) => record.maxWeight), [80, 75, 72]);
  });

  test('Barcode lookup sends no account data and rejects missing values',
      () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v2/product/3017620422003');
      expect(request.url.host, 'world.openfoodfacts.org');
      expect(request.headers['user-agent'], 'GrindX Workout Tracker');
      expect(request.headers['authorization'], isNull);
      return http.Response(
          '{"status":1,"product":{"product_name":"Test product","nutriments":{"energy_100g":418.4,"proteins_100g":1,"carbohydrates_100g":2,"fat_100g":3}}}',
          200);
    });
    final food = await BarcodeFoodLookup.find('3017620422003', client: client);
    expect(food.calories, closeTo(100, .001));
    expect(food.servingGrams, 100);
    await expectLater(
      BarcodeFoodLookup.find('3017620422003',
          client: MockClient((_) async => http.Response(
              '{"status":1,"product":{"product_name":"Test product"}}', 200))),
      throwsA(BarcodeLookupFailure.incomplete),
    );
    await expectLater(
      BarcodeFoodLookup.find('3017620422003',
          client: MockClient((_) async => http.Response('{"status":0}', 404))),
      throwsA(BarcodeLookupFailure.unknown),
    );
  });

  test('Barcode lookup tries GTIN variants, skips misreads and fills gaps',
      () async {
    expect(BarcodeFoodLookup.checksumOk('3017620422003'), isTrue);
    expect(BarcodeFoodLookup.checksumOk('3017620422004'), isFalse);
    expect(BarcodeFoodLookup.checksumOk('04252614'), isTrue); // UPC-E
    expect(BarcodeFoodLookup.codeVariants('012345678905'),
        containsAll(['012345678905', '0012345678905']));
    final asked = <String>[];
    final food = await BarcodeFoodLookup.find('012345678905',
        client: MockClient((request) async {
      asked.add(request.url.pathSegments.last);
      if (request.url.pathSegments.last != '0012345678905') {
        return http.Response('{"status":0}', 404);
      }
      return http.Response(
          '{"status":1,"product":{"product_name":"","brands":"Acme","serving_quantity":50,'
          '"nutriments":{"energy-kcal_serving":50,"proteins_serving":5,"fat_serving":3.33}}}',
          200);
    }));
    expect(asked.first, '012345678905');
    expect(food.name, 'Acme');
    expect(food.calories, closeTo(100, .001));
    expect(food.protein, closeTo(10, .001));
    expect(food.carbs, 0);
  });

  test('Workout tips can be dismissed individually and replayed', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    addTearDown(state.dispose);
    await state.dismissWorkoutTip(WorkoutTip.swipe);
    expect(state.hasSeenWorkoutTip(WorkoutTip.swipe), isTrue);
    expect(state.hasSeenWorkoutTip(WorkoutTip.rest), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('workout_seen_tips'), ['swipe']);
    await state.replayWorkoutTips();
    expect(state.hasSeenWorkoutTip(WorkoutTip.swipe), isFalse);
    expect(prefs.getStringList('workout_seen_tips'), isNull);
  });
}

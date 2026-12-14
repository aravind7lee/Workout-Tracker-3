import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/data/cardio_feature_metrics.dart';
import 'package:grindx_app/data/energy_battery.dart';
import 'package:grindx_app/data/nutrition_features.dart';
import 'package:grindx_app/data/qr_plan.dart';
import 'package:grindx_app/data/step_features.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/edit_home.dart';

CardioRoutePoint point(double lng, double? time,
        {bool segment = false, double? altitude}) =>
    CardioRoutePoint(
        lat: 0,
        lng: lng,
        movingSeconds: time,
        startsSegment: segment,
        altitudeMeters: altitude);
CardioSessionRecord session(
        String id, List<CardioRoutePoint> points, DateTime date,
        {int steps = 0, int calories = 0, String source = 'measured_timer'}) =>
    CardioSessionRecord(
        localId: id,
        activityType: 'Running',
        title: id,
        durationMinutes: 10,
        routePoints: points,
        completedAt: date,
        steps: steps,
        calories: calories,
        source: source);

void main() {
  final now = DateTime(2026, 12, 14, 18);
  test(
      'Ghost Race interpolates time, compares at matched distance and hides gaps off route',
      () {
    final race = GhostRace([point(0, 0), point(.001, 20), point(.002, 40)]);
    final frame = race.at(10, point(.001, null), 111)!;
    expect(frame.ghost.lng, closeTo(.0005, .000001));
    expect(frame.gap!.seconds, closeTo(10, .01));
    expect(frame.gap!.meters, closeTo(55.4, 1));
    expect(race.at(15, point(.003, null), 250)!.gap, isNull);
    expect(
        GhostRace([point(0, null), point(.001, null)]).at(5, null, 0), isNull);
  });

  test('Explored distance does not duplicate earlier paths or join pause gaps',
      () {
    final first = session(
        'First',
        [
          point(0, 0),
          point(.001, 20),
          point(.1, 20, segment: true),
          point(.101, 40),
        ],
        now.subtract(const Duration(days: 1)));
    final repeated = session(
        'Again',
        [
          point(.001, 0),
          point(0, 20),
          point(.2, 20, segment: true),
          point(.201, 40),
        ],
        now);
    final map = ExploredDistance.fromSessions([repeated, first]);
    expect(map.totalMeters, closeTo(333.6, 1));
    expect(map.latestMeters, closeTo(111.2, 1));
  });

  test(
      'Elevation smooths outliers and excludes discontinuities and poster trims both ends',
      () {
    final points = [
      for (var i = 0; i < 7; i++)
        point(i * .001, i * 10, altitude: i == 3 ? 300 : 100 + i * 5),
      point(.01, 60, segment: true, altitude: 500),
      point(.011, 70, altitude: 500),
    ];
    final elevation = RouteElevation(points);
    expect(elevation.segments.length, 2);
    expect(elevation.high, 500);
    expect(elevation.climb, lessThan(40));
    expect(elevation.climb, greaterThan(5));
    expect(RouteElevation([point(0, 0), point(.1, 2)]).segments, isEmpty);
    final trimmed = posterRoute(points, hideEnds: true);
    expect(trimmed.first.lng, closeTo(.0018, .00005));
    expect(trimmed.last.lng, lessThan(.006));
    expect(posterRoute([point(0, 0), point(.001, 5)], hideEnds: true), isEmpty);
  });

  test('Journey uses one entry per day and subtracts its starting baseline',
      () {
    const trail = StepJourney(JourneyTrail.everest, '2026-12-13', 2);
    final days = [
      DailyStepRecord(dateKey: '2026-12-12', distanceKm: 10, updatedAt: now),
      DailyStepRecord(dateKey: '2026-12-13', distanceKm: 3, updatedAt: now),
      DailyStepRecord(dateKey: '2026-12-14', distanceKm: 4, updatedAt: now),
      DailyStepRecord(
          dateKey: '2026-12-14',
          distanceKm: 2,
          updatedAt: now.subtract(const Duration(minutes: 2))),
    ];
    expect(trail.distance(days), 5);
    expect(trail.reached(65), 2);
    expect(
        StepJourney.decode([trail.mark(4).toJson()]).single.finished, isTrue);
  });

  test('Goal Rescue uses recent measured cadence or 110 and hides before 17:00',
      () {
    final today = DailyStepRecord(
        dateKey: '2026-12-14',
        measuredSteps: 5600,
        goalSteps: 8000,
        updatedAt: now);
    final sample = DailyStepRecord(
        dateKey: '2026-12-13',
        measuredSteps: 1200,
        activeMinutes: 10,
        updatedAt: now);
    final walk = CardioSessionRecord(
      localId: 'walk',
      activityType: 'Walking',
      title: 'Evening walk',
      durationMinutes: 10,
      steps: 1000,
      source: 'measured_timer',
      completedAt: now.subtract(const Duration(days: 1)),
    );
    expect(goalRescue(now, today, [sample], recentSessions: [walk]),
        (steps: 2400, minutes: 24));
    expect(goalRescue(now, today, [sample]), (steps: 2400, minutes: 20));
    expect(goalRescue(now, today, []), (steps: 2400, minutes: 22));
    expect(
        goalRescue(now.subtract(const Duration(hours: 2)), today, []), isNull);
    expect(goalRescue(now, today.copyWith(measuredSteps: 8000), []), isNull);
  });

  test('Plate and recipe macros scale by grams and servings', () {
    const item = PlatePortion('Yogurt', 250, MealMacros(.6, .10, .02, .01));
    final recipe = LocalRecipe('id', 'Breakfast', 2, [item]);
    final saved = LocalRecipe.decode([recipe.toJson()]).single;
    expect(saved.perServing.calories, 75);
    expect(saved.perServing.protein, 12.5);
    expect(plateMacros([item.withAmount(125)]).calories, 75);
    expect(MealMacros.validNumber(double.nan), isFalse);
  });

  MealLogRecord meal(String id, String name, DateTime time,
          {double calories = 200, double protein = 20}) =>
      MealLogRecord(
        localId: id,
        name: name,
        calories: calories,
        protein: protein,
        carbs: 15,
        fat: 4,
        consumedAt: time,
      );

  test(
      'Suggestions fit calories, prefer protein fit and deduplicate familiar foods',
      () {
    final logs = [
      meal('1', 'Tofu', now, protein: 20),
      meal('2', 'Tofu', now, protein: 20),
      meal('3', 'Rice', now, protein: 4),
      meal('4', 'Large meal', now, calories: 600, protein: 30),
    ];
    expect(
        mealSuggestions(
                logs: logs,
                templates: [],
                recipes: [],
                catalog: [],
                caloriesLeft: 300,
                proteinLeft: 22)
            .map((item) => item.name),
        ['Tofu', 'Rice']);
    expect(
        mealSuggestions(
            logs: logs,
            templates: [],
            recipes: [],
            catalog: [],
            caloriesLeft: 300,
            proteinLeft: 0),
        isEmpty);
  });

  test('Usuals require three recent hits in the same time window', () {
    final logs = [
      for (var i = 1; i <= 3; i++)
        meal('$i', 'Tofu', now.subtract(Duration(days: i))),
      meal('x', 'Rice', now.subtract(const Duration(days: 32))),
      meal('y', 'Rice', now.subtract(const Duration(hours: 7))),
    ];
    expect(usualMeals(logs, now).single.name, 'Tofu');
    expect(usualMeals(logs, now.subtract(const Duration(hours: 7))), isEmpty);
  });

  test('Energy clamps and avoids double charging steps counted by cardio', () {
    final workout = WorkoutSessionRecord(
        localId: 'w',
        title: 'Press',
        durationMinutes: 20,
        calories: 100,
        totalVolume: 100,
        completedAt: now,
        exercises: []);
    final steps = DailyStepRecord(
        dateKey: '2026-12-14', measuredSteps: 5000, updatedAt: now);
    EnergyBattery energy(double eaten, double? weight) => EnergyBattery.today(
          now: now,
          eaten: eaten,
          target: 2000,
          weightKg: weight,
          steps: steps,
          workouts: [workout],
          cardio: [session('Walk', [], now, steps: 2500, calories: 100)],
        );
    expect(energy(1300, 70).stepCalories, 100);
    expect(energy(1300, 70).level, .5);
    expect(energy(5000, 70).level, 1);
    expect(energy(200, 70).level, 0);
    expect(energy(1000, null).level, isNull);
  });

  test(
      'QR encodes 20 exercises without IDs or weights and rejects malformed bounds',
      () {
    final plan = WorkoutPlanRecord(
        localId: 'private-id',
        name: 'Strength',
        updatedAt: now,
        exercises: [
          for (var i = 0; i < 20; i++)
            PlanExerciseItem(
                name: 'Exercise ${i + 1}',
                sets: 3,
                reps: '8-12',
                weight: 123.45,
                muscle: 'Back')
        ]);
    final encoded = QrPlan.encode(plan);
    expect(encoded, isNot(contains('123.45')));
    expect(encoded, isNot(contains('private-id')));
    final decoded = QrPlan.decode(encoded);
    expect(decoded.localId, isNot(plan.localId));
    expect(decoded.exercises, hasLength(20));
    expect(decoded.exercises.every((item) => item.weight == 0), isTrue);
    for (final invalid in [
      'GRINDX:[2,"Plan",[]]',
      'GRINDX:[1,"Plan",[["Move",0,"8",60,"Back"]]]',
      'GRINDX:[1,"Plan",[["Move",3,"12-8",60,"Back"]]]',
      'GRINDX:[1,"Plan",[["Move",3,"8",3601,"Back"]]]',
      'https://example.com',
    ]) {
      expect(() => QrPlan.decode(invalid), throwsFormatException);
    }
  });

  test(
      'Home layout appends new cards, removes duplicates and keeps Today visible',
      () {
    final layout = HomeLayout.decode({
      'order': ['energy', 'today', 'energy', 'unknown'],
      'hidden': ['today', 'nutrition'],
    });
    expect(layout.order.take(2), [HomeCard.energy, HomeCard.today]);
    expect(layout.order.toSet(), HomeCard.values.toSet());
    expect(layout.hidden, {HomeCard.nutrition});
    expect(HomeLayout.decode(layout.toJson()).order, layout.order);
  });
}

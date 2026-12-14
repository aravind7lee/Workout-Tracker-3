import '../models/app_models.dart';
import 'workout_start.dart';

abstract final class ComebackWorkout {
  static String? breakId({
    required List<WorkoutSessionRecord> workouts,
    required List<CardioSessionRecord> cardio,
    required DateTime now,
  }) {
    DateTime? latest;
    String? id;
    for (final workout in workouts) {
      if (latest == null || workout.completedAt.isAfter(latest)) {
        latest = workout.completedAt;
        id = workout.localId;
      }
    }
    for (final session in cardio) {
      if (latest == null || session.completedAt.isAfter(latest)) {
        latest = session.completedAt;
        id = 'cardio:${session.localId}';
      }
    }
    return eligible(latest, now) ? id : null;
  }

  static bool eligible(DateTime? last, DateTime now) {
    if (last == null) return false;
    final local = last.toLocal();
    final localNow = now.toLocal();
    final today = DateTime.utc(localNow.year, localNow.month, localNow.day);
    return today
            .difference(DateTime.utc(local.year, local.month, local.day))
            .inDays >=
        10;
  }

  static double lighterWeight(double kg, {required bool imperial}) {
    final factor = imperial ? 2.20462 : 1.0;
    final step = imperial ? 5.0 : 2.5;
    return ((kg * factor * .8 / step + 1e-9).floor() * step) / factor;
  }

  static WorkoutStart lighten(
    WorkoutStart start, {
    required bool imperial,
    required List<ExerciseItem> catalog,
  }) {
    final bodyweight = {
      for (final item in catalog)
        if (item.equipment.toLowerCase() == 'bodyweight')
          item.name.toLowerCase(),
    };
    double load(String name, double kg) =>
        bodyweight.contains(name.toLowerCase())
            ? kg
            : lighterWeight(kg, imperial: imperial);
    if (start.plan case final plan?) {
      return WorkoutStart(
        plan: plan.copyWith(
          name: '${plan.name} · Light',
          exercises: [
            for (final ex in plan.exercises)
              PlanExerciseItem(
                name: ex.name,
                sets: (ex.sets - 1).clamp(2, 20),
                reps: ex.reps,
                weight: load(ex.name, ex.weight),
                rest: ex.rest,
                muscle: ex.muscle,
              ),
          ],
        ),
      );
    }
    if (start.previous case final session?) {
      return WorkoutStart(
        previous: session.copyWith(
          title: '${session.title} · Light',
          exercises: [
            for (final ex in session.exercises)
              WorkoutExerciseLog(
                exerciseName: ex.exerciseName,
                notes: ex.notes,
                muscle: ex.muscle,
                category: ex.category,
                sets: _lightSets(ex, load),
              ),
          ],
        ),
      );
    }
    return start;
  }

  static List<ExerciseSetLog> _lightSets(
      WorkoutExerciseLog ex, double Function(String, double) load) {
    final working = ex.sets
        .where((set) => set.setType != 'warmup' && set.completed)
        .toList();
    final count = working.length > 2 ? working.length - 1 : 2;
    final defaultSet =
        working.lastOrNull ?? const ExerciseSetLog(reps: 10, weight: 0);
    return [
      for (final set in ex.sets)
        if (set.setType == 'warmup') set.copyWith(completed: false),
      for (var i = 0; i < count; i++)
        (i < working.length ? working[i] : defaultSet).copyWith(
          completed: false,
          weight: load(ex.exerciseName,
              (i < working.length ? working[i] : defaultSet).weight),
          clearRpe: true,
        ),
    ];
  }
}

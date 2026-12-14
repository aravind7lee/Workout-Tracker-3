import '../models/app_models.dart';

typedef HistoricalLift = ({DateTime date, ExerciseSetLog set});

typedef LiftComparison = ({
  ExerciseItem exercise,
  HistoricalLift then,
  HistoricalLift now,
  double gain,
});

DateTime _day(DateTime date, [int offset = 0]) =>
    DateTime(date.year, date.month, date.day + offset);

double _strength(ExerciseSetLog set) =>
    set.reps == 1 ? set.weight : set.weight * (1 + set.reps / 30);

LiftComparison? onThisDay(
  Iterable<WorkoutSessionRecord> workouts,
  Iterable<ExerciseItem> catalog,
  DateTime localNow,
) {
  final today = _day(localNow);
  final month = DateTime(today.year, today.month - 3);
  final lastDay = DateTime(month.year, month.month + 1, 0).day;
  final anchor = DateTime(month.year, month.month, today.day.clamp(1, lastDay));
  final historicalStart = _day(anchor, -14);
  final historicalEnd = _day(anchor, 15);
  final recentStart = _day(today, -29);
  final tomorrow = _day(today, 1);
  final byName = {
    for (final exercise in catalog) exercise.name.trim().toLowerCase(): exercise
  };
  final historical = <String, HistoricalLift>{};
  final recent = <String, HistoricalLift>{};

  for (final workout in workouts) {
    final date = workout.completedAt.toLocal();
    final window =
        !date.isBefore(historicalStart) && date.isBefore(historicalEnd)
            ? historical
            : !date.isBefore(recentStart) && date.isBefore(tomorrow)
                ? recent
                : null;
    if (window == null) continue;
    for (final exercise in workout.exercises) {
      final name = exercise.exerciseName.trim().toLowerCase();
      if (!byName.containsKey(name)) continue;
      for (final set in exercise.sets) {
        if (!set.completed ||
            set.setType == 'warmup' ||
            set.reps < 1 ||
            !set.weight.isFinite ||
            set.weight <= 0) {
          continue;
        }
        final previous = window[name];
        final strength = _strength(set);
        if (previous == null ||
            strength > _strength(previous.set) ||
            (strength == _strength(previous.set) &&
                date.isAfter(previous.date))) {
          window[name] = (date: date, set: set);
        }
      }
    }
  }

  final comparisons = [
    for (final name in historical.keys)
      if (recent.containsKey(name))
        (
          exercise: byName[name]!,
          then: historical[name]!,
          now: recent[name]!,
          gain: _strength(recent[name]!.set) - _strength(historical[name]!.set),
        ),
  ]..sort((a, b) {
      final rank = b.gain.compareTo(a.gain);
      return rank == 0 ? a.exercise.name.compareTo(b.exercise.name) : rank;
    });
  return comparisons.firstOrNull;
}

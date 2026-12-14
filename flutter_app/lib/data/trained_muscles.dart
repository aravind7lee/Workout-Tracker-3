import '../models/app_models.dart';
import 'muscle_focus.dart';

class MuscleTrainingDetail {
  MuscleTrainingDetail();

  DateTime? lastTrained;
  final exercises = <String, int>{};
  int get sets => exercises.values.fold(0, (total, count) => total + count);
}

class TrainedMuscles {
  TrainedMuscles({
    required Iterable<WorkoutSessionRecord> workouts,
    required List<ExerciseItem> catalog,
    required DateTime start,
    required DateTime end,
  }) {
    final after = DateTime(end.year, end.month, end.day + 1);
    final targets = <(String, String), Set<MuscleRegion>>{};
    for (final workout in workouts) {
      final date = workout.completedAt.toLocal();
      final inPeriod = !date.isBefore(start) && date.isBefore(after);
      var sessionSets = 0;
      for (final exercise in workout.exercises) {
        final count = exercise.sets
            .where((set) => set.completed && set.setType != 'warmup')
            .length;
        if (count == 0) continue;
        sessionSets += count;
        final regions = targets.putIfAbsent(
          (exercise.exerciseName, exercise.muscle),
          () => MuscleFocus.forExercise(
            catalog,
            exercise.exerciseName,
            exercise.muscle,
          ),
        );
        for (final region in regions) {
          final detail = details.putIfAbsent(region, MuscleTrainingDetail.new);
          final previous = detail.lastTrained;
          if (previous == null || date.isAfter(previous)) {
            detail.lastTrained = date;
          }
          if (inPeriod) {
            detail.exercises.update(
              exercise.exerciseName,
              (old) => old + count,
              ifAbsent: () => count,
            );
          }
        }
      }
      if (inPeriod && sessionSets > 0) {
        sessions++;
        sets += sessionSets;
      }
    }
  }

  final details = <MuscleRegion, MuscleTrainingDetail>{};
  int sessions = 0;
  int sets = 0;

  Map<MuscleRegion, int> get counts => {
        for (final entry in details.entries)
          if (entry.value.sets > 0) entry.key: entry.value.sets,
      };
}

import '../models/app_models.dart';

enum WorkoutStartKind { resume, scheduled, repeat, empty }

class WorkoutStart {
  const WorkoutStart({this.plan, this.previous, this.draftTitle})
      : assert(plan == null || previous == null);

  final WorkoutPlanRecord? plan;
  final WorkoutSessionRecord? previous;
  final String? draftTitle;

  WorkoutStartKind get kind => switch ((draftTitle, plan, previous)) {
        (String(), _, _) => WorkoutStartKind.resume,
        (_, WorkoutPlanRecord(), _) => WorkoutStartKind.scheduled,
        (_, _, WorkoutSessionRecord()) => WorkoutStartKind.repeat,
        _ => WorkoutStartKind.empty,
      };

  String get title =>
      draftTitle ?? plan?.name ?? previous?.title ?? 'Empty workout';

  String get detail => switch (kind) {
        WorkoutStartKind.resume => 'Continue your unfinished session',
        WorkoutStartKind.scheduled =>
          'Scheduled · ${_exerciseCount(plan!.exercises.length)}',
        WorkoutStartKind.repeat =>
          'Repeat last session · ${_exerciseCount(previous!.exercises.length)}',
        WorkoutStartKind.empty => 'Add exercises to build your session',
      };

  List<({String name, String muscle})> get previewExercises => switch (kind) {
        WorkoutStartKind.scheduled => [
            for (final item in plan!.exercises)
              (name: item.name, muscle: item.muscle),
          ],
        WorkoutStartKind.repeat => [
            for (final item in previous!.exercises)
              (name: item.exerciseName, muscle: item.muscle),
          ],
        _ => const [],
      };

  String get action => switch (kind) {
        WorkoutStartKind.resume => 'Resume',
        WorkoutStartKind.empty => 'Set up workout',
        _ => 'Start workout',
      };

  static String _exerciseCount(int count) =>
      '$count exercise${count == 1 ? '' : 's'}';

  static bool sameDay(DateTime a, DateTime b) {
    final local = a.toLocal();
    return local.year == b.year && local.month == b.month && local.day == b.day;
  }
}

({int setsCount, int reps}) parseExercisePrescription(String setsStr) {
  final match = RegExp(r'^(\d+)\s*[xX×]\s*(\d+)').firstMatch(setsStr.trim());
  if (match != null) {
    final s = (int.tryParse(match.group(1)!) ?? 3).clamp(1, 15);
    final r = (int.tryParse(match.group(2)!) ?? 10).clamp(1, 200);
    return (setsCount: s, reps: r);
  }
  return (setsCount: 3, reps: 10);
}

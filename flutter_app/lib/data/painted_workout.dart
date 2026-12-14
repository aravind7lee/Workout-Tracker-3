import '../models/app_models.dart';
import 'muscle_focus.dart';

class PaintedWorkoutCatalog {
  PaintedWorkoutCatalog(
    List<ExerciseItem> catalog,
    Iterable<WorkoutSessionRecord> history,
  ) {
    final logged = {
      for (final workout in history)
        for (final exercise in workout.exercises)
          if (exercise.sets.any((set) => set.completed))
            exercise.exerciseName.toLowerCase(),
    };
    _ranked = catalog.toList()
      ..sort((a, b) {
        final nameA = a.name.toLowerCase();
        final nameB = b.name.toLowerCase();
        final byHistory =
            (logged.contains(nameB) ? 1 : 0) - (logged.contains(nameA) ? 1 : 0);
        if (byHistory != 0) return byHistory;
        final byType = (b.type.toLowerCase() == 'compound' ? 1 : 0) -
            (a.type.toLowerCase() == 'compound' ? 1 : 0);
        if (byType != 0) return byType;
        final byName = nameA.compareTo(nameB);
        return byName == 0 ? a.id.compareTo(b.id) : byName;
      });
    for (final exercise in _ranked) {
      _targets[exercise] =
          MuscleFocus.forExercise(catalog, exercise.name, exercise.muscleKey);
    }
  }

  static const limit = 8;
  late final List<ExerciseItem> _ranked;
  final _targets = <ExerciseItem, Set<MuscleRegion>>{};

  Set<MuscleRegion> targets(ExerciseItem exercise) =>
      _targets[exercise] ?? const {};

  Iterable<ExerciseItem> matching(
    Set<MuscleRegion> muscles,
    Iterable<ExerciseItem> alreadyListed,
  ) {
    final names = alreadyListed.map((item) => item.name.toLowerCase()).toSet();
    return _ranked.where((item) =>
        targets(item).any(muscles.contains) &&
        names.add(item.name.toLowerCase()));
  }

  Set<MuscleRegion> omitted(
    Set<MuscleRegion> muscles,
    Iterable<ExerciseItem> exercises,
  ) =>
      muscles
          .difference({for (final exercise in exercises) ...targets(exercise)});

  List<ExerciseItem> suggest(Set<MuscleRegion> muscles) {
    if (muscles.isEmpty) return [];
    final exercises = <ExerciseItem>[];
    final order = MuscleRegion.values.where(muscles.contains).toList();
    for (final muscle in order) {
      if (exercises.length == limit) break;
      if (exercises.any((item) => targets(item).contains(muscle))) continue;
      final first = matching({muscle}, exercises).firstOrNull;
      if (first != null) exercises.add(first);
    }
    if (omitted(muscles, exercises).isNotEmpty) {
      final best = _maximizeCoverage(muscles, exercises);
      exercises
        ..clear()
        ..addAll(best);
    }

    // Give each region a first exercise before filling second slots.
    for (final muscle in order) {
      if (exercises.length == limit) break;
      if (exercises.where((item) => targets(item).contains(muscle)).length !=
          1) {
        continue;
      }
      final saturated = muscles.where((region) =>
          exercises.where((item) => targets(item).contains(region)).length >=
          2);
      final second = matching({muscle}, exercises)
          .where((item) => !saturated.any(targets(item).contains))
          .firstOrNull;
      if (second != null) exercises.add(second);
    }
    return exercises;
  }

  List<ExerciseItem> _maximizeCoverage(
    Set<MuscleRegion> muscles,
    List<ExerciseItem> firstPass,
  ) {
    int mask(Iterable<MuscleRegion> regions) =>
        regions.fold(0, (bits, region) => bits | (1 << region.index));
    int count(int bits) {
      var size = 0;
      while (bits != 0) {
        bits &= bits - 1;
        size++;
      }
      return size;
    }

    final all = mask(muscles);
    final byMask = <int, ExerciseItem>{};
    for (final item in matching(muscles, const [])) {
      byMask.putIfAbsent(mask(targets(item)) & all, () => item);
    }
    // A strict subset cannot improve coverage compared with its superset.
    // Retain the first-pass preference when the best coverage ties.
    final candidates = byMask.keys
        .where((key) =>
            !byMask.keys.any((other) => key != other && key & other == key))
        .toList();
    var best = List.of(firstPass);
    var bestCount = muscles.length - omitted(muscles, best).length;
    final upperBound = count(mask(
          byMask.values.expand(targets),
        ) &
        all);
    final seen = <(int, int, int)>{};

    void search(int available, int covered, List<int> chosen) {
      if (bestCount == upperBound) return;
      final total = count(covered);
      if (total > bestCount) {
        best = [for (final key in chosen) byMask[key]!];
        bestCount = total;
      }
      final slots = limit - chosen.length;
      if (slots == 0 || total + count(available) <= bestCount) return;
      if (!seen.add((available, covered, slots))) return;

      final gains = [for (final option in candidates) count(option & available)]
        ..sort((a, b) => b.compareTo(a));
      if (total + gains.take(slots).fold(0, (sum, gain) => sum + gain) <=
          bestCount) {
        return;
      }

      List<int>? choices;
      var pivot = 0;
      for (var bits = available; bits != 0; bits &= bits - 1) {
        final bit = bits & -bits;
        final options = candidates.where((key) => key & bit != 0).toList();
        if (choices == null || options.length < choices.length) {
          choices = options;
          pivot = bit;
        }
      }
      for (final option in choices ?? const <int>[]) {
        search(available & ~option, covered | (option & available),
            [...chosen, option]);
      }
      search(available & ~pivot, covered, chosen);
    }

    search(all, 0, []);
    return best;
  }
}

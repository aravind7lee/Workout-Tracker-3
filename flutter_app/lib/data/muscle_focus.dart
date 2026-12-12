import '../models/app_models.dart';

enum MuscleRegion {
  upperChest('Upper chest'),
  midChest('Mid chest'),
  lowerChest('Lower chest'),
  frontDelts('Front delts'),
  sideDelts('Side delts'),
  rearDelts('Rear delts'),
  traps('Traps'),
  upperBack('Upper back'),
  lats('Lats'),
  lowerBack('Lower back'),
  biceps('Biceps'),
  triceps('Triceps'),
  forearms('Forearms'),
  abdominals('Abdominals'),
  obliques('Obliques'),
  glutes('Glutes'),
  quadriceps('Quads'),
  adductors('Adductors'),
  hamstrings('Hamstrings'),
  calves('Calves');

  const MuscleRegion(this.label);
  final String label;
}

/// Primary targets by catalog ID. A muscle can be trained by several exercises.
class MuscleFocus {
  static const _chest = <Set<int>, Set<MuscleRegion>>{
    {2, 8, 10, 13, 20}: {MuscleRegion.upperChest},
    {3, 6, 11, 14}: {MuscleRegion.lowerChest},
    {1, 4, 5, 7, 9, 12, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25}: {
      MuscleRegion.midChest
    },
  };
  static const _shoulders = <Set<int>, Set<MuscleRegion>>{
    {1, 5, 9, 12, 15, 21}: {MuscleRegion.frontDelts, MuscleRegion.sideDelts},
    {2, 10, 17, 18, 25}: {MuscleRegion.sideDelts},
    {3, 8, 13, 16, 22, 23}: {MuscleRegion.frontDelts},
    {4, 7, 11, 14}: {MuscleRegion.rearDelts},
    {6}: {MuscleRegion.sideDelts, MuscleRegion.traps},
    {19, 24}: {MuscleRegion.traps},
    {20}: {MuscleRegion.rearDelts, MuscleRegion.sideDelts},
  };
  static const _back = <Set<int>, Set<MuscleRegion>>{
    {2, 4, 9, 10, 19, 21, 25, 26, 29, 30}: {MuscleRegion.lats},
    {3, 5, 6, 11, 12, 20, 23, 27, 28}: {
      MuscleRegion.upperBack,
      MuscleRegion.lats
    },
    {7, 18, 24}: {MuscleRegion.lats, MuscleRegion.upperBack},
    {1, 13, 14, 15}: {
      MuscleRegion.glutes,
      MuscleRegion.hamstrings,
      MuscleRegion.lowerBack
    },
    {8}: {MuscleRegion.lowerBack, MuscleRegion.glutes},
    {16}: {MuscleRegion.rearDelts, MuscleRegion.upperBack},
    {17}: {MuscleRegion.lowerBack, MuscleRegion.traps, MuscleRegion.glutes},
    {22}: {
      MuscleRegion.quadriceps,
      MuscleRegion.glutes,
      MuscleRegion.upperBack
    },
  };
  static const _arms = <Set<int>, Set<MuscleRegion>>{
    {1, 5, 7, 9, 11, 15, 20, 21, 22, 23, 24, 25}: {MuscleRegion.biceps},
    {2, 4, 6, 8, 10, 12, 14, 17, 19, 27, 28, 29, 30}: {MuscleRegion.triceps},
    {3, 13, 18, 26}: {MuscleRegion.biceps, MuscleRegion.forearms},
    {16}: {MuscleRegion.forearms},
  };
  static const _legs = <Set<int>, Set<MuscleRegion>>{
    {1, 3, 7, 8, 10, 13, 14, 18, 20, 21, 29, 30}: {
      MuscleRegion.quadriceps,
      MuscleRegion.glutes
    },
    {2, 11, 16, 24}: {MuscleRegion.hamstrings, MuscleRegion.glutes},
    {4, 23}: {MuscleRegion.hamstrings},
    {5, 9, 12, 17, 22}: {MuscleRegion.quadriceps},
    {6, 19, 26, 27}: {MuscleRegion.calves},
    {15}: {
      MuscleRegion.quadriceps,
      MuscleRegion.glutes,
      MuscleRegion.adductors
    },
    {25}: {MuscleRegion.glutes},
    {28}: {
      MuscleRegion.glutes,
      MuscleRegion.quadriceps,
      MuscleRegion.adductors
    },
  };
  static const _abs = <Set<int>, Set<MuscleRegion>>{
    {1, 2, 4, 6, 8, 10, 11, 12, 13, 14, 16, 17, 18, 19, 23, 26, 27, 30}: {
      MuscleRegion.abdominals
    },
    {3, 9, 15, 21, 22, 24, 25}: {MuscleRegion.obliques},
    {5, 7, 20, 28}: {MuscleRegion.abdominals, MuscleRegion.obliques},
    {29}: {
      MuscleRegion.lowerBack,
      MuscleRegion.glutes,
      MuscleRegion.abdominals
    },
  };

  static const _byGroup = {
    'chest': _chest,
    'shoulders': _shoulders,
    'back': _back,
    'arms': _arms,
    'legs': _legs,
    'abs': _abs,
  };

  static Set<MuscleRegion> catalogTargets(String id) {
    final separator = id.indexOf('-');
    if (separator < 0) return const {};
    final number = int.tryParse(id.substring(separator + 1));
    if (number == null) return const {};
    final entries = _byGroup[id.substring(0, separator)];
    if (entries == null) return const {};
    for (final entry in entries.entries) {
      if (entry.key.contains(number)) return entry.value;
    }
    return const {};
  }

  static Set<MuscleRegion> forExercise(
    Iterable<ExerciseItem> catalog,
    String name,
    String group,
  ) {
    final normalized = _normalize(name);
    final groupKey = group.toLowerCase().trim();
    final exact = catalog.where((item) => _normalize(item.name) == normalized);
    final item = exact
            .where((item) =>
                item.muscleKey.toLowerCase() == groupKey ||
                item.muscleGroup.toLowerCase() == groupKey)
            .firstOrNull ??
        exact.firstOrNull;
    if (item != null) {
      final targets = catalogTargets(item.id);
      if (targets.isNotEmpty) return targets;
    }

    // Older routines can use a different word order or spelling.
    if (normalized.contains('incline') &&
        (normalized.contains('press') || normalized.contains('fly'))) {
      return const {MuscleRegion.upperChest};
    }
    if (normalized.contains('lateral raise')) {
      return normalized.contains('bent over') || normalized.contains('rear')
          ? const {MuscleRegion.rearDelts}
          : const {MuscleRegion.sideDelts};
    }
    return switch (groupKey) {
      'chest' => const {
          MuscleRegion.upperChest,
          MuscleRegion.midChest,
          MuscleRegion.lowerChest
        },
      'shoulders' => const {
          MuscleRegion.frontDelts,
          MuscleRegion.sideDelts,
          MuscleRegion.rearDelts
        },
      'back' => const {
          MuscleRegion.upperBack,
          MuscleRegion.lats,
          MuscleRegion.lowerBack
        },
      'arms' => const {
          MuscleRegion.biceps,
          MuscleRegion.triceps,
          MuscleRegion.forearms
        },
      'biceps' => const {MuscleRegion.biceps},
      'triceps' => const {MuscleRegion.triceps},
      'legs' || 'lower body' => const {
          MuscleRegion.quadriceps,
          MuscleRegion.hamstrings,
          MuscleRegion.glutes,
          MuscleRegion.calves
        },
      'abs' || 'core' || 'abs / core' || 'abdominals' => const {
          MuscleRegion.abdominals,
          MuscleRegion.obliques
        },
      _ => const {},
    };
  }

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

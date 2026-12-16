import 'package:flutter/material.dart';

import '../widgets/grind_photo.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

List<ExerciseSetLog> warmupRamp(double workingKg, {required bool imperial}) {
  if (!workingKg.isFinite || workingKg <= 0) return const [];
  final increment = imperial ? 5 / 2.20462 : 2.5;
  final sets = <ExerciseSetLog>[];
  for (final (fraction, reps) in [(0.4, 8), (0.6, 5), (0.8, 3)]) {
    final weight = (workingKg * fraction / increment).floor() * increment;
    if (weight <= 0 ||
        weight >= workingKg ||
        sets.lastOrNull?.weight == weight) {
      continue;
    }
    sets.add(ExerciseSetLog(
        weight: weight,
        reps: reps,
        restSeconds: 60,
        completed: false,
        setType: 'warmup'));
  }
  return sets;
}

class WarmupScreen extends StatelessWidget {
  const WarmupScreen(
      {super.key,
      required this.exercise,
      required this.workingKg,
      required this.imperial});

  final String exercise;
  final double workingKg;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final sets = warmupRamp(workingKg, imperial: imperial);
    String weight(double kg) =>
        '${(kg * (imperial ? 2.20462 : 1)).toStringAsFixed(1)} ${imperial ? 'lb' : 'kg'}';
    return Scaffold(
      appBar: AppBar(title: const Text('Warm-up')),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const GrindDataNotice(),
            GrindPhotoBanner(
                photo: GrindPhoto.stretch, title: exercise, height: 150),
            const SizedBox(height: 12),
            if (sets.isEmpty)
              GrindEmptyState(
                icon: Icons.fitness_center_rounded,
                title: 'No weighted ramp available',
                subtitle: 'Add a higher working weight to generate a ramp.',
                actionLabel: 'Back to workout',
                onAction: () => Navigator.of(context).maybePop(),
              )
            else ...[
              Text('Working weight ${weight(workingKg)}',
                  style: GrindText.mono(context)),
              const SizedBox(height: 12),
              for (final (index, set) in sets.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GrindSurfaceCard(
                      child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Warm-up ${index + 1}'),
                    subtitle: Text('${weight(set.weight)} × ${set.reps} reps',
                        style: GrindText.mono(context)),
                  )),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, sets),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Add warm-up sets'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

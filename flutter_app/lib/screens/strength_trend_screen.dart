import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'progress_tools_screens.dart';
import 'activity_history_screen.dart';

typedef StrengthTrend = ({
  String exercise,
  List<double> weeklyPeaks,
});

List<StrengthTrend> strengthTrends(
    List<WorkoutSessionRecord> workouts, DateTime now) {
  final currentMonday =
      DateTime(now.year, now.month, now.day - now.weekday + 1);
  final lastThree = [
    for (var week = 3; week >= 0; week--)
      DateTime(currentMonday.year, currentMonday.month,
          currentMonday.day - week * 7),
  ];
  final peaks = <String, List<double>>{};
  for (final workout in workouts) {
    final date = workout.completedAt.toLocal();
    if (date.isBefore(lastThree.first) || !date.isBefore(lastThree.last)) {
      continue;
    }
    final week = lastThree.indexWhere(date.isBefore) - 1;
    for (final exercise in workout.exercises) {
      final name = exercise.exerciseName.trim();
      if (name.isEmpty) continue;
      for (final set in exercise.sets) {
        if (!set.completed ||
            set.setType == 'warmup' ||
            set.reps < 1 ||
            set.reps > 12 ||
            !set.weight.isFinite ||
            set.weight <= 0) {
          continue;
        }
        final estimate = estimateOneRepMax(set.weight, set.reps);
        final lifts = peaks.putIfAbsent(name, () => List.filled(3, 0));
        if (estimate > lifts[week]) lifts[week] = estimate;
      }
    }
  }
  return [
    for (final entry in peaks.entries)
      if (entry.value.every((peak) => peak > 0))
        (exercise: entry.key, weeklyPeaks: entry.value),
  ]..sort((a, b) => a.exercise.compareTo(b.exercise));
}

class StrengthTrendScreen extends StatelessWidget {
  const StrengthTrendScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final trends = strengthTrends(state.workouts, DateTime.now());
    final imperial = state.settings.units == 'imperial';
    String lift(double kg) =>
        '${(kg * (imperial ? 2.20462 : 1)).toStringAsFixed(1)} ${imperial ? 'lb' : 'kg'}';
    return Scaffold(
      appBar: AppBar(title: const Text('Strength trends'), actions: const [HistoryCalendarButton(area: HistoryArea.records)]),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const GrindDataNotice(),
            if (trends.isEmpty)
              const GrindEmptyState(
                icon: Icons.show_chart_rounded,
                title: 'More sessions needed',
                subtitle:
                    'Log weighted working sets for the same exercise in three completed training weeks.',
              )
            else ...[
              Text('Last 3 complete weeks',
                  style: GrindText.pageTitle(context)),
              const SizedBox(height: 6),
              Text('Weekly best estimated 1RM from sets of up to 12 reps.',
                  style: GrindText.body(context)),
              const SizedBox(height: 12),
              for (final trend in trends)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GrindSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(trend.exercise,
                            style: GrindText.sectionTitle(context)),
                        const SizedBox(height: 8),
                        Text(trend.weeklyPeaks.map(lift).join('  ›  '),
                            style: GrindText.mono(context)),
                        const SizedBox(height: 8),
                        Text(
                          trend.weeklyPeaks.skip(1).any((peak) =>
                                  peak >= trend.weeklyPeaks.first * 1.02)
                              ? 'A recent week exceeded your starting estimate.'
                              : 'Your estimate hasn’t risen by 2%. Track reps at the same load to check your progress.',
                          style: GrindText.caption(context),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

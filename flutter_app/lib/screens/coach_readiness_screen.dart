import 'workout_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/grind_photo.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/grind_glass_button.dart';
import 'training_insights_screen.dart';
import 'activity_history_screen.dart';

class CoachReadinessScreen extends StatelessWidget {
  const CoachReadinessScreen({super.key, this.suggestionsOnly = false});

  final bool suggestionsOnly;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    DateTime date(int offset) =>
        DateTime(now.year, now.month, now.day + offset);
    final start = date(-6);
    final end = date(1);
    final workouts = state.workouts;
    final recent = workouts.where((workout) =>
        !workout.completedAt.isBefore(start) &&
        workout.completedAt.isBefore(end));
    double load(DateTime from, DateTime to) =>
        trainingVolume(workouts, from, to).values.fold(0.0, (a, b) => a + b);
    final recentLoad = load(start, end);
    final priorLoad = load(date(-13), start);
    final trainingDays = recent
        .map((workout) => DateUtils.dateOnly(workout.completedAt.toLocal()))
        .toSet();
    final restDays = 7 - trainingDays.length;
    final volumeChange = priorLoad > 0 ? recentLoad / priorLoad : null;
    final volumePenalty = volumeChange == null
        ? 0
        : ((volumeChange - 1) * 20).clamp(0, 25).round();
    final score = (100 -
            3 * recent.length -
            4 * (3 - restDays).clamp(0, 3) -
            volumePenalty)
        .clamp(0, 100);
    final hasHistory = workouts.any((workout) =>
        !workout.completedAt.isBefore(date(-13)) &&
        workout.completedAt.isBefore(end));
    final advice = <(String, String)>[
      if (recent.isEmpty)
        (
          'Ease back in',
          'Start with a familiar routine at a comfortable effort.'
        ),
      if (restDays < 3)
        (
          'Schedule a rest day',
          'You trained on ${trainingDays.length} of the last seven days.'
        ),
      if (volumeChange != null && volumeChange > 1.2)
        (
          'Keep the next session steady',
          'Your lifting volume increased compared with the prior week.'
        ),
      if (restDays >= 3 && recent.isNotEmpty && (volumeChange ?? 1) <= 1.2)
        (
          'Follow your usual plan',
          'Your recent schedule leaves room for your next planned workout.'
        ),
    ];
    final imperial = state.settings.units == 'imperial';
    final units = imperial ? 'lb' : 'kg';
    String display(double kg) =>
        '${(kg * (imperial ? 2.20462 : 1)).round()} $units';
    return Scaffold(
      appBar: AppBar(
          title: Text(suggestionsOnly ? 'Coach suggestions' : 'Readiness'),
          actions: const [HistoryCalendarButton()]),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const GrindDataNotice(),
            if (!hasHistory && state.isOnline && state.isSyncing)
              const GrindSkeletonState(
                  label: 'Loading training history',
                  layout: GrindSkeletonLayout.readiness)
            else if (!hasHistory)
              GrindEmptyState(
                icon: Icons.insights_outlined,
                photo: GrindPhoto.bench,
                title: 'No recent training logged',
                subtitle:
                    'Log a workout to see your readiness and suggestions.',
                actionLabel: 'Start a workout',
                onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const WorkoutSessionScreen())),
              )
            else ...[
              if (suggestionsOnly) ...[
                GrindPhotoBanner(
                  photo: GrindPhoto.bench,
                  title:
                      '${trainingDays.length} training ${trainingDays.length == 1 ? 'day' : 'days'}',
                  subtitle: 'Last seven days',
                ),
                const SizedBox(height: 14),
              ],
              if (!suggestionsOnly) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(24)),
                    image: DecorationImage(
                      image: GrindPhoto.bench.image(context),
                      fit: BoxFit.cover,
                      alignment: GrindPhoto.bench.focus,
                      opacity: .42,
                    ),
                    gradient: const RadialGradient(
                      center: Alignment(0, 1),
                      radius: 1.15,
                      colors: [
                        Color(0xFF70251C),
                        Color(0xFF200F0C),
                        Color(0xFF181615)
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          label: 'Training readiness $score out of 100',
                          excludeSemantics: true,
                          child: Center(
                            child: GrindTickRing(
                              size: 172,
                              progress: score / 100,
                              inactiveColor: GrindColors.mutedOf(context)
                                  .withValues(alpha: .35),
                              child: Text('$score',
                                  style: GrindText.metric(context,
                                      size: 56, color: Colors.white)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text('Training readiness',
                            textAlign: TextAlign.center,
                            style:
                                GrindText.body(context, color: Colors.white)),
                        const SizedBox(height: 6),
                        Text(
                          'The score starts at 100 and drops with more sessions, fewer rest days, or a higher volume than last week. Sleep and physical condition aren’t measured.',
                          textAlign: TextAlign.center,
                          style:
                              GrindText.caption(context, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                GrindSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Last 7 days', style: GrindText.body(context)),
                      const SizedBox(height: 8),
                      Text('${recent.length} sessions / $restDays rest days',
                          style: GrindText.mono(context)),
                      Text(
                          '${display(recentLoad)} lifted / ${display(priorLoad)} prior week',
                          style: GrindText.mono(context)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GrindGlassButton(
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) =>
                        const CoachReadinessScreen(suggestionsOnly: true),
                  )),
                  label: const Text('See suggestions'),
                ),
              ] else
                for (final (title, detail) in advice)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GrindSurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(title, style: GrindText.body(context)),
                          const SizedBox(height: 6),
                          Text(detail, style: GrindText.caption(context)),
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

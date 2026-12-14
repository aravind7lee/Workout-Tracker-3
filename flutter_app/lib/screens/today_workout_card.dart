import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/grind_photo.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../state/workout_start.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/grind_card_transition.dart';
import '../widgets/grindx_widgets.dart';
import 'workout_preview_sheet.dart';
import 'workout_session_screen.dart';

class TodayWorkoutCard extends StatefulWidget {
  const TodayWorkoutCard({super.key, this.onOtherOptions});

  final VoidCallback? onOtherOptions;

  @override
  State<TodayWorkoutCard> createState() => _TodayWorkoutCardState();
}

class _TodayWorkoutCardState extends State<TodayWorkoutCard>
    with WidgetsBindingObserver {
  Timer? _rollover;
  Future<WorkoutStart>? _lookup;
  (String?, int, List<WorkoutPlanRecord>, int, bool)? _inputs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleRollover();
  }

  void _scheduleRollover() {
    _rollover?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _rollover = Timer(tomorrow.difference(now), _refresh);
  }

  void _refresh() {
    setState(() => _inputs = null);
    _scheduleRollover();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    _rollover?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final inputs = (
      state.currentUser?.id,
      state.planCalendarRevision,
      state.plans,
      now.weekday,
      state.initialized
    );
    if (_inputs != inputs) {
      _inputs = inputs;
      _lookup = state.workoutStartFor(now);
    }
    return FutureBuilder<WorkoutStart>(
      future: _lookup,
      builder: (context, result) {
        return ValueListenableBuilder(
          valueListenable: state.liveWorkout,
          builder: (context, live, _) {
            final canStart = result.connectionState == ConnectionState.done ||
                live != null ||
                !state.initialized;
            final start = result.data?.kind == WorkoutStartKind.resume &&
                    !state.liveWorkout.hasDraftCache
                ? result.data!
                : state.resolveWorkoutStart(plan: result.data?.plan);
            if (!canStart) {
              return const GrindSurfaceCard(
                glass: true,
                child: GrindSkeletonState(
                  label: 'Loading today’s workout',
                  layout: GrindSkeletonLayout.todayWorkout,
                ),
              );
            }
            return GrindCardTransition(
              glass: true,
              onClosed: _refresh,
              destination: (_) => WorkoutSessionScreen(todayStart: start),
              card: (context, open) => GrindSurfaceCard(
                glass: true,
                onTap: open,
                // During the container transform, the live session can change
                // which actions fit in the destination card's old bounds.
                child: SingleChildScrollView(
                  primary: false,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Today', style: GrindText.mono(context)),
                      const SizedBox(height: 8),
                      GrindPhotoBanner(
                        photo: GrindPhoto.forMuscles([
                          start.title,
                          for (final item in start.previewExercises)
                            item.muscle,
                        ], gender: state.currentUser?.gender),
                        title: start.title,
                        subtitle: start.detail,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: open,
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48)),
                        icon: Icon(start.kind == WorkoutStartKind.resume
                            ? Icons.play_circle_outline
                            : Icons.play_arrow_rounded),
                        label: Text(start.action),
                      ),
                      if (start.previewExercises.isNotEmpty)
                        TextButton.icon(
                          onPressed: () async {
                            final shouldStart = await showGlassSheet<bool>(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              showDragHandle: true,
                              builder: (context) => WorkoutPreviewSheet(
                                start: start,
                                catalog: state.exercises,
                              ),
                            );
                            if (shouldStart == true && context.mounted) open();
                          },
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.accessibility_new_rounded),
                          label: const Text('Preview muscles'),
                        ),
                      if (widget.onOtherOptions case final onOtherOptions?)
                        TextButton(
                          onPressed: onOtherOptions,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: const Text('Other options'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

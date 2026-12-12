import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/step_tracker_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'cardio_steps_screen.dart';
import 'explore_extras_screens.dart';
import 'fitness_hub_screens.dart';
import 'library_screen.dart';
import 'onboarding_screen.dart';
import 'profile_settings_screen.dart';
import 'workout_session_screen.dart';
import 'workouts_history_details_screen.dart';

class HomeDashboardScreen extends StatelessWidget {
  final void Function(int tabIndex) onNavigateTab;
  final VoidCallback onOpenPlans;
  final VoidCallback onOpenAnalytics;
  final VoidCallback? onOpenCardioSteps;

  const HomeDashboardScreen({
    super.key,
    required this.onNavigateTab,
    required this.onOpenPlans,
    required this.onOpenAnalytics,
    this.onOpenCardioSteps,
  });

  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _greetingPrefix() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _formatInt(int value) {
    final str = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      final remaining = str.length - i;
      buf.write(str[i]);
      if (remaining > 1 && remaining % 3 == 1) {
        buf.write(',');
      }
    }
    return buf.toString();
  }

  String _formatVolume(double kg, {required bool isImperial}) {
    final val = isImperial ? kg * 2.20462 : kg;
    final unit = isImperial ? 'lb' : 'kg';
    if (val >= 100000) {
      return '${(val / 1000).toStringAsFixed(1)}k $unit';
    }
    return '${_formatInt(val.round())} $unit';
  }

  String _formatWorkoutDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(dt.year, dt.month, dt.day);
    final timeStr =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    if (dateOnly == today) return 'Today • $timeStr';
    if (dateOnly == today.subtract(const Duration(days: 1))) {
      return 'Yesterday • $timeStr';
    }
    final month = _monthNames[dt.month - 1];
    return '$month ${dt.day} • $timeStr';
  }

  Future<void> _openStartSheet(BuildContext context, AppState state) async {
    void push(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    final plan = state.plans.firstOrNull;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) {
        Widget row(IconData icon, String title, String sub, VoidCallback onTap,
            {bool accent = false}) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: GrindColors.cardOf(sheet),
              borderRadius: BorderRadius.circular(GrindRadii.card),
              child: InkWell(
                borderRadius: BorderRadius.circular(GrindRadii.card),
                onTap: () {
                  Navigator.pop(sheet);
                  onTap();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: accent
                              ? GrindColors.red.withValues(alpha: 0.12)
                              : GrindColors.bgOf(sheet),
                          borderRadius: BorderRadius.circular(GrindRadii.sm),
                        ),
                        child: Icon(icon,
                            size: 19,
                            color: accent
                                ? GrindColors.redTextOf(sheet)
                                : GrindColors.textOf(sheet)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GrindText.body(sheet)
                                    .copyWith(fontWeight: FontWeight.w800)),
                            Text(sub,
                                style: GrindText.caption(sheet,
                                    color: GrindColors.mutedOf(sheet))),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          color: GrindColors.mutedOf(sheet)),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Start a workout', style: GrindText.pageTitle(sheet)),
              const SizedBox(height: 14),
              if (plan != null)
                row(Icons.fitness_center_rounded, plan.name,
                    '${plan.exercises.length} exercises  |  your routine',
                    () => push(WorkoutSessionScreen(initialPlan: plan)),
                    accent: true),
              row(Icons.add_rounded, 'Empty workout', 'Add exercises as you go',
                  () => onNavigateTab(2)),
              row(Icons.format_list_bulleted_rounded, 'From a routine',
                  'Pick one of your saved routines', onOpenPlans),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: () => Navigator.pop(sheet),
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.cardOf(sheet),
                  foregroundColor: GrindColors.textOf(sheet),
                ),
                child: const Text('Cancel'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isImperial = state.settings.units == 'imperial';

    final userName = state.currentUser?.name ?? 'Gym Athlete';
    final recentWorkouts = state.workouts.take(5).toList();
    final nutrition = state.todayNutritionTotals;
    final targets = state.nutritionTargets;
    final showOnboardingBanner = state.currentUser?.onboardingCompleted != true;

    void pushScreen(Widget screen) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));
    }

    void openCardio() {
      if (onOpenCardioSteps != null) {
        onOpenCardioSteps!();
      } else {
        pushScreen(const CardioStepsScreen());
      }
    }

    return RefreshIndicator(
      color: GrindColors.red,
      onRefresh: () async {
        if (state.isCloudUser && state.isOnline) {
          await state.refreshAndSyncAll();
        }
      },
      child: GrindPageContainer(
        child: LayoutBuilder(
          builder: (ctx, constraints) {
            final isTablet = constraints.maxWidth >= 600;
            final gutter = isTablet ? 24.0 : 16.0;

            final heroCard = _buildAthleteHero(
              context: context,
              state: state,
              userName: userName,
            );
            final movementCard = _buildMovementAndCardioCard(
              context: context,
              state: state,
              isImperial: isImperial,
              openCardio: openCardio,
            );
            final focusCard = _buildTodayFocusAndStreakCard(
              context: context,
              state: state,
              onOpenStreak: () => pushScreen(const StreakHistoryScreen()),
            );
            final nutritionCard = _buildNutritionRingCard(
              context: context,
              nutrition: nutrition,
              targets: targets,
            );

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                if (isTablet)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: heroCard),
                      const SizedBox(width: 12),
                      Expanded(flex: 5, child: focusCard),
                    ],
                  )
                else
                  heroCard,
                const SizedBox(height: 12),
                _buildTrainingWeek(context, state, isImperial, pushScreen),
                if (state.plans.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  GrindSectionHeader(
                    title: 'Quick start',
                    actionLabel: 'Routines',
                    onActionTap: onOpenPlans,
                  ),
                  const SizedBox(height: 8),
                  for (final plan in state.plans.take(3))
                    GrindSurfaceCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                      onTap: () =>
                          pushScreen(WorkoutSessionScreen(initialPlan: plan)),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: GrindColors.red.withValues(alpha: 0.12),
                              borderRadius:
                                  BorderRadius.circular(GrindRadii.sm),
                            ),
                            child: Icon(Icons.fitness_center_rounded,
                                size: 18,
                                color: GrindColors.redTextOf(context)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  plan.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${plan.exercises.length} exercises',
                                  style: GrindText.mono(context, size: 11),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              size: 20, color: GrindColors.mutedOf(context)),
                        ],
                      ),
                    ),
                ],
                if (showOnboardingBanner) ...[
                  const SizedBox(height: 14),
                  _buildOnboardingBanner(
                      context, () => pushScreen(const OnboardingScreen())),
                ],
                const SizedBox(height: 14),
                if (isTablet)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: movementCard),
                      const SizedBox(width: 12),
                      Expanded(child: nutritionCard),
                    ],
                  )
                else ...[
                  movementCard,
                  const SizedBox(height: 14),
                  focusCard,
                ],
                const SizedBox(height: 22),
                GrindSectionHeader(
                  title: 'Overview',
                  actionLabel: 'Analytics',
                  onActionTap: onOpenAnalytics,
                ),
                const SizedBox(height: 8),
                _buildBentoMetricsGrid(context, state, isImperial,
                    isTablet: isTablet),
                const SizedBox(height: 22),
                const GrindSectionHeader(title: 'Explore'),
                const SizedBox(height: 10),
                _buildQuickActionsRow(context, pushScreen, openCardio,
                    isTablet: isTablet),
                if (!isTablet) ...[
                  const SizedBox(height: 22),
                  GrindSectionHeader(
                    title: 'Nutrition',
                    subtitle:
                        '${state.todayHydration.amountMl} / ${state.todayHydration.targetMl} ml water',
                    actionLabel: 'Log Meal',
                    onActionTap: () => onNavigateTab(3),
                  ),
                  const SizedBox(height: 8),
                  nutritionCard,
                ],
                const SizedBox(height: 22),
                GrindSectionHeader(
                  title: 'Recent workouts',
                  subtitle: '${state.workouts.length} sessions recorded',
                  actionLabel: 'History',
                  onActionTap: () => pushScreen(const WorkoutsHistoryScreen()),
                ),
                const SizedBox(height: 8),
                if (recentWorkouts.isEmpty)
                  GrindEmptyState(
                    icon: Icons.fitness_center_rounded,
                    title: 'No workouts logged yet',
                    subtitle:
                        'Start a live session or quick-log your sets.',
                    actionLabel: 'Start Workout',
                    onAction: () => onNavigateTab(2),
                  )
                else if (isTablet)
                  _buildTabletWorkoutsGrid(
                    recentWorkouts: recentWorkouts,
                    isImperial: isImperial,
                    pushScreen: pushScreen,
                  )
                else
                  ...recentWorkouts.map(
                    (w) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WorkoutHistoryCard(
                        workout: w,
                        formattedDate: _formatWorkoutDate(w.completedAt),
                        isImperial: isImperial,
                        onTap: () => pushScreen(
                            WorkoutDetailsScreen(workoutLocalId: w.localId)),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTabletWorkoutsGrid({
    required List<WorkoutSessionRecord> recentWorkouts,
    required bool isImperial,
    required void Function(Widget screen) pushScreen,
  }) {
    final rows = <Widget>[];
    for (var i = 0; i < recentWorkouts.length; i += 2) {
      final first = recentWorkouts[i];
      final second =
          i + 1 < recentWorkouts.length ? recentWorkouts[i + 1] : null;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _WorkoutHistoryCard(
                  workout: first,
                  formattedDate: _formatWorkoutDate(first.completedAt),
                  isImperial: isImperial,
                  onTap: () => pushScreen(
                      WorkoutDetailsScreen(workoutLocalId: first.localId)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: second != null
                    ? _WorkoutHistoryCard(
                        workout: second,
                        formattedDate: _formatWorkoutDate(second.completedAt),
                        isImperial: isImperial,
                        onTap: () => pushScreen(WorkoutDetailsScreen(
                            workoutLocalId: second.localId)),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _buildAthleteHero({
    required BuildContext context,
    required AppState state,
    required String userName,
  }) {
    final latest = state.workouts.firstOrNull;
    final name = userName.trim().split(RegExp(r'\s+')).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrindTrainingHero(
          minimumHeight: 238,
          imageAlignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 198),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    GrindUserAvatar(user: state.currentUser, radius: 17),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_greetingPrefix()}, $name',
                        style: GrindText.body(context, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: GrindColors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        latest == null ? 'READY TODAY' : 'LAST SESSION',
                        style: GrindText.mono(context,
                            size: 10,
                            color: Colors.white,
                            weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      latest == null ? 'Ready to train' : latest.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style:
                          GrindText.heroDisplay(context, color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      latest == null
                          ? 'Choose a routine or build a session.'
                          : '${latest.exercises.length} exercises  |  ${latest.durationMinutes} min',
                      style: GrindText.mono(context,
                          color: const Color(0xFFD9D9D9)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => _openStartSheet(context, state),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start workout'),
        ),
      ],
    );
  }

  Widget _buildTrainingWeek(
    BuildContext context,
    AppState state,
    bool isImperial,
    void Function(Widget) open,
  ) {
    final local = DateTime.now();
    final monday =
        DateTime(local.year, local.month, local.day - local.weekday + 1);
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    final workouts = state.workouts.where((workout) {
      final date = workout.completedAt.toLocal();
      return !date.isBefore(monday) && date.isBefore(nextMonday);
    }).toList();
    final activeDays = workouts
        .map((workout) => workout.completedAt.toLocal().weekday)
        .toSet();
    final volume = workouts.fold<double>(
        0, (total, workout) => total + workout.totalVolume);
    final target = state.currentUser?.trainingFrequency ?? 4;
    return GrindSurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GrindSectionHeader(
            title: 'This week',
            trailing: Text(
              '${activeDays.length} of $target',
              style: GrindText.mono(context, size: 12),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var index = 0; index < 7; index++)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 32,
                        width: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: activeDays.contains(index + 1)
                              ? GrindColors.red
                              : local.weekday == index + 1
                                  ? GrindColors.actionOf(context)
                                  : GrindColors.cardElevatedOf(context),
                        ),
                        child: activeDays.contains(index + 1)
                            ? const Icon(Icons.check_rounded,
                                size: 16, color: Colors.white)
                            : local.weekday == index + 1
                                ? Text(
                                    const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                                        [index],
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: GrindColors.onActionOf(context),
                                    ),
                                  )
                                : null,
                      ),
                      const SizedBox(height: 6),
                      Text(const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][index],
                          style: GrindText.mono(context, size: 10.5)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Builder(builder: (context) {
            // Heaviest working set this week, else from the last session.
            final source = workouts.isNotEmpty
                ? workouts
                : state.workouts.take(1).toList();
            ExerciseSetLog? top;
            String? topName;
            for (final w in source) {
              for (final e in w.exercises) {
                for (final set in e.sets) {
                  if (set.setType == 'warmup') continue;
                  if (top == null || set.weight > top.weight) {
                    top = set;
                    topName = e.exerciseName;
                  }
                }
              }
            }
            if (top == null || top.weight <= 0) {
              return Text(
                '${activeDays.length} of $target training days  |  ${_formatVolume(volume, isImperial: isImperial)} lifted',
                style: GrindText.mono(context),
              );
            }
            final shown = isImperial ? top.weight * 2.20462 : top.weight;
            final unit = isImperial ? 'lb' : 'kg';
            final plates =
                GrindBarbell.platesPerSide(shown, isImperial: isImperial);
            String plate(double v) => v == v.roundToDouble()
                ? v.round().toString()
                : v.toString().replaceAll(RegExp(r'0+$'), '');
            return Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              decoration: BoxDecoration(
                color: GrindColors.bgOf(context),
                borderRadius: BorderRadius.circular(GrindRadii.md),
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(shown.roundToDouble() == shown
                              ? '${shown.round()}'
                              : shown.toStringAsFixed(1),
                          style: GrindText.metric(context, size: 20)),
                      const SizedBox(width: 4),
                      Text(unit,
                          style: GrindText.mono(context,
                              size: 10, color: GrindColors.mutedOf(context))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'TOP SET · ${(topName ?? '').toUpperCase()}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: GrindText.mono(context,
                              size: 9.5, color: GrindColors.redTextOf(context)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  GrindBarbell(
                      weight: shown, isImperial: isImperial, height: 36),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      plates.isEmpty
                          ? 'EMPTY BAR'
                          : '${plates.map(plate).join(' + ')} PER SIDE',
                      style: GrindText.mono(context,
                          size: 9.5, color: GrindColors.mutedOf(context)),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMovementAndCardioCard({
    required BuildContext context,
    required AppState state,
    required bool isImperial,
    required VoidCallback openCardio,
  }) {
    final today = state.todayStepRecord;
    final sensorStatus = state.stepSensorStatus;
    final distanceKm = state.estimateDistanceKmForSteps(today.measuredSteps);
    final dist = isImperial ? distanceKm * 0.621371 : distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';

    final sensorLabel = switch (sensorStatus) {
      StepSensorStatus.active => 'Sensor Live',
      StepSensorStatus.permissionRequired => 'Allow Sensor',
      StepSensorStatus.permissionPermanentlyDenied => 'Settings Needed',
      StepSensorStatus.unsupported => 'Sensor unavailable',
      StepSensorStatus.waiting => 'Waiting for movement',
      _ => 'Open recorder',
    };
    final sensorColor = sensorStatus == StepSensorStatus.active
        ? GrindColors.emeraldTextOf(context)
        : GrindColors.amberTextOf(context);

    return GrindSurfaceCard(
      onTap: openCardio,
      radius: GrindRadii.panel,
      elevated: true,
      glowColor: GrindColors.cyan,
      accentBorderColor: GrindColors.cyan.withValues(alpha: 0.42),
      child: Row(
        children: [
          GrindRadialGauge(
            progress: state.dailyStepProgress,
            size: 86,
            strokeWidth: 8,
            accent: GrindColors.cyan,
            semanticsLabel: 'Daily steps',
            semanticsValue:
                '${_formatInt(today.measuredSteps)} of ${_formatInt(state.dailyStepGoal)} steps',
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatInt(today.measuredSteps),
                  style: GrindText.metric(context, size: 15),
                ),
                Text(
                  'steps',
                  style: TextStyle(
                    fontSize: 10,
                    color: GrindColors.mutedOf(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'CARDIO & STEPS',
                        style: GrindText.eyebrow(GrindColors.mutedOf(context)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: GrindStatusBadge(
                        label: sensorLabel,
                        icon: sensorStatus == StepSensorStatus.active
                            ? Icons.sensors_rounded
                            : Icons.sensors_off_rounded,
                        color: sensorColor,
                        compact: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Goal: ${_formatInt(state.dailyStepGoal)} steps • ${state.cardioSessions.length} cardio logs',
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  today.measuredSteps > 0
                      ? 'Est. ${dist.toStringAsFixed(2)} $distUnit • Est. ${state.estimateCaloriesForSteps(today.measuredSteps)} kcal'
                      : 'Tap to track live steps, distance & cardio sessions',
                  style: GrindText.caption(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnboardingBanner(
      BuildContext context, VoidCallback onOpenSetup) {
    return GrindSurfaceCard(
      onTap: onOpenSetup,
      backgroundColor: GrindColors.red,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Complete 8-Step Athlete Setup',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Calculate personalized TDEE, macros & recommended split.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFFFFE1DC)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: onOpenSetup,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: GrindColors.lightText,
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            child: const Text('Setup'),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayFocusAndStreakCard({
    required BuildContext context,
    required AppState state,
    required VoidCallback onOpenStreak,
  }) {
    final intelFocus = state.intelligenceData?['todayFocus'];
    final focusMap = intelFocus is Map
        ? Map<String, dynamic>.from(intelFocus)
        : (state.todaysSuggestion ?? <String, dynamic>{});
    final title =
        (focusMap['title'] ?? 'Recommended Training Focus').toString();
    final reason =
        (focusMap['reason'] ?? 'Ready from your training history').toString();
    final checkedToday = state.streakCheckedInToday;

    return GrindSurfaceCard(
      elevated: true,
      padding: const EdgeInsets.all(16),
      accentBorderColor: GrindColors.blue.withValues(alpha: 0.34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "TODAY'S FOCUS",
                  style: GrindText.eyebrow(GrindColors.mutedOf(context)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: GrindStatusBadge(
                  onTap: onOpenStreak,
                  semanticsLabel: checkedToday
                      ? 'Streak checked in, ${state.currentStreakDays} days. Open streak logs'
                      : 'Check in streak, ${state.currentStreakDays} days. Open streak logs',
                  label: checkedToday
                      ? '${state.currentStreakDays}d Checked In'
                      : 'Check In (${state.currentStreakDays}d)',
                  icon: Icons.local_fire_department_rounded,
                  color: checkedToday
                      ? GrindColors.emeraldTextOf(context)
                      : GrindColors.amberTextOf(context),
                  compact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(title,
              style:
                  const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(reason, style: GrindText.caption(context)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => onNavigateTab(2),
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Train Now'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(116, 48),
                ),
              ),
              if (!checkedToday)
                OutlinedButton.icon(
                  onPressed: () async {
                    final msg = await state.checkInStreakDaily();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(msg)));
                    }
                  },
                  icon:
                      const Icon(Icons.check_circle_outline_rounded, size: 16),
                  label: const Text('Check In'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(110, 48)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBentoMetricsGrid(
    BuildContext context,
    AppState state,
    bool isImperial, {
    required bool isTablet,
  }) {
    String compact(double value) => value >= 10000
        ? '${(value / 1000).toStringAsFixed(value >= 100000 ? 0 : 1)}k'
        : _formatInt(value.round());
    final nutrition = state.todayNutritionTotals;
    final targets = state.nutritionTargets;
    final water = state.todayHydration;
    final volume =
        state.totalVolumeAllTime * (isImperial ? 2.20462 : 1);
    final stats = <_HomeStat>[
      (
        icon: Icons.fitness_center_rounded,
        accent: GrindColors.red,
        label: 'Workouts',
        value: _formatInt(state.totalWorkouts),
        unit: '',
        onTap: onOpenAnalytics,
      ),
      (
        icon: Icons.today_outlined,
        accent: GrindColors.blue,
        label: 'Today',
        value: _formatInt(state.todayWorkouts),
        unit: state.todayWorkouts == 1 ? 'session' : 'sessions',
        onTap: () => onNavigateTab(2),
      ),
      (
        icon: Icons.local_fire_department_outlined,
        accent: GrindColors.orange,
        label: 'Streak',
        value: '${state.currentStreakDays}',
        unit: 'days',
        onTap: null,
      ),
      (
        icon: Icons.stacked_bar_chart_rounded,
        accent: GrindColors.emerald,
        label: 'Tonnage',
        value: compact(volume),
        unit: isImperial ? 'lb' : 'kg',
        onTap: onOpenAnalytics,
      ),
      (
        icon: Icons.bolt_outlined,
        accent: GrindColors.amber,
        label: 'Calories',
        value: _formatInt((nutrition['calories'] ?? 0).round()),
        unit: '/ ${_formatInt(targets.calories.round())}',
        onTap: () => onNavigateTab(3),
      ),
      (
        icon: Icons.egg_outlined,
        accent: GrindColors.violet,
        label: 'Protein',
        value: '${(nutrition['protein'] ?? 0).round()}',
        unit: '/ ${targets.protein.round()} g',
        onTap: () => onNavigateTab(3),
      ),
      (
        icon: Icons.water_drop_outlined,
        accent: GrindColors.cyan,
        label: 'Water',
        value: (water.amountMl / 1000).toStringAsFixed(1),
        unit: '/ ${(water.targetMl / 1000).toStringAsFixed(1)} L',
        onTap: () => onNavigateTab(3),
      ),
      (
        icon: Icons.emoji_events_outlined,
        accent: GrindColors.amber,
        label: 'Records',
        value: _formatInt(state.personalRecords.length),
        unit: 'PRs',
        onTap: onOpenAnalytics,
      ),
    ];

    return GrindSurfaceCard(
      padding: const EdgeInsets.all(6),
      child: LayoutBuilder(builder: (context, constraints) {
        // 4 across on phones, 8 across on tablets; 2 across for huge text.
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = constraints.maxWidth >= 640
            ? 8
            : textScale > 1.35 || constraints.maxWidth < 300
                ? 2
                : 4;
        final width = constraints.maxWidth / columns;
        return Wrap(
          children: [
            for (final stat in stats)
              SizedBox(
                width: width,
                child: _HomeStatCell(stat: stat),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildQuickActionsRow(
    BuildContext context,
    void Function(Widget screen) pushScreen,
    VoidCallback openCardio, {
    required bool isTablet,
  }) {
    final actions = <({String label, IconData icon, VoidCallback onTap})>[
      (
        label: 'Cardio',
        icon: Icons.directions_run_rounded,
        onTap: openCardio,
      ),
      (
        label: 'Library',
        icon: Icons.menu_book_outlined,
        onTap: () => onNavigateTab(1),
      ),
      (
        label: 'Plans',
        icon: Icons.view_week_outlined,
        onTap: onOpenPlans,
      ),
      (
        label: 'History',
        icon: Icons.history_rounded,
        onTap: () => pushScreen(const WorkoutsHistoryScreen()),
      ),
      (
        label: 'Report',
        icon: Icons.assessment_outlined,
        onTap: () => pushScreen(const ProgressReportScreen()),
      ),
      (
        label: 'Awards',
        icon: Icons.military_tech_outlined,
        onTap: () => pushScreen(const AchievementsScreen()),
      ),
      (
        label: 'Streaks',
        icon: Icons.local_fire_department_outlined,
        onTap: () => pushScreen(const StreakHistoryScreen()),
      ),
      (
        label: 'Legends',
        icon: Icons.emoji_events_outlined,
        onTap: () => pushScreen(const LegendsScreen()),
      ),
      (
        label: 'Analytics',
        icon: Icons.insights_outlined,
        onTap: onOpenAnalytics,
      ),
      (
        label: 'Search',
        icon: Icons.search_rounded,
        onTap: () => pushScreen(
              GlobalSearchScreen(
                onNavigateTab: onNavigateTab,
                onSelectExercise: (ex) =>
                    pushScreen(ExerciseDetailScreen(exercise: ex)),
                onSelectWorkout: (w) =>
                    pushScreen(WorkoutDetailsScreen(workoutLocalId: w.localId)),
                onOpenPlans: onOpenPlans,
                onOpenLegends: () => pushScreen(const LegendsScreen()),
              ),
            ),
      ),
      (
        label: 'Settings',
        icon: Icons.settings_outlined,
        onTap: () => pushScreen(
              AppSettingsScreen(
                  onOpenOnboarding: () => pushScreen(const OnboardingScreen())),
            ),
      ),
      (
        label: 'Support',
        icon: Icons.help_outline_rounded,
        onTap: () => pushScreen(const ContactSupportScreen()),
      ),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = constraints.maxWidth >= 640
          ? 6
          : textScale > 1.35
              ? 3
              : 4;
      const gap = 8.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final action in actions)
            SizedBox(
              width: width,
              child: Semantics(
                button: true,
                label: action.label,
                child: ExcludeSemantics(
                  child: Material(
                    color: GrindColors.cardOf(context),
                    borderRadius: BorderRadius.circular(GrindRadii.card),
                    child: InkWell(
                      onTap: action.onTap,
                      borderRadius: BorderRadius.circular(GrindRadii.card),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 12),
                        child: Column(
                          children: [
                            Icon(action.icon,
                                size: 22,
                                color: GrindColors.textOf(context)),
                            const SizedBox(height: 7),
                            Text(
                              action.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: GrindColors.textOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _buildNutritionRingCard({
    required BuildContext context,
    required Map<String, double> nutrition,
    required NutritionTargets targets,
  }) {
    final cal = nutrition['calories'] ?? 0;
    final pro = nutrition['protein'] ?? 0;
    final carbs = nutrition['carbs'] ?? 0;
    final fat = nutrition['fat'] ?? 0;
    final calRatio =
        targets.calories > 0 ? (cal / targets.calories).clamp(0.0, 1.0) : 0.0;

    return GrindSurfaceCard(
      onTap: () => onNavigateTab(3),
      elevated: true,
      accentBorderColor: GrindColors.red.withValues(alpha: 0.35),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final textScale = MediaQuery.textScalerOf(ctx).scale(14) / 14;
          final stackVertical = constraints.maxWidth < 250 ||
              (constraints.maxWidth < 300 && textScale > 1.35);
          final gauge = GrindRadialGauge(
            progress: calRatio,
            size: 92,
            strokeWidth: 9,
            accent: GrindColors.red,
            semanticsLabel: 'Daily calories',
            semanticsValue:
                '${cal.round()} of ${targets.calories.round()} kcal',
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${cal.round()}',
                    style: GrindText.metric(context, size: 16)),
                Text(
                  '/${targets.calories.round()}',
                  style: TextStyle(
                    fontSize: 10,
                    color: GrindColors.mutedOf(context),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
          final macros = Column(
            children: [
              _MacroProgressRow(
                label: 'Protein',
                current: pro,
                target: targets.protein,
                unit: 'g',
                color: GrindColors.emerald,
              ),
              const SizedBox(height: 10),
              _MacroProgressRow(
                label: 'Carbs',
                current: carbs,
                target: targets.carbs,
                unit: 'g',
                color: GrindColors.amber,
              ),
              const SizedBox(height: 10),
              _MacroProgressRow(
                label: 'Fat',
                current: fat,
                target: targets.fat,
                unit: 'g',
                color: GrindColors.cyan,
              ),
            ],
          );
          if (stackVertical) {
            return Column(
              children: [
                gauge,
                const SizedBox(height: 14),
                macros,
              ],
            );
          }
          return Row(
            children: [
              gauge,
              const SizedBox(width: 16),
              Expanded(child: macros),
            ],
          );
        },
      ),
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  final String label;
  final double current;
  final double target;
  final String unit;
  final Color color;

  const _MacroProgressRow({
    required this.label,
    required this.current,
    required this.target,
    required this.unit,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Semantics(
      label: '$label: ${current.round()} of ${target.round()} $unit',
      readOnly: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${current.round()} / ${target.round()} $unit',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GrindText.caption(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: GrindColors.borderOf(context),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatelessWidget {
  final WorkoutSessionRecord workout;
  final String formattedDate;
  final bool isImperial;
  final VoidCallback onTap;

  const _WorkoutHistoryCard({
    required this.workout,
    required this.formattedDate,
    required this.isImperial,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final vol =
        isImperial ? workout.totalVolume * 2.20462 : workout.totalVolume;
    final unit = isImperial ? 'lb' : 'kg';

    return GrindSurfaceCard(
      onTap: onTap,
      elevated: true,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: GrindColors.red.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.fitness_center_rounded,
                color: GrindColors.red, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        workout.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GrindStatusBadge(
                      label: workout.synced ? 'Saved' : 'Pending',
                      icon: workout.synced
                          ? Icons.check_circle_outline_rounded
                          : Icons.schedule_rounded,
                      color: workout.synced
                          ? GrindColors.emeraldTextOf(context)
                          : GrindColors.amberTextOf(context),
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '$formattedDate • ${workout.muscle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GrindText.caption(context),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _InlineMetric(
                        icon: Icons.timer_outlined,
                        label: '${workout.durationMinutes}m'),
                    _InlineMetric(
                      icon: Icons.monitor_weight_outlined,
                      label: '${vol.toStringAsFixed(0)} $unit',
                    ),
                    _InlineMetric(
                      icon: Icons.local_fire_department_outlined,
                      label: '${workout.calories} kcal',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineMetric extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InlineMetric({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: muted),
        const SizedBox(width: 3),
        Text(label,
            style: TextStyle(
                color: muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

typedef _HomeStat = ({
  IconData icon,
  Color accent,
  String label,
  String value,
  String unit,
  VoidCallback? onTap,
});

/// Compact metric cell: icon + label, tabular value, small unit line.
class _HomeStatCell extends StatelessWidget {
  const _HomeStatCell({required this.stat});

  final _HomeStat stat;

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    return Semantics(
      button: stat.onTap != null,
      label: '${stat.label}: ${stat.value} ${stat.unit}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: stat.onTap,
          borderRadius: BorderRadius.circular(GrindRadii.md),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 6, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(stat.icon, size: 14, color: stat.accent),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        stat.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(stat.value,
                      maxLines: 1, style: GrindText.metric(context, size: 19)),
                ),
                const SizedBox(height: 1),
                Text(
                  stat.unit.isEmpty ? ' ' : stat.unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GrindText.mono(context, size: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

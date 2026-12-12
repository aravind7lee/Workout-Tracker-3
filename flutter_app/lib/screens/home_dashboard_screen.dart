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

  Future<void> _handleManualSync(BuildContext context, AppState state) async {
    if (!state.isCloudUser) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Offline Guest Mode: data is saved safely on this device.'),
          ),
        );
      return;
    }
    if (!state.isOnline) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'No internet connection. Pending logs will sync automatically once online.',
            ),
          ),
        );
      return;
    }
    await state.refreshAndSyncAll();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Cloud sync complete.')));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isImperial = state.settings.units == 'imperial';

    final userName = state.currentUser?.name ?? 'Gym Athlete';
    final recentWorkouts = state.workouts.take(5).toList();
    final nutrition = state.todayNutritionTotals;
    final targets = state.nutritionTargets;
    final showOnboardingBanner = state.currentUser?.onboardingCompleted != true;

    void pushScreen(Widget screen) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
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
              isDark: isDark,
              openCardio: openCardio,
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
              padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 28),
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
                if (showOnboardingBanner) ...[
                  const SizedBox(height: 14),
                  _buildOnboardingBanner(context, () => pushScreen(const OnboardingScreen())),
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
                const SizedBox(height: 16),
                _buildBentoMetricsGrid(context, state, isImperial, isTablet: isTablet),
                const SizedBox(height: 22),
                GrindSectionHeader(
                  title: 'Training & Explorer',
                  subtitle: 'Cardio, splits, exercise library, analytics & profile tools',
                ),
                const SizedBox(height: 10),
                _buildQuickActionsRow(context, pushScreen, openCardio, isTablet: isTablet),
                if (!isTablet) ...[
                  const SizedBox(height: 22),
                  GrindSectionHeader(
                    title: "Today's Nutrition & Hydration",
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
                  title: 'Recent Strength Workouts',
                  subtitle: '${state.workouts.length} sessions recorded',
                  actionLabel: 'History',
                  onActionTap: () => pushScreen(const WorkoutsHistoryScreen()),
                ),
                const SizedBox(height: 8),
                if (recentWorkouts.isEmpty)
                  GrindEmptyState(
                    icon: Icons.fitness_center_rounded,
                    title: 'No workouts logged yet',
                    subtitle: 'Start a live session or quick-log sets — saves offline & online.',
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
                        onTap: () => pushScreen(WorkoutDetailsScreen(workoutLocalId: w.localId)),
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
      final second = i + 1 < recentWorkouts.length ? recentWorkouts[i + 1] : null;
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
                  onTap: () => pushScreen(WorkoutDetailsScreen(workoutLocalId: first.localId)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: second != null
                    ? _WorkoutHistoryCard(
                        workout: second,
                        formattedDate: _formatWorkoutDate(second.completedAt),
                        isImperial: isImperial,
                        onTap: () =>
                            pushScreen(WorkoutDetailsScreen(workoutLocalId: second.localId)),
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
    required bool isDark,
    required VoidCallback openCardio,
  }) {
    final isCloudOnline = state.isCloudUser && state.isOnline;

    return GrindSurfaceCard(
      radius: GrindRadii.hero,
      elevated: true,
      glowColor: GrindColors.red,
      accentBorderColor: GrindColors.red.withValues(alpha: isDark ? 0.48 : 0.35),
      gradientColors: isDark
          ? const [Color(0xFF23060C), Color(0xFF0E0E14), GrindColors.darkBg]
          : const [GrindColors.darkCardElevated, Color(0xFF11131B)],
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: GrindColors.redBright,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${_greetingPrefix().toUpperCase()} • ATHLETE HUB',
                            style: GrindText.eyebrow(const Color(0xFFFCA5A5)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _SyncActionButton(
                isSyncing: state.isSyncing,
                onTap: state.isSyncing ? null : () => _handleManualSync(context, state),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GrindStatusBadge(
                label: isCloudOnline ? 'Live Sync' : 'Offline Ready',
                icon: isCloudOnline ? Icons.cloud_done_rounded : Icons.wifi_off_rounded,
                color: isCloudOnline ? GrindColors.emerald : GrindColors.amber,
                compact: true,
              ),
              if (isCloudOnline && state.socketConnected)
                GrindStatusBadge(
                  label: '${state.onlineAthletes} Online',
                  icon: Icons.bolt_rounded,
                  color: GrindColors.cyan,
                  compact: true,
                ),
              if (state.pendingSyncCount > 0)
                GrindStatusBadge(
                  label: '${state.pendingSyncCount} Queued',
                  icon: Icons.sync_problem_rounded,
                  color: GrindColors.amber,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final textScale = MediaQuery.textScalerOf(ctx).scale(14) / 14;
              final stackButtons = constraints.maxWidth < 270 || textScale > 1.35;
              final primaryBtn = FilledButton.icon(
                onPressed: () => onNavigateTab(2),
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(120, 48),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const Text('Start Workout'),
              );
              final secondaryBtn = OutlinedButton.icon(
                onPressed: openCardio,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(104, 48),
                  side: BorderSide(color: GrindColors.cyan.withValues(alpha: 0.65)),
                ),
                icon: const Icon(Icons.directions_run_rounded, size: 18, color: GrindColors.sky),
                label: const Text('Cardio'),
              );
              if (stackButtons) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    primaryBtn,
                    const SizedBox(height: 8),
                    secondaryBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: primaryBtn),
                  const SizedBox(width: 10),
                  secondaryBtn,
                ],
              );
            },
          ),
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
    final cyanText = GrindColors.cyanTextOf(context);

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
            semanticsValue: '${_formatInt(today.measuredSteps)} of ${_formatInt(state.dailyStepGoal)} steps',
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
                        style: GrindText.eyebrow(cyanText),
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
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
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

  Widget _buildOnboardingBanner(BuildContext context, VoidCallback onOpenSetup) {
    return GrindSurfaceCard(
      onTap: onOpenSetup,
      accentBorderColor: GrindColors.red.withValues(alpha: 0.5),
      gradientColors: [
        GrindColors.red.withValues(alpha: 0.18),
        GrindColors.amber.withValues(alpha: 0.1),
      ],
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: GrindColors.red.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: GrindColors.red, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Complete 8-Step Athlete Setup',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 2),
                Text(
                  'Calculate personalized TDEE, macros & recommended split.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onOpenSetup,
            style: FilledButton.styleFrom(
              backgroundColor: GrindColors.red,
              padding: const EdgeInsets.symmetric(horizontal: 14),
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
    final title = (focusMap['title'] ?? 'Recommended Training Focus').toString();
    final reason = (focusMap['reason'] ?? 'Ready from your training history').toString();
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
                  style: GrindText.eyebrow(GrindColors.blue),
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
          Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(reason, style: GrindText.caption(context)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => onNavigateTab(2),
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Train Now'),
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red.withValues(alpha: 0.14),
                  foregroundColor: GrindColors.redTextOf(context),
                  minimumSize: const Size(116, 48),
                ),
              ),
              if (!checkedToday)
                OutlinedButton.icon(
                  onPressed: () async {
                    final msg = await state.checkInStreakDaily();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                  label: const Text('Check In'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(110, 48)),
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
    final tiles = [
      GrindMetricTile(
        icon: Icons.fitness_center_rounded,
        accent: GrindColors.red,
        label: 'Workouts',
        value: _formatInt(state.totalWorkouts),
        sublabel: 'All completed',
        onTap: onOpenAnalytics,
      ),
      GrindMetricTile(
        icon: Icons.today_rounded,
        accent: GrindColors.blue,
        label: 'Today',
        value: _formatInt(state.todayWorkouts),
        sublabel: 'Strength sessions',
        onTap: () => onNavigateTab(2),
      ),
      GrindMetricTile(
        icon: Icons.local_fire_department_rounded,
        accent: GrindColors.amber,
        label: 'Streak',
        value: '${state.currentStreakDays}d',
        sublabel: 'Best ${state.longestStreakDays}d',
      ),
      GrindMetricTile(
        icon: Icons.bar_chart_rounded,
        accent: GrindColors.emerald,
        label: 'Tonnage',
        value: _formatVolume(state.totalVolumeAllTime, isImperial: isImperial),
        sublabel: 'Strength volume',
        onTap: onOpenAnalytics,
      ),
    ];

    if (isTablet) {
      return Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            Expanded(child: tiles[i]),
            if (i < tiles.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 10),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: 10),
            Expanded(child: tiles[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActionsRow(
    BuildContext context,
    void Function(Widget screen) pushScreen,
    VoidCallback openCardio, {
    required bool isTablet,
  }) {
    final actions = <({String label, IconData icon, Color accent, VoidCallback onTap})>[
      (
        label: 'Cardio & Steps',
        icon: Icons.directions_run_rounded,
        accent: GrindColors.cyan,
        onTap: openCardio,
      ),
      (
        label: 'Start Workout',
        icon: Icons.play_circle_fill_rounded,
        accent: GrindColors.red,
        onTap: () => onNavigateTab(2),
      ),
      (
        label: 'Exercise Library',
        icon: Icons.menu_book_rounded,
        accent: GrindColors.blue,
        onTap: () => onNavigateTab(1),
      ),
      (
        label: 'Plans & Splits',
        icon: Icons.calendar_view_week_rounded,
        accent: GrindColors.red,
        onTap: onOpenPlans,
      ),
      (
        label: 'Workout History',
        icon: Icons.history_rounded,
        accent: GrindColors.emerald,
        onTap: () => pushScreen(const WorkoutsHistoryScreen()),
      ),
      (
        label: 'Weekly Report',
        icon: Icons.assessment_rounded,
        accent: GrindColors.blue,
        onTap: () => pushScreen(const ProgressReportScreen()),
      ),
      (
        label: 'Achievements',
        icon: Icons.military_tech_rounded,
        accent: GrindColors.amber,
        onTap: () => pushScreen(const AchievementsScreen()),
      ),
      (
        label: 'Streak Logs',
        icon: Icons.local_fire_department_rounded,
        accent: GrindColors.amber,
        onTap: () => pushScreen(const StreakHistoryScreen()),
      ),
      (
        label: 'Champs & Legends',
        icon: Icons.emoji_events_rounded,
        accent: GrindColors.red,
        onTap: () => pushScreen(const LegendsScreen()),
      ),
      (
        label: 'Analytics & PRs',
        icon: Icons.insights_rounded,
        accent: GrindColors.violet,
        onTap: onOpenAnalytics,
      ),
      (
        label: 'Global Search',
        icon: Icons.search_rounded,
        accent: GrindColors.emerald,
        onTap: () => pushScreen(
          GlobalSearchScreen(
            onSelectExercise: (ex) => pushScreen(ExerciseDetailScreen(exercise: ex)),
            onSelectWorkout: (w) => pushScreen(WorkoutDetailsScreen(workoutLocalId: w.localId)),
            onOpenPlans: onOpenPlans,
            onOpenLegends: () => pushScreen(const LegendsScreen()),
          ),
        ),
      ),
      (
        label: 'Settings',
        icon: Icons.settings_rounded,
        accent: GrindColors.blue,
        onTap: () => pushScreen(
          AppSettingsScreen(onOpenOnboarding: () => pushScreen(const OnboardingScreen())),
        ),
      ),
      (
        label: 'Support & Guide',
        icon: Icons.support_agent_rounded,
        accent: GrindColors.emerald,
        onTap: () => pushScreen(const ContactSupportScreen()),
      ),
    ];

    if (isTablet) {
      return LayoutBuilder(
        builder: (_, constraints) {
          final spacing = 10.0;
          final tileWidth = (constraints.maxWidth - (spacing * 3)) / 4;
          return Wrap(
            spacing: spacing,
            runSpacing: 10,
            children: actions.map((a) {
              return SizedBox(
                width: tileWidth,
                child: Semantics(
                  button: true,
                  label: a.label,
                  child: ExcludeSemantics(
                    child: GrindSurfaceCard(
                      onTap: a.onTap,
                      elevated: true,
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: a.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: a.accent.withValues(alpha: 0.32),
                              ),
                            ),
                            child: Icon(a.icon, color: a.accent, size: 19),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              a.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var idx = 0; idx < actions.length; idx++) ...[
              SizedBox(
                width: 126,
                child: Semantics(
                  button: true,
                  label: actions[idx].label,
                  child: ExcludeSemantics(
                    child: GrindSurfaceCard(
                      onTap: actions[idx].onTap,
                      elevated: true,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: actions[idx].accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: actions[idx].accent.withValues(alpha: 0.32),
                              ),
                            ),
                            child: Icon(actions[idx].icon, color: actions[idx].accent, size: 19),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            actions[idx].label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (idx < actions.length - 1) const SizedBox(width: 10),
            ],
          ],
        ),
      ),
    );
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
    final calRatio = targets.calories > 0 ? (cal / targets.calories).clamp(0.0, 1.0) : 0.0;

    return GrindSurfaceCard(
      onTap: () => onNavigateTab(3),
      elevated: true,
      accentBorderColor: GrindColors.red.withValues(alpha: 0.35),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final textScale = MediaQuery.textScalerOf(ctx).scale(14) / 14;
          final stackVertical = constraints.maxWidth < 250 || (constraints.maxWidth < 300 && textScale > 1.35);
          final gauge = GrindRadialGauge(
            progress: calRatio,
            size: 92,
            strokeWidth: 9,
            accent: GrindColors.red,
            semanticsLabel: 'Daily calories',
            semanticsValue: '${cal.round()} of ${targets.calories.round()} kcal',
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${cal.round()}', style: GrindText.metric(context, size: 16)),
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

class _SyncActionButton extends StatelessWidget {
  final bool isSyncing;
  final VoidCallback? onTap;

  const _SyncActionButton({required this.isSyncing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: isSyncing ? 'Syncing cloud data' : 'Sync cloud data',
      child: Material(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSyncing)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  else
                    const Icon(Icons.sync_rounded, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    isSyncing ? 'Syncing' : 'Sync',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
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
    final vol = isImperial ? workout.totalVolume * 2.20462 : workout.totalVolume;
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
              border: Border.all(color: GrindColors.red.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.fitness_center_rounded, color: GrindColors.red, size: 22),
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
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GrindStatusBadge(
                      label: workout.synced ? 'Synced' : 'Local',
                      icon: workout.synced ? Icons.cloud_done_rounded : Icons.phone_android_rounded,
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
                    _InlineMetric(icon: Icons.timer_outlined, label: '${workout.durationMinutes}m'),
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
        Text(label, style: TextStyle(color: muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

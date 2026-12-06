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
    final gutter = GrindLayout.gutter(context);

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
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 28),
          children: [
            _buildAthleteHero(
              context: context,
              state: state,
              userName: userName,
              isDark: isDark,
              openCardio: openCardio,
            ),
            if (showOnboardingBanner) ...[
              const SizedBox(height: 14),
              _buildOnboardingBanner(context, () => pushScreen(const OnboardingScreen())),
            ],
            const SizedBox(height: 14),
            _buildMovementAndCardioCard(
              context: context,
              state: state,
              isImperial: isImperial,
              openCardio: openCardio,
            ),
            const SizedBox(height: 14),
            _buildTodayFocusAndStreakCard(
              context: context,
              state: state,
              onOpenStreak: () => pushScreen(const StreakHistoryScreen()),
            ),
            const SizedBox(height: 16),
            _buildBentoMetricsGrid(context, state, isImperial),
            const SizedBox(height: 22),
            GrindSectionHeader(
              title: 'Training & Explorer',
              subtitle: 'Cardio, splits, exercise library, analytics & profile tools',
            ),
            const SizedBox(height: 10),
            _buildQuickActionsRow(context, pushScreen, openCardio),
            const SizedBox(height: 22),
            GrindSectionHeader(
              title: "Today's Nutrition & Hydration",
              subtitle:
                  '${state.todayHydration.amountMl} / ${state.todayHydration.targetMl} ml water',
              actionLabel: 'Log Meal',
              onActionTap: () => onNavigateTab(3),
            ),
            const SizedBox(height: 8),
            _buildNutritionRingCard(
              context: context,
              nutrition: nutrition,
              targets: targets,
            ),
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
        ),
      ),
    );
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
      accentBorderColor: GrindColors.red.withValues(alpha: 0.42),
      gradientColors: isDark
          ? const [GrindColors.darkHeroCrimson, GrindColors.darkHeroSlate]
          : const [GrindColors.darkCard, GrindColors.lightHeroSlate],
      padding: const EdgeInsets.all(18),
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
                    Text(
                      '${_greetingPrefix().toUpperCase()} • ATHLETE HUB',
                      style: GrindText.eyebrow(GrindColors.redBright),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.2,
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
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onNavigateTab(2),
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text('Start Workout'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: openCardio,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: GrindColors.cyan.withValues(alpha: 0.55)),
                ),
                icon: const Icon(Icons.directions_run_rounded, size: 18, color: GrindColors.cyan),
                label: const Text('Cardio'),
              ),
            ],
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
    final dist = isImperial ? today.distanceKm * 0.621371 : today.distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';

    final sensorLabel = switch (sensorStatus) {
      StepSensorStatus.active => 'Sensor Live',
      StepSensorStatus.permissionRequired => 'Allow Sensor',
      StepSensorStatus.permissionPermanentlyDenied => 'Settings Needed',
      StepSensorStatus.unsupported => 'Manual Mode',
      _ => 'Check Sensor',
    };
    final sensorColor = sensorStatus == StepSensorStatus.active
        ? GrindColors.emerald
        : GrindColors.amber;

    return GrindSurfaceCard(
      onTap: openCardio,
      radius: GrindRadii.panel,
      accentBorderColor: GrindColors.cyan.withValues(alpha: 0.35),
      child: Row(
        children: [
          GrindRadialGauge(
            progress: today.progress,
            size: 86,
            strokeWidth: 8,
            accent: GrindColors.cyan,
            center: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatInt(today.totalSteps),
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
                        style: GrindText.eyebrow(GrindColors.cyan),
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
                  'Goal: ${_formatInt(today.goalSteps)} steps • ${state.cardioSessions.length} cardio logs',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  today.totalSteps > 0
                      ? 'Est. ${dist.toStringAsFixed(2)} $distUnit • Est. ${today.caloriesBurned} kcal'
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
      padding: const EdgeInsets.all(15),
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
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onOpenStreak,
                  child: GrindStatusBadge(
                    label: checkedToday
                        ? '${state.currentStreakDays}d Checked In'
                        : 'Check In (${state.currentStreakDays}d)',
                    icon: Icons.local_fire_department_rounded,
                    color: checkedToday ? GrindColors.emerald : GrindColors.amber,
                    compact: true,
                  ),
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
                  foregroundColor: GrindColors.red,
                  minimumSize: const Size(110, 40),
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
                  style: OutlinedButton.styleFrom(minimumSize: const Size(100, 40)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBentoMetricsGrid(BuildContext context, AppState state, bool isImperial) {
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

    if (GrindLayout.isTablet(context)) {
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
    VoidCallback openCardio,
  ) {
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

    return SizedBox(
      height: 110,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: actions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, idx) {
          final a = actions[idx];
          return SizedBox(
            width: 122,
            child: GrindSurfaceCard(
              onTap: a.onTap,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: a.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(a.icon, color: a.accent, size: 19),
                  ),
                  Text(
                    a.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.2),
                  ),
                ],
              ),
            ),
          );
        },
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
      child: Row(
        children: [
          GrindRadialGauge(
            progress: calRatio,
            size: 92,
            strokeWidth: 9,
            accent: GrindColors.red,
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
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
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
            ),
          ),
        ],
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
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            Text(
              '${current.round()} / ${target.round()} $unit',
              style: GrindText.caption(context),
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
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: GrindColors.red.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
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
                      color: workout.synced ? GrindColors.emerald : GrindColors.amber,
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

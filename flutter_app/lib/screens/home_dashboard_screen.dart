import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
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

  const HomeDashboardScreen({
    super.key,
    required this.onNavigateTab,
    required this.onOpenPlans,
    required this.onOpenAnalytics,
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

  String _formatVolume(double kg) {
    if (kg >= 100000) {
      return '${(kg / 1000).toStringAsFixed(1)}k';
    }
    return _formatInt(kg.round());
  }

  String _formatWorkoutDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(dt.year, dt.month, dt.day);
    final timeStr =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    if (dateOnly == today) {
      return 'Today • $timeStr';
    }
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
            content: Text('No internet connection. Pending logs will sync automatically once online.'),
          ),
        );
      return;
    }
    await state.refreshAndSyncAll();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Cloud sync complete.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? GrindColors.darkText : GrindColors.lightText;
    final mutedColor = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final borderColor = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final cardColor = isDark ? GrindColors.darkCard : GrindColors.lightCard;

    final userName = state.currentUser?.name ?? 'Gym Athlete';
    final recentWorkouts = state.workouts.take(6).toList();
    final nutrition = state.todayNutritionTotals;
    final targets = state.nutritionTargets;
    final showOnboardingBanner = state.currentUser?.onboardingCompleted != true;

    void pushScreen(Widget screen) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    }

    return RefreshIndicator(
      color: GrindColors.red,
      onRefresh: () async {
        if (state.isCloudUser && state.isOnline) {
          await state.refreshAndSyncAll();
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _buildHeroBanner(
            context: context,
            state: state,
            userName: userName,
            isDark: isDark,
          ),
          if (showOnboardingBanner) ...[
            const SizedBox(height: 14),
            _buildOnboardingBanner(context, () => pushScreen(const OnboardingScreen())),
          ],
          const SizedBox(height: 14),
          _buildTodayFocusAndStreakCard(
            context: context,
            state: state,
            borderColor: borderColor,
            textColor: textColor,
            mutedColor: mutedColor,
            onOpenStreak: () => pushScreen(const StreakHistoryScreen()),
          ),
          const SizedBox(height: 18),
          _buildStatsGrid(state, textColor, mutedColor),
          const SizedBox(height: 22),
          _SectionHeader(
            title: 'Quick Actions & Explorer',
            subtitle: 'Training, reports, legends, settings & support',
            textColor: textColor,
            mutedColor: mutedColor,
          ),
          const SizedBox(height: 12),
          _buildQuickActionsRow(context, textColor, borderColor, cardColor, pushScreen),
          const SizedBox(height: 22),
          _SectionHeader(
            title: "Today's Nutrition & Hydration",
            subtitle:
                '${state.todayHydration.amountMl} / ${state.todayHydration.targetMl} ml water',
            textColor: textColor,
            mutedColor: mutedColor,
            trailing: TextButton(
              onPressed: () => onNavigateTab(3),
              child: const Text(
                'Log Meal',
                style: TextStyle(color: GrindColors.red, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _buildNutritionSummaryCard(
            nutrition: nutrition,
            targets: targets,
            textColor: textColor,
            mutedColor: mutedColor,
            borderColor: borderColor,
          ),
          const SizedBox(height: 22),
          _SectionHeader(
            title: 'Recent Workouts',
            subtitle: '${state.workouts.length} logged locally & synced',
            textColor: textColor,
            mutedColor: mutedColor,
            trailing: TextButton(
              onPressed: () => pushScreen(const WorkoutsHistoryScreen()),
              child: const Text(
                'View All',
                style: TextStyle(color: GrindColors.red, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (recentWorkouts.isEmpty)
            _buildEmptyWorkoutsCard(textColor, mutedColor)
          else
            ...recentWorkouts.map(
              (w) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => pushScreen(WorkoutDetailsScreen(workoutLocalId: w.localId)),
                  child: _WorkoutHistoryCard(
                    workout: w,
                    formattedDate: _formatWorkoutDate(w.completedAt),
                    textColor: textColor,
                    mutedColor: mutedColor,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeroBanner({
    required BuildContext context,
    required AppState state,
    required String userName,
    required bool isDark,
  }) {
    final isCloudOnline = state.isCloudUser && state.isOnline;
    final statusColor = isCloudOnline ? GrindColors.emerald : GrindColors.amber;
    final statusLabel = isCloudOnline ? 'Live Sync' : 'Offline Mode';
    final statusIcon = isCloudOnline ? Icons.cloud_done_rounded : Icons.wifi_off_rounded;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF1E1316), Color(0xFF141418)]
              : const [Color(0xFF18181B), Color(0xFF27272A)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: GrindColors.red.withValues(alpha: 0.35),
        ),
      ),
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
                      '${_greetingPrefix()},',
                      style: const TextStyle(
                        color: GrindColors.darkMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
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
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusPill(
                icon: statusIcon,
                label: statusLabel,
                color: statusColor,
              ),
              if (isCloudOnline && state.socketConnected)
                _StatusPill(
                  icon: Icons.bolt_rounded,
                  label: 'Socket • ${state.onlineAthletes} online',
                  color: GrindColors.blue,
                )
              else if (isCloudOnline)
                const _StatusPill(
                  icon: Icons.sensors_rounded,
                  label: 'Socket Connecting',
                  color: GrindColors.blue,
                ),
              if (state.pendingSyncCount > 0)
                _StatusPill(
                  icon: Icons.sync_problem_rounded,
                  label: '${state.pendingSyncCount} pending',
                  color: GrindColors.amber,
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
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text(
                    'Start Workout Session',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: onOpenPlans,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.view_agenda_outlined, size: 18),
                label: const Text(
                  'Splits',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(
    AppState state,
    Color textColor,
    Color mutedColor,
  ) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: 'Total Workouts',
                value: _formatInt(state.totalWorkouts),
                icon: Icons.fitness_center_rounded,
                accent: GrindColors.red,
                textColor: textColor,
                mutedColor: mutedColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatTile(
                label: "Today's Sessions",
                value: _formatInt(state.todayWorkouts),
                icon: Icons.today_rounded,
                accent: GrindColors.blue,
                textColor: textColor,
                mutedColor: mutedColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: 'Current Streak',
                value: '${state.currentStreakDays} days',
                icon: Icons.local_fire_department_rounded,
                accent: GrindColors.amber,
                textColor: textColor,
                mutedColor: mutedColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatTile(
                label: 'Total Volume',
                value: '${_formatVolume(state.totalVolumeAllTime)} kg',
                icon: Icons.bar_chart_rounded,
                accent: GrindColors.emerald,
                textColor: textColor,
                mutedColor: mutedColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOnboardingBanner(BuildContext context, VoidCallback onOpenSetup) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            GrindColors.red.withValues(alpha: 0.22),
            GrindColors.amber.withValues(alpha: 0.14),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: GrindColors.red.withValues(alpha: 0.45)),
      ),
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
                  'Complete Fitness Profile Setup',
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
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Setup', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayFocusAndStreakCard({
    required BuildContext context,
    required AppState state,
    required Color borderColor,
    required Color textColor,
    required Color mutedColor,
    required VoidCallback onOpenStreak,
  }) {
    final intelFocus = state.intelligenceData?['todayFocus'];
    final focusMap = intelFocus is Map
        ? Map<String, dynamic>.from(intelFocus)
        : (state.todaysSuggestion ?? <String, dynamic>{});
    final title = (focusMap['title'] ?? 'Recommended Training Focus').toString();
    final reason = (focusMap['reason'] ?? 'Ready offline from your training history').toString();
    final checkedToday = state.streakCheckedInToday;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: GrindColors.blue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    "TODAY'S FOCUS",
                    style: TextStyle(
                      color: GrindColors.blue,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onOpenStreak,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (checkedToday ? GrindColors.emerald : GrindColors.amber)
                          .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (checkedToday ? GrindColors.emerald : GrindColors.amber)
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 14,
                          color: checkedToday ? GrindColors.emerald : GrindColors.amber,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          checkedToday
                              ? '${state.currentStreakDays}d Checked In'
                              : 'Check In (${state.currentStreakDays}d)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: checkedToday ? GrindColors.emerald : GrindColors.amber,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(color: textColor, fontSize: 15.5, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 3),
            Text(
              reason,
              style: TextStyle(color: mutedColor, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => onNavigateTab(2),
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: const Text('Train Now', style: TextStyle(fontWeight: FontWeight.w800)),
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red.withValues(alpha: 0.14),
                    foregroundColor: GrindColors.red,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 8),
                if (!checkedToday)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final msg = await state.checkInStreakDaily();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      }
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                    label: const Text('Check In', style: TextStyle(fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionsRow(
    BuildContext context,
    Color textColor,
    Color borderColor,
    Color cardColor,
    void Function(Widget screen) pushScreen,
  ) {
    final actions = <({String label, IconData icon, Color accent, VoidCallback onTap})>[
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
        label: 'Progress Report',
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
        label: 'Streak History',
        icon: Icons.local_fire_department_rounded,
        accent: GrindColors.amber,
        onTap: () => pushScreen(const StreakHistoryScreen()),
      ),
      (
        label: 'Legends & Champs',
        icon: Icons.emoji_events_rounded,
        accent: GrindColors.red,
        onTap: () => pushScreen(const LegendsScreen()),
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
        label: 'Profile & Settings',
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
      (
        label: 'Analytics & PRs',
        icon: Icons.insights_rounded,
        accent: GrindColors.blue,
        onTap: onOpenAnalytics,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: actions.map((action) {
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: InkWell(
              onTap: action.onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 120,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: action.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(action.icon, color: action.accent, size: 20),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      action.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNutritionSummaryCard({
    required Map<String, double> nutrition,
    required NutritionTargets targets,
    required Color textColor,
    required Color mutedColor,
    required Color borderColor,
  }) {
    final cal = nutrition['calories'] ?? 0;
    final pro = nutrition['protein'] ?? 0;
    final carbs = nutrition['carbs'] ?? 0;
    final fat = nutrition['fat'] ?? 0;

    return Card(
      child: InkWell(
        onTap: () => onNavigateTab(3),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _MacroProgressRow(
                label: 'Calories',
                current: cal,
                target: targets.calories,
                unit: 'kcal',
                color: GrindColors.red,
                textColor: textColor,
                mutedColor: mutedColor,
                trackColor: borderColor,
              ),
              const SizedBox(height: 14),
              _MacroProgressRow(
                label: 'Protein',
                current: pro,
                target: targets.protein,
                unit: 'g',
                color: GrindColors.emerald,
                textColor: textColor,
                mutedColor: mutedColor,
                trackColor: borderColor,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Carbs: ${carbs.round()} / ${targets.carbs.round()}g',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'Fat: ${fat.round()} / ${targets.fat.round()}g',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyWorkoutsCard(Color textColor, Color mutedColor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.fitness_center_rounded,
              size: 36,
              color: mutedColor.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 10),
            Text(
              'No workouts logged yet',
              style: TextStyle(
                color: textColor,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Start a live session or quick-log an exercise — works 100% offline.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: mutedColor,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => onNavigateTab(2),
              style: FilledButton.styleFrom(
                backgroundColor: GrindColors.red,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'Log First Workout',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color textColor;
  final Color mutedColor;
  final Widget? trailing;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.textColor,
    required this.mutedColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: textColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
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

  const _SyncActionButton({
    required this.isSyncing,
    required this.onTap,
  });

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
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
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

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color textColor;
  final Color mutedColor;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 18, color: accent),
                ),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: mutedColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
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
  final Color textColor;
  final Color mutedColor;
  final Color trackColor;

  const _MacroProgressRow({
    required this.label,
    required this.current,
    required this.target,
    required this.unit,
    required this.color,
    required this.textColor,
    required this.mutedColor,
    required this.trackColor,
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
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${current.round()} / ${target.round()} $unit',
              style: TextStyle(
                color: mutedColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: trackColor,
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
  final Color textColor;
  final Color mutedColor;

  const _WorkoutHistoryCard({
    required this.workout,
    required this.formattedDate,
    required this.textColor,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = workout.synced ? GrindColors.emerald : GrindColors.amber;
    final badgeLabel = workout.synced ? 'Synced' : 'Local';
    final badgeIcon = workout.synced ? Icons.cloud_done_rounded : Icons.phone_android_rounded;

    return Card(
      child: Padding(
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
              child: const Icon(
                Icons.fitness_center_rounded,
                color: GrindColors.red,
                size: 22,
              ),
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
                          style: TextStyle(
                            color: textColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(badgeIcon, size: 12, color: badgeColor),
                            const SizedBox(width: 4),
                            Text(
                              badgeLabel,
                              style: TextStyle(
                                color: badgeColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$formattedDate • ${workout.muscle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _MetricTag(
                        icon: Icons.timer_outlined,
                        label: '${workout.durationMinutes} min',
                        mutedColor: mutedColor,
                      ),
                      const SizedBox(width: 12),
                      _MetricTag(
                        icon: Icons.monitor_weight_outlined,
                        label: '${workout.totalVolume.toStringAsFixed(0)} kg',
                        mutedColor: mutedColor,
                      ),
                      const SizedBox(width: 12),
                      _MetricTag(
                        icon: Icons.local_fire_department_outlined,
                        label: '${workout.calories} kcal',
                        mutedColor: mutedColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color mutedColor;

  const _MetricTag({
    required this.icon,
    required this.label,
    required this.mutedColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: mutedColor),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            color: mutedColor,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

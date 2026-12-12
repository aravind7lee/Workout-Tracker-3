import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'cardio_steps_screen.dart';
import 'explore_extras_screens.dart';
import 'fitness_hub_screens.dart';
import 'library_screen.dart';
import 'my_profile_screen.dart';
import 'onboarding_screen.dart';
import 'plans_splits_screen.dart';
import 'profile_settings_screen.dart';
import 'workouts_history_details_screen.dart';

class AnalyticsProfileScreen extends StatefulWidget {
  const AnalyticsProfileScreen({super.key});

  @override
  State<AnalyticsProfileScreen> createState() => _AnalyticsProfileScreenState();
}

class _AnalyticsProfileScreenState extends State<AnalyticsProfileScreen> {
  int _volumeWeeks = 4;
  static const List<String> _weekdayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun'
  ];

  Future<void> _openLogBodyMetricModal(AppState state) async {
    final latestWeight = state.bodyMetrics.isNotEmpty
        ? _formatNum(state.bodyMetrics.first.weight)
        : '';
    final weightCtrl = TextEditingController(text: latestWeight);
    final bfCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final inset = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + inset),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: Theme.of(ctx).brightness == Brightness.dark
                                ? GrindColors.darkBorderBright
                                : GrindColors.lightBorder,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Log Body Metric',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Body Weight (kg)',
                          hintText: 'e.g. 74.5',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Enter weight';
                          }
                          final w = double.tryParse(v.trim());
                          if (w == null || w < 20 || w > 350) {
                            return 'Enter valid weight (20-350 kg)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: bfCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Body Fat % (optional)',
                          hintText: 'e.g. 15.2',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final bf = double.tryParse(v.trim());
                          if (bf == null || bf < 2 || bf > 70) {
                            return 'Enter valid body fat % (2-70)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          hintText: 'Morning weigh-in, fasted...',
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: GrindColors.red,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(formKey.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  setSheetState(() => saving = true);
                                  final now = DateTime.now();
                                  final bfText = bfCtrl.text.trim();
                                  final metric = BodyMetricRecord(
                                    localId: 'bm-${now.millisecondsSinceEpoch}',
                                    weight:
                                        double.parse(weightCtrl.text.trim()),
                                    bodyFatPercentage: bfText.isEmpty
                                        ? null
                                        : double.parse(bfText),
                                    notes: notesCtrl.text.trim(),
                                    date: now,
                                  );
                                  await state.logBodyMetric(metric);
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  _showSnack(
                                      'Logged ${_formatNum(metric.weight)} kg');
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Save Body Metric',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                        ),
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

    weightCtrl.dispose();
    bfCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _handleSyncNow(AppState state) async {
    if (!state.isCloudUser) {
      _showSnack('Offline guest mode: switch to a Cloud account to sync.');
      return;
    }
    if (!state.isOnline) {
      _showSnack('No internet connection. Pending items stay safe in SQLite.');
      return;
    }
    await state.refreshAndSyncAll();
    if (!mounted) return;
    _showSnack('Sync complete (${state.pendingSyncCount} pending).');
  }

  Future<void> _handleLogout(AppState state) async {
    await state.logout();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _confirmClearLocalCache(AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Clear Local Cache?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'This removes locally cached workouts, meals, body metrics, chats, PRs, and pending sync items on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.clearLocalCache();
    if (!mounted) return;
    _showSnack('Local SQLite cache cleared.');
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Color _cardColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkCard
          : GrindColors.lightCard;

  Color _borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkBorder
          : GrindColors.lightBorder;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkMuted
          : GrindColors.lightMuted;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;

    final prs = state.personalRecords.values.toList()
      ..sort((a, b) => b.maxWeight.compareTo(a.maxWeight));

    final listContent = GrindPageContainer(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
            GrindLayout.gutter(context), 10, GrindLayout.gutter(context), 28),
        children: [
          _buildVolumeProgress(context, state),
          const SizedBox(height: 10),
          _buildOverviewStrip(context, state),
          const SizedBox(height: 14),
          _buildCardioSummaryCard(context, state),
          const SizedBox(height: 14),
          _buildIntelligenceCoachCard(context, state),
          const SizedBox(height: 14),
          _buildExplorerHubCard(context, state),
          const SizedBox(height: 14),
          _buildSevenDayWorkoutsChartCard(context, state),
          const SizedBox(height: 14),
          _buildWeeklyMuscleDistributionCard(context, state),
          const SizedBox(height: 14),
          _buildActivityHeatmapCard(context, state),
          const SizedBox(height: 14),
          _buildBodyWeightTrendCard(context, state),
          const SizedBox(height: 14),
          _buildPrTrophyWallCard(context, prs),
          const SizedBox(height: 14),
          _buildProfileSettingsCard(context, state),
        ],
      ),
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 2),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Progress',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _openLogBodyMetricModal(state),
                  icon: const Icon(Icons.monitor_weight_outlined, size: 18),
                  label: const Text(
                    'Log Weight',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: listContent),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => _openLogBodyMetricModal(state),
              icon: const Icon(Icons.monitor_weight_outlined, size: 18),
              label: const Text(
                'Log Weight',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: listContent,
    );
  }

  Widget _buildVolumeProgress(BuildContext context, AppState state) {
    final now = DateTime.now();
    final thisWeek = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final binSize = _volumeWeeks == 52
        ? 4
        : _volumeWeeks == 12
            ? 2
            : 1;
    final binCount = _volumeWeeks ~/ binSize;
    final firstWeek = DateTime(
      thisWeek.year,
      thisWeek.month,
      thisWeek.day - (_volumeWeeks - 1) * 7,
    );
    final ends = [
      for (var i = 1; i <= binCount; i++)
        DateTime(
            firstWeek.year, firstWeek.month, firstWeek.day + i * binSize * 7),
    ];
    final totals = List<double>.filled(binCount, 0);
    final imperial = state.settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    for (final workout in state.workouts) {
      final date = workout.completedAt.toLocal();
      if (date.isBefore(firstWeek)) continue;
      final index = ends.indexWhere(date.isBefore);
      if (index >= 0) {
        totals[index] += workout.totalVolume * (imperial ? 2.20462 : 1);
      }
    }
    final volume = totals.fold<double>(0, (sum, entry) => sum + entry);
    final maxBin =
        totals.fold<double>(1, (max, entry) => entry > max ? entry : max);
    final loc = MaterialLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 4, label: Text('4 weeks')),
            ButtonSegment(value: 12, label: Text('3 months')),
            ButtonSegment(value: 52, label: Text('1 year')),
          ],
          selected: {_volumeWeeks},
          onSelectionChanged: (value) =>
              setState(() => _volumeWeeks = value.single),
        ),
        const SizedBox(height: 10),
        GrindSurfaceCard(
          backgroundColor: const Color(0xFF191514),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Volume lifted',
                  style: GrindText.caption(context,
                      color: const Color(0xFFE2D9D4))),
              const SizedBox(height: 5),
              Text('${loc.formatDecimal(volume.round())} $unit',
                  style:
                      GrindText.metric(context, size: 32, color: Colors.white)),
              const SizedBox(height: 14),
              for (var index = 0; index < totals.length; index++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          loc.formatShortDate(DateTime(
                            ends[index].year,
                            ends[index].month,
                            ends[index].day - binSize * 7,
                          )),
                          style: GrindText.caption(
                            context,
                            color: const Color(0xFFE2D9D4),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 7,
                        child: LinearProgressIndicator(
                          value: (totals[index] / maxBin).clamp(0.0, 1.0),
                          color: index == totals.length - 1
                              ? GrindColors.red
                              : const Color(0xFFB5A6A0),
                          backgroundColor: const Color(0xFF342B28),
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(5),
                          semanticsLabel:
                              'Period ${index + 1} volume: ${totals[index].round()} $unit',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewStrip(BuildContext context, AppState state) {
    final vol = state.totalVolumeAllTime;
    final volStr = vol >= 1000
        ? '${(vol / 1000).toStringAsFixed(1)}k kg'
        : '${vol.round()} kg';
    return Row(
      children: [
        Expanded(
          child: _buildStatChip(
            context,
            label: 'Workouts',
            value: '${state.totalWorkouts}',
            accent: GrindColors.red,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildStatChip(
            context,
            label: '7-Day',
            value: '${state.weeklyWorkouts}',
            accent: GrindColors.blue,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildStatChip(
            context,
            label: 'Streak',
            value: '${state.currentStreakDays}d',
            accent: GrindColors.amber,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildStatChip(
            context,
            label: 'Volume',
            value: volStr,
            accent: GrindColors.emerald,
          ),
        ),
      ],
    );
  }

  Widget _buildCardioSummaryCard(BuildContext context, AppState state) {
    final today = state.todayStepRecord;
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    final weekCardio = state.cardioSessions
        .where((s) => s.completedAt.isAfter(cutoff))
        .toList();
    final weekMins = weekCardio.fold<int>(0, (s, c) => s + c.durationMinutes);
    final isImperial = state.settings.units == 'imperial';
    final distanceKm = state.estimateDistanceKmForSteps(today.measuredSteps);
    final distVal = isImperial ? distanceKm * 0.621371 : distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';

    return GrindSurfaceCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const CardioStepsScreen()),
      ),
      accentBorderColor: GrindColors.cyan.withValues(alpha: 0.35),
      child: Row(
        children: [
          GrindRadialGauge(
            progress: state.dailyStepProgress,
            size: 76,
            strokeWidth: 7,
            accent: GrindColors.cyan,
            center: Text(
              '${(state.dailyStepProgress * 100).round()}%',
              style:
                  GrindText.metric(context, size: 15, color: GrindColors.cyan),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CARDIO & STEPS',
                    style: GrindText.eyebrow(GrindColors.cyan)),
                const SizedBox(height: 4),
                Text(
                  '${today.measuredSteps} / ${state.dailyStepGoal} steps today',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  '${weekCardio.length} cardio sessions • $weekMins min (7d) • Est. ${distVal.toStringAsFixed(2)} $distUnit',
                  style: GrindText.caption(context),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }

  Widget _buildStatChip(
    BuildContext context, {
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: _cardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _mutedColor(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildIntelligenceCoachCard(BuildContext context, AppState state) {
    final intel = state.intelligenceData;
    final focus = intel?['todayFocus'] is Map
        ? Map<String, dynamic>.from(intel!['todayFocus'] as Map)
        : <String, dynamic>{};
    final focusTitle = (focus['title'] ?? 'Push / Strength Focus').toString();
    final focusReason = (focus['reason'] ??
            'Recommended training focus from your workout history')
        .toString();
    final overloadList = (intel?['progressiveOverload'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .take(3)
        .toList();
    final recoveryTip = (intel?['recoveryTip'] ??
            'Maintain 7-8h sleep & progressive overload targets.')
        .toString();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A0D12), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? GrindColors.red.withValues(alpha: 0.36)
              : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: GrindColors.red.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.psychology_rounded,
                      color: GrindColors.red, size: 18),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'FITNESS INTELLIGENCE COACH',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh Intelligence',
                  onPressed: () => state.loadIntelligence(),
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Today's Focus: $focusTitle",
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    focusReason,
                    style: TextStyle(fontSize: 12, color: _mutedColor(context)),
                  ),
                ],
              ),
            ),
            if (overloadList.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'PROGRESSIVE OVERLOAD TARGETS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  color: _mutedColor(context),
                ),
              ),
              const SizedBox(height: 6),
              ...overloadList.map(
                (tip) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.trending_up_rounded,
                          size: 15, color: GrindColors.emerald),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          tip,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              recoveryTip,
              style: TextStyle(
                  fontSize: 12,
                  color: _mutedColor(context),
                  fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExplorerHubCard(BuildContext context, AppState state) {
    void push(Widget page) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    }

    final unlocked = state.achievements.where((a) => a.unlocked).length;
    final tiles = <({
      String title,
      String subtitle,
      IconData icon,
      Color color,
      VoidCallback onTap,
    })>[
      (
        title: 'Streak History & Check-In',
        subtitle: state.streakCheckedInToday
            ? '${state.currentStreakDays}d active today'
            : 'Tap to log today check-in',
        icon: Icons.local_fire_department_rounded,
        color: GrindColors.amber,
        onTap: () => push(const StreakHistoryScreen()),
      ),
      (
        title: 'Achievements & Trophies',
        subtitle: '$unlocked / ${state.achievements.length} badges unlocked',
        icon: Icons.military_tech_rounded,
        color: GrindColors.emerald,
        onTap: () => push(const AchievementsScreen()),
      ),
      (
        title: 'Weekly & Monthly Report',
        subtitle: 'Volume, macros, muscle balance & deltas',
        icon: Icons.assessment_rounded,
        color: GrindColors.blue,
        onTap: () => push(const ProgressReportScreen()),
      ),
      (
        title: 'Workout History & Timeline',
        subtitle: '${state.workouts.length} logged sessions • details & share',
        icon: Icons.history_rounded,
        color: GrindColors.red,
        onTap: () => push(const WorkoutsHistoryScreen()),
      ),
      (
        title: 'Fitness Profile & TDEE Setup',
        subtitle: state.currentUser?.onboardingCompleted == true
            ? 'Review or recalculate calories & split'
            : 'Complete 8-step fitness profile wizard',
        icon: Icons.auto_awesome_rounded,
        color: GrindColors.amber,
        onTap: () => push(const OnboardingScreen()),
      ),
      (
        title: 'Profile Editor & App Settings',
        subtitle: 'Units, rest timer, notifications & JSON backup',
        icon: Icons.settings_rounded,
        color: GrindColors.blue,
        onTap: () => push(
              AppSettingsScreen(
                onOpenOnboarding: () => push(const OnboardingScreen()),
              ),
            ),
      ),
      (
        title: 'Legends & Champs',
        subtitle: 'Arnold, CBum, Ronnie & 5 more + clone splits',
        icon: Icons.emoji_events_rounded,
        color: GrindColors.red,
        onTap: () => push(const LegendsScreen()),
      ),
      (
        title: 'Global Search',
        subtitle: 'Search 170+ exercises, foods, plans, splits & champs',
        icon: Icons.search_rounded,
        color: GrindColors.emerald,
        onTap: () => push(
              GlobalSearchScreen(
                onSelectExercise: (ex) =>
                    push(ExerciseDetailScreen(exercise: ex)),
                onSelectWorkout: (w) =>
                    push(WorkoutDetailsScreen(workoutLocalId: w.localId)),
                onOpenPlans: () => push(const PlansSplitsScreen()),
                onOpenLegends: () => push(const LegendsScreen()),
              ),
            ),
      ),
      (
        title: 'Support & Offline Guide',
        subtitle: 'Live backend health check, feedback & FAQs',
        icon: Icons.support_agent_rounded,
        color: GrindColors.blue,
        onTap: () => push(const ContactSupportScreen()),
      ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'FITNESS HUB & TOOLS',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < tiles.length; i++) ...[
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                onTap: tiles[i].onTap,
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tiles[i].color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(tiles[i].icon, color: tiles[i].color, size: 20),
                ),
                title: Text(
                  tiles[i].title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                subtitle: Text(
                  tiles[i].subtitle,
                  style: TextStyle(fontSize: 11.5, color: _mutedColor(context)),
                ),
                trailing: Icon(Icons.chevron_right_rounded,
                    color: _mutedColor(context)),
              ),
              if (i != tiles.length - 1)
                Divider(height: 1, color: _borderColor(context)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSevenDayWorkoutsChartCard(BuildContext context, AppState state) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List<DateTime>.generate(
      7,
      (i) => today.subtract(Duration(days: 6 - i)),
    );
    final counts = List<int>.filled(7, 0);

    for (final w in state.workouts) {
      final local = w.completedAt.toLocal();
      final d = DateTime(local.year, local.month, local.day);
      final diff = d.difference(days.first).inDays;
      if (diff >= 0 && diff < 7) {
        counts[diff] += 1;
      }
    }

    final maxCount = counts.fold<int>(0, (prev, c) => math.max(prev, c));
    final maxY = math.max(3, maxCount + 1).toDouble();
    final interval = maxY <= 5 ? 1.0 : (maxY / 4).ceilToDouble();
    final total7d = counts.fold<int>(0, (s, c) => s + c);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF141824), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color:
              isDark ? GrindColors.darkBorderBright : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '7-DAY WORKOUTS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  '$total7d sessions',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  minY: 0,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: _borderColor(context),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => GrindColors.darkSurface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final idx = group.x.toInt().clamp(0, days.length - 1);
                        final day = days[idx];
                        final label = _weekdayNames[day.weekday - 1];
                        return BarTooltipItem(
                          '$label: ${rod.toY.round()}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: interval,
                        getTitlesWidget: (value, meta) {
                          if ((value - value.roundToDouble()).abs() > 0.01) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              value.round().toString(),
                              style: TextStyle(
                                fontSize: 11,
                                color: _mutedColor(context),
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final idx = value.round();
                          if (idx < 0 || idx >= days.length) {
                            return const SizedBox.shrink();
                          }
                          final day = days[idx];
                          final isToday = idx == 6;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _weekdayNames[day.weekday - 1],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight:
                                    isToday ? FontWeight.w900 : FontWeight.w600,
                                color: isToday
                                    ? GrindColors.red
                                    : _mutedColor(context),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(7, (i) {
                    final count = counts[i];
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: count.toDouble(),
                          width: 18,
                          color: count > 0
                              ? GrindColors.red
                              : GrindColors.red.withValues(alpha: 0.2),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: maxY,
                            color:
                                _borderColor(context).withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityHeatmapCard(BuildContext context, AppState state) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final countsByDay = <DateTime, int>{};

    for (final w in state.workouts) {
      final d = w.completedAt.toLocal();
      final key = DateTime(d.year, d.month, d.day);
      countsByDay[key] = (countsByDay[key] ?? 0) + 2;
    }
    for (final c in state.cardioSessions) {
      final d = c.completedAt.toLocal();
      final key = DateTime(d.year, d.month, d.day);
      countsByDay[key] = (countsByDay[key] ?? 0) + 1;
    }

    const weeks = 16;
    final currentWeekStart = today.subtract(Duration(days: today.weekday - 1));
    final gridStart =
        currentWeekStart.subtract(const Duration(days: (weeks - 1) * 7));
    int activeDaysCount = 0;
    for (var i = 0; i < weeks * 7; i++) {
      final dt = gridStart.add(Duration(days: i));
      if (!dt.isAfter(today) && (countsByDay[dt] ?? 0) > 0) {
        activeDaysCount++;
      }
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0A1914), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? GrindColors.emerald.withValues(alpha: 0.30)
              : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.grid_view_rounded,
                    size: 17, color: GrindColors.emerald),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    '16-WEEK ACTIVITY HEATMAP',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$activeDaysCount active days',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _mutedColor(context)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(weeks, (wIdx) {
                  return Padding(
                    padding: EdgeInsets.only(right: wIdx == weeks - 1 ? 0 : 4),
                    child: Column(
                      children: List.generate(7, (dayIdx) {
                        final dt =
                            gridStart.add(Duration(days: (wIdx * 7) + dayIdx));
                        final future = dt.isAfter(today);
                        final level = future ? 0 : (countsByDay[dt] ?? 0);
                        final Color cellColor;
                        if (future) {
                          cellColor = Colors.transparent;
                        } else if (level <= 0) {
                          cellColor =
                              _borderColor(context).withValues(alpha: 0.45);
                        } else if (level == 1) {
                          cellColor =
                              GrindColors.emerald.withValues(alpha: 0.35);
                        } else if (level == 2) {
                          cellColor =
                              GrindColors.emerald.withValues(alpha: 0.65);
                        } else {
                          cellColor = GrindColors.emerald;
                        }
                        return Tooltip(
                          message: future
                              ? ''
                              : '${dt.day}/${dt.month}: ${level > 0 ? "Active" : "Rest"}',
                          child: Container(
                            width: 14,
                            height: 14,
                            margin:
                                EdgeInsets.only(bottom: dayIdx == 6 ? 0 : 4),
                            decoration: BoxDecoration(
                              color: cellColor,
                              borderRadius: BorderRadius.circular(3.5),
                            ),
                          ),
                        );
                      }),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyWeightTrendCard(BuildContext context, AppState state) {
    final sorted = List<BodyMetricRecord>.from(state.bodyMetrics)
      ..sort((a, b) => a.date.compareTo(b.date));
    final pts =
        sorted.length > 20 ? sorted.sublist(sorted.length - 20) : sorted;

    final latest = pts.isNotEmpty ? pts.last : null;
    final previous = pts.length >= 2 ? pts[pts.length - 2] : null;
    final delta = (latest != null && previous != null)
        ? (latest.weight - previous.weight)
        : null;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BODY WEIGHT TREND',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      if (latest != null) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${_formatNum(latest.weight)} kg',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (latest.bodyFatPercentage != null)
                              Text(
                                '• ${_formatNum(latest.bodyFatPercentage!)}% BF',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _mutedColor(context),
                                ),
                              ),
                            if (delta != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (delta <= 0
                                          ? GrindColors.emerald
                                          : GrindColors.amber)
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: delta <= 0
                                        ? GrindColors.emerald
                                        : GrindColors.amber,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _openLogBodyMetricModal(state),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text(
                    'Log Metric',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (pts.isEmpty)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor(context)),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.show_chart_rounded,
                      size: 36,
                      color: _mutedColor(context),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'No body weight logs yet',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap "Log Metric" to plot your weight and body fat trend.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 12, color: _mutedColor(context)),
                    ),
                  ],
                ),
              )
            else
              _buildWeightLineChart(context, pts),
            if (pts.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'RECENT ENTRIES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 8),
              ...pts.reversed.take(3).map((m) {
                final d = m.date.toLocal();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor(context)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_formatNum(m.weight)} kg${m.bodyFatPercentage != null ? ' • ${_formatNum(m.bodyFatPercentage!)}% BF' : ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              if (m.notes.isNotEmpty)
                                Text(
                                  m.notes,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _mutedColor(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '${d.day}/${d.month}/${d.year}',
                          style: TextStyle(
                              fontSize: 11, color: _mutedColor(context)),
                        ),
                        if (!m.synced) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: GrindColors.amber,
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWeightLineChart(
      BuildContext context, List<BodyMetricRecord> pts) {
    final weights = pts.map((e) => e.weight).toList();
    final minW = weights.reduce(math.min);
    final maxW = weights.reduce(math.max);
    final minY = math.max(0.0, (minW - 2).floorToDouble());
    final rawMaxY = (maxW + 2).ceilToDouble();
    final yInterval = math.max(1.0, ((rawMaxY - minY) / 4).ceilToDouble());
    final maxY = minY + (yInterval * 4);

    final spots = List<FlSpot>.generate(
      pts.length,
      (i) => FlSpot(i.toDouble(), pts[i].weight),
    );

    final minX = pts.length == 1 ? -0.5 : 0.0;
    final maxX = pts.length == 1 ? 0.5 : (pts.length - 1).toDouble();
    final xInterval =
        pts.length <= 5 ? 1.0 : ((pts.length - 1) / 4).ceilToDouble();

    return SizedBox(
      height: 195,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: minY,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: _borderColor(context),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => GrindColors.darkSurface,
              getTooltipItems: (touchedSpots) {
                return touchedSpots.map((spot) {
                  final idx = spot.x.round().clamp(0, pts.length - 1);
                  final d = pts[idx].date.toLocal();
                  return LineTooltipItem(
                    '${_formatNum(spot.y)} kg\n${d.day}/${d.month}',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: yInterval,
                getTitlesWidget: (value, meta) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      value.round().toString(),
                      style: TextStyle(
                        fontSize: 11,
                        color: _mutedColor(context),
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.right,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: xInterval,
                getTitlesWidget: (value, meta) {
                  if ((value - value.roundToDouble()).abs() > 0.01) {
                    return const SizedBox.shrink();
                  }
                  final idx = value.round();
                  if (idx < 0 || idx >= pts.length) {
                    return const SizedBox.shrink();
                  }
                  final d = pts[idx].date.toLocal();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${d.day}/${d.month}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: _mutedColor(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: pts.length > 2,
              preventCurveOverShooting: true,
              color: GrindColors.blue,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: GrindColors.blue.withValues(alpha: 0.14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyMuscleDistributionCard(
    BuildContext context,
    AppState state,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final windowStart = today.subtract(const Duration(days: 6));

    const groups = [
      ('Chest', GrindColors.red),
      ('Back', GrindColors.blue),
      ('Legs', GrindColors.emerald),
      ('Shoulders', GrindColors.amber),
      ('Arms', GrindColors.purple),
      ('Core', GrindColors.cyan),
    ];

    final counts = <String, int>{for (final g in groups) g.$1: 0};
    int totalSets = 0;

    for (final w in state.workouts) {
      final local = w.completedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (day.isBefore(windowStart) || day.isAfter(today)) continue;
      for (final ex in w.exercises) {
        final completedCount = ex.sets.where((s) => s.completed).length;
        if (completedCount == 0) continue;
        final group =
            _mapMuscleToGroup(ex.muscle) ?? _mapMuscleToGroup(w.muscle);
        if (group != null) {
          counts[group] = (counts[group] ?? 0) + completedCount;
          totalSets += completedCount;
        }
      }
    }

    final maxGroupSets = counts.values.fold<int>(0, (a, b) => math.max(a, b));

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.bar_chart_rounded,
                  size: 18,
                  color: GrindColors.cyan,
                ),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'WEEKLY MUSCLE SET DISTRIBUTION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$totalSets sets (7d)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.cyan,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (totalSets == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: Text(
                    'No completed sets logged in the last 7 days.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                  ),
                ),
              )
            else
              ...List.generate(groups.length, (i) {
                final name = groups[i].$1;
                final color = groups[i].$2;
                final count = counts[name] ?? 0;
                final ratio = maxGroupSets > 0
                    ? (count / maxGroupSets).clamp(0.0, 1.0)
                    : 0.0;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: i == groups.length - 1 ? 0 : 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '$count ${count == 1 ? 'set' : 'sets'}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: count > 0 ? color : _mutedColor(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          backgroundColor:
                              _borderColor(context).withValues(alpha: 0.55),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  String? _mapMuscleToGroup(String raw) {
    final m = raw.trim().toLowerCase();
    if (m.isEmpty) return null;
    if (m.contains('chest') || m.contains('pec')) return 'Chest';
    if (m.contains('back') ||
        m.contains('lat') ||
        m.contains('trap') ||
        m.contains('rhomboid')) {
      return 'Back';
    }
    if (m.contains('leg') ||
        m.contains('quad') ||
        m.contains('hamstring') ||
        m.contains('glute') ||
        m.contains('calf') ||
        m.contains('calves') ||
        m.contains('lower body')) {
      return 'Legs';
    }
    if (m.contains('shoulder') || m.contains('delt')) return 'Shoulders';
    if (m.contains('arm') ||
        m.contains('bicep') ||
        m.contains('tricep') ||
        m.contains('forearm')) {
      return 'Arms';
    }
    if (m.contains('core') || m.contains('ab') || m.contains('oblique')) {
      return 'Core';
    }
    return null;
  }

  Widget _buildPrTrophyWallCard(
    BuildContext context,
    List<PersonalRecord> prs,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF171309), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? GrindColors.amber.withValues(alpha: 0.34)
              : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  size: 18,
                  color: GrindColors.amber,
                ),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'PR TROPHY WALL',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${prs.length} records',
                  style: TextStyle(fontSize: 12, color: _mutedColor(context)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (prs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'Complete a weighted workout set to unlock your first PR trophy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                  ),
                ),
              )
            else
              ...List.generate(prs.length, (i) {
                final pr = prs[i];
                final d = pr.achievedAt.toLocal();
                final isTop = i == 0;
                final isTopThree = i < 3;
                final est1Rm = pr.maxWeight * (1 + (pr.maxReps / 30.0));
                return Padding(
                  padding: EdgeInsets.only(bottom: i == prs.length - 1 ? 0 : 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isTop
                          ? GrindColors.amber.withValues(alpha: 0.12)
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isTop
                            ? GrindColors.amber.withValues(alpha: 0.45)
                            : _borderColor(context),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor:
                              (isTop ? GrindColors.amber : GrindColors.red)
                                  .withValues(alpha: 0.18),
                          child: Text(
                            '#${i + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color:
                                  isTop ? GrindColors.amber : GrindColors.red,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pr.exerciseName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${d.day}/${d.month}/${d.year}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _mutedColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${_formatNum(pr.maxWeight)} kg × ${pr.maxReps}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                                color: GrindColors.amber,
                              ),
                            ),
                            if (pr.maxWeight > 0 && pr.maxReps > 0) ...[
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (isTopThree
                                          ? GrindColors.emerald
                                          : GrindColors.blue)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: (isTopThree
                                            ? GrindColors.emerald
                                            : GrindColors.blue)
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  'Est. 1RM ${_formatNum(est1Rm)} kg',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isTopThree
                                        ? GrindColors.emerald
                                        : GrindColors.blue,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSettingsCard(BuildContext context, AppState state) {
    final user = state.currentUser;
    final isGuest = user?.isOfflineGuest ?? true;
    final displayName = user?.name ?? 'Gym Athlete';
    final displayEmail = user?.email ?? 'offline@grindx.local';
    final pending = state.pendingSyncCount;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'PROFILE & SETTINGS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const MyProfileScreen()),
                  ),
                  child: const Text(
                    'Open My Profile',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: GrindColors.red),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                GrindUserAvatar(
                  user: user,
                  radius: 26,
                  showOnlineDot: true,
                  isOnlineDot: state.isCloudUser && state.isOnline,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        displayEmail,
                        style: TextStyle(
                            fontSize: 12, color: _mutedColor(context)),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (isGuest
                                  ? GrindColors.amber
                                  : GrindColors.emerald)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: (isGuest
                                    ? GrindColors.amber
                                    : GrindColors.emerald)
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          isGuest
                              ? 'Offline Guest • Local SQLite'
                              : 'Cloud Account • Sync Enabled',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isGuest
                                ? GrindColors.amber
                                : GrindColors.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: _borderColor(context)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              secondary: Icon(
                state.isDark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                color: GrindColors.red,
              ),
              title: const Text(
                'Dark Mode',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                state.isDark ? 'Dark palette active' : 'Light palette active',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: state.isDark,
              onChanged: (_) => state.toggleTheme(),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: state.isSyncing ? null : () => _handleSyncNow(state),
                icon: state.isSyncing
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.sync_rounded, size: 19),
                label: Text(
                  state.isSyncing
                      ? 'Syncing...'
                      : 'Sync Now ($pending pending)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _borderColor(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _handleLogout(state),
                icon: Icon(
                  isGuest ? Icons.cloud_upload_outlined : Icons.logout_rounded,
                  size: 18,
                ),
                label: Text(
                  isGuest ? 'Switch to Cloud Login' : 'Sign Out',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: GrindColors.red,
                  side: BorderSide(
                      color: GrindColors.red.withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _confirmClearLocalCache(state),
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text(
                  'Clear Local Cache',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
}

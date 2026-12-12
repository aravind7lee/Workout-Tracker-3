import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

Color _hubCardColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? GrindColors.darkCard
        : GrindColors.lightCard;

Color _hubBorderColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? GrindColors.darkBorder
        : GrindColors.lightBorder;

Color _hubMutedColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? GrindColors.darkMuted
        : GrindColors.lightMuted;

String _hubDateKey(DateTime dt) {
  final l = dt.toLocal();
  return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
}

String _hubFormatInt(int value) {
  final absStr = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < absStr.length; i++) {
    final remaining = absStr.length - i;
    buf.write(absStr[i]);
    if (remaining > 1 && remaining % 3 == 1) {
      buf.write(',');
    }
  }
  return value < 0 ? '-$buf' : buf.toString();
}

const List<String> _hubMonthNames = [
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

class _StreakMilestone {
  final int days;
  final String title;
  final String subtitle;
  final IconData icon;

  const _StreakMilestone({
    required this.days,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

class StreakHistoryScreen extends StatefulWidget {
  const StreakHistoryScreen({super.key});

  @override
  State<StreakHistoryScreen> createState() => _StreakHistoryScreenState();
}

class _StreakHistoryScreenState extends State<StreakHistoryScreen> {
  static const List<_StreakMilestone> _milestones = [
    _StreakMilestone(
      days: 1,
      title: 'First Day',
      subtitle: 'Step one on the iron path',
      icon: Icons.flag_rounded,
    ),
    _StreakMilestone(
      days: 3,
      title: 'Fire',
      subtitle: '3 consecutive active days',
      icon: Icons.local_fire_department_rounded,
    ),
    _StreakMilestone(
      days: 7,
      title: 'Week Warrior',
      subtitle: 'Full 7-day consistency streak',
      icon: Icons.shield_rounded,
    ),
    _StreakMilestone(
      days: 14,
      title: '2 Week Power',
      subtitle: 'Two weeks of relentless momentum',
      icon: Icons.bolt_rounded,
    ),
    _StreakMilestone(
      days: 21,
      title: '3 Week Strong',
      subtitle: 'Discipline forged into habit',
      icon: Icons.fitness_center_rounded,
    ),
    _StreakMilestone(
      days: 30,
      title: 'Monthly Master',
      subtitle: '30 days of unbroken training',
      icon: Icons.military_tech_rounded,
    ),
    _StreakMilestone(
      days: 60,
      title: '2 Month King',
      subtitle: '60 days of elite consistency',
      icon: Icons.workspace_premium_rounded,
    ),
    _StreakMilestone(
      days: 100,
      title: 'Century Club',
      subtitle: '100-day GRIND-X legend status',
      icon: Icons.emoji_events_rounded,
    ),
  ];

  bool _checkingIn = false;
  String? _selectedDayKey;

  int _computeLongestStreak(Set<String> activeKeys) {
    if (activeKeys.isEmpty) return 0;
    final sortedDays = <DateTime>[];
    for (final k in activeKeys) {
      final parsed = DateTime.tryParse(k);
      if (parsed != null) {
        sortedDays.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }
    if (sortedDays.isEmpty) return 0;
    sortedDays.sort();

    int longest = 1;
    int run = 1;
    for (var i = 1; i < sortedDays.length; i++) {
      final diff = sortedDays[i].difference(sortedDays[i - 1]).inDays;
      if (diff == 0) continue;
      if (diff == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }
    return longest;
  }

  Future<void> _handleCheckIn(AppState state) async {
    if (_checkingIn) return;
    setState(() => _checkingIn = true);
    try {
      final msg = await state.checkInStreakDaily();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
        );
    } finally {
      if (mounted) {
        setState(() => _checkingIn = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final workoutCountsByDay = <String, int>{};
    for (final w in state.workouts) {
      final key = _hubDateKey(w.completedAt);
      workoutCountsByDay[key] = (workoutCountsByDay[key] ?? 0) + 1;
    }

    final allActiveKeys = <String>{
      ...state.streakCheckInDates,
      ...workoutCountsByDay.keys,
    };

    final currentStreak = state.currentStreakDays;
    final computedLongest = _computeLongestStreak(allActiveKeys);
    final longestStreak = math.max(
      computedLongest,
      math.max(currentStreak, state.currentUser?.longestStreak ?? 0),
    );
    final totalCheckIns = math.max(
      allActiveKeys.length,
      state.currentUser?.totalCheckIns ?? 0,
    );
    final checkedInToday = state.streakCheckedInToday;

    final last30Days = List<DateTime>.generate(
      30,
      (i) => today.subtract(Duration(days: 29 - i)),
    );

    final effectiveMilestoneStreak = math.max(currentStreak, longestStreak);
    final selectedKey = _selectedDayKey ?? _hubDateKey(today);
    final selectedParsed = DateTime.tryParse(selectedKey) ?? today;
    final selectedWorkouts = workoutCountsByDay[selectedKey] ?? 0;
    final selectedCheckIn = state.streakCheckInDates.contains(selectedKey);

    return Scaffold(
      appBar: AppBar(title: const Text('Training streak')),
      body: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            GrindLayout.gutter(context),
            10,
            GrindLayout.gutter(context),
            28,
          ),
          children: [
            _buildHeroCard(
              context,
              state: state,
              currentStreak: currentStreak,
              longestStreak: longestStreak,
              totalCheckIns: totalCheckIns,
              checkedInToday: checkedInToday,
            ),
            const SizedBox(height: 14),
            _buildHeatmapCard(
              context,
              days: last30Days,
              today: today,
              workoutCountsByDay: workoutCountsByDay,
              checkInDates: state.streakCheckInDates,
              selectedKey: selectedKey,
              selectedDate: selectedParsed,
              selectedWorkouts: selectedWorkouts,
              selectedCheckIn: selectedCheckIn,
            ),
            const SizedBox(height: 14),
            _buildMilestonesCard(
              context,
              currentStreak: currentStreak,
              effectiveStreak: effectiveMilestoneStreak,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context, {
    required AppState state,
    required int currentStreak,
    required int longestStreak,
    required int totalCheckIns,
    required bool checkedInToday,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF21070C), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? GrindColors.red.withValues(alpha: 0.42) : GrindColors.lightBorder,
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
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: GrindColors.red.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: GrindColors.red.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    color: GrindColors.red,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$currentStreak ${currentStreak == 1 ? 'Day' : 'Days'} Active',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        checkedInToday
                            ? 'Daily consistency locked in today'
                            : 'Check in or log a workout to keep your streak alive',
                        style: TextStyle(
                          fontSize: 12,
                          color: _hubMutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildStreakMetricBox(
                    context,
                    label: 'Current Streak',
                    value: '${currentStreak}d',
                    accent: GrindColors.red,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStreakMetricBox(
                    context,
                    label: 'Longest Streak',
                    value: '${longestStreak}d',
                    accent: GrindColors.amber,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStreakMetricBox(
                    context,
                    label: 'Total Check-Ins',
                    value: '$totalCheckIns',
                    accent: GrindColors.emerald,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (checkedInToday)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: GrindColors.emerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: GrindColors.emerald.withValues(alpha: 0.45),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: GrindColors.emerald,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Checked In Today • Active Badge',
                      style: TextStyle(
                        color: GrindColors.emerald,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed:
                      _checkingIn ? null : () => _handleCheckIn(state),
                  icon: _checkingIn
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.local_fire_department_rounded),
                  label: Text(
                    _checkingIn ? 'Checking In...' : 'Check In Today',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreakMetricBox(
    BuildContext context, {
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _hubBorderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _hubMutedColor(context),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeatmapCard(
    BuildContext context, {
    required List<DateTime> days,
    required DateTime today,
    required Map<String, int> workoutCountsByDay,
    required Set<String> checkInDates,
    required String selectedKey,
    required DateTime selectedDate,
    required int selectedWorkouts,
    required bool selectedCheckIn,
  }) {
    final activeLast30 = days.where((d) {
      final k = _hubDateKey(d);
      return (workoutCountsByDay[k] ?? 0) > 0 || checkInDates.contains(k);
    }).length;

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
          color: isDark ? GrindColors.emerald.withValues(alpha: 0.34) : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '30-DAY ACTIVITY HEATMAP',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$activeLast30 / 30 days active',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.emerald,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _buildHeatmapLegend(context, 'Workout', GrindColors.emerald),
                _buildHeatmapLegend(context, 'Check-In', GrindColors.red),
                _buildHeatmapLegend(
                  context,
                  'Rest Day',
                  _hubBorderColor(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: days.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                mainAxisSpacing: 7,
                crossAxisSpacing: 7,
                childAspectRatio: 1.08,
              ),
              itemBuilder: (_, i) {
                final d = days[i];
                final key = _hubDateKey(d);
                final hasWorkout = (workoutCountsByDay[key] ?? 0) > 0;
                final hasCheckIn = checkInDates.contains(key);
                final isToday = d.year == today.year &&
                    d.month == today.month &&
                    d.day == today.day;
                final isSelected = key == selectedKey;

                final Color fillColor;
                final Color textColor;
                if (hasWorkout) {
                  fillColor = GrindColors.emerald;
                  textColor = Colors.white;
                } else if (hasCheckIn) {
                  fillColor = GrindColors.red;
                  textColor = Colors.white;
                } else {
                  fillColor = Theme.of(context).colorScheme.surface;
                  textColor = _hubMutedColor(context);
                }

                return InkWell(
                  onTap: () => setState(() => _selectedDayKey = key),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: fillColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? Theme.of(context).colorScheme.onSurface
                            : isToday
                                ? GrindColors.amber
                                : _hubBorderColor(context),
                        width: isSelected || isToday ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${d.day}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                          ),
                        ),
                        Text(
                          _hubMonthNames[d.month - 1],
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: hasWorkout || hasCheckIn
                                ? Colors.white.withValues(alpha: 0.85)
                                : _hubMutedColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _hubBorderColor(context)),
              ),
              child: Text(
                '${selectedDate.day.toString().padLeft(2, '0')} ${_hubMonthNames[selectedDate.month - 1]}: '
                '${selectedWorkouts > 0 ? '$selectedWorkouts workout(s)' : 'No workout'}'
                ' • ${selectedCheckIn ? 'Streak checked in' : 'No check-in'}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _hubMutedColor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeatmapLegend(BuildContext context, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _hubMutedColor(context),
          ),
        ),
      ],
    );
  }

  Widget _buildMilestonesCard(
    BuildContext context, {
    required int currentStreak,
    required int effectiveStreak,
  }) {
    final unlockedCount =
        _milestones.where((m) => effectiveStreak >= m.days).length;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'STREAK MILESTONES LADDER',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$unlockedCount / ${_milestones.length} unlocked',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.amber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._milestones.map((m) {
              final unlocked = effectiveStreak >= m.days;
              final progressDays =
                  unlocked ? m.days : currentStreak.clamp(0, m.days);
              final ratio = (progressDays / m.days).clamp(0.0, 1.0);
              final accent = unlocked ? GrindColors.emerald : GrindColors.red;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: unlocked
                        ? GrindColors.emerald.withValues(alpha: 0.45)
                        : _hubBorderColor(context),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(m.icon, size: 19, color: accent),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${m.days}d',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      m.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                m.subtitle,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _hubMutedColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (unlocked)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: GrindColors.emerald.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: const Text(
                              'Unlocked',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: GrindColors.emerald,
                              ),
                            ),
                          )
                        else
                          Text(
                            '$progressDays/${m.days}d',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: _hubMutedColor(context),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                        backgroundColor: _hubBorderColor(context),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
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
}

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  static const List<String> _filters = ['All', 'Unlocked', 'Locked'];
  String _selectedFilter = 'All';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAchievements();
    });
  }

  Future<void> _refreshAchievements() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      await context.read<AppState>().loadAchievements();
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Color _tierColor(String tier) {
    switch (tier.trim().toLowerCase()) {
      case 'platinum':
        return GrindColors.sky;
      case 'gold':
        return GrindColors.amber;
      case 'silver':
        return GrindColors.darkMuted;
      default:
        return GrindColors.bronze;
    }
  }

  String _tierLabel(String tier) {
    final t = tier.trim();
    if (t.isEmpty) return 'Bronze';
    return '${t[0].toUpperCase()}${t.substring(1).toLowerCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final all = state.achievements;
    final unlockedCount = all.where((a) => a.unlocked).length;
    final lockedCount = all.length - unlockedCount;

    final filtered = all.where((a) {
      if (_selectedFilter == 'Unlocked') return a.unlocked;
      if (_selectedFilter == 'Locked') return !a.unlocked;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: GrindColors.red,
        onRefresh: _refreshAchievements,
        child: GrindPageContainer(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              GrindLayout.gutter(context),
              10,
              GrindLayout.gutter(context),
              28,
            ),
            children: [
            _buildUnlockedBanner(context, all, unlockedCount),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  final count = f == 'All'
                      ? all.length
                      : (f == 'Unlocked' ? unlockedCount : lockedCount);
                  final selected = _selectedFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$f ($count)'),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedFilter = f),
                      selectedColor: GrindColors.red,
                      backgroundColor: _hubCardColor(context),
                      side: BorderSide(
                        color: selected
                            ? GrindColors.red
                            : _hubBorderColor(context),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.emoji_events_outlined,
                        size: 36,
                        color: _hubMutedColor(context),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _selectedFilter == 'Unlocked'
                            ? 'No unlocked badges yet — log workouts and meals to unlock your first trophy!'
                            : 'No locked achievements remaining — you conquered them all!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: _hubMutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...filtered.map(
                (a) => _buildAchievementCard(context, a),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnlockedBanner(
    BuildContext context,
    List<AchievementRecord> all,
    int unlockedCount,
  ) {
    final total = all.length;
    final ratio = total == 0 ? 0.0 : (unlockedCount / total).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();

    final tierCounts = <String, int>{
      'Bronze': 0,
      'Silver': 0,
      'Gold': 0,
      'Platinum': 0,
    };
    for (final a in all) {
      if (!a.unlocked) continue;
      final label = _tierLabel(a.tier);
      tierCounts[label] = (tierCounts[label] ?? 0) + 1;
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: GrindColors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: GrindColors.amber,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$unlockedCount / $total Unlocked',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '$pct% trophy completion • Pull down to sync',
                        style: TextStyle(
                          fontSize: 12,
                          color: _hubMutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 9,
                backgroundColor: _hubBorderColor(context),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(GrindColors.amber),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: tierCounts.entries.map((e) {
                final c = _tierColor(e.key);
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: c.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    '${e.key}: ${e.value}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: c,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAchievementCard(BuildContext context, AchievementRecord a) {
    final tierColor = _tierColor(a.tier);
    final tierText = _tierLabel(a.tier);
    final ratio = a.ratio;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark && a.unlocked
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(GrindColors.darkCardElevated, tierColor, 0.12)!,
                  GrindColors.darkCard,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: a.unlocked
              ? tierColor.withValues(alpha: isDark ? 0.45 : 0.35)
              : (isDark ? GrindColors.darkBorder : GrindColors.lightBorder),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (a.unlocked ? tierColor : _hubBorderColor(context))
                        .withValues(alpha: a.unlocked ? 0.18 : 0.45),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: a.unlocked
                          ? tierColor.withValues(alpha: 0.6)
                          : _hubBorderColor(context),
                    ),
                  ),
                  child: Icon(
                    a.unlocked
                        ? Icons.workspace_premium_rounded
                        : Icons.lock_outline_rounded,
                    color: a.unlocked ? tierColor : _hubMutedColor(context),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            a.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tierColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              tierText,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: tierColor,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: _hubBorderColor(context),
                              ),
                            ),
                            child: Text(
                              a.category,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: _hubMutedColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        a.description,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: _hubMutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (a.unlocked) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.verified_rounded,
                    color: GrindColors.emerald,
                    size: 20,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Progress: ${_hubFormatInt(a.progress)} / ${_hubFormatInt(a.target)}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: a.unlocked
                          ? GrindColors.emerald
                          : _hubMutedColor(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(ratio * 100).round()}%',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: a.unlocked ? GrindColors.emerald : tierColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: _hubBorderColor(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                  a.unlocked ? GrindColors.emerald : tierColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProgressReportScreen extends StatefulWidget {
  const ProgressReportScreen({super.key});

  @override
  State<ProgressReportScreen> createState() => _ProgressReportScreenState();
}

class _ProgressReportScreenState extends State<ProgressReportScreen> {
  String _range = 'week';
  WeeklyProgressReportRecord? _report;
  bool _loading = false;
  bool _sharingToFeed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadReport(_range);
    });
  }

  Future<void> _loadReport(String range) async {
    if (!mounted) return;
    setState(() {
      _range = range;
      _loading = true;
    });
    try {
      final fetched =
          await context.read<AppState>().loadWeeklyReport(range: range);
      if (!mounted) return;
      setState(() {
        _report = fetched;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _formatVolumeKg(double kg) {
    if (kg >= 100000) {
      return '${(kg / 1000).toStringAsFixed(1)}k';
    }
    return _hubFormatInt(kg.round());
  }

  String _buildShareableText(WeeklyProgressReportRecord report) {
    final weightSign = report.weightChange > 0 ? '+' : '';
    final topEx = report.topExercises.isEmpty
        ? 'Varied lifts'
        : report.topExercises.join(', ');
    return 'GRIND-X ${report.period} Progress Report\n'
        '• Workouts: ${report.workoutsCompleted} (${report.deltaWorkouts} vs prev)\n'
        '• Total Volume: ${_formatVolumeKg(report.totalVolume)} kg (${report.deltaVolume})\n'
        '• Training Time: ${report.totalDuration} min • Burned: ${report.caloriesBurned} kcal\n'
        '• Nutrition Avg: ${report.avgDailyCalories} kcal/d • ${report.avgDailyProtein}g protein/d (${report.deltaProtein})\n'
        '• Weight Change: $weightSign${report.weightChange.toStringAsFixed(1)} kg • PRs Set: ${report.prsSet} • Streak: ${report.streakDays}d\n'
        '• Top Exercises: $topEx';
  }

  Future<void> _copyReport(WeeklyProgressReportRecord report) async {
    await Clipboard.setData(ClipboardData(text: _buildShareableText(report)));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Progress report copied to clipboard!'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _shareToCommunity(
    AppState state,
    WeeklyProgressReportRecord report,
  ) async {
    if (_sharingToFeed) return;
    setState(() => _sharingToFeed = true);
    try {
      await state.createCommunityPost(_buildShareableText(report), 'Progress');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              state.isCloudUser && state.isOnline
                  ? 'Shared progress report to Community Feed!'
                  : 'Saved progress post locally — will sync to Community Feed.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _sharingToFeed = false);
      }
    }
  }

  Color _deltaColor(String delta) {
    final trimmed = delta.trim();
    if (trimmed.startsWith('-')) return GrindColors.amber;
    if (trimmed.startsWith('+') &&
        trimmed != '+0' &&
        trimmed != '+0%' &&
        trimmed != '0%') {
      return GrindColors.emerald;
    }
    return GrindColors.blue;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final report = _report ?? state.weeklyReport;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress report'),
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: GrindColors.red,
        onRefresh: () => _loadReport(_range),
        child: GrindPageContainer(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              GrindLayout.gutter(context),
              10,
              GrindLayout.gutter(context),
              28,
            ),
            children: [
              _buildRangeToggleCard(context, report),
              const SizedBox(height: 14),
              if (report == null)
                const GrindLoadingState(message: 'Generating progress report...')
              else ...[
                _buildComparisonCard(context, report),
                const SizedBox(height: 14),
                _buildStatsGrid(context, report),
                const SizedBox(height: 14),
                _buildMuscleDistributionCard(context, report),
                const SizedBox(height: 14),
                _buildTopExercisesCard(context, report),
                const SizedBox(height: 14),
                _buildShareActionsCard(context, state, report),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRangeToggleCard(
    BuildContext context,
    WeeklyProgressReportRecord? report,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'REPORT TIMEFRAME',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                if (report != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      report.period,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: GrindColors.red,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(
                    value: 'week',
                    label: Text('7 Days'),
                    icon: Icon(Icons.view_week_rounded, size: 17),
                  ),
                  ButtonSegment<String>(
                    value: 'month',
                    label: Text('30 Days'),
                    icon: Icon(Icons.calendar_month_rounded, size: 17),
                  ),
                ],
                selected: {_range},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  final next = selection.first;
                  if (next != _range) {
                    _loadReport(next);
                  }
                },
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return GrindColors.red;
                    }
                    return Theme.of(context).colorScheme.surface;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    return Theme.of(context).colorScheme.onSurface;
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonCard(
    BuildContext context,
    WeeklyProgressReportRecord report,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [GrindColors.darkCardElevated, GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? GrindColors.darkBorderBright : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'VS PREVIOUS ${_range == 'month' ? '30 DAYS' : '7 DAYS'}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildDeltaBadge(
                    context,
                    label: 'Workouts',
                    delta: report.deltaWorkouts,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDeltaBadge(
                    context,
                    label: 'Volume',
                    delta: report.deltaVolume,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDeltaBadge(
                    context,
                    label: 'Protein',
                    delta: report.deltaProtein,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeltaBadge(
    BuildContext context, {
    required String label,
    required String delta,
  }) {
    final c = _deltaColor(delta);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _hubMutedColor(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            delta,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: c,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(
    BuildContext context,
    WeeklyProgressReportRecord report,
  ) {
    final weightDeltaStr =
        '${report.weightChange > 0 ? '+' : ''}${report.weightChange.toStringAsFixed(1)} kg';
    final stats = [
      (
        label: 'Workouts Completed',
        value: '${report.workoutsCompleted}',
        icon: Icons.fitness_center_rounded,
        color: GrindColors.red,
      ),
      (
        label: 'Total Volume',
        value: '${_formatVolumeKg(report.totalVolume)} kg',
        icon: Icons.bar_chart_rounded,
        color: GrindColors.blue,
      ),
      (
        label: 'Duration',
        value: '${_hubFormatInt(report.totalDuration)} min',
        icon: Icons.timer_rounded,
        color: GrindColors.amber,
      ),
      (
        label: 'Calories Burned',
        value: '${_hubFormatInt(report.caloriesBurned)} kcal',
        icon: Icons.local_fire_department_rounded,
        color: GrindColors.red,
      ),
      (
        label: 'Avg Daily Calories',
        value: '${_hubFormatInt(report.avgDailyCalories)} kcal',
        icon: Icons.restaurant_rounded,
        color: GrindColors.emerald,
      ),
      (
        label: 'Avg Daily Protein',
        value: '${report.avgDailyProtein} g',
        icon: Icons.egg_alt_rounded,
        color: GrindColors.blue,
      ),
      (
        label: 'Body Weight Change',
        value: weightDeltaStr,
        icon: Icons.monitor_weight_rounded,
        color: report.weightChange <= 0 ? GrindColors.emerald : GrindColors.amber,
      ),
      (
        label: 'PRs Set',
        value: '${report.prsSet}',
        icon: Icons.emoji_events_rounded,
        color: GrindColors.amber,
      ),
      (
        label: 'Active Streak',
        value: '${report.streakDays} days',
        icon: Icons.bolt_rounded,
        color: GrindColors.emerald,
      ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PERFORMANCE & NUTRITION STATS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 520 ? 3 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: stats.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 82,
                  ),
                  itemBuilder: (_, i) {
                    final item = stats[i];
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _hubBorderColor(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(item.icon, size: 15, color: item.color),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item.label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: _hubMutedColor(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            item.value,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMuscleDistributionCard(
    BuildContext context,
    WeeklyProgressReportRecord report,
  ) {
    final entries = report.muscleDistribution.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const palette = [
      GrindColors.red,
      GrindColors.blue,
      GrindColors.emerald,
      GrindColors.amber,
      GrindColors.purple,
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MUSCLE GROUP DISTRIBUTION',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              Text(
                'No workout muscle data recorded in this period yet.',
                style: TextStyle(fontSize: 12.5, color: _hubMutedColor(context)),
              )
            else ...[
              SizedBox(
                height: 140,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    minY: 0,
                    maxY: 100,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 25,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: _hubBorderColor(context),
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => GrindColors.darkSurface,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final idx =
                              group.x.toInt().clamp(0, entries.length - 1);
                          return BarTooltipItem(
                            '${entries[idx].key}: ${rod.toY.round()}%',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          interval: 25,
                          getTitlesWidget: (value, meta) => Text(
                            '${value.round()}%',
                            style: TextStyle(
                              fontSize: 10,
                              color: _hubMutedColor(context),
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 26,
                          getTitlesWidget: (value, meta) {
                            final idx = value.round();
                            if (idx < 0 || idx >= entries.length) {
                              return const SizedBox.shrink();
                            }
                            final raw = entries[idx].key;
                            final short =
                                raw.length > 7 ? '${raw.substring(0, 6)}…' : raw;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                short,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: _hubMutedColor(context),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(
                      math.min(entries.length, 6),
                      (i) => BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: entries[i].value.toDouble().clamp(0, 100),
                            width: 18,
                            color: palette[i % palette.length],
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: 100,
                              color:
                                  _hubBorderColor(context).withValues(alpha: 0.3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ...List.generate(entries.length, (i) {
                final entry = entries[i];
                final color = palette[i % palette.length];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.key,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${entry.value}%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (entry.value / 100).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: _hubBorderColor(context),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopExercisesCard(
    BuildContext context,
    WeeklyProgressReportRecord report,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TOP EXERCISES',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),
            if (report.topExercises.isEmpty)
              Text(
                'Log workouts to highlight your most-trained lifts.',
                style: TextStyle(fontSize: 12.5, color: _hubMutedColor(context)),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(report.topExercises.length, (i) {
                  final ex = report.topExercises[i];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: GrindColors.red.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '#${i + 1}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: GrindColors.red,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ex,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildShareActionsCard(
    BuildContext context,
    AppState state,
    WeeklyProgressReportRecord report,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SHARE YOUR PROGRESS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _hubBorderColor(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => _copyReport(report),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text(
                  'Copy Shareable Report',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _sharingToFeed
                    ? null
                    : () => _shareToCommunity(state, report),
                icon: _sharingToFeed
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.campaign_rounded, size: 20),
                label: Text(
                  _sharingToFeed
                      ? 'Sharing to Community...'
                      : 'Share to Community Feed',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

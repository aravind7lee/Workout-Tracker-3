import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class WorkoutsHistoryScreen extends StatefulWidget {
  const WorkoutsHistoryScreen({super.key});

  @override
  State<WorkoutsHistoryScreen> createState() => _WorkoutsHistoryScreenState();
}

class _WorkoutsHistoryScreenState extends State<WorkoutsHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';
  bool _calendarView = false;
  DateTime _visibleMonth = DateUtils.dateOnly(DateTime.now());
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> _availableCategories(List<WorkoutSessionRecord> workouts) {
    final seen = <String>{'all'};
    final cats = <String>['All'];
    for (final preset in const [
      'Strength',
      'Hypertrophy',
      'Powerlifting',
      'Cardio'
    ]) {
      if (seen.add(preset.toLowerCase())) {
        cats.add(preset);
      }
    }
    for (final w in workouts) {
      final c = w.category.trim();
      if (c.isNotEmpty && seen.add(c.toLowerCase())) {
        cats.add(_capitalize(c));
      }
    }
    return cats;
  }

  List<WorkoutSessionRecord> _filteredWorkouts(
      List<WorkoutSessionRecord> workouts) {
    final q = _query.trim().toLowerCase();
    final sorted = List<WorkoutSessionRecord>.from(workouts)
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    return sorted.where((w) {
      if (_selectedCategory != 'All' &&
          w.category.trim().toLowerCase() != _selectedCategory.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        final exNames = w.exercises.map((e) => e.exerciseName).join(' ');
        final haystack =
            '${w.title} ${w.category} ${w.muscle} ${w.notes} $exNames'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  bool _hasPrInWorkout(
      WorkoutSessionRecord w, Map<String, PersonalRecord> prs) {
    for (final ex in w.exercises) {
      final pr = prs[ex.exerciseName];
      if (pr == null || pr.maxWeight <= 0) continue;
      for (final s in ex.sets) {
        if (s.completed && s.weight >= pr.maxWeight) {
          return true;
        }
      }
    }
    return false;
  }

  void _openDetails(WorkoutSessionRecord w) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkoutDetailsScreen(workoutLocalId: w.localId),
      ),
    );
  }

  Widget _buildCalendar(
    BuildContext context,
    List<WorkoutSessionRecord> workouts,
    AppState state,
  ) {
    final month = DateTime(_visibleMonth.year, _visibleMonth.month);
    final localizations = MaterialLocalizations.of(context);
    final firstWeekday = localizations.firstDayOfWeekIndex;
    final offset = (month.weekday % 7 - firstWeekday + 7) % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final counts = <DateTime, int>{};
    for (final workout in workouts) {
      final date = DateUtils.dateOnly(workout.completedAt.toLocal());
      counts.update(date, (count) => count + 1, ifAbsent: () => 1);
    }
    final prDays = <DateTime>{
      for (final workout in workouts)
        if (_hasPrInWorkout(workout, state.personalRecords))
          DateUtils.dateOnly(workout.completedAt.toLocal()),
    };
    final selected = workouts.where(
      (workout) =>
          DateUtils.isSameDay(workout.completedAt.toLocal(), _selectedDay),
    );
    void changeMonth(int delta) {
      setState(() {
        _visibleMonth = DateTime(month.year, month.month + delta);
        _selectedDay = _visibleMonth;
      });
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        GrindSurfaceCard(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => changeMonth(-1),
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      localizations.formatMonthYear(month),
                      textAlign: TextAlign.center,
                      style: GrindText.sectionTitle(context),
                    ),
                  ),
                  IconButton(
                    onPressed: () => changeMonth(1),
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Text(
                          localizations.narrowWeekdays[(firstWeekday + i) % 7],
                          style: GrindText.caption(context),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: 44,
                ),
                itemCount: offset + days,
                itemBuilder: (context, index) {
                  if (index < offset) return const SizedBox.shrink();
                  final date =
                      DateTime(month.year, month.month, index - offset + 1);
                  final count = counts[date] ?? 0;
                  final active = date == _selectedDay;
                  final pr = prDays.contains(date);
                  final isToday = DateUtils.isSameDay(date, DateTime.now());
                  final fill = pr
                      ? GrindColors.red
                      : count > 0
                          ? GrindColors.actionOf(context)
                          : null;
                  final ink = fill == null
                      ? null
                      : pr
                          ? Colors.white
                          : GrindColors.onActionOf(context);
                  return Semantics(
                    selected: active,
                    button: true,
                    label:
                        '${localizations.formatFullDate(date)}, $count workouts${pr ? ', new PR' : ''}',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => setState(() => _selectedDay = date),
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: fill,
                            border: active
                                ? Border.all(
                                    color: GrindColors.red, width: 2)
                                : isToday && fill == null
                                    ? Border.all(
                                        color: GrindColors.textOf(context),
                                        width: 1.4)
                                    : null,
                          ),
                          child: Text(
                            '${date.day}',
                            style: GrindText.caption(context, color: ink)
                                .copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    _CalendarLegendDot(
                        color: GrindColors.actionOf(context), label: 'TRAINED'),
                    const SizedBox(width: 14),
                    const _CalendarLegendDot(
                        color: GrindColors.red, label: 'NEW PR'),
                    const Spacer(),
                    Text(
                      '${counts.keys.where((d) => d.year == month.year && d.month == month.month).length} DAYS',
                      style: GrindText.mono(context,
                          size: 10, color: GrindColors.mutedOf(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GrindSectionHeader(title: localizations.formatFullDate(_selectedDay)),
        if (selected.isEmpty)
          const GrindSurfaceCard(
              child: Text('No workouts logged for this day.')),
        for (final workout in selected)
          _TimelineWorkoutCard(
            workout: workout,
            hasPr: _hasPrInWorkout(workout, state.personalRecords),
            isCloudUser: state.isCloudUser,
            onTap: () => _openDetails(workout),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    final categories = _availableCategories(state.workouts);
    final filtered = _filteredWorkouts(state.workouts);
    final totalVol = filtered.fold<double>(0, (s, w) => s + w.totalVolume);
    final totalMins = filtered.fold<int>(0, (s, w) => s + w.durationMinutes);

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
      ),
      body: GrindPageContainer(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('List')),
                    ButtonSegment(value: true, label: Text('Calendar')),
                  ],
                  selected: {_calendarView},
                  onSelectionChanged: (selection) =>
                      setState(() => _calendarView = selection.single),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search workout title, muscle, or exercise...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (var idx = 0; idx < categories.length; idx++) ...[
                    Builder(
                      builder: (_) {
                        final cat = categories[idx];
                        final selected = cat == _selectedCategory;
                        return ChoiceChip(
                          label: Text(
                            cat,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected ? Colors.white : null,
                            ),
                          ),
                          selected: selected,
                          selectedColor: GrindColors.red,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        );
                      },
                    ),
                    if (idx < categories.length - 1) const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Builder(
                builder: (ctx) {
                  final isImperial = state.settings.units == 'imperial';
                  final unit = isImperial ? 'lb' : 'kg';
                  final displayVol = isImperial ? totalVol * 2.20462 : totalVol;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _MiniOverviewStat(
                            label: 'SESSIONS',
                            value: '${filtered.length}',
                            color: GrindColors.redTextOf(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniOverviewStat(
                            label: 'VOLUME',
                            value: '${_fmtWeight(displayVol)} $unit',
                            color: GrindColors.blue,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniOverviewStat(
                            label: 'TIME',
                            value: _fmtDuration(totalMins),
                            color: GrindColors.emeraldTextOf(context),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: _calendarView
                  ? _buildCalendar(context, filtered, state)
                  : filtered.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.history_rounded,
                                    size: 48, color: muted),
                                const SizedBox(height: 12),
                                Text(
                                  state.workouts.isEmpty
                                      ? 'No workouts logged yet'
                                      : 'No workouts match your filter',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  state.workouts.isEmpty
                                      ? 'Complete a session in Train or Quick Log an exercise to build your timeline.'
                                      : 'Try another search query or reset your category filter.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: muted),
                                ),
                                if (_query.isNotEmpty ||
                                    _selectedCategory != 'All') ...[
                                  const SizedBox(height: 14),
                                  FilledButton(
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {
                                        _query = '';
                                        _selectedCategory = 'All';
                                      });
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: GrindColors.red,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Clear Filters'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final w = filtered[index];
                            final hasPr =
                                _hasPrInWorkout(w, state.personalRecords);
                            final showDateHeader = index == 0 ||
                                !_isSameDay(
                                  filtered[index - 1].completedAt.toLocal(),
                                  w.completedAt.toLocal(),
                                );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showDateHeader)
                                  Padding(
                                    padding: EdgeInsets.only(
                                        top: index == 0 ? 4 : 12, bottom: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: GrindColors.red,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _dayHeading(w.completedAt.toLocal()),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.6,
                                            color: muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                _TimelineWorkoutCard(
                                  workout: w,
                                  hasPr: hasPr,
                                  isCloudUser: state.isCloudUser,
                                  onTap: () => _openDetails(w),
                                ),
                              ],
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineWorkoutCard extends StatelessWidget {
  const _TimelineWorkoutCard({
    required this.workout,
    required this.hasPr,
    required this.isCloudUser,
    required this.onTap,
  });

  final WorkoutSessionRecord workout;
  final bool hasPr;
  final bool isCloudUser;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final totalSets =
        workout.exercises.fold<int>(0, (s, e) => s + e.sets.length);
    final localDt = workout.completedAt.toLocal();

    final syncLabel =
        !isCloudUser ? 'Offline' : (workout.synced ? 'Synced' : 'Queued');
    final syncColor = !isCloudUser
        ? muted
        : (workout.synced ? GrindColors.emerald : GrindColors.amber);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasPr
              ? GrindColors.emerald.withValues(alpha: 0.45)
              : (isDark ? GrindColors.darkBorderBright : border),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _StatusPill(
                                label: _capitalize(workout.category),
                                color: GrindColors.red,
                              ),
                              _StatusPill(
                                label: workout.muscle,
                                color: GrindColors.blue,
                              ),
                              if (hasPr)
                                const _StatusPill(
                                  label: 'PR',
                                  color: GrindColors.emerald,
                                  icon: Icons.emoji_events_rounded,
                                ),
                              _StatusPill(
                                label: syncLabel,
                                color: syncColor,
                                icon: workout.synced && isCloudUser
                                    ? Icons.cloud_done_rounded
                                    : Icons.schedule_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            workout.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _fmtTime(localDt),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Icon(
                          workout.isPublic
                              ? Icons.public_rounded
                              : Icons.lock_outline_rounded,
                          size: 16,
                          color: workout.isPublic ? GrindColors.emerald : muted,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _InlineMetric(
                      icon: Icons.fitness_center_rounded,
                      text: '${_fmtWeight(workout.totalVolume)} kg',
                      color: GrindColors.blue,
                    ),
                    _InlineMetric(
                      icon: Icons.timer_outlined,
                      text: '${workout.durationMinutes} min',
                      color: GrindColors.emerald,
                    ),
                    _InlineMetric(
                      icon: Icons.local_fire_department_rounded,
                      text: '${workout.calories} kcal',
                      color: GrindColors.amber,
                    ),
                    _InlineMetric(
                      icon: Icons.repeat_rounded,
                      text: '$totalSets sets',
                      color: muted,
                    ),
                  ],
                ),
                if (workout.exercises.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, color: border),
                  const SizedBox(height: 8),
                  Text(
                    workout.exercises
                            .take(3)
                            .map((e) => e.exerciseName)
                            .join(' • ') +
                        (workout.exercises.length > 3
                            ? ' +${workout.exercises.length - 3} more'
                            : ''),
                    style: TextStyle(
                        fontSize: 12,
                        color: muted,
                        fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WorkoutDetailsScreen extends StatefulWidget {
  const WorkoutDetailsScreen({super.key, required this.workoutLocalId});

  final String workoutLocalId;

  @override
  State<WorkoutDetailsScreen> createState() => _WorkoutDetailsScreenState();
}

class _WorkoutDetailsScreenState extends State<WorkoutDetailsScreen> {
  WorkoutSessionRecord? _findWorkout(AppState state) {
    for (final w in state.workouts) {
      if (w.localId == widget.workoutLocalId) return w;
    }
    return null;
  }

  String _formatSummary(WorkoutSessionRecord w) {
    final dt = w.completedAt.toLocal();
    final buf = StringBuffer()
      ..writeln('GRIND-X Workout: ${w.title}')
      ..writeln('${_fullDate(dt)} • ${w.category} (${w.muscle})')
      ..writeln(
        'Duration: ${w.durationMinutes} min | Volume: ${_fmtWeight(w.totalVolume)} kg | Est: ${w.calories} kcal',
      );
    if (w.notes.trim().isNotEmpty) {
      buf.writeln('Notes: ${w.notes.trim()}');
    }
    buf.writeln('');
    for (final ex in w.exercises) {
      final best = ex.sets.isEmpty
          ? null
          : ex.sets.reduce(
              (a, b) => (a.weight * a.reps) >= (b.weight * b.reps) ? a : b);
      final bestStr = best == null
          ? ''
          : ' (Best: ${_fmtWeight(best.weight)} kg × ${best.reps})';
      buf.writeln(
          '• ${ex.exerciseName}: ${ex.sets.length} sets • Vol ${_fmtWeight(ex.volume)} kg$bestStr');
    }
    return buf.toString().trim();
  }

  Future<void> _showEditDialog(WorkoutSessionRecord workout) async {
    final titleCtrl = TextEditingController(text: workout.title);
    final notesCtrl = TextEditingController(text: workout.notes);
    String? error;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Edit Workout',
              style: TextStyle(fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Workout Title *',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Session Notes',
                    hintText: 'How did energy, form, and pumps feel?',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: const TextStyle(
                      color: GrindColors.red,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) {
                  setDialogState(() => error = 'Title cannot be empty.');
                  return;
                }
                Navigator.of(dialogCtx).pop(true);
              },
              style: FilledButton.styleFrom(
              ),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && mounted) {
      final updated = workout.copyWith(
        title: titleCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
      );
      await context.read<AppState>().updateWorkoutSession(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Workout updated.')),
        );
      }
    }
    titleCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _confirmDelete(WorkoutSessionRecord workout) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Workout?'),
        content:
            Text('Permanently delete "${workout.title}" from your history?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: GrindColors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<AppState>().deleteWorkoutSession(workout);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('Deleted "${workout.title}"')));
    Navigator.of(context).pop();
  }

  Future<void> _copySummary(WorkoutSessionRecord workout) async {
    await Clipboard.setData(ClipboardData(text: _formatSummary(workout)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Workout summary copied to clipboard!')),
    );
  }

  Future<void> _openShareSheet(WorkoutSessionRecord workout) async {
    final summary = _formatSummary(workout);
    final state = context.read<AppState>();
    String feedCategory = 'Progress';
    String chatRoom = 'general';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final surface =
            isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
        final border =
            isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
        final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: BoxDecoration(
                color: surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(top: BorderSide(color: border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: isDark
                            ? GrindColors.darkBorderBright
                            : GrindColors.lightBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'SHARE WORKOUT',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color:
                          isDark ? GrindColors.darkCard : GrindColors.lightBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      summary,
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                      maxLines: 7,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'COMMUNITY FEED CATEGORY',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['Progress', 'PRs', 'General'].map((c) {
                      final active = c == feedCategory;
                      return ChoiceChip(
                        label: Text(c),
                        selected: active,
                        selectedColor: GrindColors.red,
                        labelStyle:
                            TextStyle(color: active ? Colors.white : null),
                        showCheckmark: false,
                        onSelected: (_) =>
                            setSheetState(() => feedCategory = c),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      await state.createCommunityPost(summary, feedCategory);
                      if (!sheetCtx.mounted) return;
                      Navigator.of(sheetCtx).pop();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  'Shared to Community Feed ($feedCategory)!')),
                        );
                      }
                    },
                    icon: const Icon(Icons.dynamic_feed_rounded, size: 18),
                    label: const Text('Post to Community Feed'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'LIVE CHAT ROOM',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: ['general', 'prs', 'form-check'].map((r) {
                      final active = r == chatRoom;
                      return ChoiceChip(
                        label: Text('#$r'),
                        selected: active,
                        selectedColor: GrindColors.blue,
                        labelStyle:
                            TextStyle(color: active ? Colors.white : null),
                        showCheckmark: false,
                        onSelected: (_) => setSheetState(() => chatRoom = r),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await state.sendChatMessage(chatRoom, summary,
                          type: 'workout');
                      if (!sheetCtx.mounted) return;
                      Navigator.of(sheetCtx).pop();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text('Shared to #$chatRoom Live Chat!')),
                        );
                      }
                    },
                    icon: const Icon(Icons.forum_rounded, size: 18),
                    label: Text('Send to #$chatRoom Chat'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final workout = _findWorkout(state);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    if (workout == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('WORKOUT DETAILS')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_busy_rounded, size: 48, color: muted),
                const SizedBox(height: 12),
                const Text(
                  'Workout not found',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back to History'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final totalSets =
        workout.exercises.fold<int>(0, (s, e) => s + e.sets.length);
    final dt = workout.completedAt.toLocal();

    return Scaffold(
      appBar: AppBar(
        title: const Text('WORKOUT DETAILS'),
        actions: [
          IconButton(
            tooltip: 'Edit Title & Notes',
            onPressed: () => _showEditDialog(workout),
            icon: const Icon(Icons.edit_rounded),
          ),
          IconButton(
            tooltip: 'Copy Summary',
            onPressed: () => _copySummary(workout),
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            tooltip: 'Delete Workout',
            onPressed: () => _confirmDelete(workout),
            icon: const Icon(Icons.delete_outline_rounded,
                color: GrindColors.red),
          ),
        ],
      ),
      body: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            GrindLayout.gutter(context),
            12,
            GrindLayout.gutter(context),
            32,
          ),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _StatusPill(
                          label: _capitalize(workout.category),
                          color: GrindColors.red,
                        ),
                        _StatusPill(
                          label: workout.muscle,
                          color: GrindColors.blue,
                        ),
                        _StatusPill(
                          label: workout.isPublic ? 'Public' : 'Private',
                          color: workout.isPublic ? GrindColors.emerald : muted,
                          icon: workout.isPublic
                              ? Icons.public_rounded
                              : Icons.lock_outline_rounded,
                        ),
                        _StatusPill(
                          label: !state.isCloudUser
                              ? 'Local'
                              : (workout.synced ? 'Synced' : 'Queued'),
                          color: !state.isCloudUser
                              ? muted
                              : (workout.synced
                                  ? GrindColors.emerald
                                  : GrindColors.amber),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      workout.title,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _fullDate(dt),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: muted),
                    ),
                    if (workout.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? GrindColors.darkSurface
                              : GrindColors.lightBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          workout.notes,
                          style: const TextStyle(fontSize: 13.5, height: 1.35),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _DetailStatTile(
                            label: 'DURATION',
                            value: '${workout.durationMinutes}m',
                            color: GrindColors.emerald,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DetailStatTile(
                            label: 'VOLUME',
                            value: '${_fmtWeight(workout.totalVolume)} kg',
                            color: GrindColors.blue,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DetailStatTile(
                            label: 'CALORIES',
                            value: '${workout.calories}',
                            color: GrindColors.amber,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DetailStatTile(
                            label: 'SETS',
                            value: '$totalSets',
                            color: GrindColors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await state.toggleWorkoutVisibility(workout);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      !workout.isPublic
                                          ? 'Workout set to Public'
                                          : 'Workout set to Private',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: Icon(
                              workout.isPublic
                                  ? Icons.lock_outline_rounded
                                  : Icons.public_rounded,
                              size: 17,
                            ),
                            label: Text(workout.isPublic
                                ? 'Make Private'
                                : 'Make Public'),
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _openShareSheet(workout),
                            icon: const Icon(Icons.share_rounded, size: 17),
                            label: const Text('Share'),
                            style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'EXERCISE BREAKDOWN (${workout.exercises.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
                color: muted,
              ),
            ),
            const SizedBox(height: 8),
            ...workout.exercises.map((ex) {
              final history = state.exerciseHistoryFor(ex.exerciseName);
              return _ExerciseBreakdownCard(
                exerciseLog: ex,
                history: history,
                personalRecord: state.personalRecords[ex.exerciseName],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _ExerciseBreakdownCard extends StatelessWidget {
  const _ExerciseBreakdownCard({
    required this.exerciseLog,
    required this.history,
    required this.personalRecord,
  });

  final WorkoutExerciseLog exerciseLog;
  final List<({DateTime date, double bestWeight, double volume, int reps})>
      history;
  final PersonalRecord? personalRecord;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final innerBg = isDark ? GrindColors.darkSurface : GrindColors.lightBg;

    double bestWeightAllTime = 0;
    double peakVolume = 0;
    for (final h in history) {
      bestWeightAllTime = math.max(bestWeightAllTime, h.bestWeight);
      peakVolume = math.max(peakVolume, h.volume);
    }

    double? weightDelta;
    if (history.length >= 2) {
      weightDelta =
          history.last.bestWeight - history[history.length - 2].bestWeight;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exerciseLog.exerciseName,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${exerciseLog.muscle} • ${exerciseLog.sets.length} sets • Vol ${_fmtWeight(exerciseLog.volume)} kg',
                        style: TextStyle(
                            fontSize: 12,
                            color: muted,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (personalRecord != null)
                  _StatusPill(
                    label:
                        'PR ${_fmtWeight(personalRecord!.maxWeight)}kg×${personalRecord!.maxReps}',
                    color: GrindColors.emerald,
                    icon: Icons.emoji_events_rounded,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: innerBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text('SET', style: _tableHeaderStyle(muted)),
                        ),
                        Expanded(
                          child:
                              Text('WEIGHT', style: _tableHeaderStyle(muted)),
                        ),
                        Expanded(
                          child: Text('REPS', style: _tableHeaderStyle(muted)),
                        ),
                        Expanded(
                          child: Text(
                            'VOLUME',
                            textAlign: TextAlign.right,
                            style: _tableHeaderStyle(muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: border),
                  ...List.generate(exerciseLog.sets.length, (i) {
                    final s = exerciseLog.sets[i];
                    final setBadge = switch (s.setType) {
                      'warmup' => 'W${i + 1}',
                      'dropset' => 'D${i + 1}',
                      'failure' => 'F${i + 1}',
                      _ => '#${i + 1}',
                    };
                    final rpeSuffix = s.rpe != null
                        ? ' @${s.rpe == s.rpe!.roundToDouble() ? s.rpe!.round() : s.rpe}'
                        : '';
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        border: i == exerciseLog.sets.length - 1
                            ? null
                            : Border(bottom: BorderSide(color: border)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(
                              setBadge,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: s.setType == 'failure'
                                    ? GrindColors.purple
                                    : (s.setType == 'warmup'
                                        ? GrindColors.amber
                                        : GrindColors.red),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${_fmtWeight(s.weight)} kg$rpeSuffix',
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${s.reps} reps',
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${_fmtWeight(s.weight * s.reps)} kg',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            if (history.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: GrindColors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.trending_up_rounded,
                        size: 16, color: GrindColors.blue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Sessions: ${history.length}',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Best: ${_fmtWeight(bestWeightAllTime)} kg',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Peak Vol: ${_fmtWeight(peakVolume)} kg',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                          if (weightDelta != null)
                            Text(
                              'Trend: ${weightDelta >= 0 ? '+' : ''}${_fmtWeight(weightDelta)} kg',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: weightDelta >= 0
                                    ? GrindColors.emerald
                                    : GrindColors.amber,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  TextStyle _tableHeaderStyle(Color muted) => TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
        color: muted,
      );
}

class _CalendarLegendDot extends StatelessWidget {
  const _CalendarLegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: GrindText.mono(context,
                size: 10, color: GrindColors.mutedOf(context))),
      ],
    );
  }
}

class _MiniOverviewStat extends StatelessWidget {
  const _MiniOverviewStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: GrindText.mono(context, size: 10, color: muted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GrindText.metric(context, size: 18),
        ),
      ],
    );
  }
}

class _DetailStatTile extends StatelessWidget {
  const _DetailStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: GrindColors.cardOf(context),
        borderRadius: BorderRadius.circular(GrindRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: GrindText.mono(context, size: 9.5, color: muted),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GrindText.metric(context, size: 17),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: GrindColors.mutedOf(context)),
        const SizedBox(width: 4),
        Text(
          text,
          style: GrindText.mono(context,
              size: 11.5, color: GrindColors.mutedOf(context)),
        ),
      ],
    );
  }
}

const List<String> _months = [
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

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dayHeading(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(dt.year, dt.month, dt.day);
  if (target == today) return 'TODAY';
  if (target == today.subtract(const Duration(days: 1))) return 'YESTERDAY';
  return '${_months[dt.month - 1].toUpperCase()} ${dt.day}, ${dt.year}';
}

String _fullDate(DateTime dt) =>
    '${_months[dt.month - 1]} ${dt.day}, ${dt.year} • ${_fmtTime(dt)}';

String _fmtTime(DateTime dt) =>
    '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

String _fmtDuration(int mins) {
  if (mins < 60) return '${mins}m';
  final h = mins ~/ 60;
  final m = mins % 60;
  return '${h}h ${m}m';
}

String _fmtWeight(double v) =>
    v == v.truncateToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _capitalize(String raw) =>
    raw.isEmpty ? raw : '${raw[0].toUpperCase()}${raw.substring(1)}';

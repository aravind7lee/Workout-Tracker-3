import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'chats_community_screen.dart';
import 'workouts_history_details_screen.dart';

enum HistoryArea {
  all('All', Icons.apps_rounded, GrindColors.red),
  workout('Workouts', Icons.fitness_center_rounded, GrindColors.red),
  records('Records', Icons.emoji_events_outlined, GrindColors.amber),
  cardio('Cardio', Icons.directions_run_rounded, GrindColors.cyan),
  steps('Steps', Icons.directions_walk_rounded, GrindColors.emerald),
  meals('Nutrition', Icons.restaurant_outlined, GrindColors.orange),
  water('Hydration', Icons.water_drop_outlined, GrindColors.blue),
  body('Body', Icons.monitor_weight_outlined, GrindColors.violet),
  streak('Streaks', Icons.local_fire_department_outlined, GrindColors.rose);

  const HistoryArea(this.label, this.icon, this.accent);
  final String label;
  final IconData icon;
  final Color accent;

  Color foreground(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return switch (this) {
        all || workout => GrindColors.redBright,
        water => GrindColors.sky,
        body => const Color(0xFFC4A7FF),
        _ => accent,
      };
    }

    return switch (this) {
      all || workout => GrindColors.redDark,
      records || meals => const Color(0xFF92400E),
      cardio => const Color(0xFF155E75),
      steps => const Color(0xFF065F46),
      water => const Color(0xFF1D4ED8),
      body => const Color(0xFF6332B8),
      streak => const Color(0xFFA51E42),
    };
  }
}

class HistoryCalendarButton extends StatelessWidget {
  const HistoryCalendarButton({super.key, this.area = HistoryArea.all});

  final HistoryArea area;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Activity calendar',
        icon: const Icon(Icons.calendar_month_outlined),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ActivityHistoryScreen(initialArea: area),
        )),
      );
}

class SendToUsersButton extends StatelessWidget {
  const SendToUsersButton({super.key, required this.summary});

  final String summary;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Send to users',
        icon: const Icon(Icons.send_outlined),
        onPressed: () => openShareToUsers(context, summary),
      );
}

typedef _Entry = ({
  HistoryArea area,
  DateTime date,
  bool timed,
  String title,
  String detail,
  String? workoutId,
});

class ActivityHistoryScreen extends StatefulWidget {
  const ActivityHistoryScreen({
    super.key,
    this.initialArea = HistoryArea.all,
    this.initialDate,
  });

  final HistoryArea initialArea;
  final DateTime? initialDate;

  @override
  State<ActivityHistoryScreen> createState() => _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends State<ActivityHistoryScreen> {
  late var _date = _clampToToday(
      DateUtils.dateOnly(widget.initialDate?.toLocal() ?? DateTime.now()));
  late var _area = widget.initialArea;
  var _week = false;
  Future<
      ({
        List<CardioSessionRecord> sessions,
        List<DailyStepRecord> steps,
        List<HydrationRecord> water,
      })>? _history;
  AppState? _owner;
  List<CardioSessionRecord>? _recentSessions;
  List<DailyStepRecord>? _recentSteps;
  HydrationRecord? _todayWater;

  static DateTime _offset(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static DateTime _clampToToday(DateTime date) {
    final today = DateUtils.dateOnly(DateTime.now());
    return date.isAfter(today) ? today : date;
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateUtils.dateOnly(DateTime.now()),
      helpText: 'Select date',
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  /// Every record in [start, end) across all areas, newest first.
  List<_Entry> _collect(
    AppState state,
    DateTime start,
    DateTime end,
    ({
      List<CardioSessionRecord> sessions,
      List<DailyStepRecord> steps,
      List<HydrationRecord> water,
    })? data,
  ) {
    final entries = <_Entry>[];
    void add(HistoryArea area, DateTime? when, String title, String detail,
        {String? workoutId, bool timed = true}) {
      if (when == null) return;
      final local = when.toLocal();
      if (local.isBefore(start) || !local.isBefore(end)) return;
      entries.add((
        area: area,
        date: local,
        timed: timed,
        title: title,
        detail: detail,
        workoutId: workoutId,
      ));
    }

    final imperial = state.settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    String weight(double kg) =>
        '${(imperial ? kg * 2.20462 : kg).toStringAsFixed(1)} $unit';
    for (final workout in state.workouts) {
      add(
          HistoryArea.workout,
          workout.completedAt,
          workout.title,
          '${workout.durationMinutes} min · ${weight(workout.totalVolume)} · ${workout.exercises.length} exercises',
          workoutId: workout.localId);
    }
    for (final pr in state.personalRecords.values) {
      add(HistoryArea.records, pr.achievedAt, pr.exerciseName,
          '${weight(pr.maxWeight)} × ${pr.maxReps} reps');
    }
    for (final meal in state.meals) {
      add(HistoryArea.meals, meal.consumedAt, meal.name,
          '${meal.calories.round()} kcal · P ${meal.protein.round()} g · C ${meal.carbs.round()} g · F ${meal.fat.round()} g');
    }
    for (final metric in state.bodyMetrics) {
      add(
          HistoryArea.body,
          metric.date,
          'Body weight',
          '${weight(metric.weight)}${metric.bodyFatPercentage == null ? '' : ' · ${metric.bodyFatPercentage}% body fat'}');
    }
    for (final day in state.streakCheckInDates) {
      add(HistoryArea.streak, DateTime.tryParse(day), 'Streak check-in',
          'Training day logged',
          timed: false);
    }
    for (final session
        in data?.sessions ?? const <CardioSessionRecord>[]) {
      add(
          HistoryArea.cardio,
          session.completedAt,
          session.title.isEmpty ? session.activityType : session.title,
          '${session.durationSeconds ~/ 60}m ${session.durationSeconds % 60}s · ${session.distanceKm.toStringAsFixed(2)} km · ${session.steps} steps');
    }
    for (final steps in data?.steps ?? const <DailyStepRecord>[]) {
      if (steps.totalSteps <= 0 && steps.activeMinutes <= 0) continue;
      add(HistoryArea.steps, DateTime.tryParse(steps.dateKey), 'Daily steps',
          '${steps.totalSteps} of ${steps.goalSteps} steps · ${steps.activeMinutes} active min',
          timed: false);
    }
    for (final water in data?.water ?? const <HydrationRecord>[]) {
      if (water.amountMl > 0) {
        add(HistoryArea.water, DateTime.tryParse(water.dateKey),
            'Water logged', '${water.amountMl} of ${water.targetMl} mL',
            timed: false);
      }
    }
    entries.sort((a, b) {
      final day = DateUtils.dateOnly(b.date).compareTo(DateUtils.dateOnly(a.date));
      if (day != 0) return day;
      // Day-level records sit after timed ones within the same day.
      if (a.timed != b.timed) return a.timed ? -1 : 1;
      return b.date.compareTo(a.date);
    });
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (_owner != state ||
        _recentSessions != state.cardioSessions ||
        _recentSteps != state.dailySteps ||
        _todayWater != state.todayHydration) {
      _owner = state;
      _recentSessions = state.cardioSessions;
      _recentSteps = state.dailySteps;
      _todayWater = state.todayHydration;
      _history = state.loadActivityHistory();
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final weekStart = _offset(_date, 1 - _date.weekday);
    final weekEnd = _offset(weekStart, 7);
    final start = _week ? weekStart : _date;
    final end = _week ? weekEnd : _offset(_date, 1);
    final dates = MaterialLocalizations.of(context);
    final label = _week
        ? '${dates.formatShortMonthDay(weekStart)} – ${dates.formatShortMonthDay(_offset(weekEnd, -1))}'
        : _date == today
            ? 'Today'
            : _date == _offset(today, -1)
                ? 'Yesterday'
                : dates.formatMediumDate(_date);
    final sublabel = _week
        ? (weekStart == _offset(today, 1 - today.weekday)
            ? 'This week'
            : '${weekStart.year}')
        : dates.formatFullDate(_date);
    final canGoNext = _week ? weekEnd.isBefore(_offset(today, 1)) : _date.isBefore(today);
    final gutter = GrindLayout.gutter(context);

    return FutureBuilder(
      future: _history,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final weekEntries = _collect(state, weekStart, weekEnd, snapshot.data);
        final scoped = [
          for (final e in weekEntries)
            if (_area == HistoryArea.all || e.area == _area) e,
        ];
        final entries = [
          for (final e in scoped)
            if (!e.date.isBefore(start) && e.date.isBefore(end)) e,
        ];
        final activeDays = {
          for (final e in scoped) DateUtils.dateOnly(e.date),
        };
        final periodAll = [
          for (final e in weekEntries)
            if (!e.date.isBefore(start) && e.date.isBefore(end)) e,
        ];
        final counts = <HistoryArea, int>{};
        for (final e in periodAll) {
          counts.update(e.area, (v) => v + 1, ifAbsent: () => 1);
        }

        void share() {
          final body = entries.take(5).map((e) =>
              '${dates.formatShortMonthDay(e.date)} · ${e.title}\n${e.detail}');
          final remainder = entries.length - body.length;
          openShareToUsers(
              context,
              '${_week ? 'Weekly' : 'Daily'} activity · $label\n'
              '${entries.length} ${_area == HistoryArea.all ? 'records' : _area.label.toLowerCase()}\n'
              '${body.join('\n')}'
              '${remainder > 0 ? '\n+ $remainder more records' : ''}');
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Activity history'),
            actions: [
              IconButton(
                tooltip: 'Send to users',
                onPressed: entries.isEmpty ? null : share,
                icon: const Icon(Icons.send_outlined),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: GrindPageContainer(
            maxWidth: 680,
            child: RefreshIndicator(
              color: GrindColors.red,
              onRefresh: () async {
                setState(() => _history = state.loadActivityHistory());
                await _history;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
                    sliver: SliverList.list(children: [
                      const GrindDataNotice(),
                      _PeriodToggle(
                        week: _week,
                        onChanged: (week) => setState(() => _week = week),
                      ),
                      const SizedBox(height: 14),
                      _DateNavigator(
                        label: label,
                        sublabel: sublabel,
                        week: _week,
                        onPrevious: () => setState(
                            () => _date = _offset(_date, _week ? -7 : -1)),
                        onNext: canGoNext
                            ? () => setState(() => _date = _clampToToday(
                                _offset(_date, _week ? 7 : 1)))
                            : null,
                        onPick: _pickDate,
                      ),
                      const SizedBox(height: 12),
                      _WeekStrip(
                        weekStart: weekStart,
                        selected: _week ? null : _date,
                        today: today,
                        activeDays: activeDays,
                        onSelect: (day) => setState(() {
                          _date = day;
                          _week = false;
                        }),
                      ),
                      const SizedBox(height: 14),
                      _AreaFilter(
                        selected: _area,
                        counts: counts,
                        total: periodAll.length,
                        onSelected: (area) => setState(() => _area = area),
                      ),
                      const SizedBox(height: 14),
                      if (periodAll.isNotEmpty)
                        _PeriodSummary(
                          counts: counts,
                          total: periodAll.length,
                          week: _week,
                        ),
                      if (snapshot.hasError) ...[
                        const SizedBox(height: 12),
                        GrindErrorState(
                          message:
                              'Cardio, steps and water history couldn’t load.',
                          onRetry: () => setState(
                              () => _history = state.loadActivityHistory()),
                        ),
                      ],
                      if (loading && entries.isEmpty) ...[
                        const SizedBox(height: 16),
                        const GrindSkeletonState(label: 'Loading activity'),
                      ],
                    ]),
                  ),
                  if (!loading && entries.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(gutter, 12, gutter,
                            24 + MediaQuery.paddingOf(context).bottom),
                        child: GrindEmptyState(
                          icon: _area == HistoryArea.all
                              ? Icons.event_busy_outlined
                              : _area.icon,
                          title: 'Nothing logged',
                          subtitle: _area == HistoryArea.all
                              ? 'No activity ${_week ? 'this week' : 'on this day'}. Pick another ${_week ? 'week' : 'day'} or log a session.'
                              : 'No ${_area.label.toLowerCase()} ${_week ? 'this week' : 'on this day'}.',
                          actionLabel: _area != HistoryArea.all
                              ? 'Show all activity'
                              : _date != today
                                  ? 'Jump to today'
                                  : null,
                          onAction: _area != HistoryArea.all
                              ? () => setState(() => _area = HistoryArea.all)
                              : _date != today
                                  ? () => setState(() => _date = today)
                                  : null,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 18, gutter,
                          24 + MediaQuery.paddingOf(context).bottom),
                      sliver: SliverList.list(children: [
                        for (var i = 0; i < entries.length; i++) ...[
                          if (i == 0 ||
                              !DateUtils.isSameDay(
                                  entries[i - 1].date, entries[i].date))
                            _DayHeader(
                              date: entries[i].date,
                              today: today,
                              count: entries
                                  .where((e) => DateUtils.isSameDay(
                                      e.date, entries[i].date))
                                  .length,
                              first: i == 0,
                            ),
                          _EntryTile(
                            entry: entries[i],
                            last: i == entries.length - 1 ||
                                !DateUtils.isSameDay(
                                    entries[i + 1].date, entries[i].date),
                            onOpen: entries[i].workoutId == null
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => WorkoutDetailsScreen(
                                            workoutLocalId:
                                                entries[i].workoutId!),
                                      ),
                                    ),
                            onShare: () => openShareToUsers(
                              context,
                              '${entries[i].title} · ${dates.formatMediumDate(entries[i].date)}\n${entries[i].detail}',
                            ),
                          ),
                        ],
                      ]),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.week, required this.onChanged});

  final bool week;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String text, bool value) {
      final selected = week == value;
      return Expanded(
        child: Semantics(
          selected: selected,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(GrindRadii.pill),
              onTap: () => onChanged(value),
              child: Ink(
                decoration: BoxDecoration(
                  color: selected
                      ? GrindColors.actionOf(context)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(GrindRadii.pill),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: Text(
                        text,
                        style: GrindText.body(
                          context,
                          color: selected
                              ? GrindColors.onActionOf(context)
                              : GrindColors.textOf(context),
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: GrindColors.cardOf(context),
        borderRadius: BorderRadius.circular(GrindRadii.pill),
      ),
      child: Row(children: [option('Day', false), option('Week', true)]),
    );
  }
}

class _DateNavigator extends StatelessWidget {
  const _DateNavigator({
    required this.label,
    required this.sublabel,
    required this.week,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
  });

  final String label;
  final String sublabel;
  final bool week;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final style = IconButton.styleFrom(
      backgroundColor: GrindColors.cardOf(context),
      minimumSize: const Size(44, 44),
    );
    return Row(
      children: [
        IconButton(
          tooltip: week ? 'Previous week' : 'Previous day',
          onPressed: onPrevious,
          style: style,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Semantics(
            button: true,
            label: '$label, $sublabel. Choose date',
            onTap: onPick,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: onPick,
                borderRadius: BorderRadius.circular(GrindRadii.md),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: GrindText.sectionTitle(context)
                                  .copyWith(fontSize: 19),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.calendar_month_outlined,
                              size: 17, color: GrindColors.redTextOf(context)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sublabel,
                        textAlign: TextAlign.center,
                        style: GrindText.caption(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: week ? 'Next week' : 'Next day',
          onPressed: onNext,
          style: style,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.weekStart,
    required this.selected,
    required this.today,
    required this.activeDays,
    required this.onSelect,
  });

  final DateTime weekStart;
  final DateTime? selected;
  final DateTime today;
  final Set<DateTime> activeDays;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final duration = GrindLayout.motionDuration(
        context, const Duration(milliseconds: 200));
    return GrindSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Builder(builder: (context) {
              final day = DateTime(
                  weekStart.year, weekStart.month, weekStart.day + i);
              final future = day.isAfter(today);
              final isSelected = selected == day;
              final isToday = day == today;
              final active = activeDays.contains(day);
              final fg = isSelected
                  ? GrindColors.onActionOf(context)
                  : future
                      ? GrindColors.mutedOf(context)
                      : GrindColors.textOf(context);
              return Expanded(
                child: Semantics(
                  button: !future,
                  selected: isSelected,
                  enabled: !future,
                  onTap: future ? null : () => onSelect(day),
                  label:
                      '${dates.formatFullDate(day)}${active ? ', has activity' : ''}',
                  child: ExcludeSemantics(
                    child: InkWell(
                      onTap: future ? null : () => onSelect(day),
                      borderRadius: BorderRadius.circular(GrindRadii.md),
                      child: AnimatedContainer(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? GrindColors.actionOf(context)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(GrindRadii.md),
                          border: isToday && !isSelected
                              ? Border.all(
                                  color: GrindColors.red.withValues(alpha: .6))
                              : null,
                        ),
                        child: Column(
                          children: [
                            Text(
                              const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? fg
                                    : GrindColors.mutedOf(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${day.day}',
                              style: GrindText.metric(context,
                                  size: 16, color: fg),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: active
                                    ? (isSelected
                                        ? GrindColors.onActionOf(context)
                                        : GrindColors.red)
                                    : Colors.transparent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _AreaFilter extends StatelessWidget {
  const _AreaFilter({
    required this.selected,
    required this.counts,
    required this.total,
    required this.onSelected,
  });

  final HistoryArea selected;
  final Map<HistoryArea, int> counts;
  final int total;
  final ValueChanged<HistoryArea> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: (MediaQuery.textScalerOf(context).scale(14) * 1.4 + 16)
          .clamp(48.0, double.infinity),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: HistoryArea.values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final area = HistoryArea.values[index];
          final isSelected = area == selected;
          final count = area == HistoryArea.all ? total : counts[area] ?? 0;
          return Semantics(
            button: true,
            selected: isSelected,
            label: '${area.label}, $count',
            onTap: () => onSelected(area),
            child: ExcludeSemantics(
              child: Material(
                color: isSelected
                    ? GrindColors.actionOf(context)
                    : GrindColors.cardOf(context),
                borderRadius: BorderRadius.circular(GrindRadii.pill),
                child: InkWell(
                  onTap: () => onSelected(area),
                  borderRadius: BorderRadius.circular(GrindRadii.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Icon(area.icon,
                            size: 16,
                            color: isSelected
                                ? GrindColors.onActionOf(context)
                                : area.foreground(context)),
                        const SizedBox(width: 6),
                        Text(
                          area.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? GrindColors.onActionOf(context)
                                : GrindColors.textOf(context),
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: 6),
                          Text(
                            '$count',
                            style: GrindText.mono(context,
                                size: 11,
                                color: isSelected
                                    ? GrindColors.onActionOf(context)
                                        .withValues(alpha: .7)
                                    : GrindColors.mutedOf(context)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PeriodSummary extends StatelessWidget {
  const _PeriodSummary({
    required this.counts,
    required this.total,
    required this.week,
  });

  final Map<HistoryArea, int> counts;
  final int total;
  final bool week;

  @override
  Widget build(BuildContext context) {
    final areas = [
      for (final area in HistoryArea.values)
        if (area != HistoryArea.all && (counts[area] ?? 0) > 0) area,
    ];
    return GrindSurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$total', style: GrindText.metric(context, size: 28)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${total == 1 ? 'activity' : 'activities'} ${week ? 'this week' : 'this day'}',
                  style: GrindText.caption(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(GrindRadii.pill),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  for (final area in areas)
                    Expanded(
                      flex: counts[area]!,
                      child: Container(
                        margin: const EdgeInsetsDirectional.only(end: 2),
                        color: area.accent,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final area in areas)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          color: area.accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text('${area.label} ${counts[area]}',
                        style: GrindText.caption(context)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.date,
    required this.today,
    required this.count,
    required this.first,
  });

  final DateTime date;
  final DateTime today;
  final int count;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final day = DateUtils.dateOnly(date);
    final title = day == today
        ? 'Today'
        : day == DateTime(today.year, today.month, today.day - 1)
            ? 'Yesterday'
            : dates.formatMediumDate(day);
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : 18, bottom: 10),
      child: Semantics(
        header: true,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(title, style: GrindText.sectionTitle(context)),
            Text('$count ${count == 1 ? 'entry' : 'entries'}',
                style: GrindText.mono(context, size: 11)),
          ],
        ),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.last,
    required this.onOpen,
    required this.onShare,
  });

  final _Entry entry;
  final bool last;
  final VoidCallback? onOpen;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final accent = entry.area.accent;
    final foreground = entry.area.foreground(context);
    final time = entry.timed
        ? MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(entry.date),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))
        : 'All day';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline rail: icon node with a connector to the next entry.
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(entry.area.icon, size: 18, color: foreground),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: GrindColors.borderOf(context),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 10),
              child: GrindSurfaceCard(
                onTap: onOpen,
                padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                entry.area.label,
                                style: GrindText.caption(context,
                                        color: foreground)
                                    .copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(time,
                                  style: GrindText.mono(context, size: 10.5)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.title,
                            style: GrindText.body(context, size: 15)
                                .copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            entry.detail,
                            style: GrindText.caption(context),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Send to users',
                      onPressed: onShare,
                      icon: Icon(Icons.send_outlined,
                          size: 19, color: GrindColors.mutedOf(context)),
                    ),
                    if (onOpen != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Icon(Icons.chevron_right_rounded,
                            size: 20, color: GrindColors.mutedOf(context)),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

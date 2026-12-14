import '../services/grind_haptics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/muscle_focus.dart';
import '../data/trained_muscles.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'grindx_widgets.dart';
import 'glass.dart';
import 'turnable_muscle_body.dart';

enum _Period { thisWeek, lastWeek, custom }

class TrainedAreasCard extends StatefulWidget {
  const TrainedAreasCard({
    super.key,
    required this.workouts,
    required this.catalog,
  });

  final List<WorkoutSessionRecord> workouts;
  final List<ExerciseItem> catalog;

  @override
  State<TrainedAreasCard> createState() => _TrainedAreasCardState();
}

class _TrainedAreasCardState extends State<TrainedAreasCard> {
  var _period = _Period.thisWeek;
  DateTimeRange? _custom;

  DateTimeRange get _range {
    if (_period == _Period.custom) return _custom!;
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final offset = _period == _Period.lastWeek ? -7 : 0;
    return DateTimeRange(
      start: DateTime(monday.year, monday.month, monday.day + offset),
      end: DateTime(monday.year, monday.month, monday.day + offset + 6),
    );
  }

  Future<void> _pickRange(DateTimeRange shown) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = widget.workouts.fold<DateTime>(
      DateTime(today.year - 5, 1),
      (date, workout) => workout.completedAt.toLocal().isBefore(date)
          ? DateUtils.dateOnly(workout.completedAt.toLocal())
          : date,
    );
    final rangeForPicker = DateTimeRange(
      start: shown.start,
      end: shown.end.isAfter(today) ? today : shown.end,
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: today,
      initialDateRange: rangeForPicker,
      helpText: 'Select training dates',
      builder: GrindHaptics.confirmedDatePicker,
    );
    if (picked == null ||
        !mounted ||
        (_period == _Period.custom && picked == rangeForPicker)) {
      return;
    }
    GrindHaptics.selection();
    setState(() {
      _custom = picked;
      _period = _Period.custom;
    });
  }

  MuscleRegion? _selected;
  (List<WorkoutSessionRecord>, List<ExerciseItem>, DateTimeRange)? _inputs;
  late TrainedMuscles _training;

  Future<void> _openMuscle(MuscleRegion muscle, DateTimeRange range) async {
    if (_selected != null) return;
    GrindHaptics.selection();
    setState(() => _selected = muscle);
    final detail = _training.details[muscle];
    final exercises = (detail?.exercises.entries.toList() ?? [])
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount == 0 ? a.key.compareTo(b.key) : byCount;
      });
    await showGlassSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final dates = MaterialLocalizations.of(context);
        final last = detail?.lastTrained;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(muscle.label, style: GrindText.pageTitle(context)),
                const SizedBox(height: 8),
                Text(
                  '${dates.formatCompactDate(range.start)} – ${dates.formatCompactDate(range.end)}',
                  style: GrindText.caption(context),
                ),
                const SizedBox(height: 14),
                Text(
                  '${detail?.sets ?? 0} completed working sets',
                  style: GrindText.sectionTitle(context),
                ),
                Text(
                    'Last trained · ${last == null ? 'Never' : dates.formatMediumDate(last)}',
                    style: GrindText.body(context)),
                const SizedBox(height: 16),
                if (exercises.isEmpty)
                  Text('Not trained in this period',
                      style: GrindText.body(context)),
                for (final exercise in exercises)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                        '${exercise.key} · ${exercise.value} ${exercise.value == 1 ? 'set' : 'sets'}',
                        style: GrindText.body(context)),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final inputs = (widget.workouts, widget.catalog, range);
    if (_inputs?.$1 != inputs.$1 ||
        !listEquals(_inputs?.$2, inputs.$2) ||
        _inputs?.$3 != range) {
      _inputs = inputs;
      _training = TrainedMuscles(
        workouts: widget.workouts,
        catalog: widget.catalog,
        start: range.start,
        end: range.end,
      );
    }
    final regions = _training.counts;
    final sessions = _training.sessions;
    final sets = _training.sets;
    final sorted = regions.entries.toList()
      ..sort((a, b) {
        final count = b.value.compareTo(a.value);
        return count == 0 ? a.key.index.compareTo(b.key.index) : count;
      });
    final dates = MaterialLocalizations.of(context);
    final muted = GrindColors.mutedOf(context);
    return GrindSurfaceCard(
      glass: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text('Trained areas',
                      style: GrindText.sectionTitle(context))),
              IconButton(
                tooltip: 'Choose date range',
                onPressed: () => _pickRange(range),
                icon: const Icon(Icons.date_range_outlined),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                  label: const Text('This week'),
                  selected: _period == _Period.thisWeek,
                  onSelected: GrindHaptics.choice(
                      () => setState(() => _period = _Period.thisWeek))),
              ChoiceChip(
                  label: const Text('Last week'),
                  selected: _period == _Period.lastWeek,
                  onSelected: GrindHaptics.choice(
                      () => setState(() => _period = _Period.lastWeek))),
              if (_custom != null)
                ChoiceChip(
                    label: const Text('Custom dates'),
                    selected: _period == _Period.custom,
                    onSelected: GrindHaptics.choice(
                        () => setState(() => _period = _Period.custom))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
              '${dates.formatCompactDate(range.start)} – ${dates.formatCompactDate(range.end)}',
              style: TextStyle(color: muted)),
          const SizedBox(height: 14),
          Center(
            child: TurnableMuscleBody(
              counts: regions,
              liquid: _period == _Period.thisWeek,
              selected: _selected,
              onMuscle: (muscle) => _openMuscle(muscle, range),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            sessions == 0
                ? 'No completed working sets in this period.'
                : '$sessions ${sessions == 1 ? 'workout' : 'workouts'} · $sets working ${sets == 1 ? 'set' : 'sets'}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (sorted.isNotEmpty) ...[
            if (_period == _Period.thisWeek)
              const Text('10 working sets fill a muscle.'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in sorted)
                  _muscleChip(item.key, item.value, range),
              ],
            ),
          ],
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            title: Text('Browse muscles', style: GrindText.body(context)),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final muscle in MuscleRegion.values)
                    _muscleChip(muscle, regions[muscle] ?? 0, range),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _muscleChip(MuscleRegion muscle, int count, DateTimeRange range) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: ActionChip(
          label: Text('${muscle.label} · $count'),
          onPressed: () => _openMuscle(muscle, range),
        ),
      );
}

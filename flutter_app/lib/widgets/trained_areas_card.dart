import 'package:flutter/material.dart';

import '../data/muscle_focus.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'grindx_widgets.dart';
import 'muscle_focus_diagram.dart';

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
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: shown.start,
        end: shown.end.isAfter(today) ? today : shown.end,
      ),
      helpText: 'Select training dates',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _custom = picked;
      _period = _Period.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final end = DateTime(range.end.year, range.end.month, range.end.day + 1);
    final regions = <MuscleRegion, int>{};
    var sessions = 0;
    var sets = 0;
    for (final workout in widget.workouts) {
      final date = workout.completedAt.toLocal();
      if (date.isBefore(range.start) || !date.isBefore(end)) continue;
      var sessionSets = 0;
      for (final exercise in workout.exercises) {
        final count = exercise.sets
            .where(
              (set) => set.completed && set.setType != 'warmup',
            )
            .length;
        if (count == 0) continue;
        sessionSets += count;
        for (final region in MuscleFocus.forExercise(
            widget.catalog, exercise.exerciseName, exercise.muscle)) {
          regions.update(region, (previous) => previous + count,
              ifAbsent: () => count);
        }
      }
      if (sessionSets > 0) {
        sessions++;
        sets += sessionSets;
      }
    }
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
                  onSelected: (_) =>
                      setState(() => _period = _Period.thisWeek)),
              ChoiceChip(
                  label: const Text('Last week'),
                  selected: _period == _Period.lastWeek,
                  onSelected: (_) =>
                      setState(() => _period = _Period.lastWeek)),
              if (_custom != null)
                ChoiceChip(
                    label: const Text('Custom dates'),
                    selected: _period == _Period.custom,
                    onSelected: (_) =>
                        setState(() => _period = _Period.custom)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
              '${dates.formatCompactDate(range.start)} – ${dates.formatCompactDate(range.end)}',
              style: TextStyle(color: muted)),
          const SizedBox(height: 14),
          Center(
              child: SizedBox(
                  width: 240,
                  child: _period == _Period.thisWeek
                      ? LiquidMuscleDiagram(counts: regions)
                      : MuscleFocusDiagram(regions: regions.keys.toSet()))),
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
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 6),
                      child: Text('${item.key.label} · ${item.value}'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

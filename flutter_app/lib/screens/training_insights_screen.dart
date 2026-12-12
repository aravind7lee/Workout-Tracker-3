import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

const _poundsPerKg = 2.20462;

String _muscleGroup(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('chest') || lower.contains('pec')) return 'Chest';
  if (lower.contains('shoulder') || lower.contains('delt')) return 'Shoulders';
  if (lower.contains('back') || RegExp(r'\blats?\b').hasMatch(lower)) {
    return 'Back';
  }
  if (RegExp('arm|bicep|tricep').hasMatch(lower)) return 'Arms';
  if (RegExp('leg|quad|hamstring|calf|glute|calves').hasMatch(lower)) {
    return 'Legs';
  }
  if (RegExp('core|abs|abdominal').hasMatch(lower)) return 'Core';
  return 'Other';
}

Map<String, double> trainingVolume(
  List<WorkoutSessionRecord> workouts,
  DateTime start,
  DateTime end,
) {
  final totals = <String, double>{};
  for (final workout in workouts) {
    if (workout.completedAt.isBefore(start) ||
        !workout.completedAt.isBefore(end)) {
      continue;
    }
    for (final exercise in workout.exercises) {
      var group = _muscleGroup(exercise.muscle);
      if (group == 'Other') group = _muscleGroup(workout.muscle);
      for (final set in exercise.sets) {
        if (!set.completed ||
            !set.weight.isFinite ||
            set.weight <= 0 ||
            set.reps <= 0) {
          continue;
        }
        totals.update(group, (value) => value + set.weight * set.reps,
            ifAbsent: () => set.weight * set.reps);
      }
    }
  }
  return totals;
}

class TrainingVolumeScreen extends StatefulWidget {
  const TrainingVolumeScreen({super.key, this.showMap = true});

  final bool showMap;

  @override
  State<TrainingVolumeScreen> createState() => _TrainingVolumeScreenState();
}

class _TrainingVolumeScreenState extends State<TrainingVolumeScreen> {
  int _days = 7;
  String? _focus;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day + 1);
    final start = DateTime(now.year, now.month, now.day + 1 - _days);
    final totals = trainingVolume(state.workouts, start, end);
    final rows = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = totals.values.fold(0.0, (a, b) => a + b);
    final maxVolume = rows.firstOrNull?.value ?? 1;
    final imperial = state.settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    final format = MaterialLocalizations.of(context);
    String volume(double kg) =>
        '${format.formatDecimal((kg * (imperial ? _poundsPerKg : 1)).round())} $unit';
    return Scaffold(
      appBar: AppBar(title: Text(widget.showMap ? 'Muscle focus' : 'Volume')),
      body: GrindPageContainer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const GrindDataNotice(),
            Wrap(
              spacing: 8,
              children: [
                for (final days in [7, 30, 90])
                  ChoiceChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    label: Text('$days days'),
                    selected: _days == days,
                    onSelected: (_) => setState(() {
                      _days = days;
                      _focus = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (rows.isEmpty && state.isOnline && state.isSyncing)
              const GrindSkeletonState(label: 'Loading training volume')
            else if (rows.isEmpty)
              const GrindEmptyState(
                icon: Icons.monitor_weight_outlined,
                title: 'No lifting volume yet',
                subtitle: 'Complete a weighted set to see your muscle load.',
              )
            else ...[
              GrindSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total volume', style: GrindText.caption(context)),
                    Text(volume(total), style: GrindText.pageTitle(context)),
                    if (widget.showMap) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        image: true,
                        label:
                            'Front and back muscle map. Red marks logged volume.',
                        child: SizedBox(
                          height: 240,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _MuscleMapPainter(
                              totals: totals,
                              peak: maxVolume,
                              focus: _focus,
                              base: GrindColors.mutedOf(context)
                                  .withValues(alpha: .26),
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: Text('FRONT / BACK',
                            style: GrindText.mono(context)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text('Volume by muscle', style: GrindText.pageTitle(context)),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: GrindSurfaceCard(
                    onTap: widget.showMap
                        ? () => setState(
                            () => _focus = _focus == row.key ? null : row.key)
                        : null,
                    child: Semantics(
                      selected: widget.showMap ? _focus == row.key : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                  child: Text(row.key,
                                      style: GrindText.body(context))),
                              Expanded(
                                  child: Text(volume(row.value),
                                      textAlign: TextAlign.end,
                                      style: GrindText.mono(context))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: row.value / total,
                            semanticsLabel: '${row.key} share of volume',
                            color: row.key == (_focus ?? rows.first.key)
                                ? GrindColors.red
                                : GrindColors.mutedOf(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MuscleMapPainter extends CustomPainter {
  const _MuscleMapPainter({
    required this.totals,
    required this.peak,
    required this.focus,
    required this.base,
  });

  final Map<String, double> totals;
  final double peak;
  final String? focus;
  final Color base;

  static const _limbs = <String, List<Rect>>{
    'Shoulders': [Rect.fromLTWH(17, 40, 17, 26), Rect.fromLTWH(66, 40, 17, 26)],
    'Arms': [Rect.fromLTWH(12, 66, 14, 43), Rect.fromLTWH(74, 66, 14, 43)],
    'Legs': [Rect.fromLTWH(29, 109, 19, 72), Rect.fromLTWH(52, 109, 19, 72)],
    'Core': [Rect.fromLTWH(35, 68, 30, 38)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 222, size.height / 186);
    final paint = Paint();
    canvas.save();
    canvas.translate((size.width - 222 * scale) / 2, 0);
    canvas.scale(scale);
    for (final back in [false, true]) {
      final torso = back ? 'Back' : 'Chest';
      canvas.drawOval(const Rect.fromLTWH(38, 3, 24, 29), paint..color = base);
      final parts = {
        ..._limbs,
        torso: [const Rect.fromLTWH(34, 39, 32, 27)],
      };
      for (final part in parts.entries) {
        final share = (totals[part.key] ?? 0) / peak;
        final highlight = share > 0 && (focus == null || focus == part.key);
        paint.color = highlight
            ? GrindColors.red.withValues(alpha: .35 + share * .65)
            : base;
        for (final rect in part.value) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(rect, const Radius.circular(9)), paint);
        }
      }
      canvas.translate(122, 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MuscleMapPainter oldDelegate) =>
      oldDelegate.totals != totals ||
      oldDelegate.focus != focus ||
      oldDelegate.base != base ||
      oldDelegate.peak != peak;
}

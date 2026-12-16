import '../services/grind_haptics.dart';
import 'dart:math' as math;

import 'workout_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/grind_glass_button.dart';
import 'plans_splits_screen.dart';
import 'activity_history_screen.dart';

const _muscles = ['Chest', 'Back', 'Legs', 'Shoulders', 'Core', 'Arms'];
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
    final previous = trainingVolume(state.workouts,
        DateTime(now.year, now.month, now.day + 1 - _days * 2), start);
    final maxVolume = rows.firstOrNull?.value ?? 1;
    final imperial = state.settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    final format = MaterialLocalizations.of(context);
    String volume(double kg) =>
        '${format.formatDecimal((kg * (imperial ? _poundsPerKg : 1)).round())} $unit';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.showMap ? 'Muscle focus' : 'Volume'),
        actions: [
          if (rows.isNotEmpty)
            SendToUsersButton(
              summary: 'Training volume · last $_days days\n'
                  'Total ${volume(total)}\n'
                  '${rows.map((r) => '${r.key}: ${volume(r.value)}').join('\n')}',
            ),
          const HistoryCalendarButton(area: HistoryArea.workout),
        ],
      ),
      bottomNavigationBar: widget.showMap
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: SizedBox(
                    width: double.infinity,
                    child: GrindGlassButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const PlansSplitsScreen()),
                      ),
                      label: const Text('Open workout plans'),
                    ),
                  ),
                ),
              ),
            )
          : null,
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
                    onSelected: GrindHaptics.choice(() => setState(() {
                          _days = days;
                          _focus = null;
                        })),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (widget.showMap) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF181615),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Load map',
                          style: GrindText.pageTitle(context,
                              color: Colors.white)),
                      Text(
                          rows.isEmpty
                              ? 'No lifting volume yet'
                              : _focus == null
                                  ? '${volume(total)} total volume'
                                  : '$_focus · ${volume(totals[_focus] ?? 0)}',
                          style: GrindText.caption(context,
                              color: Colors.white70)),
                      const SizedBox(height: 12),
                      Semantics(
                        image: true,
                        label:
                            'Front and back muscle map. Brighter red indicates higher logged volume.',
                        child: SizedBox(
                          height: 264,
                          child: CustomPaint(
                            painter: _MuscleMapPainter(totals, maxVolume,
                                focus: _focus),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Text('FRONT',
                              style: GrindText.mono(context,
                                  color: Colors.white70)),
                          Text('BACK',
                              style: GrindText.mono(context,
                                  color: Colors.white70)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text('Trained areas', style: GrindText.pageTitle(context)),
              const SizedBox(height: 8),
              LayoutBuilder(builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(14);
                final columns = constraints.maxWidth >= 640
                    ? 3
                    : textScale > 22
                        ? 1
                        : 2;
                final width =
                    (constraints.maxWidth - (columns - 1) * 8) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final group in _muscles)
                      SizedBox(
                        width: width,
                        child: Semantics(
                          selected: _focus == group,
                          child: GrindSurfaceCard(
                            accentBorderColor:
                                _focus == group ? GrindColors.red : null,
                            backgroundColor: _focus == group
                                ? Color.alphaBlend(
                                    GrindColors.red.withValues(alpha: .10),
                                    GrindColors.cardOf(context))
                                : null,
                            onTap: () => GrindHaptics.select(
                                _focus,
                                _focus == group ? null : group,
                                (next) => setState(() => _focus = next)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(
                                    child: Text(group,
                                        style: GrindText.body(context)),
                                  ),
                                  AnimatedOpacity(
                                    opacity: _focus == group ? 1 : 0,
                                    duration: const Duration(milliseconds: 160),
                                    child: const Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                        color: GrindColors.red),
                                  ),
                                ]),
                                SizedBox(
                                  height: 82,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _MuscleMapPainter(
                                        totals, maxVolume,
                                        focus: group,
                                        single: true,
                                        highlight: _focus == group),
                                  ),
                                ),
                                Text(volume(totals[group] ?? 0),
                                    style: GrindText.mono(context)),
                                Text(
                                  previous[group] == null
                                      ? (totals[group] == null
                                          ? 'No logged volume'
                                          : 'New this period')
                                      : '${(totals[group] ?? 0) >= previous[group]! ? '+' : '−'}${volume(((totals[group] ?? 0) - previous[group]!).abs())} vs prior',
                                  style: GrindText.caption(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }),
            ],
            if (rows.isEmpty && state.isOnline && state.isSyncing)
              const GrindSkeletonState(
                  label: 'Loading training volume',
                  layout: GrindSkeletonLayout.volume)
            else if (rows.isEmpty && !widget.showMap)
              GrindEmptyState(
                icon: Icons.monitor_weight_outlined,
                title: 'No lifting volume yet',
                subtitle: 'Complete a weighted set to see your muscle load.',
                actionLabel: 'Start a workout',
                onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const WorkoutSessionScreen())),
              )
            else if (rows.isNotEmpty) ...[
              if (!widget.showMap)
                GrindSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total volume', style: GrindText.caption(context)),
                      Text(volume(total), style: GrindText.pageTitle(context)),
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
                        ? () => GrindHaptics.select(
                            _focus,
                            _focus == row.key ? null : row.key,
                            (next) => setState(() => _focus = next))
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
  const _MuscleMapPainter(this.totals, this.peak,
      {this.focus, this.single = false, this.highlight = false});

  final Map<String, double> totals;
  final double peak;
  final String? focus;
  final bool single;
  final bool highlight;

  static Path _contour(
    (double, double) start,
    List<(double, double, double, double, double, double)> curves,
  ) {
    final path = Path()..moveTo(start.$1, start.$2);
    for (final (x1, y1, x2, y2, x, y) in curves) {
      path.cubicTo(x1, y1, x2, y2, x, y);
    }
    return path..close();
  }

  static final _frame = _contour((
    50,
    4
  ), [
    (40, 4, 37, 11, 39, 22),
    (39, 29, 41, 34, 39, 38),
    (35, 42, 29, 44, 22, 45),
    (12, 47, 10, 60, 8, 74),
    (7, 85, 4, 95, 4, 105),
    (2, 111, 0, 119, 3, 125),
    (6, 128, 11, 123, 12, 118),
    (17, 107, 19, 96, 22, 85),
    (25, 80, 27, 73, 28, 69),
    (29, 83, 31, 92, 27, 108),
    (23, 121, 24, 138, 28, 151),
    (29, 157, 25, 164, 27, 174),
    (29, 184, 31, 195, 28, 203),
    (26, 208, 33, 209, 40, 208),
    (45, 207, 44, 204, 43, 199),
    (44, 187, 45, 177, 44, 168),
    (42, 161, 46, 152, 46, 143),
    (47, 132, 49, 125, 50, 120),
    (51, 125, 53, 132, 54, 143),
    (54, 152, 58, 161, 56, 168),
    (55, 177, 56, 187, 57, 199),
    (56, 204, 55, 207, 60, 208),
    (67, 209, 74, 208, 72, 203),
    (69, 195, 71, 184, 73, 174),
    (75, 164, 71, 157, 72, 151),
    (76, 138, 77, 121, 73, 108),
    (69, 92, 71, 83, 72, 69),
    (73, 73, 75, 80, 78, 85),
    (81, 96, 83, 107, 88, 118),
    (89, 123, 94, 128, 97, 125),
    (100, 119, 98, 111, 96, 105),
    (96, 95, 93, 85, 92, 74),
    (90, 60, 88, 47, 78, 45),
    (71, 44, 65, 42, 61, 38),
    (59, 34, 61, 29, 61, 22),
    (63, 11, 60, 4, 50, 4),
  ]);

  static final _shared = <String, List<Path>>{
    'Shoulders': [
      _contour((
        25,
        47
      ), [
        (15, 47, 12, 56, 12, 64),
        (19, 64, 23, 59, 28, 54),
        (29, 50, 29, 48, 25, 47),
      ])
    ],
    'Arms': [
      _contour((
        24,
        63
      ), [
        (17, 64, 14, 67, 14, 74),
        (13, 79, 13, 82, 14, 84),
        (19, 81, 23, 75, 24, 63),
      ]),
      _contour((
        17,
        84
      ), [
        (12, 85, 9, 92, 9, 99),
        (8, 105, 7, 112, 8, 114),
        (13, 110, 16, 98, 17, 84),
      ]),
    ],
    'Legs': [
      _contour((
        32,
        112
      ), [
        (25, 120, 26, 135, 31, 148),
        (36, 150, 39, 145, 38, 135),
        (37, 126, 34, 119, 32, 112),
      ]),
      _contour((
        43,
        120
      ), [
        (45, 127, 45, 139, 41, 149),
        (37, 153, 37, 144, 39, 135),
        (41, 128, 40, 124, 43, 120),
      ]),
      _contour((
        32,
        158
      ), [
        (27, 167, 31, 181, 35, 188),
        (40, 181, 42, 167, 38, 159),
        (36, 156, 34, 156, 32, 158),
      ]),
    ],
  };

  static final _front = <String, List<Path>>{
    'Chest': [
      _contour((
        48,
        53
      ), [
        (41, 49, 34, 48, 29, 53),
        (25, 59, 24, 66, 29, 70),
        (36, 74, 44, 72, 48, 67),
        (49, 62, 49, 56, 48, 53),
      ])
    ],
    'Core': [
      for (var y = 74.0; y <= 98; y += 8)
        Path()
          ..addRRect(
              RRect.fromLTRBR(39, y, 48, y + 6, const Radius.circular(2))),
      _contour((
        30,
        74
      ), [
        (28, 81, 31, 94, 36, 102),
        (38, 93, 36, 84, 35, 77),
        (33, 76, 31, 75, 30, 74),
      ]),
    ],
  };

  static final _back = <String, List<Path>>{
    'Back': [
      _contour((
        48,
        43
      ), [
        (42, 42, 39, 46, 33, 48),
        (34, 54, 43, 56, 47, 65),
        (49, 60, 49, 50, 48, 43),
      ]),
      _contour((
        30,
        56
      ), [
        (23, 63, 25, 73, 32, 80),
        (36, 85, 38, 91, 40, 93),
        (43, 89, 44, 80, 46, 72),
        (42, 64, 34, 63, 30, 56),
      ]),
      _contour((
        47,
        77
      ), [
        (45, 83, 44, 93, 42, 103),
        (43, 107, 46, 108, 48, 106),
        (48, 96, 49, 85, 47, 77),
      ]),
    ],
    'Legs': [
      ..._shared['Legs']!,
      _contour((
        47,
        108
      ), [
        (43, 103, 36, 101, 32, 105),
        (28, 110, 29, 116, 34, 119),
        (39, 121, 44, 116, 47, 108),
      ]),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final naturalWidth = single ? 100.0 : 228.0;
    final scale = math.min(size.width / naturalWidth, size.height / 211);
    canvas.save();
    canvas.translate((size.width - naturalWidth * scale) / 2,
        (size.height - 211 * scale) / 2);
    canvas.scale(scale);
    final paint = Paint();
    for (final back in single ? [focus == 'Back'] : [false, true]) {
      canvas.drawPath(_frame, paint..color = const Color(0xFF24211F));
      canvas.drawPath(
          _frame,
          paint
            ..color = const Color(0xFF79716A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .85);
      paint.style = PaintingStyle.fill;
      final muscles = {..._shared, ...(back ? _back : _front)};
      for (final entry in muscles.entries) {
        final share = ((totals[entry.key] ?? 0) / peak).clamp(0.0, 1.0);
        final picked = focus == entry.key && (!single || highlight);
        // A picked muscle is always red; brighter with more logged volume.
        final fill = picked
            ? Color.lerp(const Color(0xFFE5392B), const Color(0xFFFF6A50),
                math.sqrt(share))!
            : focus == entry.key && single
                ? const Color(0xFF8C5148)
                : focus == null && share > 0
                    ? Color.lerp(const Color(0xFF733125),
                        const Color(0xFFFF573F), math.sqrt(share))!
                    : focus == null
                        ? const Color(0xFF55504B)
                        : const Color(0xFF383431);
        for (final mirrored in [false, true]) {
          canvas.save();
          if (mirrored) {
            canvas.translate(100, 0);
            canvas.scale(-1, 1);
          }
          for (final path in entry.value) {
            canvas.drawPath(path, paint..color = fill);
            canvas.drawPath(
                path,
                paint
                  ..color = const Color(0xFF171513)
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = .8);
            paint.style = PaintingStyle.fill;
          }
          canvas.restore();
        }
      }
      canvas.translate(128, 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MuscleMapPainter oldDelegate) =>
      oldDelegate.totals != totals ||
      oldDelegate.peak != peak ||
      oldDelegate.focus != focus ||
      oldDelegate.single != single ||
      oldDelegate.highlight != highlight;
}

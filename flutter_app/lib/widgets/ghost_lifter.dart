import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'workout_motion_visibility.dart';

ExerciseSetLog? ghostSetAt(List<ExerciseSetLog> history, int workingIndex) {
  if (workingIndex < 0) return null;
  return history
      .where((set) => set.completed && set.setType != 'warmup')
      .skip(workingIndex)
      .firstOrNull;
}

class GhostLifter extends StatefulWidget {
  const GhostLifter({
    super.key,
    required this.previous,
    required this.weight,
    required this.reps,
    required this.completed,
    required this.imperial,
    required this.active,
    required this.shattered,
    this.playing = true,
  });

  static const repTime = Duration(milliseconds: 1050);

  final ExerciseSetLog previous;
  final double weight;
  final int reps;
  final bool completed, imperial, active, shattered, playing;

  @override
  State<GhostLifter> createState() => _GhostLifterState();
}

class _GhostLifterState extends State<GhostLifter>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        WorkoutMotionVisibility<GhostLifter> {
  late final _motion = AnimationController(vsync: this, value: 1);
  bool _reduce = false;
  bool _breaking = false;

  int get _reps => math.max(0, widget.previous.reps);

  @override
  void initState() {
    super.initState();
    if (widget.active && !widget.shattered) _motion.value = 0;
  }

  @override
  void didChangeDependencies() {
    _reduce = MediaQuery.disableAnimationsOf(context);
    super.didChangeDependencies();
    if (_reduce) _motion.value = 1;
    workoutMotionVisibilityChanged();
  }

  @override
  void didUpdateWidget(GhostLifter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.shattered && widget.shattered) {
      _breaking = oldWidget.active && workoutMotionVisible && !_reduce;
      _motion.value = _breaking ? 0 : 1;
    } else if (!oldWidget.active && widget.active && !widget.shattered) {
      _motion.value = _reduce ? 1 : 0;
    } else if (oldWidget.active && !widget.active && !_breaking) {
      _motion.value = 1;
    }
    workoutMotionVisibilityChanged();
    checkWorkoutMotionViewport();
  }

  @override
  void workoutMotionVisibilityChanged() {
    if (!workoutMotionVisible || _reduce || !widget.playing) {
      if (_breaking) _motion.value = 1;
      _motion.stop();
      return;
    }
    if (_motion.isAnimating || _motion.isCompleted) return;
    if (_breaking) {
      _motion.duration = const Duration(milliseconds: 460);
    } else if (widget.active && !widget.shattered && _reps > 0) {
      _motion.duration = GhostLifter.repTime * _reps;
    } else {
      return;
    }
    _motion.forward();
  }

  void _replay() {
    if (_reduce) return;
    _motion.value = 0;
    workoutMotionVisibilityChanged();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final delta = widget.weight * widget.reps -
        widget.previous.weight * widget.previous.reps;
    final won = widget.completed && delta > 0;
    final imperial = widget.imperial;
    final unit = imperial ? 'lb' : 'kg';
    final previousWeight = (widget.previous.weight * (imperial ? 2.20462 : 1))
        .toStringAsFixed(1)
        .replaceFirst(RegExp(r'\.0$'), '');
    final accent = GrindColors.redTextOf(context);
    final neutral = GrindColors.mutedOf(context);
    final status = won
        ? 'Ghost beaten'
        : delta > 0
            ? 'Ahead'
            : delta < 0
                ? 'Behind'
                : 'Even';
    final canReplay =
        widget.active && widget.playing && !widget.shattered && !_reduce;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          final progress = _reduce ? 1.0 : _motion.value;
          final count = widget.shattered ? _reps : (progress * _reps).floor();
          final title = 'Ghost · $previousWeight $unit × $_reps';
          final repLabel = 'Rep $count of $_reps';
          return Semantics(
            button: canReplay,
            label: '$title. $status. $repLabel. Estimated tempo.',
            onTap: canReplay ? _replay : null,
            hint: canReplay ? 'Replay ghost set' : null,
            excludeSemantics: true,
            child: InkWell(
              excludeFromSemantics: true,
              onTap: canReplay ? _replay : null,
              borderRadius: BorderRadius.circular(12),
              child: Ink(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: GrindColors.cardElevatedOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      children: [
                        Text(title, style: GrindText.mono(context, size: 11)),
                        Text(status,
                            style: GrindText.mono(context,
                                size: 11, color: won ? accent : neutral)),
                      ],
                    ),
                    if (!widget.shattered || progress < 1)
                      CustomPaint(
                        key: const ValueKey('ghost-barbell'),
                        size: const Size(0, 46),
                        painter: _GhostBarbell(
                          travel: widget.shattered
                              ? 0
                              : math.sin(math.pi * ((progress * _reps) % 1)),
                          fracture: widget.shattered ? progress : 0,
                          ink: neutral,
                          edge: GrindColors.textOf(context),
                        ),
                      ),
                    if (widget.active)
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        children: [
                          Text('$repLabel · Estimated tempo',
                              style:
                                  GrindText.caption(context, color: neutral)),
                          if (canReplay)
                            Icon(Icons.replay_rounded,
                                size: 16, color: neutral),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GhostBarbell extends CustomPainter {
  const _GhostBarbell(
      {required this.travel,
      required this.fracture,
      required this.ink,
      required this.edge});

  final double travel, fracture;
  final Color ink, edge;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = size.center(Offset(0, (0.5 - travel) * 18));
    final width = math.min(150.0, size.width - 28);
    if (width <= 0) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final phase = Curves.easeOut.transform(fracture);
    final fill = Paint()..color = ink.withValues(alpha: .48 * (1 - phase));
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = edge.withValues(alpha: .65 * (1 - phase));
    void piece(double x, double y, double w, double h, int index) {
      canvas.save();
      canvas.translate(origin.dx + x + (index - 4) * phase * 7,
          origin.dy + y + (index.isEven ? -1 : 1) * phase * 21);
      canvas.rotate((index - 4) * phase * .24);
      final shape = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        const Radius.circular(2),
      );
      canvas.drawRRect(shape, fill);
      canvas.drawRRect(shape, outline);
      canvas.restore();
    }

    if (phase == 0) {
      piece(0, 0, width, 5, 4);
    } else {
      for (var i = 0; i < 5; i++) {
        piece((i - 2) * width / 5, 0, width / 5, 5, i + 2);
      }
    }
    for (final side in [-1, 1]) {
      piece(side * width * .34, 0, 8, 24, side == -1 ? 1 : 7);
      piece(side * width * .42, 0, 7, 18, side == -1 ? 0 : 8);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GhostBarbell oldDelegate) =>
      oldDelegate.travel != travel ||
      oldDelegate.fracture != fracture ||
      oldDelegate.ink != ink ||
      oldDelegate.edge != edge;
}

import 'dart:math' as math;

import 'workout_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/grind_haptics.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/workout_motion_visibility.dart';

List<PersonalRecord> forgedRecords(
  Iterable<WorkoutSessionRecord> workouts,
  Iterable<PersonalRecord> existing,
) {
  final best = <String, PersonalRecord>{};
  final rack = <(String, double, int), PersonalRecord>{};
  final ordered = workouts.toList()
    ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
  for (final workout in ordered) {
    final sessionBest = <String, PersonalRecord>{};
    for (final lift in workout.exercises) {
      final key = lift.exerciseName.trim().toLowerCase();
      for (final set in lift.sets) {
        if (!set.completed ||
            set.setType == 'warmup' ||
            set.weight <= 0 ||
            set.reps <= 0) {
          continue;
        }
        final previous = sessionBest[key] ?? best[key];
        if (previous != null &&
            (set.weight < previous.maxWeight ||
                (set.weight == previous.maxWeight &&
                    set.reps <= previous.maxReps))) {
          continue;
        }
        sessionBest[key] = PersonalRecord(
            exerciseName: lift.exerciseName,
            maxWeight: set.weight,
            maxReps: set.reps,
            achievedAt: workout.completedAt);
      }
    }
    best.addAll(sessionBest);
    for (final item in sessionBest.entries) {
      rack[(item.key, item.value.maxWeight, item.value.maxReps)] = item.value;
    }
  }
  for (final record in existing) {
    rack.putIfAbsent((
      record.exerciseName.trim().toLowerCase(),
      record.maxWeight,
      record.maxReps
    ), () => record);
  }
  return rack.values.toList()
    ..sort((a, b) => b.achievedAt.compareTo(a.achievedAt));
}

class IronForgeScreen extends StatelessWidget {
  const IronForgeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final records = forgedRecords(state.workouts, state.personalRecords.values);
    final imperial = state.settings.units == 'imperial';
    return Scaffold(
      appBar: AppBar(title: const Text('Iron Forge')),
      body: GrindPageContainer(
        child: records.isEmpty
            ? Center(
                child: GrindEmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'The rack is empty',
                subtitle: 'Save a personal record to earn your first plate.',
                actionLabel: 'Start a workout',
                onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const WorkoutSessionScreen())),
              ))
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 235,
                  mainAxisExtent: 260,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: records.length,
                itemBuilder: (context, index) {
                  final record = records[index];
                  return GrindSurfaceCard(
                    onTap: () =>
                        showForging(context, record, imperial: imperial),
                    child: Column(
                      children: [
                        Expanded(
                            child: Center(
                                child: ForgedPlate(
                          record: record,
                          imperial: imperial,
                          progress: 1,
                        ))),
                        const SizedBox(height: 4),
                        Text(record.exerciseName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GrindText.sectionTitle(context)),
                        Text('${record.maxReps} reps',
                            style: GrindText.caption(context)),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

Future<void> showForging(BuildContext context, PersonalRecord record,
        {required bool imperial}) =>
    showDialog<void>(
        context: context,
        animationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (_) => _ForgeDialog(record: record, imperial: imperial));

class _ForgeDialog extends StatelessWidget {
  const _ForgeDialog({required this.record, required this.imperial});
  final PersonalRecord record;
  final bool imperial;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(record.exerciseName),
        scrollable: true,
        content: ForgeSequence(record: record, imperial: imperial),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done')),
        ],
      );
}

class ForgeSequence extends StatefulWidget {
  const ForgeSequence(
      {super.key,
      required this.record,
      required this.imperial,
      this.foreground});

  static const impact = .78;
  final PersonalRecord record;
  final bool imperial;
  final Color? foreground;

  @override
  State<ForgeSequence> createState() => _ForgeSequenceState();
}

class _ForgeSequenceState extends State<ForgeSequence>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        WorkoutMotionVisibility<ForgeSequence> {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..addListener(_stamp);
  bool _impacted = false;

  @override
  void didChangeDependencies() {
    if (MediaQuery.disableAnimationsOf(context)) _skip();
    super.didChangeDependencies();
  }

  @override
  void workoutMotionVisibilityChanged() {
    if (!workoutMotionVisible) {
      _progress.stop();
    } else if (!_progress.isCompleted && !_progress.isAnimating) {
      _progress.forward();
    }
  }

  void _stamp() {
    if (!_impacted && _progress.value >= ForgeSequence.impact) {
      _impacted = true;
      GrindHaptics.heavy();
    }
  }

  void _skip() {
    _impacted = true;
    _progress.value = 1;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _progress,
        builder: (context, _) {
          final value = _progress.value;
          final stage = value < .42
              ? 'Pouring'
              : value < ForgeSequence.impact
                  ? 'Cooling'
                  : value < .94
                      ? 'Stamping'
                      : 'Plate forged';
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                  dimension: 152,
                  child: ForgedPlate(
                    record: widget.record,
                    imperial: widget.imperial,
                    progress: value,
                  )),
              Text(stage,
                  style: GrindText.caption(context, color: widget.foreground)),
              SizedBox(
                  height: 48,
                  child: value == 1
                      ? null
                      : TextButton(
                          onPressed: _skip,
                          style: TextButton.styleFrom(
                              foregroundColor: widget.foreground),
                          child: const Text('Skip animation'),
                        )),
            ],
          );
        },
      );
}

class ForgedPlate extends StatelessWidget {
  const ForgedPlate(
      {super.key,
      required this.record,
      required this.imperial,
      required this.progress});

  final PersonalRecord record;
  final bool imperial;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final shown = (record.maxWeight * (imperial ? 2.20462 : 1))
        .toStringAsFixed(1)
        .replaceFirst(RegExp(r'\.0$'), '');
    final unit = imperial ? 'lb' : 'kg';
    return AspectRatio(
      aspectRatio: 1,
      child: Semantics(
        image: true,
        label: 'Forged plate, $shown $unit',
        excludeSemantics: true,
        child: CustomPaint(
          painter: _ForgePainter(progress),
          foregroundPainter: _ForgeStamp(progress),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Opacity(
                opacity: progress >= ForgeSequence.impact ? 1 : 0,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$shown $unit',
                      style: const TextStyle(
                        fontSize: 25,
                        color: Color(0xffe0d8cf),
                        fontWeight: FontWeight.w900,
                        shadows: [
                          Shadow(color: Colors.black, offset: Offset(0, -1)),
                          Shadow(
                              color: Color(0xff746a63), offset: Offset(0, 1)),
                        ],
                      )),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgePainter extends CustomPainter {
  const _ForgePainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final shock = ((progress - ForgeSequence.impact) / .14).clamp(0.0, 1.0);
    final hit = progress < ForgeSequence.impact
        ? 0.0
        : math.sin(shock * math.pi * 3) * (1 - shock);
    final center = size.center(Offset(0, hit * 5));
    final radius = size.shortestSide * .43;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final fill = (progress / .46).clamp(0.0, 1.0);
    final cool = ((progress - .45) / .36).clamp(0.0, 1.0);
    canvas.drawCircle(
        center, radius + 2, Paint()..color = const Color(0xff383330));
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xff191716));
    canvas.save();
    canvas.clipPath(Path()..addOval(bounds));
    final top = bounds.bottom - bounds.height * fill;
    final liquid = Path()..moveTo(bounds.left, top);
    for (var i = 1; i <= 20; i++) {
      liquid.lineTo(bounds.left + bounds.width * i / 20,
          top + math.sin(i / 3 + progress * 18) * 4 * (1 - fill));
    }
    liquid.lineTo(bounds.right, bounds.bottom);
    liquid.lineTo(bounds.left, bounds.bottom);
    liquid.close();
    canvas.drawPath(
        liquid,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(GrindColors.redBright, const Color(0xff605650), cool)!,
              Color.lerp(GrindColors.redDark, const Color(0xff22201f), cool)!,
            ],
          ).createShader(bounds));
    canvas.restore();
    if (progress < .45) {
      canvas.drawLine(
          Offset(center.dx - radius * .30, 0),
          Offset(center.dx - radius * .15, top),
          Paint()
            ..color = GrindColors.redBright
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round);
    }
    canvas.drawCircle(
        center,
        radius * .77,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: .22));
    canvas.drawCircle(center.translate(0, -radius * .38), radius * .11,
        Paint()..color = const Color(0xff171514));
  }

  @override
  bool shouldRepaint(_ForgePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _ForgeStamp extends CustomPainter {
  const _ForgeStamp(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final shock = ((progress - ForgeSequence.impact) / .14).clamp(0.0, 1.0);
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .43;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (progress >= .58 && progress < .95) {
      final descend =
          const Interval(.67, ForgeSequence.impact, curve: Curves.easeIn)
              .transform(progress);
      final retract =
          const Interval(.80, .95, curve: Curves.easeOut).transform(progress);
      final contact = center.dy + 23;
      final y = contact - size.height * .65 * (1 - descend + retract);
      final ram = Rect.fromCenter(
          center: Offset(center.dx, y - 14), width: radius * 1.64, height: 28);
      canvas.drawRect(
          Rect.fromLTWH(center.dx - 7, 0, 14, math.max(0, ram.top + 3)),
          Paint()..color = const Color(0xff6d635d));
      canvas.drawRRect(
          RRect.fromRectAndRadius(ram, const Radius.circular(4)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff9a9189), Color(0xff302c2a), Color(0xffc6b9aa)],
            ).createShader(ram));
    }
    if (shock > 0 && shock < 1) {
      for (var i = 0; i < 9; i++) {
        final angle = i * math.pi * 2 / 9;
        final direction = Offset(math.cos(angle), math.sin(angle));
        final start = center + direction * (radius * (.67 + shock * .58));
        canvas.drawLine(
            start,
            start + direction * (7 * (1 - shock)),
            Paint()
              ..strokeWidth = 2
              ..color = GrindColors.redBright.withValues(alpha: 1 - shock));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ForgeStamp oldDelegate) =>
      oldDelegate.progress != progress;
}

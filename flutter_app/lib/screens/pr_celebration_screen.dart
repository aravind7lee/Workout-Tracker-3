import 'chats_community_screen.dart';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

String _fmt(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

String _plate(double v) => v == v.roundToDouble()
    ? v.round().toString()
    : v.toString().replaceAll(RegExp(r'0+$'), '');

/// ROOK "New personal record" moment: red plate medallion, confetti, the
/// lift in huge type, the improvement over the last PR and the loaded bar.
class PrCelebrationScreen extends StatefulWidget {
  const PrCelebrationScreen({
    super.key,
    required this.record,
    this.previousWeight,
    this.extraRecords = 0,
  });

  final PersonalRecord record;

  /// Previous best in kg, if the lift had one.
  final double? previousWeight;

  /// Other PRs set in the same session, shown as a footnote.
  final int extraRecords;

  @override
  State<PrCelebrationScreen> createState() => _PrCelebrationScreenState();
}

class _PrCelebrationScreenState extends State<PrCelebrationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _sharing = false;
  bool _shared = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _burst.value = 1;
      } else {
        _burst.forward();
      }
    });
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  Future<void> _share(String text) async {
    if (_sharing || _shared) return;
    setState(() => _sharing = true);
    final state = context.read<AppState>();
    try {
      await state.createCommunityPost(text, 'PRs');
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _shared = true;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(state.isCloudUser && state.isOnline
              ? 'PR shared to Community'
              : 'PR saved offline and queued for Community'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sharing = false);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Could not share PR: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final imperial = context.read<AppState>().settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    double conv(double kg) => imperial ? kg * 2.20462 : kg;
    final r = widget.record;
    final weight = conv(r.maxWeight).roundToDouble() == conv(r.maxWeight)
        ? conv(r.maxWeight)
        : double.parse(conv(r.maxWeight).toStringAsFixed(1));
    final prev = widget.previousWeight;
    final delta = prev == null ? null : conv(r.maxWeight) - conv(prev);
    final plates = GrindBarbell.platesPerSide(weight, isImperial: imperial);
    const dim = Color(0xB3FFFFFF);

    final improvement = delta == null
        ? 'First logged record for this lift'
        : delta > 0
            ? '+${_fmt(delta)} $unit over your last PR'
            : 'More reps at ${_fmt(weight)} $unit than ever';

    return Material(
      color: Colors.black,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, 1.1),
            radius: 1.3,
            colors: [
              Color(0xFFF0603F),
              Color(0xFFC4301F),
              Color(0xFF4A0E07),
              Colors.black
            ],
            stops: [0, 0.3, 0.66, 0.95],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _burst,
                builder: (context, _) => CustomPaint(
                  painter: _ConfettiPainter(_burst.value),
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight - 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            tooltip: 'Close',
                            onPressed: () => Navigator.of(context).pop(),
                            style: IconButton.styleFrom(
                                backgroundColor: Colors.black),
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 20),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Center(
                          child: ScaleTransition(
                            scale: CurvedAnimation(
                              parent: _burst,
                              curve: const Interval(0, 0.45,
                                  curve: Curves.easeOutBack),
                            ),
                            child: _PrPlate(value: _fmt(weight)),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('NEW PERSONAL RECORD',
                            textAlign: TextAlign.center,
                            style: GrindText.mono(context,
                                size: 11, color: dim)),
                        const SizedBox(height: 8),
                        Text(r.exerciseName,
                            textAlign: TextAlign.center,
                            style: GrindText.sectionTitle(context,
                                color: Colors.white)),
                        Semantics(
                          label: '${_fmt(weight)} $unit for ${r.maxReps} reps',
                          excludeSemantics: true,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  child: Text(
                                    _fmt(weight),
                                    style: GrindText.metric(context,
                                            size: 96, color: Colors.white)
                                        .copyWith(height: 1.05),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(unit,
                                  style: GrindText.sectionTitle(context,
                                      color: Colors.white)),
                            ],
                          ),
                        ),
                        Text('× ${r.maxReps} reps',
                            textAlign: TextAlign.center,
                            style: GrindText.mono(context,
                                size: 12, color: dim)),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                                delta != null && delta > 0
                                    ? Icons.arrow_upward_rounded
                                    : Icons.auto_awesome_rounded,
                                color: Colors.white,
                                size: 16),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(improvement,
                                  style: GrindText.caption(context,
                                      color: Colors.white)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(GrindRadii.panel),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: Container(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 14, 14),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius:
                                    BorderRadius.circular(GrindRadii.panel),
                                border: Border.all(
                                    color:
                                        Colors.white.withValues(alpha: 0.22)),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Text(_fmt(weight),
                                          style: GrindText.metric(context,
                                              size: 20, color: Colors.white)),
                                      const SizedBox(width: 4),
                                      Text(unit.toUpperCase(),
                                          style: GrindText.mono(context,
                                              size: 9.5, color: dim)),
                                      const Spacer(),
                                      Flexible(
                                        child: Text(
                                          plates.isEmpty
                                              ? 'EMPTY BAR'
                                              : '${plates.map(_plate).join(' + ')} PER SIDE',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GrindText.mono(context,
                                              size: 10,
                                              color: const Color(0xFFFFB3A6)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  GrindBarbell(
                                    weight: weight,
                                    isImperial: imperial,
                                    height: 44,
                                    barColor:
                                        Colors.white.withValues(alpha: 0.7),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (widget.extraRecords > 0) ...[
                          const SizedBox(height: 10),
                          Text(
                            '+${widget.extraRecords} more PR${widget.extraRecords == 1 ? '' : 's'} this session',
                            textAlign: TextAlign.center,
                            style: GrindText.mono(context,
                                size: 10.5, color: dim),
                          ),
                        ],
                        const SizedBox(height: 28),
                        FilledButton.icon(
                          onPressed: (_sharing || _shared)
                              ? null
                              : () => _share(
                                  'New PR on GRIND-X: ${r.exerciseName} ${_fmt(weight)} $unit × ${r.maxReps}${delta != null && delta > 0 ? ' (+${_fmt(delta)} $unit)' : ''}'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            disabledBackgroundColor:
                                Colors.white.withValues(alpha: 0.3),
                            disabledForegroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(54),
                          ),
                          icon: _sharing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Icon(
                                  _shared
                                      ? Icons.check_rounded
                                      : Icons.ios_share_rounded,
                                  size: 18),
                          label: Text(_shared ? 'PR shared' : 'Share PR'),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: Colors.white),
                          onPressed: () => openShareToUsers(context, 'New PR on GrindX: ${r.exerciseName} ${_fmt(weight)} $unit × ${r.maxReps}'),
                          icon: const Icon(Icons.send_outlined),
                          label: const Text('Send to users'),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('Continue'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrPlate extends StatelessWidget {
  const _PrPlate({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 136,
      height: 136,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [Color(0xFFE5482F), Color(0xFFB3261C)],
        ),
        boxShadow: [
          BoxShadow(
            color: GrindColors.red.withValues(alpha: 0.6),
            blurRadius: 40,
            spreadRadius: 4,
          ),
        ],
      ),
      child: CustomPaint(
        painter: _PlateRingsPainter(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('PR',
                style: GrindText.mono(context,
                    size: 11, color: Colors.white, weight: FontWeight.w800)),
            const SizedBox(height: 6),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
            const SizedBox(height: 6),
            Text(value,
                style: GrindText.mono(context,
                    size: 12, color: Colors.white, weight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _PlateRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.28);
    for (final f in [0.84, 0.62, 0.42]) {
      canvas.drawCircle(c, size.width / 2 * f, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;
  static final _pieces = List.generate(26, (i) {
    final r = math.Random(i * 7919);
    return (
      x: r.nextDouble(),
      y: r.nextDouble() * 0.55,
      angle: r.nextDouble() * math.pi,
      white: i % 4 == 0,
      dot: i % 3 == 0,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final ease = Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));
    final center = Offset(size.width / 2, size.height * 0.28);
    for (final p in _pieces) {
      final target = Offset(p.x * size.width, 40 + p.y * size.height);
      final pos = Offset.lerp(center, target, ease)!;
      final paint = Paint()
        ..color = (p.white ? Colors.white : GrindColors.redBright)
            .withValues(alpha: ease);
      if (p.dot) {
        canvas.drawCircle(pos, 3, paint);
      } else {
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(p.angle + ease * 1.5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-5, -2, 10, 4), const Radius.circular(1)),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

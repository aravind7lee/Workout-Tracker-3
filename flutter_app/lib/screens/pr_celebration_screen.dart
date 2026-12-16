import 'iron_forge_screen.dart';
import '../widgets/share_card.dart';
import 'chats_community_screen.dart';
import 'dart:math' as math;
import '../widgets/glass.dart';

import 'package:flutter/material.dart';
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
    this.previousReps,
    this.extraRecords = 0,
  });

  /// Reps at the previous best weight, to show the old record in full.
  final int? previousReps;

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
  final _forgeAnchor = GlobalKey();
  int _forgeReplay = 0;

  Future<void> _replayForge() async {
    final target = _forgeAnchor.currentContext;
    if (target == null) return;
    setState(() => _forgeReplay++);
    await Scrollable.ensureVisible(
      target,
      alignment: .12,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _burst.value = 1;
    } else if (TickerMode.of(context) &&
        (ModalRoute.isCurrentOf(context) ?? true)) {
      if (!_burst.isCompleted && !_burst.isAnimating) _burst.forward();
    } else {
      _burst.stop();
    }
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
        GrindMessage(
          content: Text(state.isCloudUser && state.isOnline
              ? 'PR shared to Community'
              : 'PR saved offline and queued for Community'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sharing = false);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        GrindMessage(content: Text('Could not share PR: $e')),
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
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Tap the background or swipe up or down to close.
          onTap: () => Navigator.of(context).maybePop(),
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0).abs() > 300) {
              Navigator.of(context).maybePop();
            }
          },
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
                      constraints:
                          BoxConstraints(minHeight: box.maxHeight - 28),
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
                          Text('NEW PERSONAL RECORD',
                              textAlign: TextAlign.center,
                              style: GrindText.mono(context,
                                  size: 11, color: dim)),
                          const SizedBox(height: 12),
                          KeyedSubtree(
                            key: _forgeAnchor,
                            child: ForgeSequence(
                              key: ValueKey(_forgeReplay),
                              record: r,
                              imperial: imperial,
                              foreground: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(r.exerciseName,
                              textAlign: TextAlign.center,
                              style: GrindText.sectionTitle(context,
                                  color: Colors.white)),
                          Semantics(
                            label:
                                '${_fmt(weight)} $unit for ${r.maxReps} reps',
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
                          if (prev != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Previous best ${_fmt(conv(prev))} $unit'
                              '${widget.previousReps == null ? '' : ' × ${widget.previousReps}'}',
                              textAlign: TextAlign.center,
                              style: GrindText.caption(context, color: dim),
                            ),
                          ],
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
                          GlassSurface(
                            dark: true,
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                                  barColor: Colors.white.withValues(alpha: 0.7),
                                ),
                              ],
                            ),
                          ),
                          if (widget.extraRecords > 0) ...[
                            const SizedBox(height: 10),
                            Text(
                              '+${widget.extraRecords} more PR${widget.extraRecords == 1 ? '' : 's'} on the Iron Forge rack',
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
                          Builder(builder: (buttonContext) {
                            final card = GrindShareCard(
                              heading: 'Personal record',
                              value: r.exerciseName,
                              caption:
                                  '${_fmt(weight)} $unit × ${r.maxReps} reps',
                            );
                            return TextButton.icon(
                              onPressed: () => card.showPreview(buttonContext),
                              style: TextButton.styleFrom(
                                  foregroundColor: Colors.white),
                              icon: const Icon(Icons.image_outlined),
                              label: const Text('Share PR image'),
                            );
                          }),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                                foregroundColor: Colors.white),
                            onPressed: () => openShareToUsers(context,
                                'New PR on GrindX: ${r.exerciseName} ${_fmt(weight)} $unit × ${r.maxReps}'),
                            icon: const Icon(Icons.send_outlined),
                            label: const Text('Send to users'),
                          ),
                          TextButton.icon(
                            onPressed: _replayForge,
                            style: TextButton.styleFrom(
                                foregroundColor: Colors.white),
                            icon: const Icon(Icons.hardware_rounded),
                            label: const Text('Forge this plate'),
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
      ),
    );
  }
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

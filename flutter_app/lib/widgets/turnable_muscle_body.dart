import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../data/muscle_focus.dart';
import '../services/grind_haptics.dart';
import 'muscle_focus_diagram.dart';
import 'visual_viewport.dart';

class TurnableMuscleBody extends StatefulWidget {
  const TurnableMuscleBody({
    super.key,
    required this.counts,
    required this.liquid,
    required this.onMuscle,
    this.selected,
  });

  final Map<MuscleRegion, int> counts;
  final bool liquid;
  final MuscleRegion? selected;
  final ValueChanged<MuscleRegion> onMuscle;

  @override
  State<TurnableMuscleBody> createState() => _TurnableMuscleBodyState();
}

class _TurnableMuscleBodyState extends State<TurnableMuscleBody>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        VisualViewport<TurnableMuscleBody> {
  late final _turn = AnimationController.unbounded(vsync: this);
  var _side = MuscleSide.front;
  double _dragDistance = 0;
  double? _dragSign;
  var _dragging = false;
  var _perspectiveDirection = 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !TickerMode.of(context)) {
      _finishTurn();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _finishTurn();
  }

  @override
  void visualViewportChanged() {
    if (!insideVisualViewport) _finishTurn();
  }

  void _finishTurn() => _turn.value = _side.index.toDouble();

  void _settle(MuscleSide side, [double velocity = 0]) {
    GrindHaptics.select(_side, side, (value) => setState(() => _side = value));
    if (MediaQuery.disableAnimationsOf(context) ||
        (_turn.value - side.index).abs() < .001) {
      _finishTurn();
      return;
    }
    _turn.animateWith(SpringSimulation(
      SpringDescription(mass: 1, stiffness: 460, damping: 42),
      _turn.value,
      side.index.toDouble(),
      velocity,
      tolerance: const Tolerance(distance: .001, velocity: .01),
    ));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final side in MuscleSide.values)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 72),
                child: ChoiceChip(
                  label: Text(side == MuscleSide.front ? 'Front' : 'Back'),
                  selected: _side == side,
                  onSelected: (_) {
                    if (side != _side || _turn.isAnimating) _settle(side);
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 180,
          height: (MediaQuery.sizeOf(context).height * .7).clamp(180.0, 342.0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragStart: (_) {
                  _dragging = true;
                  _dragSign = null;
                  _dragDistance = 0;
                  _turn.stop();
                },
                onHorizontalDragUpdate: (event) {
                  _dragDistance += event.delta.dx;
                  if (reduced || event.delta.dx == 0) return;
                  final target = _side == MuscleSide.front ? 1 : -1;
                  if (_dragSign == null) {
                    _dragSign = event.delta.dx.sign * target;
                    if ((_turn.value - _side.index).abs() < .001) {
                      _perspectiveDirection = _dragSign!;
                    }
                  }
                  _turn.value = (_turn.value +
                          event.delta.dx * _dragSign! / (size.width * .64))
                      .clamp(0.0, 1.0);
                },
                onHorizontalDragEnd: (event) {
                  _dragging = false;
                  if (reduced) {
                    if (_dragDistance.abs() >= 28) {
                      _settle(MuscleSide.values[1 - _side.index]);
                    }
                    _dragDistance = 0;
                  } else {
                    final velocity = event.velocity.pixelsPerSecond.dx *
                        (_dragSign ?? 0) /
                        (size.width * .64);
                    _settle(
                      _turn.value >= .5 ? MuscleSide.back : MuscleSide.front,
                      velocity.clamp(-3.0, 3.0),
                    );
                  }
                },
                onHorizontalDragCancel: () {
                  if (!_dragging) return;
                  _dragging = false;
                  _dragDistance = 0;
                  _settle(_side);
                },
                onTapUp: (event) {
                  if ((_turn.value - _side.index).abs() > .025) return;
                  _finishTurn();
                  final muscle = MuscleDiagramGeometry.hitTest(
                    _side,
                    size,
                    event.localPosition,
                  );
                  if (muscle != null) widget.onMuscle(muscle);
                },
                child: AnimatedBuilder(
                  animation: _turn,
                  child: _figure(MuscleSide.front),
                  builder: (context, front) {
                    final progress = _turn.value.clamp(0.0, 1.0);
                    final back = progress >= .5;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .0018)
                        ..rotateY((progress - (back ? 1 : 0)) *
                            math.pi *
                            _perspectiveDirection),
                      child: back ? _figure(MuscleSide.back) : front,
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _figure(MuscleSide side) => widget.liquid
      ? LiquidMuscleDiagram(
          counts: widget.counts, side: side, selected: widget.selected)
      : MuscleBodyFigure(
          side: side,
          regions: widget.counts.keys.toSet(),
          selected: widget.selected,
        );
}

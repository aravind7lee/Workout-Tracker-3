import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../data/muscle_focus.dart';
import '../data/painted_workout.dart';
import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../state/workout_start.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/muscle_focus_diagram.dart';
import 'workout_session_screen.dart';

class PaintWorkoutScreen extends StatefulWidget {
  const PaintWorkoutScreen({super.key});

  @override
  State<PaintWorkoutScreen> createState() => _PaintWorkoutScreenState();
}

typedef _MuscleView = ({MuscleSide side, bool rightHalf});

class _PaintWorkoutScreenState extends State<PaintWorkoutScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _title = 'Painted workout';
  Set<MuscleRegion> _selected = {};
  List<ExerciseItem> _exercises = [];
  final _undo = <(Set<MuscleRegion>, List<ExerciseItem>)>[];
  late PaintedWorkoutCatalog _catalog;
  List<ExerciseItem>? _catalogItems;
  List<WorkoutSessionRecord>? _history;
  Set<MuscleRegion>? _pending;
  final _viewportKey = GlobalKey();
  final _boardKey = GlobalKey();
  final _rowKeys = <String, GlobalKey>{};
  Map<String, Offset> _previousPositions = {};
  List<_ExerciseFlight> _flights = [];
  late final _flightClock = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _interruptFlight();
    });
  int _sequence = 0;
  int _durationMs = 0;
  bool _canAnimate = false;
  var _starting = false;

  void _remember() => _undo.add((Set.of(_selected), List.of(_exercises)));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _canAnimate = !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (!_canAnimate) _clearFlight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _interruptFlight();
  }

  @override
  void didChangeMetrics() => _interruptFlight();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flightClock.dispose();
    super.dispose();
  }

  void _clearFlight() {
    _sequence++;
    _flightClock.stop();
    _flights = [];
    _previousPositions = {};
  }

  void _interruptFlight() {
    if (_flights.isNotEmpty || _previousPositions.isNotEmpty) {
      setState(_clearFlight);
    }
  }

  RenderBox? _box(GlobalKey? key) {
    final render = key?.currentContext?.findRenderObject();
    return render is RenderBox && render.attached && render.hasSize
        ? render
        : null;
  }

  String _rowId(ExerciseItem item) => item.name.toLowerCase();

  Offset? _muscleOrigin(
    MuscleRegion muscle,
    _MuscleView? view,
    RenderBox viewport,
  ) {
    final board = _box(_boardKey);
    if (board == null) return null;
    final half = board.size.width / 2;
    final size = Size(half, board.size.height);
    for (final side in view == null ? MuscleSide.values : [view.side]) {
      final point = MuscleDiagramGeometry.positionFor(
        side,
        size,
        muscle,
        rightHalf: view?.rightHalf ?? false,
      );
      if (point != null) {
        return board.localToGlobal(
          point + Offset(side == MuscleSide.back ? half : 0, 0),
          ancestor: viewport,
        );
      }
    }
    return null;
  }

  void _prepareFlight(
    List<ExerciseItem> next,
    Set<MuscleRegion> selected,
    Map<MuscleRegion, _MuscleView> painted,
  ) {
    final viewport = _box(_viewportKey);
    final added = selected.difference(_selected);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!_canAnimate ||
        added.isEmpty ||
        viewport == null ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    final existing = _exercises.map(_rowId).toSet();
    for (final item in next) {
      final id = _rowId(item);
      if (existing.contains(id)) {
        if (_box(_rowKeys[id]) case final row?) {
          _previousPositions[id] = row.localToGlobal(Offset.zero);
        }
        continue;
      }
      final matches = _catalog.targets(item).intersection(selected);
      final muscle = matches.where(added.contains).firstOrNull ?? matches.first;
      final origin = _muscleOrigin(muscle, painted[muscle], viewport);
      if (origin != null) {
        _flights.add(_ExerciseFlight(item, origin, _flights.length));
      }
    }
    if (_flights.isEmpty && _previousPositions.isEmpty) return;
    _durationMs = math.max(250, _flights.lastOrNull?.endMs ?? 0);
    _flightClock
      ..duration = Duration(milliseconds: _durationMs)
      ..reset();
    final sequence = _sequence;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || sequence != _sequence) return;
      for (final flight in _flights) {
        final row = _box(_rowKeys[_rowId(flight.item)]);
        if (row == null) continue;
        final destination =
            row.localToGlobal(Offset.zero, ancestor: viewport) & row.size;
        flight.setDestination(destination, viewport.size);
      }
      _flightClock.forward();
    });
  }

  void _applySelection(
    Set<MuscleRegion> selected, {
    Map<MuscleRegion, _MuscleView> painted = const {},
  }) {
    if (selected.length == _selected.length &&
        selected.containsAll(_selected)) {
      setState(() => _pending = null);
      return;
    }
    GrindHaptics.selection();
    setState(() {
      _remember();
      _clearFlight();
      final next = _catalog.suggest(selected);
      _prepareFlight(next, selected, painted);
      _selected = selected;
      _pending = null;
      _exercises = next;
    });
  }

  void _toggle(MuscleRegion muscle, [_MuscleView? view]) {
    final next = Set<MuscleRegion>.of(_selected);
    if (!next.remove(muscle)) next.add(muscle);
    _applySelection(next, painted: {if (view != null) muscle: view});
  }

  Future<void> _chooseExercise({int? index}) async {
    _interruptFlight();
    final previous = index == null ? null : _exercises[index];
    final muscles = previous == null
        ? _selected
        : _selected.intersection(_catalog.targets(previous));
    final choices = _catalog.matching(muscles, _exercises).toList();
    if (choices.isEmpty) return;
    final selected = await showGlassSheet<ExerciseItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          itemCount: choices.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Text(previous == null ? 'Add exercise' : 'Swap exercise',
                  style: GrindText.pageTitle(context));
            }
            final item = choices[index - 1];
            return ListTile(
              title: Text(item.name, style: GrindText.body(context)),
              subtitle: Text('${item.equipment} · ${item.sets}',
                  style: GrindText.caption(context)),
              onTap: () => Navigator.pop(context, item),
            );
          },
        ),
      ),
    );
    if (!mounted || selected == null) return;
    GrindHaptics.selection();
    setState(() {
      _remember();
      if (index == null) {
        _exercises.add(selected);
      } else {
        _exercises[index] = selected;
      }
    });
  }

  Future<void> _start(AppState state) async {
    if (_starting || _exercises.isEmpty) return;
    _interruptFlight();
    final owner = state.currentUser?.id;
    setState(() => _starting = true);
    try {
      final draft = await state.loadStrengthDraft();
      if (!mounted || owner != state.currentUser?.id) return;
      final current = state.resolveWorkoutStart(draft: draft);
      final WorkoutStart start;
      if (current.kind == WorkoutStartKind.resume) {
        final resume = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Unfinished workout'),
            content: const Text('Resume it or return to your painted workout.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Resume'),
              ),
            ],
          ),
        );
        if (!mounted || resume != true || owner != state.currentUser?.id) {
          return;
        }
        start = current;
      } else {
        start = WorkoutStart(
          plan: WorkoutPlanRecord(
            localId: 'painted-workout',
            name: _title,
            updatedAt: DateTime.now(),
            exercises: [
              for (final item in _exercises)
                PlanExerciseItem(
                  name: item.name,
                  muscle: item.muscleGroup,
                  sets: parseExercisePrescription(item.sets).setsCount,
                  reps: '${parseExercisePrescription(item.sets).reps}',
                  weight: state.personalRecords[item.name]?.maxWeight ?? 0,
                  rest: state.settings.defaultRestSeconds.clamp(15, 600),
                ),
            ],
          ),
        );
      }
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutSessionScreen(todayStart: start),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          GrindMessage(
              content: const Text('Could not open your workout. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Widget _exerciseCard(
    BuildContext context,
    ExerciseItem item,
    int index, {
    bool inFlight = false,
  }) {
    final muscles = _selected.intersection(_catalog.targets(item));
    final canSwap = _catalog.matching(muscles, _exercises).isNotEmpty;
    return GrindSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.name, style: GrindText.sectionTitle(context)),
          Text(
            '${item.sets} · ${muscles.map((muscle) => muscle.label).join(', ')}',
            style: GrindText.caption(context),
          ),
          Wrap(
            children: [
              TextButton(
                key: inFlight ? null : ValueKey('painted-swap-${item.id}'),
                onPressed: canSwap ? () => _chooseExercise(index: index) : null,
                child: const Text('Swap'),
              ),
              TextButton(
                onPressed: () {
                  GrindHaptics.selection();
                  setState(() {
                    _clearFlight();
                    _remember();
                    _exercises.removeAt(index);
                  });
                },
                child: const Text('Remove'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _exerciseRow(BuildContext context, ExerciseItem item, int index) {
    final id = _rowId(item);
    final flight =
        _flights.where((entry) => _rowId(entry.item) == id).firstOrNull;
    final previous = _previousPositions[id];
    final card = RepaintBoundary(
      key: _rowKeys.putIfAbsent(id, GlobalKey.new),
      child: _exerciseCard(context, item, index),
    );
    final Widget row;
    if (flight == null && previous == null) {
      row = card;
    } else {
      row = AnimatedBuilder(
        animation: _flightClock,
        child: card,
        builder: (context, child) {
          final elapsed = _flightClock.value * _durationMs;
          if (flight != null) {
            final waiting = elapsed + .001 < flight.endMs;
            return ExcludeFocus(
              excluding: waiting,
              child: IgnorePointer(
                ignoring: waiting,
                child: Opacity(
                  opacity: waiting ? 0 : 1,
                  alwaysIncludeSemantics: true,
                  child: child,
                ),
              ),
            );
          }
          return _MovingExerciseRow(
            origin: previous!,
            fraction: 1 -
                Curves.easeOutCubic.transform(
                  (elapsed / 250).clamp(0.0, 1.0),
                ),
            child: child!,
          );
        },
      );
    }
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.only(top: 8),
      child: row,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final catalog = state.exercises;
    if (!listEquals(_catalogItems, catalog) || _history != state.workouts) {
      _catalogItems = catalog;
      _history = state.workouts;
      _catalog = PaintedWorkoutCatalog(catalog, state.workouts);
    }
    final activeIds = _exercises.map(_rowId).toSet();
    _rowKeys.removeWhere((id, _) => !activeIds.contains(id));
    final omitted = _catalog.omitted(_selected, _exercises);
    final canAdd = _exercises.length < PaintedWorkoutCatalog.limit &&
        _catalog.matching(_selected, _exercises).isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Paint a workout')),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _starting || _exercises.isEmpty
                      ? null
                      : () => _start(state),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start workout'),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: GrindPageContainer(
          maxWidth: 760,
          child: Stack(
            key: _viewportKey,
            fit: StackFit.expand,
            children: [
              NotificationListener<ScrollStartNotification>(
                onNotification: (notification) {
                  if (notification.depth == 0) _interruptFlight();
                  return false;
                },
                // There are at most eight rows. Lay them out together so
                // even destinations below the fold have known coordinates.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Choose the muscles to train',
                          style: GrindText.sectionTitle(context)),
                      const SizedBox(height: 4),
                      Text(
                          'Paint with a finger, tap a muscle, or use the muscle list.',
                          style: GrindText.caption(context)),
                      const SizedBox(height: 12),
                      GrindSurfaceCard(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          children: [
                            Row(
                              textDirection: TextDirection.ltr,
                              children: [
                                for (final label in ['Front', 'Back'])
                                  Expanded(
                                    child: Text(label,
                                        textAlign: TextAlign.center,
                                        style: GrindText.caption(context)),
                                  ),
                              ],
                            ),
                            SizedBox(
                              height: (MediaQuery.sizeOf(context).height * .43)
                                  .clamp(132.0, 242.0),
                              child: _PaintBoard(
                                key: _boardKey,
                                onBegin: _interruptFlight,
                                selected: _pending ?? _selected,
                                original: _selected,
                                onTap: _toggle,
                                onStroke: (muscles) {
                                  setState(() =>
                                      _pending = {..._selected, ...muscles});
                                },
                                onCommit: (muscles) => _applySelection(
                                  {..._selected, ...muscles.keys},
                                  painted: muscles,
                                ),
                                onCancel: () => setState(() => _pending = null),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: _undo.isEmpty
                                ? null
                                : () {
                                    GrindHaptics.selection();
                                    setState(() {
                                      _clearFlight();
                                      final (muscles, exercises) =
                                          _undo.removeLast();
                                      _selected = muscles;
                                      _exercises = exercises;
                                    });
                                  },
                            icon: const Icon(Icons.undo_rounded),
                            label: const Text('Undo'),
                          ),
                          TextButton(
                            onPressed: _selected.isEmpty
                                ? null
                                : () => _applySelection({}),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                      if (_selected.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final muscle in MuscleRegion.values
                                .where(_selected.contains))
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 48),
                                child: InputChip(
                                  label: Text(muscle.label),
                                  deleteButtonTooltipMessage:
                                      'Remove ${muscle.label}',
                                  onDeleted: () => _toggle(muscle),
                                ),
                              ),
                          ],
                        ),
                      ExpansionTile(
                        onExpansionChanged: (_) => _interruptFlight(),
                        tilePadding: EdgeInsets.zero,
                        title: Text('Choose from all muscles',
                            style: GrindText.body(context)),
                        children: [
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final muscle in MuscleRegion.values)
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 48),
                                  child: FilterChip(
                                    label: Text(muscle.label),
                                    selected: _selected.contains(muscle),
                                    onSelected: (_) => _toggle(muscle),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Exercises · ${_exercises.length}/8',
                          style: GrindText.sectionTitle(context)),
                      if (_selected.isEmpty)
                        const Text('Choose a muscle to see exercises.'),
                      if (omitted.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'No exercise listed for ${MuscleRegion.values.where(omitted.contains).map((item) => item.label).join(', ')}.',
                            style: GrindText.caption(context),
                          ),
                        ),
                      for (final (index, item) in _exercises.indexed)
                        _exerciseRow(context, item, index),
                      if (canAdd)
                        OutlinedButton.icon(
                          onPressed: _chooseExercise,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add exercise'),
                        ),
                    ],
                  ),
                ),
              ),
              if (_flights.isNotEmpty)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: ExcludeFocus(
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: Stack(
                            children: [
                              for (final flight in _flights)
                                AnimatedBuilder(
                                  animation: _flightClock,
                                  child: RepaintBoundary(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                            GrindRadii.card),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Theme.of(context)
                                                .shadowColor
                                                .withValues(alpha: .25),
                                            offset: const Offset(0, 4),
                                            blurRadius: 12,
                                          ),
                                        ],
                                      ),
                                      child: _exerciseCard(
                                        context,
                                        flight.item,
                                        _exercises.indexOf(flight.item),
                                        inFlight: true,
                                      ),
                                    ),
                                  ),
                                  builder: (_, child) => flight.build(
                                    _flightClock.value * _durationMs,
                                    child!,
                                  ),
                                ),
                            ],
                          ),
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

class _ExerciseFlight {
  _ExerciseFlight(this.item, this.origin, this.order);

  final ExerciseItem item;
  final Offset origin;
  final int order;
  Rect? _destination;
  Size? _viewport;
  static const _flightMs = 350;

  int get _startMs => order * 80;
  int get endMs => _startMs + _flightMs;

  void setDestination(Rect destination, Size viewport) {
    _destination = destination;
    _viewport = viewport;
  }

  Widget build(double elapsed, Widget child) {
    final destination = _destination;
    if (destination == null || elapsed < _startMs || elapsed + .001 >= endMs) {
      return const SizedBox.shrink();
    }
    final viewport = _viewport!;
    final time = (elapsed - _startMs) / _flightMs;
    final travel = Curves.easeOutCubic.transform(time);
    final belowFold = destination.top >= viewport.height;
    final from = Offset(origin.dx, origin.dy.clamp(0, viewport.height));
    final to = belowFold
        ? Offset(destination.center.dx, viewport.height)
        : destination.center;
    final center = Offset.lerp(from, to, travel)!;
    final scale = .20 + .80 * travel;
    final fadeIn = Curves.easeOutCubic.transform((time / .20).clamp(0.0, 1.0));
    final fadeOut = belowFold ? ((1 - time) / .30).clamp(0.0, 1.0) : 1.0;
    return Positioned.fromRect(
      rect: Rect.fromCenter(
        center: center,
        width: destination.width,
        height: destination.height,
      ),
      child: Opacity(
        key: ValueKey('painted-flight-${item.id}'),
        opacity: fadeIn * fadeOut,
        child: Transform.scale(scale: scale, child: child),
      ),
    );
  }
}

/// Paint retained rows from their previous position on the first layout frame
/// and let their hit targets travel with them as they settle.
class _MovingExerciseRow extends SingleChildRenderObjectWidget {
  const _MovingExerciseRow({
    required this.origin,
    required this.fraction,
    required super.child,
  });

  final Offset origin;
  final double fraction;

  @override
  _RenderMovingExerciseRow createRenderObject(BuildContext context) =>
      _RenderMovingExerciseRow()..update(origin, fraction);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMovingExerciseRow renderObject,
  ) =>
      renderObject.update(origin, fraction);
}

class _RenderMovingExerciseRow extends RenderProxyBox {
  Offset _origin = Offset.zero;
  double _fraction = 0;

  void update(Offset origin, double fraction) {
    _origin = origin;
    _fraction = fraction;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  Offset get _shift =>
      _fraction == 0 ? Offset.zero : globalToLocal(_origin) * _fraction;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final shift = _shift;
    transform.translateByDouble(shift.dx, shift.dy, 0, 1);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _shift,
        position: position,
        hitTest: (result, position) =>
            super.hitTest(result, position: position),
      );
}

class _PaintBoard extends StatefulWidget {
  const _PaintBoard({
    super.key,
    required this.onBegin,
    required this.selected,
    required this.original,
    required this.onTap,
    required this.onStroke,
    required this.onCommit,
    required this.onCancel,
  });

  final Set<MuscleRegion> selected;
  final Set<MuscleRegion> original;
  final VoidCallback onBegin;
  final void Function(MuscleRegion, _MuscleView) onTap;
  final ValueChanged<Set<MuscleRegion>> onStroke;
  final ValueChanged<Map<MuscleRegion, _MuscleView>> onCommit;
  final VoidCallback onCancel;

  @override
  State<_PaintBoard> createState() => _PaintBoardState();
}

class _PaintBoardState extends State<_PaintBoard> {
  final _trail = ValueNotifier<List<Offset>>(const []);
  final _painted = <MuscleRegion, _MuscleView>{};
  int? _pointer;
  Offset? _start;
  var _painting = false;

  @override
  void dispose() {
    _trail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final reduced = MediaQuery.disableAnimationsOf(context);
          (MuscleRegion, _MuscleView)? hit(Offset point) {
            if (!(Offset.zero & size).contains(point)) return null;
            final half = size.width / 2;
            final back = point.dx >= half;
            final side = back ? MuscleSide.back : MuscleSide.front;
            final local = back ? point - Offset(half, 0) : point;
            final muscle = MuscleDiagramGeometry.hitTest(
              side,
              Size(half, size.height),
              local,
            );
            return muscle == null
                ? null
                : (muscle, (side: side, rightHalf: local.dx >= half / 2));
          }

          return ClipRect(
            child: RawGestureDetector(
              excludeFromSemantics: true,
              gestures: {
                EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                    EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
              },
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  if (_pointer != null) return;
                  widget.onBegin();
                  _pointer = event.pointer;
                  _start = event.localPosition;
                  _trail.value = [_start!];
                  _painting = false;
                  _painted.clear();
                },
                onPointerMove: (event) {
                  if (_pointer != event.pointer || _start == null) return;
                  final point = event.localPosition;
                  if (!_painting && (point - _start!).distance < 5) return;
                  _painting = true;
                  final previous = _trail.value.last;
                  final steps =
                      math.max(1, ((point - previous).distance / 2).ceil());
                  var changed = false;
                  for (var i = 0; i <= steps; i++) {
                    final target =
                        hit(Offset.lerp(previous, point, i / steps)!);
                    if (target case (final region, final view)
                        when !widget.original.contains(region) &&
                            !_painted.containsKey(region)) {
                      _painted[region] = view;
                      changed = true;
                    }
                  }
                  if (changed) widget.onStroke(_painted.keys.toSet());
                  _trail.value = [
                    ..._trail.value.reversed.take(39).toList().reversed,
                    point
                  ];
                },
                onPointerUp: (event) {
                  if (_pointer != event.pointer) return;
                  if (_painting) {
                    widget.onCommit(_painted);
                  } else if (hit(event.localPosition)
                      case (final muscle, final view)) {
                    widget.onTap(muscle, view);
                  }
                  _pointer = null;
                  _trail.value = const [];
                },
                onPointerCancel: (event) {
                  if (_pointer != event.pointer) return;
                  _pointer = null;
                  _trail.value = const [];
                  widget.onCancel();
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        for (final side in MuscleSide.values)
                          Expanded(
                            child: MuscleBodyFigure(
                              side: side,
                              regions: widget.selected,
                            ),
                          ),
                      ],
                    ),
                    if (!reduced)
                      IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _TrailPainter(_trail),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.trail) : super(repaint: trail);

  final ValueNotifier<List<Offset>> trail;

  @override
  void paint(Canvas canvas, Size size) {
    final points = trail.value;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    for (var i = 1; i < points.length; i++) {
      paint.color =
          GrindColors.redBright.withValues(alpha: .65 * i / points.length);
      canvas.drawLine(points[i - 1], points[i], paint);
    }
  }

  @override
  bool shouldRepaint(_TrailPainter oldDelegate) => trail != oldDelegate.trail;
}

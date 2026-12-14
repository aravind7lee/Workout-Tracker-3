import 'dart:async';

import 'package:flutter/material.dart';

import '../data/muscle_focus.dart';
import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../state/workout_start.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/muscle_focus_diagram.dart';

class WorkoutPreviewSheet extends StatefulWidget {
  const WorkoutPreviewSheet({
    super.key,
    required this.start,
    required this.catalog,
  });

  final WorkoutStart start;
  final List<ExerciseItem> catalog;

  @override
  State<WorkoutPreviewSheet> createState() => _WorkoutPreviewSheetState();
}

class _WorkoutPreviewSheetState extends State<WorkoutPreviewSheet>
    with WidgetsBindingObserver {
  late final _exercises = widget.start.previewExercises;
  late final _targets = [
    for (final item in _exercises) _targetsFor(item.name, item.muscle),
  ];
  late final _all = _targets.expand((set) => set).toSet();
  Timer? _timer;
  var _index = 0;
  var _playing = true;
  var _solo = false;
  var _visible = false;
  var _reduceMotion = false;
  var _resumed = true;

  Set<MuscleRegion> _targetsFor(String name, String muscle) {
    final targets = MuscleFocus.forExercise(widget.catalog, name, muscle);
    if (targets.isNotEmpty) return targets;
    final match = widget.catalog
        .where(
          (item) => item.name.toLowerCase().trim() == name.toLowerCase().trim(),
        )
        .firstOrNull;
    return match == null
        ? const {}
        : MuscleFocus.forExercise(widget.catalog, name, match.muscleKey);
  }

  bool get _ended => _index >= _exercises.length;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _resumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _visible =
        TickerMode.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _schedule();
  }

  void _schedule() {
    if (!_playing || _ended || !_resumed || !_visible || _reduceMotion) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer(const Duration(milliseconds: 800), () {
      _timer = null;
      setState(() => _index++);
      _schedule();
    });
  }

  void _change(VoidCallback change) {
    GrindHaptics.selection();
    _timer?.cancel();
    _timer = null;
    setState(change);
    _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _reduceMotion && !_solo || _ended ? _all : _targets[_index];
    final earlier = _reduceMotion || _ended || _solo
        ? const <MuscleRegion>{}
        : _targets.take(_index).expand((set) => set).toSet();
    final allShown = (_reduceMotion && !_solo) || _ended;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Muscle preview', style: GrindText.pageTitle(context)),
                  Text(widget.start.title, style: GrindText.body(context)),
                  const SizedBox(height: 12),
                  GrindSurfaceCard(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        RepaintBoundary(
                          child: Row(
                            children: [
                              for (final side in MuscleSide.values)
                                Expanded(
                                  child: Column(
                                    children: [
                                      Text(
                                          side == MuscleSide.front
                                              ? 'Front'
                                              : 'Back',
                                          style: GrindText.caption(context)),
                                      SizedBox(
                                        height: 176,
                                        child: MuscleBodyFigure(
                                          side: side,
                                          regions: active,
                                          earlier: earlier,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          allShown
                              ? 'All workout muscles'
                              : 'Exercise ${_index + 1} of ${_exercises.length}',
                          style: GrindText.caption(context),
                        ),
                        if (active.isNotEmpty)
                          Text(
                            active.map((muscle) => muscle.label).join(' · '),
                            textAlign: TextAlign.center,
                            style: GrindText.body(context),
                          ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (!_reduceMotion && !_ended)
                        TextButton.icon(
                          icon: Icon(_playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded),
                          label: Text(_playing ? 'Pause' : 'Play'),
                          onPressed: () => _change(() {
                            _playing = !_playing;
                            if (_playing) _solo = false;
                          }),
                        ),
                      if (!_reduceMotion)
                        TextButton.icon(
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text('Replay'),
                          onPressed: _index == 0 && _playing && !_solo
                              ? null
                              : () => _change(() {
                                    _solo = false;
                                    _index = 0;
                                    _playing = true;
                                  }),
                        )
                      else if (_solo)
                        TextButton.icon(
                          onPressed: () => _change(() => _solo = false),
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text('Show all muscles'),
                        ),
                    ],
                  ),
                  if (_exercises.isEmpty)
                    const Text('No exercises in this workout.'),
                  for (final (index, item) in _exercises.indexed)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      selected: !allShown && _index == index,
                      selectedColor: GrindColors.redTextOf(context),
                      selectedTileColor: GrindColors.accentTintOf(context),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(GrindRadii.md)),
                      leading: !_reduceMotion && !allShown && _index == index
                          ? const Icon(Icons.play_arrow_rounded)
                          : !_reduceMotion &&
                                  !allShown &&
                                  !_solo &&
                                  index < _index
                              ? const Icon(Icons.check_rounded,
                                  semanticLabel: 'Shown earlier')
                              : Text('${index + 1}',
                                  style: GrindText.mono(context)),
                      title: Text(item.name),
                      subtitle: Text(_targets[index].isEmpty
                          ? 'No muscle data'
                          : _targets[index]
                              .map((muscle) => muscle.label)
                              .join(' · ')),
                      onTap: () {
                        if (_solo && _index == index) return;
                        _change(() {
                          _index = index;
                          _solo = true;
                          _playing = false;
                        });
                      },
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: FilledButton.icon(
              onPressed: _exercises.isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Start workout'),
            ),
          ),
        ],
      ),
    );
  }
}

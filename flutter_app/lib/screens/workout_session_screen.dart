import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'cardio_steps_screen.dart';

class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({
    super.key,
    this.initialPlan,
    this.initialExercise,
  });

  final WorkoutPlanRecord? initialPlan;
  final ExerciseItem? initialExercise;

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen> {
  static const List<String> _muscleCategories = [
    'Full Body',
    'Chest',
    'Back',
    'Legs',
    'Shoulders',
    'Arms',
    'Abs / Core',
    'Push',
    'Pull',
    'Upper Body',
    'Lower Body',
  ];

  static const List<String> _workoutCategories = [
    'Strength',
    'Hypertrophy',
    'Powerlifting',
    'Cardio',
    'Endurance',
    'Mobility',
  ];

  static const List<String?> _supersetCycle = [null, 'SS-A', 'SS-B', 'SS-C'];
  static const List<int> _baseRestPresets = [60, 90, 120];

  final TextEditingController _titleController = TextEditingController();
  final List<_ActiveExerciseEntry> _activeExercises = [];

  String _selectedMuscle = 'Full Body';
  String _selectedCategory = 'Strength';
  String? _loadedPlanName;

  // Elapsed workout timer (wall-clock accurate across app backgrounding)
  Timer? _elapsedTimer;
  int _elapsedAccumulatedMs = 0;
  int _elapsedAnchorMs = 0;
  bool _elapsedRunning = true;

  // Rest countdown timer
  Timer? _restTimer;
  List<int> _restPresets = const [60, 90, 120];
  int _restPresetSeconds = 60;
  int _restRemainingSeconds = 60;
  int? _restEndsAtMs;
  bool _restRunning = false;
  bool _autoRestOnSet = true;

  bool _saving = false;

  int get _elapsedSeconds {
    var ms = _elapsedAccumulatedMs;
    if (_elapsedRunning && _elapsedAnchorMs > 0) {
      ms += DateTime.now().millisecondsSinceEpoch - _elapsedAnchorMs;
    }
    return (ms / 1000).floor().clamp(0, 86400);
  }

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    final defaultRest = appState.settings.defaultRestSeconds.clamp(15, 600);
    _restPresetSeconds = defaultRest;
    _restRemainingSeconds = defaultRest;
    _restPresets = (<int>{..._baseRestPresets, defaultRest}.toList()..sort());
    _elapsedAnchorMs = DateTime.now().millisecondsSinceEpoch;

    final plan = widget.initialPlan;
    final initialEx = widget.initialExercise;
    if (plan != null) {
      _applyPlan(plan, notifyUser: false);
    } else if (initialEx != null) {
      _preloadInitialExercise(initialEx, appState.personalRecords[initialEx.name]);
    } else {
      _titleController.text = 'Strength Workout';
    }
    _startElapsedTicker();
  }

  void _preloadInitialExercise(ExerciseItem ex, PersonalRecord? pr) {
    _titleController.text = '${ex.name} Session';
    _selectedMuscle = _matchOption(
      ex.muscleGroup,
      _muscleCategories,
      fallback: 'Full Body',
    );
    _selectedCategory = _matchOption(
      ex.type,
      _workoutCategories,
      fallback: 'Strength',
    );
    final parsed = _parseSetsAndReps(ex.sets);
    final defaultWeight = pr?.maxWeight ??
        (ex.equipment.toLowerCase() == 'bodyweight' ? 0.0 : 20.0);
    final sets = List.generate(
      parsed.setsCount,
      (_) => _EditableSetEntry(
        weight: defaultWeight,
        reps: parsed.reps,
        restSeconds: _restPresetSeconds,
        completed: false,
      ),
    );
    _activeExercises.add(
      _ActiveExerciseEntry(
        exerciseName: ex.name,
        muscle: ex.muscleGroup,
        category: _selectedCategory,
        sets: sets,
      ),
    );
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _titleController.dispose();
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    super.dispose();
  }

  void _startElapsedTicker() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restRunning && _restEndsAtMs != null) {
        final rem = ((_restEndsAtMs! - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
        if (rem <= 0) {
          _restTimer?.cancel();
          _restEndsAtMs = null;
          _restRemainingSeconds = 0;
          _restRunning = false;
          HapticFeedback.mediumImpact();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Rest complete — ready for your next set!'),
            ),
          );
        } else {
          _restRemainingSeconds = rem;
        }
      }
      if (_elapsedRunning || _restRunning) {
        setState(() {});
      }
    });
  }

  void _toggleElapsed() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      if (_elapsedRunning) {
        if (_elapsedAnchorMs > 0) {
          _elapsedAccumulatedMs += (nowMs - _elapsedAnchorMs).clamp(0, 86400000);
        }
        _elapsedAnchorMs = 0;
        _elapsedRunning = false;
      } else {
        _elapsedAnchorMs = nowMs;
        _elapsedRunning = true;
      }
    });
  }

  void _selectRestPreset(int seconds) {
    _restTimer?.cancel();
    setState(() {
      _restPresetSeconds = seconds;
      _restRemainingSeconds = seconds;
      _restEndsAtMs = null;
      _restRunning = false;
    });
  }

  void _startRestCountdown([int? secondsOverride]) {
    final target = (secondsOverride ?? _restRemainingSeconds) > 0
        ? (secondsOverride ?? _restRemainingSeconds)
        : _restPresetSeconds;
    _restTimer?.cancel();
    setState(() {
      _restRemainingSeconds = target;
      _restEndsAtMs = DateTime.now().millisecondsSinceEpoch + (target * 1000);
      _restRunning = true;
    });
  }

  void _toggleRestTimer() {
    if (_restRunning) {
      if (_restEndsAtMs != null) {
        _restRemainingSeconds = ((_restEndsAtMs! - DateTime.now().millisecondsSinceEpoch) / 1000)
            .ceil()
            .clamp(0, 3600);
      }
      _restEndsAtMs = null;
      setState(() => _restRunning = false);
      return;
    }

    _startRestCountdown(_restRemainingSeconds <= 0 ? _restPresetSeconds : _restRemainingSeconds);
  }

  void _resetRestTimer() {
    _restTimer?.cancel();
    setState(() {
      _restRemainingSeconds = _restPresetSeconds;
      _restEndsAtMs = null;
      _restRunning = false;
    });
  }

  void _applyPlan(WorkoutPlanRecord plan, {bool notifyUser = true}) {
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    _activeExercises.clear();

    _titleController.text = plan.name;
    _loadedPlanName = plan.name;
    _selectedCategory = _matchOption(
      plan.category,
      _workoutCategories,
      fallback: 'Strength',
    );
    _selectedMuscle = _inferPlanMuscle(plan);

    for (final item in plan.exercises) {
      final count = item.sets.clamp(1, 20);
      final reps = _parseInitialReps(item.reps);
      final sets = List.generate(
        count,
        (_) => _EditableSetEntry(
          weight: item.weight,
          reps: reps,
          restSeconds: item.rest,
          completed: false,
        ),
      );
      _activeExercises.add(
        _ActiveExerciseEntry(
          exerciseName: item.name,
          muscle: item.muscle,
          category: _selectedCategory,
          sets: sets,
        ),
      );
    }

    if (notifyUser && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Loaded plan: ${plan.name}')),
      );
    }
  }

  void _repeatLastSession(WorkoutSessionRecord last) {
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    _activeExercises.clear();

    _titleController.text = last.title;
    _loadedPlanName = null;
    _selectedMuscle = _matchOption(
      last.muscle,
      _muscleCategories,
      fallback: 'Full Body',
    );
    _selectedCategory = _matchOption(
      last.category,
      _workoutCategories,
      fallback: 'Strength',
    );

    for (final exLog in last.exercises) {
      final parsedNotes = _parseSupersetTagFromNotes(exLog.notes);
      final sets = exLog.sets.isEmpty
          ? [
              _EditableSetEntry(
                weight: 20,
                reps: 10,
                restSeconds: _restPresetSeconds,
                completed: false,
              ),
            ]
          : exLog.sets
              .map(
                (s) => _EditableSetEntry(
                  weight: s.weight,
                  reps: s.reps > 0 ? s.reps : 10,
                  restSeconds: s.restSeconds > 0 ? s.restSeconds : _restPresetSeconds,
                  completed: false,
                  setType: s.setType,
                  rpe: s.rpe,
                ),
              )
              .toList();
      _activeExercises.add(
        _ActiveExerciseEntry(
          exerciseName: exLog.exerciseName,
          muscle: exLog.muscle,
          category: exLog.category,
          supersetGroup: parsedNotes.supersetGroup,
          notes: parsedNotes.cleanNotes,
          sets: sets,
        ),
      );
    }

    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Loaded last session: ${last.title}')),
      );
    }
  }

  void _cycleSupersetGroup(int exIndex) {
    if (exIndex < 0 || exIndex >= _activeExercises.length) return;
    final entry = _activeExercises[exIndex];
    final currentIdx = _supersetCycle.indexOf(entry.supersetGroup);
    final nextIdx = (currentIdx + 1) % _supersetCycle.length;
    HapticFeedback.selectionClick();
    setState(() {
      entry.supersetGroup = _supersetCycle[nextIdx];
    });
  }

  String _inferPlanMuscle(WorkoutPlanRecord plan) {
    final muscles = plan.exercises
        .map((e) => e.muscle.trim())
        .where((m) => m.isNotEmpty)
        .toSet();
    if (muscles.length == 1) {
      return _matchOption(
        muscles.first,
        _muscleCategories,
        fallback: 'Full Body',
      );
    }
    final nameLower = plan.name.toLowerCase();
    if (nameLower.contains('push')) return 'Push';
    if (nameLower.contains('pull')) return 'Pull';
    if (nameLower.contains('leg')) return 'Legs';
    if (nameLower.contains('upper')) return 'Upper Body';
    if (nameLower.contains('lower')) return 'Lower Body';
    return 'Full Body';
  }

  void _addExerciseFromCatalog(ExerciseItem ex, PersonalRecord? pr) {
    final parsed = _parseSetsAndReps(ex.sets);
    final defaultWeight = pr?.maxWeight ??
        (ex.equipment.toLowerCase() == 'bodyweight' ? 0.0 : 20.0);
    final sets = List.generate(
      parsed.setsCount,
      (_) => _EditableSetEntry(
        weight: defaultWeight,
        reps: parsed.reps,
        restSeconds: _restPresetSeconds,
        completed: false,
      ),
    );
    setState(() {
      _activeExercises.add(
        _ActiveExerciseEntry(
          exerciseName: ex.name,
          muscle: ex.muscleGroup,
          category: _selectedCategory,
          sets: sets,
        ),
      );
    });
  }

  void _addCustomExercise(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _activeExercises.add(
        _ActiveExerciseEntry(
          exerciseName: trimmed,
          muscle: _selectedMuscle,
          category: _selectedCategory,
          sets: [
            _EditableSetEntry(
              weight: 20,
              reps: 10,
              restSeconds: _restPresetSeconds,
              completed: false,
            ),
            _EditableSetEntry(
              weight: 20,
              reps: 10,
              restSeconds: _restPresetSeconds,
              completed: false,
            ),
            _EditableSetEntry(
              weight: 20,
              reps: 10,
              restSeconds: _restPresetSeconds,
              completed: false,
            ),
          ],
        ),
      );
    });
  }

  void _removeExercise(int index) {
    setState(() {
      final removed = _activeExercises.removeAt(index);
      removed.dispose();
    });
  }

  void _addSetToExercise(int exIndex) {
    final ex = _activeExercises[exIndex];
    final last = ex.sets.isNotEmpty ? ex.sets.last : null;
    setState(() {
      ex.sets.add(
        _EditableSetEntry(
          weight: last?.weight ?? 20,
          reps: last?.reps ?? 10,
          restSeconds: last?.restSeconds ?? _restPresetSeconds,
          completed: false,
        ),
      );
    });
  }

  void _removeSetFromExercise(int exIndex, int setIndex) {
    setState(() {
      final removed = _activeExercises[exIndex].sets.removeAt(setIndex);
      removed.dispose();
    });
  }

  int get _totalSetCount =>
      _activeExercises.fold(0, (sum, ex) => sum + ex.sets.length);

  int get _completedSetCount => _activeExercises.fold(
        0,
        (sum, ex) => sum + ex.sets.where((s) => s.completed).length,
      );

  double get _completedVolume => _activeExercises.fold(
        0.0,
        (sum, ex) => sum + ex.completedVolume,
      );

  int get _estimatedCalories {
    if (_completedSetCount == 0 && _elapsedSeconds < 20) return 0;
    final mins = _elapsedSeconds / 60.0;
    final raw = (mins * 5.5) + (_completedSetCount * 6.0) + (_completedVolume * 0.015);
    return raw.round().clamp(1, 3500);
  }

  Future<void> _showPlanPicker(AppState state) async {
    if (state.plans.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No saved plans yet. Create one in Plans & Splits!'),
        ),
      );
      return;
    }

    final selectedPlan = await showModalBottomSheet<WorkoutPlanRecord>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _PlanPickerSheet(plans: state.plans),
    );

    if (selectedPlan == null || !mounted) return;

    if (_activeExercises.isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Replace current exercises?'),
          content: Text(
            'Loading "${selectedPlan.name}" will replace the exercises currently in this session.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Keep Current'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: GrindColors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Load Plan'),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }

    _applyPlan(selectedPlan);
  }

  Future<void> _showSwapExercisePicker(AppState state, int exIndex) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _ExercisePickerModal(
        exercises: state.exercises,
        personalRecords: state.personalRecords,
        onPickExercise: (ex) {
          setState(() {
            final current = _activeExercises[exIndex];
            _activeExercises[exIndex] = _ActiveExerciseEntry(
              exerciseName: ex.name,
              muscle: ex.muscleGroup,
              category: current.category,
              sets: current.sets,
            );
          });
          Navigator.of(sheetCtx).pop();
        },
        onAddCustom: (name) {
          final trimmed = name.trim();
          if (trimmed.isNotEmpty) {
            setState(() {
              final current = _activeExercises[exIndex];
              _activeExercises[exIndex] = _ActiveExerciseEntry(
                exerciseName: trimmed,
                muscle: current.muscle,
                category: current.category,
                sets: current.sets,
              );
            });
          }
          Navigator.of(sheetCtx).pop();
        },
      ),
    );
  }

  void _openPlateCalculatorSheet(AppState state, double initialWeight) {
    final isImperial = state.settings.units == 'imperial';
    double barWeight = isImperial ? 45.0 : 20.0;
    double targetWeight = initialWeight > barWeight ? initialWeight : (isImperial ? 135.0 : 60.0);
    final weightCtrl = TextEditingController(text: _formatWeight(targetWeight));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final unit = isImperial ? 'lb' : 'kg';
          final bars = isImperial ? [45.0, 35.0] : [20.0, 15.0, 10.0];
          final platesCatalog = isImperial
              ? [45.0, 35.0, 25.0, 10.0, 5.0, 2.5]
              : [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
          final perSide = <({double plate, int count})>[];
          double remaining = ((targetWeight - barWeight) / 2.0).clamp(0.0, 500.0);
          for (final p in platesCatalog) {
            final count = (remaining + 0.001) ~/ p;
            if (count > 0) {
              perSide.add((plate: p, count: count));
              remaining -= count * p;
            }
          }
          final loadedPerSide = perSide.fold<double>(0.0, (s, e) => s + (e.plate * e.count));
          final achievableTotal = barWeight + (loadedPerSide * 2);

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.calculate_rounded, color: GrindColors.red),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Barbell Plate Calculator',
                          style: GrindText.pageTitle(ctx),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Target Total Weight ($unit)',
                      suffixText: unit,
                    ),
                    onChanged: (raw) {
                      final parsed = double.tryParse(raw.trim());
                      if (parsed != null) {
                        setSheet(() => targetWeight = parsed.clamp(0.0, 1000.0));
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: bars.map((b) {
                      final sel = barWeight == b;
                      return ChoiceChip(
                        label: Text('Bar ${_formatWeight(b)} $unit'),
                        selected: sel,
                        selectedColor: GrindColors.red,
                        labelStyle: TextStyle(color: sel ? Colors.white : null, fontWeight: FontWeight.w700),
                        onSelected: (_) => setSheet(() => barWeight = b),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  GrindSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PER SIDE (${_formatWeight(loadedPerSide)} $unit each)',
                          style: GrindText.eyebrow(GrindColors.cyan),
                        ),
                        const SizedBox(height: 8),
                        if (targetWeight <= barWeight)
                          Text('Use empty ${_formatWeight(barWeight)} $unit bar (no plates needed).',
                              style: GrindText.caption(ctx))
                        else if (perSide.isEmpty)
                          Text('Increment smaller than available plates.', style: GrindText.caption(ctx))
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: perSide
                                .map((e) => GrindStatusBadge(
                                      label: '${e.count}x ${_formatWeight(e.plate)} $unit',
                                      icon: Icons.radio_button_checked_rounded,
                                      color: GrindColors.red,
                                    ))
                                .toList(),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          'Loaded Total: ${_formatWeight(achievableTotal)} $unit',
                          style: GrindText.caption(ctx),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(weightCtrl.dispose);
  }

  Future<void> _showExercisePicker(AppState state) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _ExercisePickerModal(
        exercises: state.exercises,
        personalRecords: state.personalRecords,
        onPickExercise: (ex) {
          _addExerciseFromCatalog(ex, state.personalRecords[ex.name]);
          Navigator.of(sheetCtx).pop();
        },
        onAddCustom: (name) {
          _addCustomExercise(name);
          Navigator.of(sheetCtx).pop();
        },
      ),
    );
  }

  Future<void> _finishAndSaveWorkout() async {
    if (_saving) return;

    if (_activeExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one exercise before saving your workout.'),
        ),
      );
      return;
    }

    var markAllCompleted = false;
    if (_completedSetCount == 0) {
      final hasAnySets = _totalSetCount > 0;
      if (!hasAnySets) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Add at least one set to finish your workout.'),
          ),
        );
        return;
      }

      final choice = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('No sets marked completed'),
          content: const Text(
            'None of your sets are checked off yet. Mark all sets as completed and save this workout?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Keep Editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: GrindColors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Mark All & Save'),
            ),
          ],
        ),
      );
      if (choice != true || !mounted) return;
      markAllCompleted = true;
    }

    if (markAllCompleted) {
      setState(() {
        for (final ex in _activeExercises) {
          for (final s in ex.sets) {
            s.completed = true;
          }
        }
      });
    }

    final exerciseLogs = <WorkoutExerciseLog>[];
    for (final ex in _activeExercises) {
      final completedSets = ex.sets
          .where((s) => s.completed && s.reps > 0)
          .map(
            (s) => ExerciseSetLog(
              reps: s.reps,
              weight: s.weight,
              restSeconds: s.restSeconds,
              completed: true,
              setType: s.setType,
              rpe: s.rpe,
            ),
          )
          .toList();
      if (completedSets.isNotEmpty) {
        exerciseLogs.add(
          WorkoutExerciseLog(
            exerciseName: ex.exerciseName,
            muscle: ex.muscle,
            category: _selectedCategory,
            sets: completedSets,
            notes: _composeSupersetNotes(ex.supersetGroup, ex.notes),
          ),
        );
      }
    }

    if (exerciseLogs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ensure completed sets have at least 1 rep.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    _elapsedRunning = false;
    _restTimer?.cancel();
    _restRunning = false;

    final appState = context.read<AppState>();
    final previousPrs = Map<String, PersonalRecord>.from(appState.personalRecords);

    final totalVolume = exerciseLogs.fold(0.0, (sum, ex) => sum + ex.volume);
    final completedSetsTotal =
        exerciseLogs.fold(0, (sum, ex) => sum + ex.sets.length);
    final durationMinutes = (_elapsedSeconds / 60).ceil().clamp(1, 600);
    final calories = _estimatedCalories > 0
        ? _estimatedCalories
        : ((durationMinutes * 5) + (completedSetsTotal * 6)).clamp(15, 3500);
    final title = _titleController.text.trim().isEmpty
        ? '$_selectedMuscle Workout'
        : _titleController.text.trim();

    final session = WorkoutSessionRecord(
      localId: 'workout-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      category: _selectedCategory,
      muscle: _selectedMuscle,
      durationMinutes: durationMinutes,
      calories: calories,
      totalVolume: totalVolume,
      exercises: exerciseLogs,
      completedAt: DateTime.now(),
    );

    try {
      await appState.logWorkout(session);
      if (!mounted) return;

      final unlockedPrs = <PersonalRecord>[];
      for (final ex in exerciseLogs) {
        final latestPr = appState.personalRecords[ex.exerciseName];
        final prev = previousPrs[ex.exerciseName];
        if (latestPr != null &&
            (prev == null ||
                latestPr.maxWeight > prev.maxWeight ||
                (latestPr.maxWeight == prev.maxWeight &&
                    latestPr.maxReps > prev.maxReps))) {
          unlockedPrs.add(latestPr);
        }
      }

      HapticFeedback.heavyImpact();
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => _WorkoutCompletionDialog(
          session: session,
          completedSets: completedSetsTotal,
          streakDays: appState.currentStreakDays,
          isCloudSynced: appState.isCloudUser && appState.isOnline,
          isCloudUser: appState.isCloudUser,
          unlockedPrs: unlockedPrs,
        ),
      );

      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        _resetSessionForNext();
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save workout: $err')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _resetSessionForNext() {
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    setState(() {
      _activeExercises.clear();
      _loadedPlanName = null;
      _titleController.text = 'Strength Workout';
      _selectedMuscle = 'Full Body';
      _selectedCategory = 'Strength';
      _elapsedAccumulatedMs = 0;
      _elapsedAnchorMs = DateTime.now().millisecondsSinceEpoch;
      _elapsedRunning = true;
      _restRemainingSeconds = _restPresetSeconds;
      _restEndsAtMs = null;
      _restRunning = false;
    });
  }

  Widget _buildElapsedPill() {
    final pillColor = _elapsedRunning ? GrindColors.emerald : GrindColors.amber;
    return InkWell(
      onTap: _toggleElapsed,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: pillColor.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: pillColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _elapsedRunning
                  ? Icons.timer_rounded
                  : Icons.pause_circle_filled_rounded,
              size: 16,
              color: pillColor,
            ),
            const SizedBox(width: 6),
            Text(
              _formatClock(_elapsedSeconds),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: pillColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinishBar(Color surface, Color border, {bool includeSafeArea = true}) {
    final bar = Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border)),
      ),
      child: FilledButton.icon(
        onPressed: _saving ? null : _finishAndSaveWorkout,
        icon: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.check_circle_rounded),
        label: Text(
          _saving ? 'SAVING WORKOUT...' : 'FINISH & SAVE WORKOUT',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 0.6,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: GrindColors.red,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
    return includeSafeArea ? SafeArea(top: false, child: bar) : bar;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    final mainColumn = Column(
      children: [
        if (hasParentScaffold)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            decoration: BoxDecoration(
              color: surface,
              border: Border(bottom: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                const Text(
                  'WORKOUT SESSION',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const CardioStepsScreen()),
                  ),
                  child: const GrindStatusBadge(
                    label: 'Cardio',
                    icon: Icons.directions_run_rounded,
                    color: GrindColors.cyan,
                    compact: true,
                  ),
                ),
                const Spacer(),
                _buildElapsedPill(),
              ],
            ),
          ),
        _RestTimerBanner(
          presetSeconds: _restPresetSeconds,
          remainingSeconds: _restRemainingSeconds,
          isRunning: _restRunning,
          autoRestEnabled: _autoRestOnSet,
          presets: _restPresets,
          onToggleAutoRest: (v) => setState(() => _autoRestOnSet = v),
          onSelectPreset: _selectRestPreset,
          onToggleRun: _toggleRestTimer,
          onReset: _resetRestTimer,
        ),
        Expanded(
          child: GrindPageContainer(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                GrindLayout.gutter(context),
                12,
                GrindLayout.gutter(context),
                28,
              ),
              children: [
              _PlanPickerBanner(
                loadedPlanName: _loadedPlanName,
                planCount: state.plans.length,
                onPickPlan: () => _showPlanPicker(state),
                lastWorkoutTitle:
                    state.workouts.isNotEmpty ? state.workouts.first.title : null,
                onRepeatLast: state.workouts.isNotEmpty
                    ? () => _repeatLastSession(state.workouts.first)
                    : null,
              ),
              const SizedBox(height: 12),
              _LiveTelemetryRow(
                elapsedSeconds: _elapsedSeconds,
                volumeKg: _completedVolume,
                calories: _estimatedCalories,
                completedSets: _completedSetCount,
                totalSets: _totalSetCount,
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Workout Title',
                          hintText: 'e.g. Push Day Hypertrophy',
                          prefixIcon: Icon(Icons.edit_rounded, size: 19),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('muscle-$_selectedMuscle'),
                              initialValue: _selectedMuscle,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Muscle Focus',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              items: _muscleCategories
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(
                                        m,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedMuscle = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('cat-$_selectedCategory'),
                              initialValue: _selectedCategory,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Category',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              items: _workoutCategories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(
                                        c,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedCategory = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'EXERCISES (${_activeExercises.length})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                        color: muted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _showExercisePicker(state),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Exercise'),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red.withValues(alpha: 0.16),
                      foregroundColor: GrindColors.red,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_activeExercises.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.fitness_center_rounded,
                          size: 42,
                          color: muted,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No exercises added yet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add exercises from the 170+ library or load a saved plan above.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _showExercisePicker(state),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add Exercise'),
                              style: FilledButton.styleFrom(
                                backgroundColor: GrindColors.red,
                                foregroundColor: Colors.white,
                              ),
                            ),
                            if (state.plans.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () => _showPlanPicker(state),
                                icon: const Icon(
                                  Icons.playlist_play_rounded,
                                  size: 18,
                                ),
                                label: const Text('Load Plan'),
                              ),
                            if (state.workouts.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _repeatLastSession(state.workouts.first),
                                icon: const Icon(
                                  Icons.replay_rounded,
                                  size: 18,
                                ),
                                label: const Text('Repeat Last Session'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...List.generate(_activeExercises.length, (exIndex) {
                  final ex = _activeExercises[exIndex];
                  final pr = state.personalRecords[ex.exerciseName];
                  final prevHint = state.previousPerformanceHint(ex.exerciseName);
                  return _ActiveExerciseCard(
                    key: ValueKey(ex.uid),
                    entry: ex,
                    personalRecord: pr,
                    previousHint: prevHint,
                    onCycleSuperset: () => _cycleSupersetGroup(exIndex),
                    onSwapExercise: () => _showSwapExercisePicker(state, exIndex),
                    onOpenPlateCalculator: () {
                      final topWeight = ex.sets.isNotEmpty
                          ? ex.sets.map((s) => s.weight).reduce((a, b) => a >= b ? a : b)
                          : 60.0;
                      _openPlateCalculatorSheet(state, topWeight);
                    },
                    onRemoveExercise: () => _removeExercise(exIndex),
                    onAddSet: () => _addSetToExercise(exIndex),
                    onRemoveSet: (setIndex) =>
                        _removeSetFromExercise(exIndex, setIndex),
                    onSetCompletedChanged: (completed) {
                      if (completed && _autoRestOnSet) {
                        _startRestCountdown(_restPresetSeconds);
                      }
                      setState(() {});
                    },
                    onChanged: () => setState(() {}),
                  );
                }),
              if (_activeExercises.isNotEmpty) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _showExercisePicker(state),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Another Exercise'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    side: BorderSide(
                      color: GrindColors.red.withValues(alpha: 0.5),
                    ),
                    foregroundColor: GrindColors.red,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ],
            ),
          ),
        ),
        if (hasParentScaffold && !keyboardOpen)
          _buildFinishBar(surface, border, includeSafeArea: false),
      ],
    );

    if (hasParentScaffold) {
      return mainColumn;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('WORKOUT SESSION'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _buildElapsedPill(),
          ),
        ],
      ),
      bottomNavigationBar: _buildFinishBar(surface, border),
      body: mainColumn,
    );
  }
}

class _RestTimerBanner extends StatelessWidget {
  const _RestTimerBanner({
    required this.presetSeconds,
    required this.remainingSeconds,
    required this.isRunning,
    required this.autoRestEnabled,
    required this.presets,
    required this.onToggleAutoRest,
    required this.onSelectPreset,
    required this.onToggleRun,
    required this.onReset,
  });

  final int presetSeconds;
  final int remainingSeconds;
  final bool isRunning;
  final bool autoRestEnabled;
  final List<int> presets;
  final ValueChanged<bool> onToggleAutoRest;
  final ValueChanged<int> onSelectPreset;
  final VoidCallback onToggleRun;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final progress = presetSeconds > 0
        ? (remainingSeconds / presetSeconds).clamp(0.0, 1.0)
        : 0.0;
    final timerColor = isRunning
        ? GrindColors.amber
        : (remainingSeconds == 0 ? GrindColors.emerald : GrindColors.blue);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: surface,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.hourglass_bottom_rounded, size: 18, color: timerColor),
              const SizedBox(width: 6),
              Text(
                'REST',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: muted,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatClock(remainingSeconds),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: timerColor,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => onToggleAutoRest(!autoRestEnabled),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: autoRestEnabled
                        ? GrindColors.emerald.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: autoRestEnabled ? GrindColors.emerald : border,
                    ),
                  ),
                  child: Text(
                    autoRestEnabled ? 'AUTO' : 'MANUAL',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      color: autoRestEnabled ? GrindColors.emerald : muted,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              IconButton.filledTonal(
                tooltip: isRunning ? 'Pause rest' : 'Start rest',
                onPressed: onToggleRun,
                icon: Icon(
                  isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 18,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: timerColor.withValues(alpha: 0.18),
                  foregroundColor: timerColor,
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Reset rest timer',
                onPressed: onReset,
                icon: Icon(Icons.replay_rounded, size: 18, color: muted),
                style: IconButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: presets.map((sec) {
                  final active = presetSeconds == sec;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => onSelectPreset(sec),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? GrindColors.red.withValues(alpha: 0.16)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active ? GrindColors.red : border,
                          ),
                        ),
                        child: Text(
                          '${sec}s',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: active ? GrindColors.red : muted,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: border,
              valueColor: AlwaysStoppedAnimation<Color>(timerColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanPickerBanner extends StatelessWidget {
  const _PlanPickerBanner({
    required this.loadedPlanName,
    required this.planCount,
    required this.onPickPlan,
    this.lastWorkoutTitle,
    this.onRepeatLast,
  });

  final String? loadedPlanName;
  final int planCount;
  final VoidCallback onPickPlan;
  final String? lastWorkoutTitle;
  final VoidCallback? onRepeatLast;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;

    return Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onPickPlan,
            borderRadius: onRepeatLast != null
                ? const BorderRadius.vertical(top: Radius.circular(18))
                : BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.playlist_add_check_rounded,
                      color: GrindColors.red,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loadedPlanName ?? 'Freestyle Session',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          planCount > 0
                              ? 'Tap to load from $planCount saved plan${planCount == 1 ? '' : 's'}'
                              : 'No saved plans yet — build below',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded),
                ],
              ),
            ),
          ),
          if (onRepeatLast != null && lastWorkoutTitle != null) ...[
            Divider(height: 1, color: border),
            InkWell(
              onTap: onRepeatLast,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.replay_rounded,
                      size: 16,
                      color: GrindColors.cyan,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Repeat Last Session: $lastWorkoutTitle',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: GrindColors.cyan,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Repeat',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: GrindColors.cyan,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: GrindColors.cyan,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveTelemetryRow extends StatelessWidget {
  const _LiveTelemetryRow({
    required this.elapsedSeconds,
    required this.volumeKg,
    required this.calories,
    required this.completedSets,
    required this.totalSets,
  });

  final int elapsedSeconds;
  final double volumeKg;
  final int calories;
  final int completedSets;
  final int totalSets;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            label: 'VOLUME',
            value: '${_formatWeight(volumeKg)} kg',
            color: GrindColors.blue,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricTile(
            label: 'CALORIES',
            value: '~$calories kcal',
            color: GrindColors.amber,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricTile(
            label: 'SETS DONE',
            value: '$completedSets / $totalSets',
            color: GrindColors.emerald,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? GrindColors.darkCard : GrindColors.lightCard;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: color,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ActiveExerciseCard extends StatelessWidget {
  const _ActiveExerciseCard({
    super.key,
    required this.entry,
    required this.personalRecord,
    required this.previousHint,
    required this.onCycleSuperset,
    required this.onSwapExercise,
    required this.onOpenPlateCalculator,
    required this.onRemoveExercise,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onSetCompletedChanged,
    required this.onChanged,
  });

  final _ActiveExerciseEntry entry;
  final PersonalRecord? personalRecord;
  final String? previousHint;
  final VoidCallback onCycleSuperset;
  final VoidCallback onSwapExercise;
  final VoidCallback onOpenPlateCalculator;
  final VoidCallback onRemoveExercise;
  final VoidCallback onAddSet;
  final ValueChanged<int> onRemoveSet;
  final ValueChanged<bool> onSetCompletedChanged;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final pr = personalRecord;
    final hint = previousHint;
    final ssGroup = entry.supersetGroup;
    final ssColor = _supersetBadgeColor(ssGroup) ?? muted;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: ssGroup != null
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: ssColor.withValues(alpha: 0.45)),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.exerciseName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: onCycleSuperset,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: ssGroup != null
                                    ? ssColor.withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: ssGroup != null
                                      ? ssColor.withValues(alpha: 0.55)
                                      : border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.link_rounded,
                                    size: 12,
                                    color: ssGroup != null ? ssColor : muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    ssGroup ?? 'None',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: ssGroup != null ? ssColor : muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Text(
                            entry.muscle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: muted,
                            ),
                          ),
                          Text(
                            'Vol: ${_formatWeight(entry.completedVolume)} kg',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: GrindColors.blue,
                            ),
                          ),
                          if (pr != null)
                            Text(
                              'PR: ${_formatWeight(pr.maxWeight)} kg × ${pr.maxReps}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: GrindColors.emerald,
                              ),
                            ),
                        ],
                      ),
                      if (hint != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: GrindColors.amber.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: GrindColors.amber.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.history_rounded,
                                size: 13,
                                color: GrindColors.amber,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  hint,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: GrindColors.amber,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Plate calculator',
                  onPressed: onOpenPlateCalculator,
                  icon: Icon(
                    Icons.calculate_outlined,
                    color: muted,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Swap exercise',
                  onPressed: onSwapExercise,
                  icon: Icon(
                    Icons.swap_horiz_rounded,
                    color: muted,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Remove exercise',
                  onPressed: onRemoveExercise,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: muted,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: border),
            const SizedBox(height: 10),
            ...List.generate(entry.sets.length, (setIndex) {
              final setEntry = entry.sets[setIndex];
              return _SetEditorRow(
                key: ValueKey(setEntry.uid),
                setNumber: setIndex + 1,
                entry: setEntry,
                onRemove: () => onRemoveSet(setIndex),
                onSetCompletedChanged: onSetCompletedChanged,
                onChanged: onChanged,
              );
            }),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: onAddSet,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text('Add Set'),
              style: TextButton.styleFrom(
                foregroundColor: GrindColors.red,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetEditorRow extends StatelessWidget {
  const _SetEditorRow({
    super.key,
    required this.setNumber,
    required this.entry,
    required this.onRemove,
    required this.onSetCompletedChanged,
    required this.onChanged,
  });

  final int setNumber;
  final _EditableSetEntry entry;
  final VoidCallback onRemove;
  final ValueChanged<bool> onSetCompletedChanged;
  final VoidCallback onChanged;

  static const List<String> _setTypeOrder = ['normal', 'warmup', 'dropset', 'failure'];
  static const List<double?> _rpeChoices = [null, 6.5, 7.0, 7.5, 8.0, 8.5, 9.0, 9.5, 10.0];

  void _cycleSetType() {
    final idx = _setTypeOrder.indexOf(entry.setType);
    entry.setType = _setTypeOrder[(idx + 1) % _setTypeOrder.length];
    onChanged();
  }

  void _cycleRpe() {
    final idx = _rpeChoices.indexOf(entry.rpe);
    entry.rpe = _rpeChoices[(idx + 1) % _rpeChoices.length];
    onChanged();
  }

  ({String tag, Color color}) _setTypeBadge(Color muted) {
    return switch (entry.setType) {
      'warmup' => (tag: 'W$setNumber', color: GrindColors.amber),
      'dropset' => (tag: 'D$setNumber', color: GrindColors.cyan),
      'failure' => (tag: 'F$setNumber', color: GrindColors.purple),
      _ => (tag: 'SET $setNumber', color: entry.completed ? GrindColors.emerald : muted),
    };
  }

  void _nudgeWeight(double delta) {
    final next = (entry.weight + delta).clamp(0.0, 999.0);
    entry.weight = next;
    entry.weightController.text = _formatWeight(next);
    onChanged();
  }

  void _nudgeReps(int delta) {
    final next = (entry.reps + delta).clamp(0, 300);
    entry.reps = next;
    entry.repsController.text = next.toString();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final bg = entry.completed
        ? GrindColors.emerald.withValues(alpha: 0.10)
        : (isDark ? GrindColors.darkSurface : GrindColors.lightBg);

    final setBadge = _setTypeBadge(muted);
    final rpeLabel = entry.rpe == null
        ? 'RPE'
        : 'RPE ${entry.rpe == entry.rpe!.roundToDouble() ? entry.rpe!.round() : entry.rpe}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: entry.completed
              ? GrindColors.emerald.withValues(alpha: 0.45)
              : border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Tooltip(
                message: 'Tap to switch Normal / Warm-up (W) / Drop (D) / Failure (F)',
                child: InkWell(
                  onTap: _cycleSetType,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: setBadge.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      setBadge.tag,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: setBadge.color,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Tap to log RPE (Rate of Perceived Exertion)',
                child: InkWell(
                  onTap: _cycleRpe,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: entry.rpe != null
                          ? GrindColors.red.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: entry.rpe != null ? GrindColors.red.withValues(alpha: 0.45) : border,
                      ),
                    ),
                    child: Text(
                      rpeLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: entry.rpe != null ? GrindColors.red : muted,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_formatWeight(entry.weight * entry.reps)} kg',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Tooltip(
                message: entry.completed ? 'Set completed' : 'Mark set complete',
                child: Checkbox(
                  value: entry.completed,
                  activeColor: GrindColors.emerald,
                  visualDensity: VisualDensity.compact,
                  onChanged: (val) {
                    final checked = val ?? false;
                    entry.completed = checked;
                    onSetCompletedChanged(checked);
                  },
                ),
              ),
              IconButton(
                tooltip: 'Remove set',
                onPressed: onRemove,
                icon: Icon(Icons.close_rounded, size: 17, color: muted),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _StepperNumberField(
                  label: 'Weight (kg)',
                  controller: entry.weightController,
                  allowDecimal: true,
                  onDecrement: () => _nudgeWeight(-2.5),
                  onIncrement: () => _nudgeWeight(2.5),
                  onSubmittedText: (raw) {
                    entry.weight = (double.tryParse(raw) ?? 0).clamp(0.0, 999.0);
                    onChanged();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StepperNumberField(
                  label: 'Reps',
                  controller: entry.repsController,
                  allowDecimal: false,
                  onDecrement: () => _nudgeReps(-1),
                  onIncrement: () => _nudgeReps(1),
                  onSubmittedText: (raw) {
                    entry.reps = (int.tryParse(raw) ?? 0).clamp(0, 300);
                    onChanged();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperNumberField extends StatelessWidget {
  const _StepperNumberField({
    required this.label,
    required this.controller,
    required this.allowDecimal,
    required this.onDecrement,
    required this.onIncrement,
    required this.onSubmittedText,
  });

  final String label;
  final TextEditingController controller;
  final bool allowDecimal;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final ValueChanged<String> onSubmittedText;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: muted,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            _StepperMiniButton(
              icon: Icons.remove_rounded,
              borderColor: border,
              onTap: onDecrement,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: allowDecimal,
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 9,
                  ),
                ),
                onChanged: onSubmittedText,
              ),
            ),
            const SizedBox(width: 4),
            _StepperMiniButton(
              icon: Icons.add_rounded,
              borderColor: border,
              onTap: onIncrement,
            ),
          ],
        ),
      ],
    );
  }
}

class _StepperMiniButton extends StatelessWidget {
  const _StepperMiniButton({
    required this.icon,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 32,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Icon(icon, size: 17),
      ),
    );
  }
}

class _PlanPickerSheet extends StatelessWidget {
  const _PlanPickerSheet({required this.plans});

  final List<WorkoutPlanRecord> plans;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: muted.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Row(
              children: [
                Text(
                  'LOAD SAVED PLAN',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              itemCount: plans.length,
              itemBuilder: (_, index) {
                final plan = plans[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    onTap: () => Navigator.of(context).pop(plan),
                    title: Text(
                      plan.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${plan.category} • ${plan.exercises.length} exercise${plan.exercises.length == 1 ? '' : 's'}',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                    trailing: const Icon(
                      Icons.play_circle_fill_rounded,
                      color: GrindColors.red,
                      size: 28,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ExercisePickerModal extends StatefulWidget {
  const _ExercisePickerModal({
    required this.exercises,
    required this.personalRecords,
    required this.onPickExercise,
    required this.onAddCustom,
  });

  final List<ExerciseItem> exercises;
  final Map<String, PersonalRecord> personalRecords;
  final ValueChanged<ExerciseItem> onPickExercise;
  final ValueChanged<String> onAddCustom;

  @override
  State<_ExercisePickerModal> createState() => _ExercisePickerModalState();
}

class _ExercisePickerModalState extends State<_ExercisePickerModal> {
  static const List<String> _muscles = [
    'All',
    'Chest',
    'Back',
    'Legs',
    'Shoulders',
    'Arms',
    'Abs / Core',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _muscle = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ExerciseItem> get _filtered {
    final q = _query.trim().toLowerCase();
    return widget.exercises.where((ex) {
      if (_muscle != 'All') {
        if (_muscle == 'Abs / Core') {
          final key = ex.muscleKey.toLowerCase();
          final grp = ex.muscleGroup.toLowerCase();
          if (key != 'abs' && !grp.contains('ab') && !grp.contains('core')) {
            return false;
          }
        } else if (ex.muscleGroup.toLowerCase() != _muscle.toLowerCase()) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${ex.name} ${ex.muscleGroup} ${ex.equipment}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final list = _filtered;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Container(
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: border)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: 'Search ${widget.exercises.length} exercises...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _muscles.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final m = _muscles[idx];
                    final selected = m == _muscle;
                    return ChoiceChip(
                      label: Text(
                        m,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      selected: selected,
                      selectedColor: GrindColors.red,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : null,
                      ),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _muscle = m),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              if (_query.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => widget.onAddCustom(_query.trim()),
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: Text('Add custom "${_query.trim()}"'),
                      style: TextButton.styleFrom(
                        foregroundColor: GrindColors.red,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: list.length,
                  itemBuilder: (_, index) {
                    final ex = list[index];
                    final pr = widget.personalRecords[ex.name];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => widget.onPickExercise(ex),
                        title: Text(
                          ex.name,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${ex.muscleGroup} • ${ex.equipment} • ${ex.sets}'
                          '${pr != null ? ' • PR ${_formatWeight(pr.maxWeight)}kg' : ''}',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                        trailing: const Icon(
                          Icons.add_circle_rounded,
                          color: GrindColors.red,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WorkoutCompletionDialog extends StatefulWidget {
  const _WorkoutCompletionDialog({
    required this.session,
    required this.completedSets,
    required this.streakDays,
    required this.isCloudSynced,
    required this.isCloudUser,
    required this.unlockedPrs,
  });

  final WorkoutSessionRecord session;
  final int completedSets;
  final int streakDays;
  final bool isCloudSynced;
  final bool isCloudUser;
  final List<PersonalRecord> unlockedPrs;

  @override
  State<_WorkoutCompletionDialog> createState() =>
      _WorkoutCompletionDialogState();
}

class _WorkoutCompletionDialogState extends State<_WorkoutCompletionDialog> {
  bool _sharing = false;
  bool _shared = false;

  String _buildCommunityPostText() {
    final s = widget.session;
    final buf = StringBuffer()
      ..writeln('Crushed "${s.title}" on GRIND-X!')
      ..writeln(
        '${s.durationMinutes} min • ${_formatWeight(s.totalVolume)} kg volume • ${widget.completedSets} sets • ~${s.calories} kcal',
      );
    if (widget.unlockedPrs.isNotEmpty) {
      final prSummary = widget.unlockedPrs
          .map((p) =>
              '${p.exerciseName} (${_formatWeight(p.maxWeight)} kg × ${p.maxReps})')
          .join(', ');
      buf.writeln('New PRs: $prSummary');
    }
    buf.write('Streak: ${widget.streakDays} day${widget.streakDays == 1 ? '' : 's'} strong!');
    return buf.toString();
  }

  Future<void> _shareToCommunity() async {
    if (_sharing || _shared) return;
    setState(() => _sharing = true);
    final state = context.read<AppState>();
    try {
      await state.createCommunityPost(_buildCommunityPostText(), 'PRs');
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _shared = true;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              state.isCloudUser && state.isOnline
                  ? 'Workout shared to Community Feed!'
                  : 'Workout post saved offline & queued for Community Feed!',
            ),
          ),
        );
    } catch (e) {
      if (mounted) {
        setState(() => _sharing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share workout: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: GrindColors.emerald.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                color: GrindColors.emerald,
                size: 40,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'WORKOUT CRUSHED!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.session.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: muted,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                _SummaryStatChip(
                  label: 'Duration',
                  value: '${widget.session.durationMinutes} min',
                  color: GrindColors.blue,
                ),
                _SummaryStatChip(
                  label: 'Volume',
                  value: '${_formatWeight(widget.session.totalVolume)} kg',
                  color: GrindColors.emerald,
                ),
                _SummaryStatChip(
                  label: 'Sets',
                  value: '${widget.completedSets}',
                  color: GrindColors.red,
                ),
                _SummaryStatChip(
                  label: 'Calories',
                  value: '~${widget.session.calories} kcal',
                  color: GrindColors.amber,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: GrindColors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.local_fire_department_rounded,
                    color: GrindColors.amber,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${widget.streakDays} day active streak!',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: GrindColors.amber,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.unlockedPrs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GrindColors.emerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: GrindColors.emerald.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NEW PERSONAL RECORDS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        color: GrindColors.emerald,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...widget.unlockedPrs.map(
                      (pr) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '• ${pr.exerciseName}: ${_formatWeight(pr.maxWeight)} kg × ${pr.maxReps}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              widget.isCloudSynced
                  ? 'Saved locally & synced to cloud'
                  : (widget.isCloudUser
                      ? 'Saved offline — queued for cloud sync'
                      : 'Saved locally on device (Offline mode)'),
              style: TextStyle(fontSize: 11.5, color: muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      actions: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: (_sharing || _shared) ? null : _shareToCommunity,
              icon: _sharing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      _shared
                          ? Icons.check_circle_rounded
                          : Icons.share_rounded,
                      size: 18,
                      color: _shared ? GrindColors.emerald : GrindColors.red,
                    ),
              label: Text(
                _shared
                    ? 'Shared to Community!'
                    : 'Share Workout to Community',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: _shared ? GrindColors.emerald : null,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                side: BorderSide(
                  color: _shared
                      ? GrindColors.emerald.withValues(alpha: 0.6)
                      : GrindColors.red.withValues(alpha: 0.5),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: GrindColors.red,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Done',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryStatChip extends StatelessWidget {
  const _SummaryStatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 114,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ActiveExerciseEntry {
  _ActiveExerciseEntry({
    required this.exerciseName,
    required this.muscle,
    required this.category,
    required this.sets,
    this.supersetGroup,
    this.notes = '',
  }) : uid = '${DateTime.now().microsecondsSinceEpoch}-$exerciseName';

  final String uid;
  final String exerciseName;
  final String muscle;
  final String category;
  final List<_EditableSetEntry> sets;
  String? supersetGroup;
  String notes;

  double get completedVolume => sets
      .where((s) => s.completed)
      .fold(0.0, (sum, s) => sum + (s.weight * s.reps));

  void dispose() {
    for (final s in sets) {
      s.dispose();
    }
  }
}

class _EditableSetEntry {
  _EditableSetEntry({
    required this.weight,
    required this.reps,
    this.restSeconds = 60,
    this.completed = false,
    this.setType = 'normal',
    this.rpe,
  })  : uid = '${_counter++}-${DateTime.now().microsecondsSinceEpoch}',
        weightController = TextEditingController(text: _formatWeight(weight)),
        repsController = TextEditingController(text: reps.toString());

  static int _counter = 0;

  final String uid;
  double weight;
  int reps;
  int restSeconds;
  bool completed;
  String setType;
  double? rpe;
  final TextEditingController weightController;
  final TextEditingController repsController;

  void dispose() {
    weightController.dispose();
    repsController.dispose();
  }
}

String _matchOption(
  String raw,
  List<String> options, {
  required String fallback,
}) {
  final lower = raw.trim().toLowerCase();
  for (final opt in options) {
    if (opt.toLowerCase() == lower) return opt;
  }
  return fallback;
}

int _parseInitialReps(String repsRaw) {
  final match = RegExp(r'\d+').firstMatch(repsRaw);
  if (match == null) return 10;
  return (int.tryParse(match.group(0)!) ?? 10).clamp(1, 200);
}

({int setsCount, int reps}) _parseSetsAndReps(String setsStr) {
  final match = RegExp(r'^(\d+)\s*[xX×]\s*(\d+)').firstMatch(setsStr.trim());
  if (match != null) {
    final s = (int.tryParse(match.group(1)!) ?? 3).clamp(1, 15);
    final r = (int.tryParse(match.group(2)!) ?? 10).clamp(1, 200);
    return (setsCount: s, reps: r);
  }
  return (setsCount: 3, reps: 10);
}

String _formatClock(int totalSeconds) {
  final clamped = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = clamped ~/ 3600;
  final mins = (clamped % 3600) ~/ 60;
  final secs = clamped % 60;
  final mm = mins.toString().padLeft(2, '0');
  final ss = secs.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$mm:$ss';
  }
  return '$mm:$ss';
}

String _formatWeight(double value) {
  if (value.truncateToDouble() == value) {
    return value.toInt().toString();
  }
  return value.toStringAsFixed(1);
}

Color? _supersetBadgeColor(String? group) {
  switch (group) {
    case 'SS-A':
      return GrindColors.purple;
    case 'SS-B':
      return GrindColors.cyan;
    case 'SS-C':
      return GrindColors.amber;
    default:
      return null;
  }
}

String _composeSupersetNotes(String? supersetGroup, String existingNotes) {
  final stripped = existingNotes
      .replaceAll(RegExp(r'\[SS-[ABC]\]'), '')
      .trim();
  if (supersetGroup == null || supersetGroup.isEmpty) {
    return stripped;
  }
  return stripped.isEmpty ? '[$supersetGroup]' : '[$supersetGroup] $stripped';
}

({String? supersetGroup, String cleanNotes}) _parseSupersetTagFromNotes(
  String rawNotes,
) {
  final match = RegExp(r'\[(SS-[ABC])\]').firstMatch(rawNotes);
  final group = match?.group(1);
  final clean = rawNotes
      .replaceAll(RegExp(r'\[SS-[ABC]\]'), '')
      .trim();
  return (supersetGroup: group, cleanNotes: clean);
}

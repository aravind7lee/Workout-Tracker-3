import '../widgets/grind_photo.dart';
import '../services/workout_platform.dart';
import '../services/workout_sounds.dart';
import '../widgets/set_value_ruler.dart';
import 'chats_community_screen.dart';
import 'activity_history_screen.dart';
import 'dart:async';
import 'dart:math' as math;
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import '../widgets/ghost_lifter.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/fcm_service.dart';

import '../models/app_models.dart';
import '../models/workout_tip.dart';
import '../data/muscle_focus.dart';
import '../data/weight_format.dart';
import '../widgets/muscle_focus_diagram.dart';
import '../widgets/exercise_set_setup.dart';
import '../state/app_state.dart';
import '../state/workout_start.dart';
import '../state/live_workout.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/grind_glass_button.dart';
import 'cardio_steps_screen.dart';
import 'form_check_screen.dart';
import 'pr_celebration_screen.dart';
import 'pr_capsules_screen.dart';
import 'warmup_screen.dart';
import 'workout_feedback_screen.dart';

class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({
    super.key,
    this.initialPlan,
    this.initialExercise,
    this.recoverDraft = false,
    this.active = true,
    this.launchRequest = 0,
    this.launchPlan,
    this.todayStart,
  });

  final WorkoutPlanRecord? initialPlan;
  final ExerciseItem? initialExercise;
  final bool recoverDraft;
  final bool active;
  final int launchRequest;
  final WorkoutPlanRecord? launchPlan;
  final WorkoutStart? todayStart;

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen>
    with WidgetsBindingObserver {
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

  WorkoutFeedback _feedback = (rating: null, notes: '');
  String? _finishLocalId;
  late final AppState _appState;
  late final String? _draftOwnerId;
  Timer? _draftTimer;
  bool _restoringDraft = false;
  WorkoutTip? _visibleTip;
  bool _restored = false;
  bool _draftCommitted = false;
  WorkoutSessionClock _clock = WorkoutSessionClock();
  final TextEditingController _titleController = TextEditingController();
  String? _lastCompletedSet;
  final List<_ActiveExerciseEntry> _activeExercises = [];

  String _selectedMuscle = 'Full Body';
  String _selectedCategory = 'Strength';
  String? _loadedPlanName;

  // Elapsed workout timer (wall-clock accurate across app backgrounding)
  Timer? _elapsedTimer;
  Stopwatch get _workoutClock => _clock.elapsed;
  bool _workoutStarted = false;
  bool get _elapsedRunning => _workoutClock.isRunning;

  // Rest countdown timer
  List<int> _restPresets = const [60, 90, 120];
  int _restPresetSeconds = 60;
  int get _restRemainingSeconds => _clock.restRemainingSeconds;
  set _restRemainingSeconds(int value) => _clock.restRemainingSeconds = value;
  int? get _restEndsAtMs => _clock.restEndsAtMs;
  set _restEndsAtMs(int? value) => _clock.restEndsAtMs = value;
  bool get _restRunning => _clock.restRunning;
  set _restRunning(bool value) => _clock.restRunning = value;
  bool _autoRestOnSet = true;
  final Object _editor = Object();
  Object get _restAlertOwner => _appState.liveWorkout;
  RestAlertStatus _restAlertStatus = RestAlertStatus.unavailable;
  bool _restPermissionMessageShown = false;
  bool _wakeEnabled = false;
  static Future<void> _wakeWrites = Future.value();

  void _updateWakeLock(bool enabled) {
    if (_wakeEnabled == enabled) return;
    _wakeEnabled = enabled;
    _wakeWrites = _wakeWrites
        .then((_) => WakelockPlus.toggle(enable: enabled))
        .catchError((Object error) {
      if (error is! MissingPluginException) {
        debugPrint('GrindX wake lock failed: ${error.runtimeType}');
      }
    });
  }

  Future<void> _refreshRestAlert(int? deadline) async {
    _restAlertStatus = RestAlertStatus.unavailable;
    final status = await FcmService.instance.updateRestAlert(
      deadline == null ? null : DateTime.fromMillisecondsSinceEpoch(deadline),
      owner: _restAlertOwner,
      cue: _appState.restCue,
    );
    if (!mounted ||
        deadline == null ||
        deadline != _restEndsAtMs ||
        !_restRunning) {
      return;
    }
    _restAlertStatus = status;
    if (status == RestAlertStatus.exact ||
        _restPermissionMessageShown ||
        !FcmService.isSupportedMobilePlatform) {
      return;
    }
    _restPermissionMessageShown = true;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(GrindMessage(
      content: Text(status == RestAlertStatus.delayed
          ? 'Exact alarms are off. Rest alerts may arrive late in the background.'
          : 'Enable GrindX notifications for rest alerts when your phone is locked.'),
    ));
  }

  bool _saving = false;
  bool _reviewingFinish = false;
  bool _oneHand = false;
  bool _changingHandMode = false;
  String? _focusedSet;
  final Set<String> _soundedSets = {};
  final _recordSoundPeaks = <String, ({double weight, int reps})>{};
  static const _oneHandKey = 'oneHandWorkout';

  Future<void> _loadHandMode() async {
    try {
      final data = await _appState.loadFeatureData();
      if (mounted && !_changingHandMode) {
        super.setState(() => _oneHand = data[_oneHandKey] == true);
      }
    } catch (_) {
      // The full editor is available when local preferences cannot be read.
    }
  }

  Future<void> _changeHandMode(bool value) async {
    if (_changingHandMode || value == _oneHand) return;
    GrindHaptics.selection();
    setState(() {
      _changingHandMode = true;
      _oneHand = value;
    });
    try {
      await _appState.updateFeatureData(_oneHandKey, (_) => value);
    } catch (_) {
      if (!mounted) return;
      setState(() => _oneHand = !value);
      ScaffoldMessenger.of(context).showSnackBar(
        GrindMessage(content: const Text('Could not save workout view.')),
      );
    } finally {
      if (mounted) setState(() => _changingHandMode = false);
    }
  }

  int get _elapsedSeconds => _clock.elapsedSeconds;

  @override
  void initState() {
    super.initState();
    final appState = _appState = context.read<AppState>();
    _draftOwnerId = appState.currentUser?.id;
    if (appState.initialized) unawaited(_loadHandMode());
    final defaultRest = appState.settings.defaultRestSeconds.clamp(15, 600);
    _restPresetSeconds = defaultRest;
    _restRemainingSeconds = defaultRest;
    _restPresets = (<int>{..._baseRestPresets, defaultRest}.toList()..sort());
    WorkoutPlatform.setActionListener(_onPlatformAction);
    unawaited(WorkoutPlatform.takeQueuedActions());
    unawaited(_checkLockScreen());

    final plan = widget.initialPlan;
    final initialEx = widget.initialExercise;
    if (plan != null) {
      _applyPlan(plan, notifyUser: false);
    } else if (initialEx != null) {
      _preloadInitialExercise(
          initialEx, appState.personalRecords[initialEx.name]);
    } else {
      _titleController.text = 'Strength Workout';
    }
    WidgetsBinding.instance.addObserver(this);
    _titleController.addListener(_scheduleDraftWrite);
    if (widget.todayStart != null) {
      _restoringDraft = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_restoreStrengthDraft());
      });
    } else if (widget.recoverDraft && appState.initialized) {
      _beginRecovery();
    } else if (widget.launchRequest > 0) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _applyLaunchRequest());
    }
  }

  @override
  void didUpdateWidget(covariant WorkoutSessionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active) _visibleTip = null;
    if (widget.launchRequest != oldWidget.launchRequest) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _applyLaunchRequest());
    }
    if (widget.recoverDraft &&
        widget.active &&
        !oldWidget.active &&
        !_workoutStarted &&
        _appState.liveWorkout.value != null) {
      _beginRecovery();
    }
  }

  void _applyLaunchRequest() {
    if (!mounted || !widget.active || _restoringDraft || _workoutStarted) {
      return;
    }
    if (_appState.liveWorkout.value != null) {
      _beginRecovery();
      return;
    }
    final plan = widget.launchPlan;
    if (plan == null || _activeExercises.isNotEmpty) return;
    _applyPlan(plan, notifyUser: false);
    _startWorkout();
  }

  void _beginRecovery() {
    if (_restoringDraft || _workoutStarted) return;
    _restoringDraft = true;
    unawaited(_restoreStrengthDraft());
  }

  Future<void> _restoreStrengthDraft() async {
    var canStart = false;
    try {
      final live = _appState.liveWorkout;
      if (live.value != null && !live.isEditing(_editor)) {
        if (widget.todayStart != null) live.handoff();
        await live.editorReleased;
        if (!mounted || _draftOwnerId != _appState.currentUser?.id) return;
      }
      final draft = await _appState.loadStrengthDraft();
      if (!mounted) return;
      if (draft == null) {
        canStart = true;
        return;
      }
      final session = WorkoutSessionRecord.fromJson(draft);
      if (_appState.workouts
          .any((workout) => workout.localId == session.localId)) {
        _queueDraft(null);
        canStart = true;
        return;
      }
      final activeClock = live.clock;
      if (session.exercises.isEmpty ||
          !live.claim(_editor, clock: _clock, onHandoff: _yieldEditor)) {
        return;
      }
      final imperial = _appState.settings.units == 'imperial';
      final shattered =
          (draft['ghostWins'] as List?)?.whereType<String>().toSet() ??
              const <String>{};
      final active = [
        for (final (exerciseIndex, exercise) in session.exercises.indexed)
          _ActiveExerciseEntry(
            exerciseName: exercise.exerciseName,
            muscle: exercise.muscle,
            category: exercise.category,
            notes: _parseSupersetTagFromNotes(exercise.notes).cleanNotes,
            supersetGroup:
                _parseSupersetTagFromNotes(exercise.notes).supersetGroup,
            sets: [
              for (final (setIndex, set) in exercise.sets.indexed)
                _EditableSetEntry(
                    weight: set.weight,
                    reps: set.reps,
                    restSeconds: set.restSeconds,
                    completed: set.completed,
                    setType: set.setType,
                    rpe: set.rpe,
                    isImperial: imperial)
                  ..ghostShattered =
                      shattered.contains('$exerciseIndex:$setIndex'),
            ],
          ),
      ];
      super.setState(() {
        _titleController.text = session.title;
        _selectedCategory = _matchOption(session.category, _workoutCategories,
            fallback: 'Strength');
        _selectedMuscle = _matchOption(session.muscle, _muscleCategories,
            fallback: 'Full Body');
        _finishLocalId = session.localId;
        _restPresetSeconds =
            (draft['restPreset'] as int? ?? _restPresetSeconds).clamp(15, 600);
        _restPresets = ({..._restPresets, _restPresetSeconds}.toList()..sort());
        if (activeClock != null) {
          _clock = activeClock;
          _restAlertStatus = RestAlertStatus.exact;
        } else {
          _clock.carriedSeconds =
              (draft['elapsedSeconds'] as int? ?? 0).clamp(0, 86400);
          _restRemainingSeconds =
              (draft['restRemaining'] as int? ?? _restPresetSeconds)
                  .clamp(0, 600);
          final deadline = draft['restDeadline'] as int?;
          if (deadline != null &&
              deadline > DateTime.now().millisecondsSinceEpoch) {
            _restEndsAtMs = deadline;
            _restRunning = true;
            _restAlertStatus = RestAlertStatus.exact;
            _restRemainingSeconds =
                ((deadline - DateTime.now().millisecondsSinceEpoch) / 1000)
                    .ceil();
          } else if (deadline != null) {
            _restRemainingSeconds = 0;
          }
        }
        _autoRestOnSet = draft['autoRest'] != false;
        _feedback = (rating: session.rating, notes: session.notes);
        _workoutStarted = true;
        _restored = !_elapsedRunning;
        for (final exercise in _activeExercises) {
          exercise.dispose();
        }
        _activeExercises
          ..clear()
          ..addAll(active);
      });
    } catch (error) {
      debugPrint('Could not recover strength workout: ${error.runtimeType}');
    } finally {
      if (mounted) {
        super.setState(() => _restoringDraft = false);
        if (_workoutStarted) {
          _publishWorkout();
          _startElapsedTicker();
        } else if (widget.todayStart case final today?) {
          if (canStart &&
              _draftOwnerId == _appState.currentUser?.id &&
              _appState.liveWorkout.value == null) {
            if (today.plan case final plan?) {
              _applyPlan(plan, notifyUser: false);
            } else if (today.previous case final previous?) {
              _repeatLastSession(previous, notifyUser: false);
            }
            if (_activeExercises.isNotEmpty) _startWorkout();
          }
        } else if (widget.launchRequest > 0 &&
            _appState.liveWorkout.value == null) {
          _applyLaunchRequest();
        }
      }
    }
  }

  void _yieldEditor() {
    _writeStrengthDraft();
    _elapsedTimer?.cancel();
    _appState.liveWorkout.release(_editor);
    _updateWakeLock(false);
    super.setState(() {
      _workoutStarted = false;
      _restored = false;
      for (final exercise in _activeExercises) {
        exercise.dispose();
      }
      _activeExercises.clear();
      _clock = WorkoutSessionClock();
      _finishLocalId = null;
      _titleController.text = 'Strength Workout';
    });
  }

  void _queueDraft(Map<String, dynamic>? draft) {
    unawaited(_appState.saveStrengthDraft(_draftOwnerId, draft));
  }

  List<WorkoutExerciseLog> _snapshotExercises() => [
        for (final exercise in _activeExercises)
          WorkoutExerciseLog(
            exerciseName: exercise.exerciseName,
            muscle: exercise.muscle,
            category: exercise.category,
            notes:
                _composeSupersetNotes(exercise.supersetGroup, exercise.notes),
            sets: [
              for (final set in exercise.sets)
                ExerciseSetLog(
                  weight: set.weight,
                  reps: set.reps,
                  restSeconds: set.restSeconds,
                  completed: set.completed,
                  setType: set.setType,
                  rpe: set.rpe,
                ),
            ],
          ),
      ];

  void _publishWorkout() {
    final live = _appState.liveWorkout;
    if (!_workoutStarted || _draftCommitted || !live.isEditing(_editor)) return;
    final (exercise, set, count) =
        LiveWorkoutSnapshot.nextSetOf(_snapshotExercises());
    final deadline = _restEndsAtMs;
    live.publish(
        _editor,
        LiveWorkoutSnapshot(
          id: _finishLocalId ??=
              'workout-${DateTime.now().microsecondsSinceEpoch}',
          exercise: exercise,
          setNumber: set,
          setCount: count,
          paused: !_elapsedRunning,
          restDeadline: deadline == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(deadline),
        ));
  }

  void _writeStrengthDraft() {
    _draftTimer?.cancel();
    if (!_workoutStarted ||
        _draftCommitted ||
        _restoringDraft ||
        !_appState.liveWorkout.isEditing(_editor)) {
      return;
    }
    final id =
        _finishLocalId ??= 'workout-${DateTime.now().microsecondsSinceEpoch}';
    _queueDraft({
      'localId': id,
      'title': _titleController.text,
      'category': _selectedCategory,
      'muscle': _selectedMuscle,
      'notes': _feedback.notes,
      'rating': _feedback.rating,
      'elapsedSeconds': _elapsedSeconds,
      'restPreset': _restPresetSeconds,
      'restRemaining': _restRemainingSeconds,
      'restDeadline': _restEndsAtMs,
      'autoRest': _autoRestOnSet,
      'ghostWins': [
        for (final (exerciseIndex, exercise) in _activeExercises.indexed)
          for (final (setIndex, set) in exercise.sets.indexed)
            if (set.ghostShattered) '$exerciseIndex:$setIndex',
      ],
      'exercises':
          _snapshotExercises().map((exercise) => exercise.toJson()).toList(),
    });
  }

  void _scheduleDraftWrite() {
    if (!_appState.initialized ||
        !_workoutStarted ||
        _draftCommitted ||
        _restoringDraft) {
      return;
    }
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 350), _writeStrengthDraft);
  }

  @override
  void setState(VoidCallback fn) {
    final deadline = _restEndsAtMs;
    super.setState(fn);
    if (deadline != _restEndsAtMs) unawaited(_refreshRestAlert(_restEndsAtMs));
    _publishWorkout();
    _scheduleDraftWrite();
  }

  bool _lockScreenBlocked = false;
  bool _lockScreenHintClosed = false;

  /// Notifications off means no lock-screen timer; say so in the workout.
  Future<void> _checkLockScreen() async {
    final allowed = await WorkoutPlatform.invoke<bool>('notificationsAllowed');
    if (mounted && (allowed == false) != _lockScreenBlocked) {
      super.setState(() => _lockScreenBlocked = allowed == false);
    }
  }

  /// "Skip rest" or "Done set" from the lock-screen notification.
  void _onPlatformAction(String action) {
    if (!mounted) return;
    if (_restoringDraft) {
      // The saved workout is still loading; apply the tap once it is back.
      Timer(const Duration(milliseconds: 300), () => _onPlatformAction(action));
      return;
    }
    if (!_workoutStarted || _saving || _draftCommitted) return;
    if (!_appState.liveWorkout.isEditing(_editor)) return;
    if (action == 'skip') {
      if (!_restRunning && _restEndsAtMs == null) return;
      setState(() {
        _restEndsAtMs = null;
        _restRemainingSeconds = 0;
        _restRunning = false;
      });
      _writeStrengthDraft();
      return;
    }
    for (final exercise in _activeExercises) {
      for (final set in exercise.sets) {
        if (!set.completed) {
          _completeSet(exercise, set, true);
          _writeStrengthDraft();
          return;
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _updateWakeLock(false);
    if (state == AppLifecycleState.resumed) {
      unawaited(WorkoutPlatform.takeQueuedActions());
      unawaited(_checkLockScreen());
    }
    if (state == AppLifecycleState.resumed && mounted) super.setState(() {});
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _writeStrengthDraft();
    }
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
    final parsed = parseExercisePrescription(ex.sets);
    final defaultWeight = pr?.maxWeight ??
        (ex.equipment.toLowerCase() == 'bodyweight' ? 0.0 : 20.0);
    final isImperial = context.read<AppState>().settings.units == 'imperial';
    final sets = List.generate(
      parsed.setsCount,
      (_) => _EditableSetEntry(
        weight: defaultWeight,
        reps: parsed.reps,
        restSeconds: _restPresetSeconds,
        completed: false,
        isImperial: isImperial,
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
    WorkoutPlatform.setActionListener(null);
    _updateWakeLock(false);
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    _writeStrengthDraft();
    _appState.liveWorkout.release(_editor);
    _elapsedTimer?.cancel();
    _titleController.dispose();
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    super.dispose();
  }

  int? _lastCountdownCue;

  /// Exercises whose record was already celebrated in this workout.
  final Set<String> _celebratedLive = {};

  /// Full-screen record moment the moment a set beats the best.
  Future<void> _celebrateRecord(
      String name, double weight, int reps, PersonalRecord? previous) async {
    await Future<void>.delayed(Duration.zero);
    if (!mounted || !widget.active) return;
    unawaited(GrindHaptics.heavy());
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    await Navigator.of(context, rootNavigator: true).push(RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
      transitionBuilder: (context, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
      pageBuilder: (_, __, ___) => PrCelebrationScreen(
        record: PersonalRecord(
            exerciseName: name,
            maxWeight: weight,
            maxReps: reps,
            achievedAt: DateTime.now()),
        previousWeight: previous?.maxWeight,
        previousReps: previous?.maxReps,
      ),
    ));
  }

  void _startElapsedTicker() {
    _elapsedTimer?.cancel();
    if (!_elapsedRunning && !_restRunning) return;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restRunning && _restEndsAtMs != null) {
        final rem =
            ((_restEndsAtMs! - DateTime.now().millisecondsSinceEpoch) / 1000)
                .ceil();
        final foreground =
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
        if (rem <= 0) {
          _restEndsAtMs = null;
          _restRemainingSeconds = 0;
          _restRunning = false;
          _lastCountdownCue = null;
          _publishWorkout();
          _writeStrengthDraft();
          if (foreground) unawaited(GrindHaptics.heavy());
          if (_restAlertStatus == RestAlertStatus.unavailable && foreground) {
            unawaited(FcmService.instance
                .updateRestAlert(null, owner: _restAlertOwner));
            // No notification will sound, so the app plays the rest-over cue.
            unawaited(_appState.playRestCue(WorkoutSound.restOver));
          }
          ScaffoldMessenger.of(context).showSnackBar(
            GrindMessage(
              content: Text('Rest complete — ready for your next set!'),
            ),
          );
        } else {
          _restRemainingSeconds = rem;
          // 3, 2, 1: a tick and a light tap each second.
          if (rem <= 3 && rem != _lastCountdownCue && foreground) {
            _lastCountdownCue = rem;
            unawaited(GrindHaptics.light());
            unawaited(_appState.playRestCue(WorkoutSound.tick));
          } else if (rem > 3) {
            _lastCountdownCue = null;
          }
        }
      }
      if (widget.active) super.setState(() {});
      if (!_elapsedRunning && !_restRunning) _elapsedTimer?.cancel();
    });
  }

  void _startWorkout() {
    if (_restoringDraft ||
        _workoutStarted ||
        _activeExercises.isEmpty ||
        _saving) {
      return;
    }
    if (_appState.liveWorkout.value != null ||
        !_appState.liveWorkout
            .claim(_editor, clock: _clock, onHandoff: _yieldEditor)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        GrindMessage(
            content: const Text('Return to the workout already in progress.')),
      );
      return;
    }
    setState(() {
      _workoutStarted = true;
      _soundedSets.clear();
      _recordSoundPeaks.clear();
      _draftCommitted = false;
      _workoutClock.start();
    });
    _writeStrengthDraft();
    _startElapsedTicker();
  }

  Future<void> _toggleElapsed() async {
    if (!_workoutStarted || _saving || _reviewingFinish) return;
    if (!_elapsedRunning) {
      setState(() {
        _workoutClock.start();
        _restored = false;
      });
      _startElapsedTicker();
      return;
    }
    setState(_workoutClock.stop);
    if (_restRunning) _toggleRestTimer();
    _startElapsedTicker();
    final resume = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (_) => WorkoutPausedScreen(
                title: _titleController.text,
                elapsed: _formatClock(_elapsedSeconds),
                completedSets: _completedSetCount,
              )),
    );
    if (!mounted || resume != true) return;
    setState(_workoutClock.start);
    _startElapsedTicker();
  }

  Future<void> _openSessionSettings() async {
    final settings = await Navigator.of(context).push<WorkoutRestSettings>(
      MaterialPageRoute(
          builder: (_) => WorkoutRestSettingsScreen(
                initial: (
                  seconds: _restPresetSeconds,
                  autoStart: _autoRestOnSet
                ),
                presets: _restPresets,
              )),
    );
    if (!mounted || settings == null) return;
    setState(() {
      _autoRestOnSet = settings.autoStart;
      if (!_restRunning) _restRemainingSeconds = settings.seconds;
      _restPresetSeconds = settings.seconds;
    });
  }

  Future<void> _editWorkoutNotes() async {
    final updated = await showGlassSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => WorkoutNotesSheet(initial: _feedback.notes),
    );
    if (mounted && updated != null) {
      setState(() => _feedback = (rating: _feedback.rating, notes: updated));
    }
  }

  void _selectRestPreset(int seconds) {
    if (seconds != _restPresetSeconds) unawaited(GrindHaptics.selection());
    setState(() {
      _restPresetSeconds = seconds;
      _restRemainingSeconds = seconds;
      _restEndsAtMs = null;
      _restRunning = false;
    });
  }

  void _startRestCountdown([int? secondsOverride]) {
    if (!_elapsedRunning || _saving) return;
    final target = (secondsOverride ?? _restRemainingSeconds) > 0
        ? (secondsOverride ?? _restRemainingSeconds)
        : _restPresetSeconds;
    setState(() {
      _restRemainingSeconds = target;
      _restEndsAtMs = DateTime.now().millisecondsSinceEpoch + (target * 1000);
      _restRunning = true;
    });
    _startElapsedTicker();
  }

  void _toggleRestTimer() {
    if (_restRunning) {
      if (_restEndsAtMs != null) {
        _restRemainingSeconds =
            ((_restEndsAtMs! - DateTime.now().millisecondsSinceEpoch) / 1000)
                .ceil()
                .clamp(0, 3600);
      }
      setState(() {
        _restEndsAtMs = null;
        _restRunning = false;
      });
      return;
    }

    _startRestCountdown(_restRemainingSeconds <= 0
        ? _restPresetSeconds
        : _restRemainingSeconds);
  }

  void _resetRestTimer() {
    setState(() {
      _restRemainingSeconds = _restPresetSeconds;
      _restEndsAtMs = null;
      _restRunning = false;
    });
  }

  void _adjustRest(int seconds) {
    final remaining = (_restRemainingSeconds + seconds).clamp(0, 600);
    setState(() {
      _restRemainingSeconds = remaining;
      if (remaining == 0) _restRunning = false;
      _restEndsAtMs = _restRunning
          ? DateTime.now().millisecondsSinceEpoch + remaining * 1000
          : null;
    });
  }

  Future<void> _reorderExercises() async {
    final order = List<_ActiveExerciseEntry>.of(_activeExercises);
    final accepted = await showGlassSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: 0.82,
        child: StatefulBuilder(
          builder: (context, update) => SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text('Reorder exercises',
                      style: GrindText.pageTitle(context)),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: order.length,
                    onReorder: (source, destination) {
                      if (source < destination) destination--;
                      update(() =>
                          order.insert(destination, order.removeAt(source)));
                    },
                    buildDefaultDragHandles: false,
                    itemBuilder: (context, index) => ListTile(
                      key: ValueKey(order[index].uid),
                      contentPadding:
                          const EdgeInsetsDirectional.only(start: 8),
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.drag_handle_rounded)),
                      ),
                      title: Text(order[index].exerciseName),
                      subtitle: Text('${order[index].sets.length} sets'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip:
                                'Move ${order[index].exerciseName} earlier',
                            onPressed: index == 0
                                ? null
                                : () => update(() {
                                      order.insert(
                                          index - 1, order.removeAt(index));
                                    }),
                            icon: const Icon(Icons.keyboard_arrow_up_rounded),
                          ),
                          IconButton(
                            tooltip: 'Move ${order[index].exerciseName} later',
                            onPressed: index == order.length - 1
                                ? null
                                : () => update(() {
                                      order.insert(
                                          index + 1, order.removeAt(index));
                                    }),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheet, true),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() => _activeExercises
      ..clear()
      ..addAll(order));
  }

  Future<void> _openRestFocus() async {
    final updates = Stream<void>.periodic(const Duration(milliseconds: 250));
    await showGeneralDialog<void>(
      context: context,
      barrierLabel: 'Rest timer',
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (context, anim, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
      pageBuilder: (sheet, _, __) => StreamBuilder<void>(
        stream: updates,
        builder: (context, _) => _buildRestFocus(sheet),
      ),
    );
  }

  /// First exercise that still has an unfinished set, with that set's number.
  ({String name, int setNo, int ofSets, double weight, int reps})?
      get _nextUpSet {
    for (final ex in _activeExercises) {
      for (var i = 0; i < ex.sets.length; i++) {
        final s = ex.sets[i];
        if (!s.completed) {
          return (
            name: ex.exerciseName,
            setNo: i + 1,
            ofSets: ex.sets.length,
            weight: s.weight,
            reps: s.reps
          );
        }
      }
    }
    return null;
  }

  /// "Next: Bench press 3×8 @ 80 kg" for the rest banner.
  String _restNextLabel(bool imperial) {
    final next = _nextUpSet;
    if (next == null) return 'Workout complete · finish when ready';
    final left = _activeExercises
        .where((ex) => ex.exerciseName == next.name)
        .expand((ex) => ex.sets)
        .where((set) => !set.completed)
        .length;
    final unfinished = _activeExercises
        .expand((ex) => ex.sets)
        .where((set) => !set.completed)
        .length;
    final weight = next.weight <= 0
        ? 'bodyweight'
        : '${formatWorkoutWeight(imperial ? next.weight * 2.20462 : next.weight)} ${imperial ? 'lb' : 'kg'}';
    final lead = unfinished == 1 ? 'Last set' : 'Next';
    return '$lead: ${next.name} $left×${next.reps} @ $weight';
  }

  Widget _buildRestFocus(BuildContext sheet) {
    final remaining = _restRemainingSeconds;
    final total = _restPresetSeconds <= 0 ? 1 : _restPresetSeconds;
    final remainingShare = (remaining / total).clamp(0.0, 1.0);
    final next = _nextUpSet;
    final isImperial = context.read<AppState>().settings.units == 'imperial';
    final unit = isImperial ? 'lb' : 'kg';
    const dim = Color(0xB3FFFFFF);
    final reduceMotion = MediaQuery.disableAnimationsOf(sheet);
    final mins = remaining ~/ 60;
    final secs = (remaining % 60).toString().padLeft(2, '0');
    final subtitle = next == null
        ? 'All sets logged'
        : next.setNo > 1
            ? 'After set ${next.setNo - 1} of ${next.ofSets}'
            : '$_completedSetCount of $_totalSetCount sets done';

    Widget roundButton({
      required String tooltip,
      required VoidCallback? onTap,
      required Widget child,
      bool light = false,
      double size = 60,
    }) {
      return Tooltip(
        message: tooltip,
        child: Material(
          color: light ? Colors.white : Colors.black,
          shape: CircleBorder(
              side: light
                  ? BorderSide.none
                  : BorderSide(color: Colors.white.withValues(alpha: 0.14))),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap == null
                ? null
                : () {
                    GrindHaptics.selection();
                    onTap();
                  },
            child: SizedBox(
              width: size,
              height: size,
              child: Center(child: child),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.black,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, 1.05),
            radius: 1.25,
            colors: [
              Color(0xFFE5482F),
              Color(0xFFB3261C),
              Color(0xFF3A0B06),
              Colors.black
            ],
            stops: [0, 0.28, 0.62, 0.9],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final ring = math.min(300.0, box.maxWidth - 64);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          roundButton(
                            tooltip: 'Close rest timer',
                            size: 44,
                            onTap: () => Navigator.pop(sheet),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 20),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text('Rest',
                                    style: GrindText.body(context,
                                            color: Colors.white)
                                        .copyWith(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 2),
                                Text(subtitle,
                                    style: GrindText.mono(context,
                                        size: 11, color: dim)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 44),
                        ],
                      ),
                      const SizedBox(height: 30),
                      Center(
                        child: Semantics(
                          label: 'Rest remaining',
                          value: _formatClock(remaining),
                          liveRegion: true,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(end: remainingShare),
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 400),
                            builder: (context, v, child) => GrindTickRing(
                              size: ring,
                              progress: v,
                              ticks: 60,
                              discColor: Colors.black,
                              activeColor: Colors.white,
                              inactiveColor: const Color(0x33FFFFFF),
                              child: child!,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ExcludeSemantics(
                                  child: Text(
                                    '$mins:$secs',
                                    style: GrindText.metric(context,
                                            size: 56, color: Colors.white)
                                        .copyWith(fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ]),
                                  ),
                                ),
                                Text(
                                  remaining <= 0
                                      ? 'go lift'
                                      : _restRunning
                                          ? 'remaining'
                                          : 'paused',
                                  style: GrindText.caption(context, color: dim),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          roundButton(
                            tooltip: 'Remove 15 seconds',
                            onTap: () => _adjustRest(-15),
                            child: Text('-15',
                                style:
                                    GrindText.body(context, color: Colors.white)
                                        .copyWith(fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 18),
                          roundButton(
                            tooltip: _restRunning ? 'Pause rest' : 'Start rest',
                            light: true,
                            size: 68,
                            onTap: _elapsedRunning ? _toggleRestTimer : null,
                            child: Icon(
                              _restRunning
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: GrindColors.red,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 18),
                          roundButton(
                            tooltip: 'Add 15 seconds',
                            onTap: () => _adjustRest(15),
                            child: Text('+15',
                                style:
                                    GrindText.body(context, color: Colors.white)
                                        .copyWith(fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      if (next != null)
                        GlassSurface(
                          dark: true,
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              GrindPhotoThumb(
                                  GrindPhoto.forMuscles([next.name]),
                                  size: 48,
                                  radius: 10),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('UP NEXT',
                                        style: GrindText.mono(context,
                                            size: 10, color: dim)),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Set ${next.setNo}  |  ${next.name}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GrindText.body(context,
                                              color: Colors.white)
                                          .copyWith(
                                              fontWeight: FontWeight.w800),
                                    ),
                                    Text(
                                      '${formatWorkoutWeight(isImperial ? next.weight * 2.20462 : next.weight)} $unit x ${next.reps} reps',
                                      style: GrindText.caption(context,
                                          color: dim),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
                          _adjustRest(-remaining);
                          Navigator.pop(sheet);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: GrindColors.redDark,
                          minimumSize: const Size.fromHeight(54),
                        ),
                        child: const Text('Skip rest'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _applyPlan(WorkoutPlanRecord plan, {bool notifyUser = true}) {
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    _undoGeneration++;
    _activeExercises.clear();

    _titleController.text = plan.name;
    _loadedPlanName = plan.name;
    _selectedCategory = _matchOption(
      plan.category,
      _workoutCategories,
      fallback: 'Strength',
    );
    _selectedMuscle = _inferPlanMuscle(plan);

    final isImperial = context.read<AppState>().settings.units == 'imperial';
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
          isImperial: isImperial,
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
        GrindMessage(content: Text('Loaded plan: ${plan.name}')),
      );
    }
  }

  void _repeatLastSession(WorkoutSessionRecord last, {bool notifyUser = true}) {
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    _undoGeneration++;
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

    final isImperial = context.read<AppState>().settings.units == 'imperial';
    for (final exLog in last.exercises) {
      final parsedNotes = _parseSupersetTagFromNotes(exLog.notes);
      final sets = exLog.sets.isEmpty
          ? [
              _EditableSetEntry(
                weight: 20,
                reps: 10,
                restSeconds: _restPresetSeconds,
                completed: false,
                isImperial: isImperial,
              ),
            ]
          : exLog.sets
              .map(
                (s) => _EditableSetEntry(
                  weight: s.weight,
                  reps: s.reps > 0 ? s.reps : 10,
                  restSeconds:
                      s.restSeconds > 0 ? s.restSeconds : _restPresetSeconds,
                  completed: false,
                  setType: s.setType,
                  rpe: s.rpe,
                  isImperial: isImperial,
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

    if (notifyUser && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        GrindMessage(content: Text('Loaded last session: ${last.title}')),
      );
    }
  }

  void _cycleSupersetGroup(int exIndex) {
    if (exIndex < 0 || exIndex >= _activeExercises.length) return;
    final entry = _activeExercises[exIndex];
    final currentIdx = _supersetCycle.indexOf(entry.supersetGroup);
    final nextIdx = (currentIdx + 1) % _supersetCycle.length;
    GrindHaptics.selection();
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

  Future<void> _configureExercise(
    AppState state, {
    required String name,
    required String muscle,
    required List<ExerciseSetLog> initialSets,
    _ActiveExerciseEntry? existing,
  }) async {
    final imperial = state.settings.units == 'imperial';
    final saved = await showGlassSheet<List<ExerciseSetLog>>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ExerciseSetSetup(
        name: name,
        regions: MuscleFocus.forExercise(state.exercises, name, muscle),
        initialSets: initialSets,
        imperial: imperial,
        editing: existing != null,
      ),
    );
    if (!mounted || saved == null) return;
    _EditableSetEntry create(ExerciseSetLog log) => _EditableSetEntry(
          weight: log.weight,
          reps: log.reps,
          restSeconds: log.restSeconds,
          completed: log.completed,
          setType: log.setType,
          rpe: log.rpe,
          isImperial: imperial,
        );
    if (existing == null) {
      setState(() => _activeExercises.add(_ActiveExerciseEntry(
            exerciseName: name,
            muscle: muscle,
            category: _selectedCategory,
            sets: saved.map(create).toList(),
          )));
      return;
    }
    final removed = existing.sets.skip(saved.length).toList();
    setState(() {
      existing.sets.removeWhere(removed.contains);
      for (var i = 0; i < saved.length; i++) {
        final log = saved[i];
        if (i >= existing.sets.length) {
          existing.sets.add(create(log));
          continue;
        }
        final set = existing.sets[i];
        if (set.completed) continue;
        set.weight = log.weight;
        set.reps = log.reps;
        set.weightController.text =
            formatWorkoutWeight(log.weight * (imperial ? 2.20462 : 1));
        set.repsController.text = log.reps.toString();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final set in removed) {
        set.dispose();
      }
    });
  }

  int _undoGeneration = 0;

  void _offerRemovalUndo({
    required String label,
    required bool Function() restore,
    required VoidCallback disposeRemoved,
  }) {
    final generation = _undoGeneration;
    var restored = false;
    final message = ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
      content: Text(label),
      duration: AppState.undoWindow,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          if (!mounted ||
              _saving ||
              _draftCommitted ||
              generation != _undoGeneration) {
            return;
          }
          setState(() => restored = restore());
          if (restored) _writeStrengthDraft();
        },
      ),
    ));
    unawaited(message.closed.then((_) {
      if (!restored) disposeRemoved();
    }));
  }

  void _removeExercise(int index) {
    final removed = _activeExercises[index];
    setState(() => _activeExercises.removeAt(index));
    _writeStrengthDraft();
    _offerRemovalUndo(
      label: 'Removed ${removed.exerciseName}',
      restore: () {
        _activeExercises.insert(
            index.clamp(0, _activeExercises.length), removed);
        return true;
      },
      disposeRemoved: removed.dispose,
    );
  }

  void _addSetToExercise(int exIndex) {
    final isImperial = context.read<AppState>().settings.units == 'imperial';
    final ex = _activeExercises[exIndex];
    final last = ex.sets.isNotEmpty ? ex.sets.last : null;
    setState(() {
      ex.sets.add(
        _EditableSetEntry(
          weight: last?.weight ?? 20,
          reps: last?.reps ?? 10,
          restSeconds: last?.restSeconds ?? _restPresetSeconds,
          completed: false,
          isImperial: isImperial,
        ),
      );
    });
  }

  void _removeSetFromExercise(int exIndex, int setIndex) {
    final exercise = _activeExercises[exIndex];
    final removed = exercise.sets[setIndex];
    setState(() => exercise.sets.removeAt(setIndex));
    _writeStrengthDraft();
    _offerRemovalUndo(
      label: 'Removed set ${setIndex + 1}',
      restore: () {
        if (!_activeExercises.contains(exercise)) return false;
        exercise.sets.insert(setIndex.clamp(0, exercise.sets.length), removed);
        return true;
      },
      disposeRemoved: removed.dispose,
    );
  }

  void _duplicateSet(int exIndex, int setIndex) {
    final sets = _activeExercises[exIndex].sets;
    final source = sets[setIndex];
    setState(() => sets.insert(
        setIndex + 1,
        _EditableSetEntry(
          weight: source.weight,
          reps: source.reps,
          restSeconds: source.restSeconds,
          setType: source.setType,
          rpe: source.rpe,
          isImperial: _appState.settings.units == 'imperial',
        )));
    _writeStrengthDraft();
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
    if (!_workoutStarted || (_completedSetCount == 0 && _elapsedSeconds < 20)) {
      return 0;
    }
    final mins = _elapsedSeconds / 60.0;
    final raw =
        (mins * 5.5) + (_completedSetCount * 6.0) + (_completedVolume * 0.015);
    return raw.round().clamp(1, 3500);
  }

  Future<void> _showPlanPicker(AppState state) async {
    if (state.plans.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        GrindMessage(
          content: Text('No saved plans yet. Create one in Plans & Splits!'),
        ),
      );
      return;
    }

    final selectedPlan = await showGlassSheet<WorkoutPlanRecord>(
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
        builder: (dialogCtx) => GlassAlert(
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
              style: FilledButton.styleFrom(),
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
    final current = _activeExercises[exIndex];
    final replacement = await showGlassSheet<({String name, String muscle})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => _ExercisePickerModal(
        swapFrom: current.exerciseName,
        exercises: state.exercises
            .where((exercise) => exercise.name != current.exerciseName)
            .toList(),
        personalRecords: state.personalRecords,
        onPickExercise: (exercise) => Navigator.pop(
            sheet, (name: exercise.name, muscle: exercise.muscleGroup)),
        onAddCustom: (name) =>
            Navigator.pop(sheet, (name: name.trim(), muscle: current.muscle)),
      ),
    );
    if (!mounted ||
        replacement == null ||
        replacement.name.isEmpty ||
        replacement.name.toLowerCase() == current.exerciseName.toLowerCase() ||
        !_activeExercises.contains(current)) {
      return;
    }
    final completed = current.sets.where((set) => set.completed).toList();
    final pending = current.sets.where((set) => !set.completed).toList();
    final imperial = state.settings.units == 'imperial';
    final next = _ActiveExerciseEntry(
      exerciseName: replacement.name,
      muscle: replacement.muscle,
      category: current.category,
      supersetGroup: current.supersetGroup,
      sets: [
        for (final set in pending)
          _EditableSetEntry(
              weight: 0,
              reps: set.reps,
              restSeconds: set.restSeconds,
              isImperial: imperial),
        if (pending.isEmpty)
          _EditableSetEntry(
              weight: 0,
              reps: current.sets.lastOrNull?.reps ?? 10,
              restSeconds: _restPresetSeconds,
              isImperial: imperial),
      ],
    );
    setState(() {
      final index = _activeExercises.indexOf(current);
      if (completed.isEmpty) {
        _activeExercises[index] = next;
      } else {
        current.sets
          ..clear()
          ..addAll(completed);
        _activeExercises.insert(index + 1, next);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (completed.isEmpty) {
        current.dispose();
      } else {
        for (final set in pending) {
          set.dispose();
        }
      }
    });
  }

  Future<void> _openWarmup(_ActiveExerciseEntry entry, bool imperial) async {
    final workingWeight = entry.sets
        .where((set) => set.setType != 'warmup')
        .map((set) => set.weight)
        .fold(0.0, math.max);
    final sets = await Navigator.of(context).push<List<ExerciseSetLog>>(
      MaterialPageRoute(
          builder: (_) => WarmupScreen(
                exercise: entry.exerciseName,
                workingKg: workingWeight,
                imperial: imperial,
              )),
    );
    if (!mounted || sets == null || !_activeExercises.contains(entry)) return;
    setState(() {
      final index = entry.sets
          .indexWhere((set) => !set.completed && set.setType != 'warmup');
      entry.sets.insertAll(
        index < 0 ? entry.sets.length : index,
        sets.map((set) => _EditableSetEntry(
              weight: set.weight,
              reps: set.reps,
              restSeconds: set.restSeconds,
              setType: set.setType,
              isImperial: imperial,
            )),
      );
    });
  }

  void _openPlateCalculatorSheet(AppState state, double initialWeight) {
    final isImperial = state.settings.units == 'imperial';
    double barWeight = isImperial ? 45.0 : 20.0;
    double targetWeight =
        initialWeight > barWeight ? initialWeight : (isImperial ? 135.0 : 60.0);
    final weightCtrl =
        TextEditingController(text: formatWorkoutWeight(targetWeight));

    showGlassSheet<void>(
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
          double remaining =
              ((targetWeight - barWeight) / 2.0).clamp(0.0, 500.0);
          for (final p in platesCatalog) {
            final count = (remaining + 0.001) ~/ p;
            if (count > 0) {
              perSide.add((plate: p, count: count));
              remaining -= count * p;
            }
          }
          final loadedPerSide =
              perSide.fold<double>(0.0, (s, e) => s + (e.plate * e.count));
          final achievableTotal = barWeight + (loadedPerSide * 2);

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.calculate_rounded,
                          color: GrindColors.red),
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
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Target Total Weight ($unit)',
                      suffixText: unit,
                    ),
                    onChanged: (raw) {
                      final parsed = double.tryParse(raw.trim());
                      if (parsed != null) {
                        setSheet(
                            () => targetWeight = parsed.clamp(0.0, 1000.0));
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: bars.map((b) {
                      final sel = barWeight == b;
                      return ChoiceChip(
                        label: Text('Bar ${formatWorkoutWeight(b)} $unit'),
                        selected: sel,
                        selectedColor: GrindColors.red,
                        labelStyle: TextStyle(
                            color: sel ? Colors.white : null,
                            fontWeight: FontWeight.w700),
                        onSelected: GrindHaptics.choice(
                            () => setSheet(() => barWeight = b)),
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
                          'PER SIDE (${formatWorkoutWeight(loadedPerSide)} $unit each)',
                          style:
                              GrindText.eyebrow(GrindColors.mutedOf(context)),
                        ),
                        const SizedBox(height: 8),
                        if (targetWeight <= barWeight)
                          Text(
                              'Use empty ${formatWorkoutWeight(barWeight)} $unit bar (no plates needed).',
                              style: GrindText.caption(ctx))
                        else if (perSide.isEmpty)
                          Text('Increment smaller than available plates.',
                              style: GrindText.caption(ctx))
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: perSide
                                .map((e) => GrindStatusBadge(
                                      label:
                                          '${e.count}x ${formatWorkoutWeight(e.plate)} $unit',
                                      icon: Icons.radio_button_checked_rounded,
                                      color: GrindColors.red,
                                    ))
                                .toList(),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          'Loaded Total: ${formatWorkoutWeight(achievableTotal)} $unit',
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
    final choice = await showGlassSheet<({String name, ExerciseItem? item})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _ExercisePickerModal(
        exercises: state.exercises,
        personalRecords: state.personalRecords,
        onPickExercise: (ex) =>
            Navigator.of(sheetCtx).pop((name: ex.name, item: ex)),
        onAddCustom: (name) =>
            Navigator.of(sheetCtx).pop((name: name.trim(), item: null)),
      ),
    );
    if (!mounted || choice == null || choice.name.isEmpty) return;
    final item = choice.item;
    var muscle = item?.muscleGroup ?? _selectedMuscle;
    if (item == null &&
        MuscleFocus.forExercise(state.exercises, choice.name, muscle).isEmpty) {
      final selected = await showGlassSheet<String>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            ListTile(
                title: Text('Target muscle',
                    style: GrindText.sectionTitle(sheet))),
            for (final group in [
              'Chest',
              'Back',
              'Legs',
              'Shoulders',
              'Arms',
              'Abs / Core'
            ])
              ListTile(
                  title: Text(group),
                  onTap: () => Navigator.of(sheet).pop(group)),
          ]),
        ),
      );
      if (selected == null || !mounted) return;
      muscle = selected;
    }
    final parsed = parseExercisePrescription(item?.sets ?? '3x10');
    await _configureExercise(
      state,
      name: choice.name,
      muscle: muscle,
      initialSets: List.generate(
          parsed.setsCount,
          (_) => ExerciseSetLog(
                weight: state.personalRecords[choice.name]?.maxWeight ?? 0,
                reps: parsed.reps,
                restSeconds: _restPresetSeconds,
                completed: false,
              )),
    );
  }

  Future<void> _finishAndSaveWorkout() async {
    if (_saving || _reviewingFinish || !_workoutStarted) return;

    if (_activeExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        GrindMessage(
          content:
              Text('Add at least one exercise before saving your workout.'),
        ),
      );
      return;
    }

    var markAllCompleted = false;
    if (_completedSetCount == 0) {
      final hasAnySets = _totalSetCount > 0;
      if (!hasAnySets) {
        ScaffoldMessenger.of(context).showSnackBar(
          GrindMessage(
            content: Text('Add at least one set to finish your workout.'),
          ),
        );
        return;
      }

      _reviewingFinish = true;
      final choice = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => GlassAlert(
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
      _reviewingFinish = false;
      if (choice != true || !mounted) return;
      markAllCompleted = true;
    } else if (_completedSetCount < _totalSetCount) {
      _reviewingFinish = true;
      final finish = await showGlassSheet<bool>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (sheet) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Finish workout?', style: GrindText.pageTitle(sheet)),
                const SizedBox(height: 6),
                Text(
                  () {
                    final left = _totalSetCount - _completedSetCount;
                    return '$left set${left == 1 ? ' is' : 's are'} still unchecked. You can finish now and ${left == 1 ? 'it' : 'they'} will be skipped.';
                  }(),
                  style:
                      GrindText.body(sheet, color: GrindColors.mutedOf(sheet)),
                ),
                const SizedBox(height: 16),
                Builder(builder: (sheet) {
                  final imperial =
                      context.read<AppState>().settings.units == 'imperial';
                  final vol =
                      imperial ? _completedVolume * 2.20462 : _completedVolume;
                  Widget tile(String label, String value) => Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(
                            color: GrindColors.cardOf(sheet),
                            borderRadius:
                                BorderRadius.circular(GrindRadii.card),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label,
                                  style: GrindText.caption(sheet,
                                      color: GrindColors.mutedOf(sheet))),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(value,
                                    style: GrindText.metric(sheet, size: 18)),
                              ),
                            ],
                          ),
                        ),
                      );
                  return Row(children: [
                    tile('Time', _formatClock(_elapsedSeconds)),
                    const SizedBox(width: 8),
                    tile('Volume',
                        '${formatWorkoutWeight(vol.roundToDouble())} ${imperial ? 'lb' : 'kg'}'),
                    const SizedBox(width: 8),
                    tile('Sets', '$_completedSetCount of $_totalSetCount'),
                  ]);
                }),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.pop(sheet, true),
                  child: const Text('Finish workout'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(sheet, false),
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.cardOf(sheet),
                    foregroundColor: GrindColors.textOf(sheet),
                  ),
                  child: const Text('Keep going'),
                ),
              ],
            ),
          ),
        ),
      );
      _reviewingFinish = false;
      if (finish != true || !mounted) return;
    }

    final exerciseLogs = <WorkoutExerciseLog>[];
    for (final ex in _activeExercises) {
      final completedSets = ex.sets
          .where((s) => (markAllCompleted || s.completed) && s.reps > 0)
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
        GrindMessage(
          content: Text('Ensure completed sets have at least 1 rep.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final wasRunning = _elapsedRunning;
    _workoutClock.stop();
    _resetRestTimer();
    _elapsedTimer?.cancel();

    final appState = context.read<AppState>();
    final previousPrs =
        Map<String, PersonalRecord>.from(appState.personalRecords);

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

    final feedback = await Navigator.of(context).push<WorkoutFeedback>(
      MaterialPageRoute(
          builder: (_) => WorkoutFeedbackScreen(
                title: title,
                summary:
                    '${_formatClock(_elapsedSeconds)} / $completedSetsTotal sets',
                initial: _feedback,
              )),
    );
    if (!mounted) return;
    if (feedback == null) {
      setState(() {
        _saving = false;
        if (wasRunning) _workoutClock.start();
      });
      _startElapsedTicker();
      return;
    }
    _feedback = feedback;

    final session = WorkoutSessionRecord(
      localId: _finishLocalId ??=
          'workout-${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      category: _selectedCategory,
      muscle: _selectedMuscle,
      durationMinutes: durationMinutes,
      calories: calories,
      totalVolume: totalVolume,
      exercises: exerciseLogs,
      notes: feedback.notes,
      rating: feedback.rating,
      completedAt: DateTime.now(),
    );

    try {
      final unlockedCapsules = await appState.logWorkout(session);
      _draftCommitted = true;
      if (mounted) super.setState(() {});
      _draftTimer?.cancel();
      _queueDraft(null);
      appState.liveWorkout.clear();
      if (!mounted) return;

      final unlockedPrs = <PersonalRecord>[];
      for (final name in exerciseLogs.map((ex) => ex.exerciseName).toSet()) {
        // Already celebrated when the set was done.
        if (_celebratedLive.contains(name)) continue;
        final latestPr = appState.personalRecords[name];
        final prev = previousPrs[name];
        if (latestPr != null &&
            (prev == null ||
                latestPr.maxWeight > prev.maxWeight ||
                (latestPr.maxWeight == prev.maxWeight &&
                    latestPr.maxReps > prev.maxReps))) {
          unlockedPrs.add(latestPr);
        }
      }

      if (unlockedPrs.any((record) {
        final cue = _recordSoundPeaks[record.exerciseName];
        return cue == null ||
            record.maxWeight > cue.weight ||
            (record.maxWeight == cue.weight && record.maxReps > cue.reps);
      })) {
        unawaited(appState.playWorkoutSound(WorkoutSound.record));
      } else {
        unawaited(appState.playWorkoutSound(WorkoutSound.finish));
      }

      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      if (unlockedPrs.isEmpty) {
        unawaited(GrindHaptics.heavy());
      } else {
        if (reduceMotion) unawaited(GrindHaptics.heavy());
        final top =
            unlockedPrs.reduce((a, b) => b.maxWeight > a.maxWeight ? b : a);
        final celebration = RawDialogRoute<void>(
          barrierDismissible: false,
          barrierColor: Colors.black,
          transitionDuration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
          transitionBuilder: (context, anim, _, child) => FadeTransition(
            opacity: anim,
            child: child,
          ),
          pageBuilder: (_, __, ___) => PrCelebrationScreen(
            record: top,
            previousWeight: previousPrs[top.exerciseName]?.maxWeight,
            extraRecords: unlockedPrs.length - 1,
          ),
        );
        await Navigator.of(context, rootNavigator: true).push(celebration);
        await celebration.completed;
        if (!mounted) return;
      }
      await showCapsuleUnlocks(context, appState, unlockedCapsules);
      if (!mounted) return;
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black,
        transitionDuration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
        transitionBuilder: (context, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: child,
        ),
        pageBuilder: (dialogCtx, _, __) => WorkoutCompleteScreen(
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
        final saved = _draftCommitted;
        if (saved) {
          _resetSessionForNext();
        } else {
          if (wasRunning) _workoutClock.start();
          _startElapsedTicker();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          GrindMessage(
              content: Text(saved
                  ? 'Workout saved. The celebration could not be shown.'
                  : 'Failed to save workout: $err')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _discardSession() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => GlassAlert(
        title: const Text('Discard workout?'),
        content: const Text('This session and its sets will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep workout')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard')),
        ],
      ),
    );
    if (!mounted || discard != true) return;
    _draftTimer?.cancel();
    _queueDraft(null);
    _appState.liveWorkout.clear();
    _resetSessionForNext();
  }

  void _resetSessionForNext() {
    for (final ex in _activeExercises) {
      ex.dispose();
    }
    setState(() {
      _undoGeneration++;
      _activeExercises.clear();
      _feedback = (rating: null, notes: '');
      _finishLocalId = null;
      _loadedPlanName = null;
      _titleController.text = 'Strength Workout';
      _selectedMuscle = 'Full Body';
      _selectedCategory = 'Strength';
      _workoutClock
        ..stop()
        ..reset();
      _clock.carriedSeconds = 0;
      _restored = false;
      _visibleTip = null;
      _workoutStarted = false;
      _restRemainingSeconds = _restPresetSeconds;
      _restEndsAtMs = null;
      _restRunning = false;
    });
  }

  Widget _workoutTip(AppState state) {
    if (!_workoutStarted || !widget.active || !state.initialized) {
      return const SizedBox.shrink();
    }
    final available = [
      if (_restRunning) WorkoutTip.rest,
      if (_activeExercises.isNotEmpty) WorkoutTip.swipe,
      if (_activeExercises
          .any((exercise) => _usesBarbell(exercise.exerciseName)))
        WorkoutTip.plates,
      if (state.ghostLifter &&
          _activeExercises.any((exercise) =>
              ghostSetAt(_previousSetsFor(state, exercise.exerciseName), 0) !=
              null))
        WorkoutTip.ghost,
    ];
    final tip = _visibleTip ??
        available.where((tip) => !state.hasSeenWorkoutTip(tip)).firstOrNull;
    if (tip == null) return const SizedBox.shrink();
    if (_visibleTip == null) {
      _visibleTip = tip;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(state.dismissWorkoutTip(tip));
      });
    }
    return GrindSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tip.title, style: GrindText.sectionTitle(context)),
          const SizedBox(height: 4),
          Text(tip.body),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => setState(() => _visibleTip = null),
              child: const Text('Dismiss tip'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildElapsedPill() {
    final pillColor = _elapsedRunning
        ? GrindColors.onActionOf(context)
        : GrindColors.textOf(context);
    return Semantics(
      button: true,
      label: _elapsedRunning
          ? 'Workout elapsed time ${_formatClock(_elapsedSeconds)}, running. Tap to pause'
          : 'Workout elapsed time ${_formatClock(_elapsedSeconds)}, paused. Tap to resume',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _toggleElapsed,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: ExcludeSemantics(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _elapsedRunning
                        ? GrindColors.actionOf(context)
                        : GrindColors.cardOf(context),
                    borderRadius: BorderRadius.circular(20),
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
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFinishBar({bool includeSafeArea = true}) {
    final bar = GlassSurface(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: GrindGlassButton(
        onPressed: _saving
            ? null
            : _workoutStarted
                ? _finishAndSaveWorkout
                : _activeExercises.isEmpty
                    ? null
                    : _startWorkout,
        icon: _saving && !_draftCommitted
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: GrindColors.onActionOf(context),
                ),
              )
            : Icon(_workoutStarted
                ? Icons.check_circle_rounded
                : Icons.play_arrow_rounded),
        label: Text(
          _saving
              ? (_draftCommitted ? 'Workout saved' : 'Saving workout')
              : _workoutStarted
                  ? 'Finish & save workout'
                  : 'Start workout',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
    return includeSafeArea ? SafeArea(top: false, child: bar) : bar;
  }

  @override
  Widget build(BuildContext context) {
    final current = ModalRoute.isCurrentOf(context) ?? true;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _updateWakeLock(widget.active &&
        current &&
        _elapsedRunning &&
        !_saving &&
        !_reviewingFinish &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed));

    if (_restoringDraft) {
      return const GrindPageContainer(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: GrindSkeletonState(
              label: 'Loading workout', layout: GrindSkeletonLayout.routine),
        ),
      );
    }
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final isImperial = state.settings.units == 'imperial';
    final isWideTablet = GrindLayout.isWideTablet(context);

    final restTimer = TweenAnimationBuilder<double>(
      key: ValueKey(_restRunning),
      tween: Tween(begin: _restRunning ? 0 : 1, end: 1),
      duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
          ? Duration.zero
          : const Duration(milliseconds: 210),
      curve: Curves.easeOutCubic,
      builder: (_, phase, child) => Transform.translate(
        offset: Offset(0, (1 - phase) * 7),
        child: child,
      ),
      child: _RestTimerBanner(
        presetSeconds: _restPresetSeconds,
        remainingSeconds: _restRemainingSeconds,
        isRunning: _restRunning,
        autoRestEnabled: _autoRestOnSet,
        presets: _restPresets,
        nextLabel: _restRunning
            ? _restNextLabel(
                context.read<AppState>().settings.units == 'imperial')
            : null,
        onToggleAutoRest: (v) {
          unawaited(GrindHaptics.selection());
          setState(() => _autoRestOnSet = v);
        },
        onSelectPreset: _selectRestPreset,
        onToggleRun: _toggleRestTimer,
        onReset: _resetRestTimer,
        onOpenFocus: _openRestFocus,
      ),
    );
    final liveBarbell = GrindSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: GrindLiveBarbell(
        addedSet: _lastCompletedSet,
        sets: {
          for (final exercise in _activeExercises)
            for (final set in exercise.sets)
              if (set.completed && set.setType != 'warmup') set.uid: set.weight,
        },
      ),
    );
    final handMode = _workoutStarted &&
        _oneHand &&
        _activeExercises.any(
          (exercise) => exercise.sets.isNotEmpty,
        );
    final hand = handMode ? _oneHandEditor(isImperial) : null;
    // Keep core controls thumb-reachable where the keyboard and viewport allow.
    final pinHand = hand != null &&
        !keyboardOpen &&
        MediaQuery.sizeOf(context).height >=
            480 + MediaQuery.textScalerOf(context).scale(24) * 3;
    final finishBar = pinHand
        ? SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: GrindLayout.gutter(context),
                vertical: 8,
              ),
              child: hand.controls,
            ),
          )
        : hand == null
            ? _buildFinishBar(includeSafeArea: !hasParentScaffold)
            : null;
    final handToggle = SwitchListTile(
      key: const ValueKey('one-hand-workout'),
      title: const Text('One-hand workout'),
      value: _oneHand,
      onChanged: _saving || _changingHandMode ? null : _changeHandMode,
    );
    final pinHandToggle = MediaQuery.sizeOf(context).height >= 580;
    final handScroll = hand == null
        ? null
        : CustomScrollView(
            key: const PageStorageKey('one-hand-set-list'),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  GrindLayout.gutter(context),
                  8,
                  GrindLayout.gutter(context),
                  pinHand ? 12 : 24,
                ),
                sliver: SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!pinHandToggle) handToggle,
                      Expanded(child: hand.hero),
                      const SizedBox(height: 12),
                      hand.actions,
                      if (!pinHand) hand.controls,
                    ],
                  ),
                ),
              ),
            ],
          );
    final mainColumn = Column(
      children: [
        if (_restored)
          Padding(
            padding: const EdgeInsets.all(12),
            child: GrindSurfaceCard(
              child: Text('Session restored · Tap the clock to resume',
                  style: GrindText.body(context)),
            ),
          ),
        if (hasParentScaffold)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            decoration: BoxDecoration(
              color: surface,
              border: Border(bottom: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                Expanded(
                    child: Semantics(
                  header: true,
                  child: const Text(
                    'Workout session',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                )),
                const SizedBox(width: 10),
                GrindStatusBadge(
                  label: 'Cardio',
                  icon: Icons.directions_run_rounded,
                  color: GrindColors.mutedOf(context),
                  compact: true,
                  semanticsLabel: 'Open Cardio and Steps',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const CardioStepsScreen()),
                  ),
                ),
                if (_workoutStarted) ...[
                  const SizedBox(width: 8),
                  _buildElapsedPill(),
                  IconButton(
                    tooltip: 'Discard workout',
                    onPressed: _saving ? null : _discardSession,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ],
            ),
          ),
        if (_workoutStarted && _lockScreenBlocked && !_lockScreenHintClosed)
          _LockScreenHint(
            onAllow: () async {
              await WorkoutPlatform.invoke<void>('openNotificationSettings');
            },
            onClose: () => setState(() => _lockScreenHintClosed = true),
          ),
        if (_workoutStarted && !handMode) restTimer,
        if (_workoutStarted && !handMode && !keyboardOpen) liveBarbell,
        if (_workoutStarted && pinHandToggle)
          Padding(
            padding:
                EdgeInsets.symmetric(horizontal: GrindLayout.gutter(context)),
            child: handToggle,
          ),
        Expanded(
          child: GrindPageContainer(
            child: handScroll ??
                ListView(
                  key: PageStorageKey('workout-set-list'),
                  padding: EdgeInsets.fromLTRB(
                    GrindLayout.gutter(context),
                    8,
                    GrindLayout.gutter(context),
                    24,
                  ),
                  children: [
                    if (_workoutStarted && !pinHandToggle) handToggle,
                    if (_workoutStarted) _workoutTip(state),
                    if (!_workoutStarted && _activeExercises.isEmpty) ...[
                      GrindTrainingHero(
                        photo: GrindPhoto.chalk,
                        minimumHeight: 156,
                        child: Text(
                          'Build a workout',
                          style: GrindText.heroDisplay(context,
                              color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_activeExercises.isNotEmpty)
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48)),
                            onPressed: _saving ? null : _editWorkoutNotes,
                            icon: const Icon(Icons.notes_rounded, size: 18),
                            label: const Text('Notes'),
                          ),
                          IconButton(
                            tooltip: 'Session settings',
                            onPressed: _saving ? null : _openSessionSettings,
                            icon: const Icon(Icons.tune_rounded),
                          ),
                          if (_activeExercises.length > 1)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48)),
                              onPressed: _saving ? null : _reorderExercises,
                              icon:
                                  const Icon(Icons.swap_vert_rounded, size: 18),
                              label: const Text('Reorder'),
                            ),
                        ],
                      ),
                    _PlanPickerBanner(
                      loadedPlanName: _loadedPlanName,
                      planCount: state.plans.length,
                      onPickPlan: () => _showPlanPicker(state),
                      lastWorkoutTitle: state.workouts.isNotEmpty
                          ? state.workouts.first.title
                          : null,
                      onRepeatLast: state.workouts.isNotEmpty
                          ? () => _repeatLastSession(state.workouts.first)
                          : null,
                    ),
                    const SizedBox(height: 8),
                    _LiveTelemetryRow(
                      elapsedSeconds: _elapsedSeconds,
                      volumeKg: _completedVolume,
                      calories: _estimatedCalories,
                      completedSets: _completedSetCount,
                      totalSets: _totalSetCount,
                      isImperial: isImperial,
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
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
                            const SizedBox(height: 8),
                            LayoutBuilder(
                              builder: (ctx, constraints) {
                                final textScale =
                                    MediaQuery.textScalerOf(ctx).scale(14) / 14;
                                final stackFields =
                                    constraints.maxWidth < 290 ||
                                        textScale > 1.3;
                                final muscleField =
                                    DropdownButtonFormField<String>(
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
                                );
                                final categoryField =
                                    DropdownButtonFormField<String>(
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
                                );
                                if (stackFields) {
                                  return Column(
                                    children: [
                                      muscleField,
                                      const SizedBox(height: 10),
                                      categoryField,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: muscleField),
                                    const SizedBox(width: 10),
                                    Expanded(child: categoryField),
                                  ],
                                );
                              },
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
                        Flexible(
                          child: FilledButton.tonalIcon(
                            onPressed: () => _showExercisePicker(state),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add Exercise',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  GrindColors.red.withValues(alpha: 0.16),
                              foregroundColor: GrindColors.redTextOf(context),
                              minimumSize: const Size(48, 48),
                            ),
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
                              const GrindEmptyArt(
                                  icon: Icons.fitness_center_rounded,
                                  size: 104),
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
                                    icon:
                                        const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Add Exercise'),
                                    style: FilledButton.styleFrom(),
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
                                      onPressed: () => _repeatLastSession(
                                          state.workouts.first),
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
                    else if (isWideTablet)
                      _buildTabletExerciseGrid(state, isImperial)
                    else
                      ...List.generate(_activeExercises.length, (exIndex) {
                        return _buildExerciseCardForIndex(
                            state, exIndex, isImperial);
                      }),
                    if (_activeExercises.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () => _showExercisePicker(state),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add exercise'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: GrindColors.cardOf(context),
                          foregroundColor: GrindColors.textOf(context),
                        ),
                      ),
                    ],
                  ],
                ),
          ),
        ),
        if (hasParentScaffold && !keyboardOpen)
          Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
            child: finishBar,
          ),
      ],
    );

    if (hasParentScaffold) {
      return mainColumn;
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        forceMaterialTransparency: true,
        flexibleSpace: const GlassHeader(),
        titleSpacing: 8,
        title: handMode
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('Workout', style: GrindText.sectionTitle(context)),
              )
            : Text(
                'Workout session',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GrindText.sectionTitle(context),
              ),
        actions: [
          const HistoryCalendarButton(area: HistoryArea.workout),
          if (_workoutStarted)
            IconButton(
              tooltip: 'Discard workout',
              onPressed: _saving ? null : _discardSession,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          if (_workoutStarted)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _buildElapsedPill(),
            ),
        ],
      ),
      bottomNavigationBar: keyboardOpen ? null : finishBar,
      body: mainColumn,
    );
  }

  Future<void> _openLoadCoach(
    AppState state,
    _ActiveExerciseEntry exercise,
    bool imperial,
  ) async {
    final set = exercise.sets
        .where((set) => !set.completed && set.setType == 'normal')
        .firstOrNull;
    if (set == null || set.weight <= 0 || set.reps <= 0) return;
    final currentWeight = set.weight;
    final targetReps = set.reps;
    final exerciseName = exercise.exerciseName.trim().toLowerCase();
    final history = state.workouts
        .where((workout) => workout.exercises.any((log) =>
            log.exerciseName.trim().toLowerCase() == exerciseName &&
            log.sets.any((set) => set.completed && set.setType == 'normal')))
        .toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    final recent = history.take(2).toList();
    final progressed = recent.length == 2 &&
        recent.every((workout) => workout.exercises
            .where(
                (log) => log.exerciseName.trim().toLowerCase() == exerciseName)
            .expand((log) => log.sets)
            .any((set) =>
                set.completed &&
                set.setType == 'normal' &&
                set.reps >= targetReps &&
                (set.weight - currentWeight).abs() < .05 &&
                (set.rpe == null || set.rpe! <= 8)));
    final unit = imperial ? 'lb' : 'kg';
    final factor = imperial ? 2.20462 : 1.0;
    final increment = imperial ? 5.0 : 2.5;
    final nextWeight = currentWeight + increment / factor;
    final current = formatWorkoutWeight(currentWeight * factor);
    final target = formatWorkoutWeight(nextWeight * factor);

    final accepted = await showGlassSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Coach suggests', style: GrindText.pageTitle(sheet)),
              const SizedBox(height: 12),
              Text('${progressed ? target : current} $unit × $targetReps',
                  style: GrindText.metric(sheet, size: 40)),
              const SizedBox(height: 8),
              Text(progressed
                  ? 'You reached $targetReps reps at $current $unit in your last two workouts with this lift. Try adding ${formatWorkoutWeight(increment)} $unit if the set feels steady.'
                  : 'Keep this load until you can complete $targetReps reps at $current $unit in two workouts.'),
              const SizedBox(height: 16),
              if (progressed) ...[
                GrindBarbell(weight: nextWeight * factor, isImperial: imperial),
                const SizedBox(height: 16),
                GrindGlassButton(
                  emphasis: true,
                  onPressed: () => Navigator.pop(sheet, true),
                  label: Text('Use $target $unit'),
                ),
              ],
              TextButton(
                onPressed: () => Navigator.pop(sheet, false),
                child: Text('Keep $current $unit'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted ||
        accepted != true ||
        !_activeExercises.contains(exercise) ||
        !exercise.sets.contains(set) ||
        set.completed ||
        set.weight != currentWeight ||
        set.reps != targetReps) {
      return;
    }
    setState(() {
      set.weight = nextWeight;
      set.weightController.text = target;
    });
  }

  void _completeSet(
    _ActiveExerciseEntry exercise,
    _EditableSetEntry set,
    bool completed, {
    bool swiped = false,
  }) {
    setState(() => set.completed = completed);
    if (!completed) {
      if (swiped) unawaited(GrindHaptics.light());
      _writeStrengthDraft();
      return;
    }
    if (set.setType != 'warmup') {
      _lastCompletedSet = set.uid;
      final ordinal = exercise.sets
          .takeWhile((candidate) => candidate != set)
          .where((candidate) => candidate.setType != 'warmup')
          .length;
      if (_appState.ghostLifter &&
          _workoutStarted &&
          _appState.liveWorkout.isEditing(_editor)) {
        final ghost = ghostSetAt(
          _previousSetsFor(_appState, exercise.exerciseName),
          ordinal,
        );
        if (ghost != null &&
            set.weight * set.reps > ghost.weight * ghost.reps) {
          set.ghostShattered = true;
        }
      }
    }
    if (_workoutStarted && _soundedSets.add(set.uid)) {
      var bestWeight =
          _appState.personalRecords[exercise.exerciseName]?.maxWeight ?? 0.0;
      var bestReps =
          _appState.personalRecords[exercise.exerciseName]?.maxReps ?? 0;
      for (final otherExercise in _activeExercises) {
        if (otherExercise.exerciseName != exercise.exerciseName) continue;
        for (final other in otherExercise.sets) {
          if (other == set || !other.completed || other.setType == 'warmup') {
            continue;
          }
          if (other.weight > bestWeight ||
              (other.weight == bestWeight && other.reps > bestReps)) {
            bestWeight = other.weight;
            bestReps = other.reps;
          }
        }
      }
      final record = set.setType != 'warmup' &&
          set.weight > 0 &&
          set.reps > 0 &&
          (set.weight > bestWeight ||
              (set.weight == bestWeight && set.reps > bestReps));
      if (record) {
        _recordSoundPeaks[exercise.exerciseName] =
            (weight: set.weight, reps: set.reps);
        // Only a beaten record, not the first ever set of a new lift.
        final previous = _appState.personalRecords[exercise.exerciseName];
        if (previous != null && _celebratedLive.add(exercise.exerciseName)) {
          unawaited(_celebrateRecord(
              exercise.exerciseName, set.weight, set.reps, previous));
        }
      }
      unawaited(_appState
          .playWorkoutSound(record ? WorkoutSound.record : WorkoutSound.set));
    }
    unawaited(swiped ? GrindHaptics.light() : GrindHaptics.medium());
    if (_autoRestOnSet) _startRestCountdown(_restPresetSeconds);
    setState(() {});
  }

  ({Widget hero, Widget actions, Widget controls}) _oneHandEditor(
      bool imperial) {
    final entries = [
      for (final exercise in _activeExercises)
        for (final (number, set) in exercise.sets.indexed)
          (exercise: exercise, number: number, set: set),
    ];
    final selected =
        entries.indexWhere((entry) => entry.set.uid == _focusedSet);
    final unfinished = entries.indexWhere((entry) => !entry.set.completed);
    final index = selected >= 0 ? selected : (unfinished >= 0 ? unfinished : 0);
    final current = entries[index];
    final set = current.set;
    final previous = _previousSetsFor(_appState, current.exercise.exerciseName);
    final past =
        current.number < previous.length ? previous[current.number] : null;
    final factor = imperial ? 2.20462 : 1.0;
    final unit = imperial ? 'lb' : 'kg';
    final increment = imperial ? 5.0 : 2.5;
    void moveTo(int next) {
      if (next == index || next < 0 || next >= entries.length) return;
      GrindHaptics.selection();
      setState(() => _focusedSet = entries[next].set.uid);
    }

    final previousExercise = entries.lastIndexWhere(
      (entry) => entry.exercise != current.exercise,
      index,
    );
    final nextExercise = entries.indexWhere(
      (entry) => entry.exercise != current.exercise,
      index,
    );
    final stepStyle = IconButton.styleFrom(
      minimumSize: const Size.square(48),
      backgroundColor: GrindColors.cardElevatedOf(context),
      foregroundColor: GrindColors.textOf(context),
      disabledForegroundColor: GrindColors.mutedOf(context),
      disabledBackgroundColor: GrindColors.cardOf(context),
    );
    Widget stepper(
      String title,
      String value,
      VoidCallback? minus,
      VoidCallback? plus, {
      String? unit,
    }) =>
        GrindSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              IconButton.filled(
                style: stepStyle,
                tooltip: 'Decrease ${title.toLowerCase()}',
                onPressed: minus,
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(unit == null ? title : '$title · $unit',
                        textAlign: TextAlign.center,
                        style: GrindText.caption(context)),
                    Text(value,
                        textAlign: TextAlign.center,
                        style: GrindText.metric(context, size: 24)),
                  ],
                ),
              ),
              IconButton.filled(
                style: stepStyle,
                tooltip: 'Increase ${title.toLowerCase()}',
                onPressed: plus,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        );
    void weight(double delta) {
      GrindHaptics.selection();
      setState(() {
        set.weight = (set.weight + delta / factor).clamp(0.0, 999.0);
        set.weightController.text = formatWorkoutWeight(set.weight * factor);
      });
    }

    void reps(int delta) {
      GrindHaptics.selection();
      setState(() {
        set.reps = (set.reps + delta).clamp(0, 300);
        set.repsController.text = '${set.reps}';
      });
    }

    final others = entries
        .where((entry) => entry.set != set && !entry.set.completed)
        .toList();
    final superset = current.exercise.supersetGroup;
    final ink = GrindColors.textOf(context);
    final muted = GrindColors.mutedOf(context);
    final accent = GrindColors.redTextOf(context);
    final raised = GrindColors.cardElevatedOf(context);
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    Widget result(String label, String value) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: GrindText.caption(context, color: muted)),
            const SizedBox(height: 4),
            Text(value,
                style: GrindText.metric(context, size: largeText ? 16 : 19)),
          ],
        );
    final hero = GrindSurfaceCard(
      emberCorner: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(current.exercise.exerciseName,
                    style: largeText
                        ? GrindText.metric(context, size: 23)
                        : GrindText.pageTitle(context)),
              ),
              const SizedBox(height: 6),
              Text(
                  'Set ${current.number + 1} of ${current.exercise.sets.length}',
                  style: GrindText.sectionTitle(context, color: accent)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (number, entry) in current.exercise.sets.indexed)
                  Semantics(
                    label: 'Set ${number + 1}: ${[
                      if (entry == set) 'current',
                      if (entry.completed)
                        'done'
                      else if (entry != set)
                        'remaining',
                    ].join(', ')}',
                    child: Container(
                      width: 26,
                      height: 24,
                      decoration: BoxDecoration(
                        color: entry.completed ? ink : raised,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: entry == set
                              ? accent
                              : GrindColors.borderOf(context),
                          width: entry == set ? 2 : 1,
                        ),
                      ),
                      child: entry.completed || entry == set
                          ? Icon(
                              entry.completed
                                  ? Icons.check_rounded
                                  : Icons.circle,
                              size: entry.completed ? 13 : 7,
                              color: entry.completed
                                  ? GrindColors.surfaceOf(context)
                                  : accent,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: raised,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: result('Target',
                        '${formatWorkoutWeight(set.targetWeight * factor)} $unit × ${set.targetReps}')),
                const SizedBox(width: 12),
                Expanded(
                    child: result(
                        'Previous',
                        past == null
                            ? 'No result'
                            : '${formatWorkoutWeight(past.weight * factor)} $unit × ${past.reps}')),
              ],
            ),
          ),
        ],
      ),
    );
    final buttonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: ink,
      disabledForegroundColor: muted,
      backgroundColor: raised,
      disabledBackgroundColor: GrindColors.cardOf(context),
      side: BorderSide(color: GrindColors.borderOf(context)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    );
    Widget action(
      String label,
      IconData icon,
      VoidCallback? press, {
      String? neighbour,
    }) {
      final copy = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            largeText ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(label,
              textAlign: largeText ? TextAlign.center : TextAlign.start,
              style: largeText
                  ? const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)
                  : null),
          if (neighbour != null)
            Text(neighbour,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GrindText.caption(context)),
        ],
      );
      return OutlinedButton(
        style: buttonStyle,
        onPressed: _saving ? null : press,
        child: largeText
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(height: 3),
                  copy
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 5),
                  Flexible(child: copy),
                ],
              ),
      );
    }

    Widget pair(Widget first, Widget second) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: first),
              const SizedBox(width: 8),
              Expanded(child: second),
            ],
          ),
        );
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pair(
          action('Previous set', Icons.chevron_left_rounded,
              index > 0 ? () => moveTo(index - 1) : null),
          action('Next set', Icons.chevron_right_rounded,
              index + 1 < entries.length ? () => moveTo(index + 1) : null),
        ),
        const SizedBox(height: 6),
        pair(
          action(
              'Previous exercise',
              Icons.skip_previous_rounded,
              previousExercise >= 0
                  ? () => moveTo(entries.indexWhere((entry) =>
                      entry.exercise == entries[previousExercise].exercise))
                  : null,
              neighbour: previousExercise >= 0
                  ? entries[previousExercise].exercise.exerciseName
                  : null),
          action('Next exercise', Icons.skip_next_rounded,
              nextExercise >= 0 ? () => moveTo(nextExercise) : null,
              neighbour: nextExercise >= 0
                  ? entries[nextExercise].exercise.exerciseName
                  : null),
        ),
        const SizedBox(height: 12),
        pair(
          action(
              'Skip set',
              Icons.fast_forward_rounded,
              others.isEmpty
                  ? null
                  : () {
                      final next = entries
                              .skip(index + 1)
                              .where((entry) => !entry.set.completed)
                              .firstOrNull ??
                          others.first;
                      moveTo(entries.indexOf(next));
                    }),
          action(
              _restRunning
                  ? 'Rest ${_formatClock(_restRemainingSeconds)}'
                  : 'Rest timer',
              Icons.timer_outlined,
              _openRestFocus),
        ),
        const SizedBox(height: 6),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: accent.withValues(alpha: .12),
            foregroundColor: accent,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          onPressed: _saving ? null : _finishAndSaveWorkout,
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: const Text('Finish & save workout'),
        ),
      ],
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        stepper(
            'Weight',
            formatWorkoutWeight(set.weight * factor),
            set.weight > 0 ? () => weight(-increment) : null,
            set.weight < 999 ? () => weight(increment) : null,
            unit: unit),
        const SizedBox(height: 8),
        stepper('Reps', '${set.reps}', set.reps > 0 ? () => reps(-1) : null,
            set.reps < 300 ? () => reps(1) : null),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(60),
            disabledForegroundColor: muted,
            disabledBackgroundColor: raised,
          ),
          onPressed: _saving || (set.reps < 1 && !set.completed)
              ? null
              : () {
                  final completing = !set.completed;
                  _completeSet(current.exercise, set, completing);
                  if (!completing) return;
                  if (others.isEmpty) {
                    unawaited(_finishAndSaveWorkout());
                    return;
                  }
                  final next = (superset == null
                          ? null
                          : others
                              .where((entry) =>
                                  entry.exercise != current.exercise &&
                                  entry.exercise.supersetGroup == superset)
                              .firstOrNull) ??
                      entries
                          .skip(index + 1)
                          .where((entry) => !entry.set.completed)
                          .firstOrNull ??
                      others.first;
                  setState(() => _focusedSet = next.set.uid);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(GrindMessage(
                      content: const Text('Set completed'),
                      action: SnackBarAction(
                        label: 'Undo',
                        onPressed: () {
                          if (!mounted ||
                              !_workoutStarted ||
                              _saving ||
                              !set.completed ||
                              !current.exercise.sets.contains(set)) {
                            return;
                          }
                          _completeSet(current.exercise, set, false);
                          setState(() => _focusedSet = set.uid);
                        },
                      ),
                    ));
                },
          child: Text(set.completed ? 'Undo completion' : 'Done'),
        ),
      ],
    );
    return (hero: hero, actions: actions, controls: controls);
  }

  Widget _buildExerciseCardForIndex(
      AppState state, int exIndex, bool isImperial) {
    final ex = _activeExercises[exIndex];
    final pr = state.personalRecords[ex.exerciseName];
    final prevHint = state.previousPerformanceHint(ex.exerciseName);
    final activeExercise = _activeExercises.indexWhere(
      (exercise) => exercise.sets.any((set) => !set.completed),
    );
    return _ActiveExerciseCard(
      key: ValueKey(ex.uid),
      entry: ex,
      regions:
          MuscleFocus.forExercise(state.exercises, ex.exerciseName, ex.muscle),
      onEditExercise: () => _configureExercise(
        state,
        name: ex.exerciseName,
        muscle: ex.muscle,
        existing: ex,
        initialSets: [
          for (final set in ex.sets)
            ExerciseSetLog(
              reps: set.reps,
              weight: set.weight,
              restSeconds: set.restSeconds,
              completed: set.completed,
              setType: set.setType,
              rpe: set.rpe,
            ),
        ],
      ),
      personalRecord: pr,
      previousHint: prevHint,
      previousSets: _previousSetsFor(state, ex.exerciseName),
      showGhost: _workoutStarted &&
          state.liveWorkout.isEditing(_editor) &&
          state.ghostLifter,
      focusGhost: exIndex == activeExercise,
      replayGhost: widget.active && _elapsedRunning,
      isImperial: isImperial,
      onCycleSuperset: () => _cycleSupersetGroup(exIndex),
      onSwapExercise: () => _showSwapExercisePicker(state, exIndex),
      onOpenCoach: !_workoutStarted ||
              !_usesBarbell(ex.exerciseName) ||
              !ex.sets.any((set) =>
                  !set.completed &&
                  set.setType == 'normal' &&
                  set.weight > 0 &&
                  set.reps > 0)
          ? null
          : () => _openLoadCoach(state, ex, isImperial),
      onOpenWarmup: ex.sets.any((set) => set.setType == 'warmup')
          ? null
          : () => _openWarmup(ex, isImperial),
      onOpenPlateCalculator: () {
        final topWeight = ex.sets.isNotEmpty
            ? ex.sets.map((s) => s.weight).reduce((a, b) => a >= b ? a : b)
            : 60.0;
        _openPlateCalculatorSheet(state, topWeight);
      },
      onRemoveExercise: () => _removeExercise(exIndex),
      onAddSet: () => _addSetToExercise(exIndex),
      onDuplicateSet: (setIndex) => _duplicateSet(exIndex, setIndex),
      onRemoveSet: (setIndex) => _removeSetFromExercise(exIndex, setIndex),
      onSetCompletedChanged: (set, completed) =>
          _completeSet(ex, set, completed),
      onSetSwiped: (set) => _completeSet(ex, set, !set.completed, swiped: true),
      onChanged: () => setState(() {}),
    );
  }

  Widget _buildTabletExerciseGrid(AppState state, bool isImperial) {
    final rows = <Widget>[];
    for (var i = 0; i < _activeExercises.length; i += 2) {
      final first = _buildExerciseCardForIndex(state, i, isImperial);
      final second = i + 1 < _activeExercises.length
          ? _buildExerciseCardForIndex(state, i + 1, isImperial)
          : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 12),
            Expanded(child: second ?? const SizedBox.shrink()),
          ],
        ),
      );
    }
    return Column(children: rows);
  }
}

class _LockScreenHint extends StatelessWidget {
  const _LockScreenHint({required this.onAllow, required this.onClose});

  final VoidCallback onAllow;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GrindSurfaceCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          child: Row(children: [
            Icon(Icons.notifications_off_outlined,
                color: GrindColors.redTextOf(context)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Lock-screen timer is off',
                      style: GrindText.body(context, size: 14)
                          .copyWith(fontWeight: FontWeight.w800)),
                  Text(
                      'Allow notifications to see your rest countdown and skip rest without unlocking.',
                      style: GrindText.caption(context)),
                  const SizedBox(height: 6),
                  FilledButton.tonal(
                    onPressed: onAllow,
                    child: const Text('Allow notifications'),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hide this tip',
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
            ),
          ]),
        ),
      );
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
    required this.onOpenFocus,
    this.nextLabel,
  });

  /// What comes after this rest, shown while it runs.
  final String? nextLabel;
  final int presetSeconds;
  final int remainingSeconds;
  final bool isRunning;
  final bool autoRestEnabled;
  final List<int> presets;
  final ValueChanged<bool> onToggleAutoRest;
  final ValueChanged<int> onSelectPreset;
  final VoidCallback onToggleRun;
  final VoidCallback onReset;
  final VoidCallback onOpenFocus;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final progress = presetSeconds > 0
        ? (remainingSeconds / presetSeconds).clamp(0.0, 1.0)
        : 0.0;
    final timerColor = isRunning
        ? GrindColors.redTextOf(context)
        : GrindColors.textOf(context);
    final pill = GrindColors.cardOf(context);
    final action = GrindColors.actionOf(context);
    final onAction = GrindColors.onActionOf(context);

    return GlassSurface(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.hourglass_bottom_rounded,
                            size: 18, color: timerColor),
                        const SizedBox(width: 6),
                        Text(
                          'REST',
                          style:
                              GrindText.mono(context, size: 10.5, color: muted),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: onOpenFocus,
                      onLongPress: onOpenFocus,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        foregroundColor: timerColor,
                      ),
                      child: Text(
                        _formatClock(remainingSeconds),
                        style: GrindText.metric(context,
                            size: 18, color: timerColor),
                      ),
                    ),
                    Semantics(
                      button: true,
                      toggled: autoRestEnabled,
                      label: autoRestEnabled
                          ? 'Auto rest timer enabled. Tap to switch to manual'
                          : 'Manual rest timer. Tap to enable auto rest',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onToggleAutoRest(!autoRestEnabled),
                          borderRadius: BorderRadius.circular(999),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                                minHeight: 48, minWidth: 48),
                            child: Center(
                              widthFactor: 1,
                              heightFactor: 1,
                              child: ExcludeSemantics(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: autoRestEnabled ? action : pill,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    autoRestEnabled ? 'AUTO' : 'MANUAL',
                                    style: GrindText.mono(context,
                                        size: 10,
                                        weight: FontWeight.w800,
                                        color:
                                            autoRestEnabled ? onAction : muted),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: isRunning ? 'Pause rest' : 'Start rest',
                onPressed: onToggleRun,
                icon: Icon(
                  isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 20,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: isRunning ? GrindColors.red : action,
                  foregroundColor: isRunning ? Colors.white : onAction,
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Reset rest timer',
                onPressed: onReset,
                icon: Icon(Icons.replay_rounded, size: 20, color: muted),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: presets.map((sec) {
                  final active = presetSeconds == sec;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Semantics(
                      button: true,
                      selected: active,
                      label: '$sec seconds rest preset',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => onSelectPreset(sec),
                          borderRadius: BorderRadius.circular(10),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                                minHeight: 44, minWidth: 48),
                            child: Center(
                              widthFactor: 1,
                              heightFactor: 1,
                              child: ExcludeSemantics(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active ? action : pill,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    sec >= 60 && sec % 60 == 0
                                        ? '${sec ~/ 60} min'
                                        : '${sec}s',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: active ? onAction : muted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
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
              valueColor: const AlwaysStoppedAnimation<Color>(GrindColors.red),
            ),
          ),
          if (nextLabel case final label?) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Row(children: [
                Icon(Icons.east_rounded,
                    size: 16, color: GrindColors.redTextOf(context)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GrindText.body(context, size: 13)
                          .copyWith(fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ],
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

    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onPickPlan,
            borderRadius: onRepeatLast != null
                ? const BorderRadius.vertical(top: Radius.circular(18))
                : BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.replay_rounded,
                      size: 16,
                      color: GrindColors.redTextOf(context),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Repeat Last Session: $lastWorkoutTitle',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Repeat',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: GrindColors.mutedOf(context),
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
    required this.isImperial,
  });

  final int elapsedSeconds;
  final double volumeKg;
  final int calories;
  final int completedSets;
  final int totalSets;
  final bool isImperial;

  @override
  Widget build(BuildContext context) {
    final unit = isImperial ? 'lb' : 'kg';
    final displayVol = isImperial ? volumeKg * 2.20462 : volumeKg;
    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            label: 'Volume',
            value: '${formatWorkoutWeight(displayVol)} $unit',
            color: GrindColors.neutralMark,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricTile(
            label: 'Calories',
            value: '~$calories kcal',
            color: GrindColors.mutedOf(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricTile(
            label: 'Sets',
            value: '$completedSets / $totalSets',
            color: GrindColors.mutedOf(context),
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
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Semantics(
      label: '$label: $value',
      readOnly: true,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(GrindRadii.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: GrindText.mono(context, size: 10, color: muted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: GrindText.metric(context, size: 17),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveExerciseCard extends StatelessWidget {
  const _ActiveExerciseCard({
    super.key,
    required this.entry,
    required this.regions,
    required this.onEditExercise,
    required this.personalRecord,
    required this.previousHint,
    this.previousSets = const [],
    required this.showGhost,
    required this.focusGhost,
    required this.replayGhost,
    required this.isImperial,
    required this.onCycleSuperset,
    required this.onSwapExercise,
    this.onOpenCoach,
    this.onOpenWarmup,
    required this.onOpenPlateCalculator,
    required this.onRemoveExercise,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onDuplicateSet,
    required this.onSetCompletedChanged,
    required this.onSetSwiped,
    required this.onChanged,
  });

  final _ActiveExerciseEntry entry;
  final Set<MuscleRegion> regions;
  final VoidCallback onEditExercise;
  final PersonalRecord? personalRecord;
  final String? previousHint;
  final List<ExerciseSetLog> previousSets;
  final bool showGhost;
  final bool focusGhost;
  final bool replayGhost;
  final bool isImperial;
  final VoidCallback onCycleSuperset;
  final VoidCallback onSwapExercise;
  final VoidCallback? onOpenCoach;
  final VoidCallback? onOpenWarmup;
  final VoidCallback onOpenPlateCalculator;
  final VoidCallback onRemoveExercise;
  final VoidCallback onAddSet;
  final ValueChanged<int> onRemoveSet;
  final ValueChanged<int> onDuplicateSet;
  final void Function(_EditableSetEntry, bool) onSetCompletedChanged;

  /// Swipe right on a set: done, or undone when it was already done.
  final ValueChanged<_EditableSetEntry> onSetSwiped;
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
    final unit = isImperial ? 'lb' : 'kg';
    final displayVol =
        isImperial ? entry.completedVolume * 2.20462 : entry.completedVolume;
    final displayPrWeight =
        pr != null ? (isImperial ? pr.maxWeight * 2.20462 : pr.maxWeight) : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        borderRadius: BorderRadius.circular(GrindRadii.panel),
        border: ssGroup != null
            ? Border.all(color: ssColor.withValues(alpha: 0.7), width: 1.4)
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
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
                          Semantics(
                            button: true,
                            label: ssGroup != null
                                ? 'Superset group $ssGroup. Tap to cycle'
                                : 'No superset group. Tap to assign',
                            child: InkWell(
                              onTap: onCycleSuperset,
                              borderRadius: BorderRadius.circular(999),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                    minHeight: 44, minWidth: 48),
                                child: Center(
                                  widthFactor: 1,
                                  heightFactor: 1,
                                  child: ExcludeSemantics(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ssGroup != null
                                            ? ssColor.withValues(alpha: 0.16)
                                            : Colors.transparent,
                                        borderRadius:
                                            BorderRadius.circular(999),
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
                                            color: ssGroup != null
                                                ? ssColor
                                                : muted,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            ssGroup ?? 'None',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: ssGroup != null
                                                  ? ssColor
                                                  : muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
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
                            'Vol: ${formatWorkoutWeight(displayVol)} $unit',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (pr != null)
                            Text(
                              'PR: ${formatWorkoutWeight(displayPrWeight)} $unit × ${pr.maxReps}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                      if (onOpenCoach != null)
                        TextButton.icon(
                          onPressed: onOpenCoach,
                          icon: const Icon(Icons.auto_graph_rounded, size: 18),
                          label: const Text('Load coach'),
                        ),
                      if (hint != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                GrindColors.neutralMark.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_rounded,
                                size: 13,
                                color: GrindColors.mutedOf(context),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  hint,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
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
                  tooltip: 'Edit exercise sets',
                  onPressed: onEditExercise,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            Wrap(
              spacing: 2,
              children: [
                IconButton(
                  tooltip: 'Form check',
                  onPressed: () => _openFormCheck(context, entry),
                  icon: Icon(Icons.ondemand_video_rounded,
                      color: muted, size: 20),
                ),
                IconButton(
                  tooltip: 'Plate calculator',
                  onPressed: onOpenPlateCalculator,
                  icon: Icon(Icons.calculate_outlined, color: muted, size: 20),
                ),
                IconButton(
                  tooltip: 'Swap exercise',
                  onPressed: onSwapExercise,
                  icon: Icon(Icons.swap_horiz_rounded, color: muted, size: 20),
                ),
                IconButton(
                  tooltip: 'Remove exercise',
                  onPressed: onRemoveExercise,
                  icon: Icon(Icons.delete_outline_rounded,
                      color: muted, size: 20),
                ),
              ],
            ),
            if (regions.isNotEmpty) ...[
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: border),
                  borderRadius: BorderRadius.circular(GrindRadii.card),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                          width: 82,
                          child: MuscleFocusDiagram(regions: regions)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Muscle focus',
                              style: TextStyle(color: muted, fontSize: 12)),
                          Text(
                              regions.map((region) => region.label).join(' · '),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ],
                      )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (onOpenWarmup != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onOpenWarmup,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: const Icon(Icons.fitness_center_rounded, size: 18),
                  label: const Text('Generate warm-up'),
                ),
              ),
            if (_usesBarbell(entry.exerciseName) && entry.sets.isNotEmpty) ...[
              const SizedBox(height: 6),
              Builder(builder: (context) {
                final working = entry.sets.firstWhere(
                  (s) => !s.completed,
                  orElse: () => entry.sets.last,
                );
                final shown =
                    isImperial ? working.weight * 2.20462 : working.weight;
                return Row(
                  children: [
                    Expanded(
                      child: GrindBarbell(
                        weight: shown,
                        isImperial: isImperial,
                        height: 40,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${formatWorkoutWeight(shown)} $unit',
                      style: GrindText.mono(context,
                          size: 11.5, weight: FontWeight.w800),
                    ),
                  ],
                );
              }),
            ],
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 6, 4),
              child: Row(
                children: [
                  SizedBox(
                      width: 44,
                      child: Text('SET',
                          textAlign: TextAlign.center,
                          style: GrindText.mono(context,
                              size: 9.5, color: muted))),
                  SizedBox(
                      width: 62,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text('PREVIOUS',
                            semanticsLabel: 'Previous working set',
                            style: GrindText.mono(context,
                                size: 9.5, color: muted)),
                      )),
                  Expanded(
                      child: Text(unit.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: GrindText.mono(context,
                              size: 9.5, color: muted))),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text('REPS',
                          textAlign: TextAlign.center,
                          style: GrindText.mono(context,
                              size: 9.5, color: muted))),
                  const SizedBox(width: 54),
                ],
              ),
            ),
            ...List.generate(entry.sets.length, (setIndex) {
              final setEntry = entry.sets[setIndex];
              final activeIndex = entry.sets.indexWhere((s) => !s.completed);
              final ghost = showGhost && setEntry.setType != 'warmup'
                  ? ghostSetAt(
                      previousSets,
                      entry.sets
                          .take(setIndex)
                          .where((set) => set.setType != 'warmup')
                          .length)
                  : null;
              final ghostFocused = focusGhost && setIndex == activeIndex;
              return Dismissible(
                  key: ValueKey(setEntry.uid),
                  background:
                      _SetSwipeCue(done: !setEntry.completed, remove: false),
                  secondaryBackground:
                      const _SetSwipeCue(done: false, remove: true),
                  dismissThresholds: const {
                    DismissDirection.startToEnd: .3,
                    DismissDirection.endToStart: .45,
                  },
                  confirmDismiss: (direction) async {
                    if (direction == DismissDirection.startToEnd) {
                      onSetSwiped(setEntry);
                      return false;
                    }
                    return true;
                  },
                  onDismissed: (_) => onRemoveSet(setIndex),
                  child: Column(children: [
                    _SetEditorRow(
                      setNumber: setIndex + 1,
                      entry: setEntry,
                      isImperial: isImperial,
                      isActive: setIndex == activeIndex,
                      previous: setIndex < previousSets.length
                          ? previousSets[setIndex]
                          : null,
                      onRemove: () => onRemoveSet(setIndex),
                      onDuplicate: () => onDuplicateSet(setIndex),
                      onSetCompletedChanged: (completed) {
                        onSetCompletedChanged(setEntry, completed);
                      },
                      onChanged: onChanged,
                    ),
                    if (ghost != null && (ghostFocused || setEntry.completed))
                      GhostLifter(
                          previous: ghost,
                          weight: setEntry.weight,
                          reps: setEntry.reps,
                          active: ghostFocused,
                          playing: replayGhost,
                          shattered: setEntry.ghostShattered,
                          completed: setEntry.completed,
                          imperial: isImperial),
                  ]));
            }),
            const SizedBox(height: 4),
            FilledButton.tonalIcon(
              onPressed: onAddSet,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add set'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                backgroundColor: GrindColors.cardElevatedOf(context),
                foregroundColor: GrindColors.textOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetSwipeCue extends StatelessWidget {
  const _SetSwipeCue({required this.done, required this.remove});

  /// Swiping right marks the set done ([done]) or undoes it.
  final bool done;
  final bool remove;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = remove
        ? (
            Icons.delete_outline_rounded,
            'Delete',
            GrindColors.cardElevatedOf(context)
          )
        : done
            ? (Icons.check_rounded, 'Done', GrindColors.red)
            : (Icons.undo_rounded, 'Undo', GrindColors.cardElevatedOf(context));
    final fg = !remove && done ? Colors.white : GrindColors.textOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      alignment: remove
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: fg),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

class _SetEditorRow extends StatelessWidget {
  const _SetEditorRow({
    required this.setNumber,
    required this.entry,
    required this.isImperial,
    required this.isActive,
    required this.previous,
    required this.onRemove,
    required this.onDuplicate,
    required this.onSetCompletedChanged,
    required this.onChanged,
  });

  final int setNumber;
  final _EditableSetEntry entry;
  final bool isImperial;

  /// The next set to log; drawn raised like ROOK's current row.
  final bool isActive;

  /// Same set from the last session that included this exercise.
  final ExerciseSetLog? previous;
  final VoidCallback onRemove;
  final VoidCallback onDuplicate;
  final ValueChanged<bool> onSetCompletedChanged;
  final VoidCallback onChanged;

  static const List<String> _setTypeOrder = [
    'normal',
    'warmup',
    'dropset',
    'failure'
  ];
  static const List<double?> _rpeChoices = [
    null,
    6.5,
    7.0,
    7.5,
    8.0,
    8.5,
    9.0,
    9.5,
    10.0
  ];

  void _cycleSetType() {
    GrindHaptics.selection();
    final idx = _setTypeOrder.indexOf(entry.setType);
    entry.setType = _setTypeOrder[(idx + 1) % _setTypeOrder.length];
    onChanged();
  }

  String get _badge => switch (entry.setType) {
        'warmup' => 'W$setNumber',
        'dropset' => 'D$setNumber',
        'failure' => 'F$setNumber',
        _ => '$setNumber',
      };

  String get _unit => isImperial ? 'lb' : 'kg';

  double get _displayWeight =>
      isImperial ? entry.weight * 2.20462 : entry.weight;

  String _rpeText(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  Future<void> _editWeight(BuildContext context) async {
    final result = await showGlassSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SetValueSheet(
        title: 'Set $setNumber weight',
        unit: _unit,
        initial: _displayWeight,
        allowDecimal: true,
        step: isImperial ? 5 : 2.5,
        max: isImperial ? 2200 : 999,
        showBarbell: true,
        isImperial: isImperial,
      ),
    );
    if (result == null) return;
    entry.weight = isImperial
        ? (result / 2.20462).clamp(0.0, 999.0)
        : result.clamp(0.0, 999.0);
    entry.weightController.text = formatWorkoutWeight(result);
    onChanged();
  }

  Future<void> _editReps(BuildContext context) async {
    final result = await showGlassSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SetValueSheet(
        title: 'Set $setNumber reps',
        unit: 'reps',
        initial: entry.reps.toDouble(),
        allowDecimal: false,
        step: 1,
        max: 300,
      ),
    );
    if (result == null) return;
    entry.reps = result.round().clamp(0, 300);
    entry.repsController.text = entry.reps.toString();
    onChanged();
  }

  Future<void> _openOptions(BuildContext context) async {
    await showGlassSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          Widget option(IconData icon, String title, String sub, String type) {
            final selected = entry.setType == type;
            return _SheetOption(
              icon: icon,
              title: title,
              subtitle: sub,
              selected: selected,
              onTap: () {
                GrindHaptics.select(entry.setType, type, (next) {
                  entry.setType = next;
                  onChanged();
                });
                Navigator.pop(sheet);
              },
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Set $setNumber', style: GrindText.pageTitle(sheet)),
                Text(
                  '${formatWorkoutWeight(_displayWeight)} $_unit × ${entry.reps} reps',
                  style: GrindText.mono(sheet,
                      size: 11.5, color: GrindColors.mutedOf(sheet)),
                ),
                const SizedBox(height: 14),
                option(Icons.check_rounded, 'Working set',
                    'Counts toward volume', 'normal'),
                option(Icons.show_chart_rounded, 'Warm-up set',
                    'Lighter weight, not a working set', 'warmup'),
                option(Icons.trending_down_rounded, 'Drop set',
                    'Reduce the weight and keep going', 'dropset'),
                option(Icons.local_fire_department_outlined, 'Failure set',
                    'Mark this set as taken to failure', 'failure'),
                const SizedBox(height: 10),
                Text('EFFORT (RPE)',
                    style: GrindText.mono(sheet,
                        size: 10, color: GrindColors.mutedOf(sheet))),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in _rpeChoices)
                      ChoiceChip(
                        label: Text(r == null ? 'None' : 'RPE ${_rpeText(r)}'),
                        selected: entry.rpe == r,
                        showCheckmark: false,
                        onSelected: GrindHaptics.choice(() {
                          entry.rpe = r;
                          onChanged();
                          setSheet(() {});
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _SheetOption(
                  icon: Icons.copy_rounded,
                  title: 'Duplicate set',
                  subtitle: 'Add a new unchecked set with the same values',
                  onTap: () {
                    Navigator.pop(sheet);
                    onDuplicate();
                  },
                ),
                _SheetOption(
                  icon: Icons.close_rounded,
                  title: 'Delete set',
                  subtitle: 'Remove it from this workout',
                  destructive: true,
                  onTap: () {
                    Navigator.pop(sheet);
                    onRemove();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    final text = GrindColors.textOf(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 210);
    final done = entry.completed;
    final raised = isActive && !done;
    final cellFill = raised
        ? GrindColors.bgOf(context)
        : GrindColors.cardElevatedOf(context).withValues(alpha: done ? 0 : 1);
    final prev = previous;
    final prevText = prev == null
        ? '—'
        : '${formatWorkoutWeight(isImperial ? prev.weight * 2.20462 : prev.weight)}×${prev.reps}';
    final typeTag = entry.setType != 'normal';

    Widget cell({
      required String value,
      required String semantics,
      required VoidCallback onTap,
    }) {
      return Semantics(
        button: true,
        label: semantics,
        excludeSemantics: true,
        child: Material(
          color: cellFill,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: GrindText.metric(context,
                      size: 20, color: done ? muted : text),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return AnimatedContainer(
      duration: duration,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(4, 6, 6, 6),
      decoration: BoxDecoration(
        color: done
            ? GrindColors.red.withValues(alpha: .1)
            : raised
                ? GrindColors.cardElevatedOf(context)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label:
                'Set $setNumber type ${entry.setType}. Tap to cycle, long press for options',
            excludeSemantics: true,
            child: InkWell(
              onTap: _cycleSetType,
              onLongPress: () => _openOptions(context),
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 44,
                height: 48,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _badge,
                      style: GrindText.metric(context,
                          size: typeTag ? 15 : 19,
                          color:
                              typeTag ? GrindColors.redTextOf(context) : text),
                    ),
                    if (entry.rpe != null)
                      Text('@${_rpeText(entry.rpe!)}',
                          style:
                              GrindText.mono(context, size: 9, color: muted)),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 62,
            child: Text(
              prevText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GrindText.mono(context, size: 11, color: muted),
            ),
          ),
          Expanded(
            child: cell(
              value: formatWorkoutWeight(_displayWeight),
              semantics:
                  'Set $setNumber weight, ${formatWorkoutWeight(_displayWeight)} $_unit. Tap to edit',
              onTap: () => _editWeight(context),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: cell(
              value: '${entry.reps}',
              semantics: 'Set $setNumber reps, ${entry.reps}. Tap to edit',
              onTap: () => _editReps(context),
            ),
          ),
          const SizedBox(width: 6),
          Semantics(
            label: 'Mark set $setNumber complete',
            checked: done,
            button: true,
            excludeSemantics: true,
            child: InkResponse(
              radius: 26,
              onTap: () {
                onSetCompletedChanged(!done);
              },
              onLongPress: () => _openOptions(context),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: AnimatedContainer(
                    duration: duration,
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? GrindColors.red
                          : raised
                              ? GrindColors.textOf(context)
                              : GrindColors.cardElevatedOf(context),
                    ),
                    child: TweenAnimationBuilder<double>(
                      duration: duration,
                      tween: Tween(end: done ? 1 : 0),
                      builder: (_, progress, __) => CustomPaint(
                        painter: _SetCheckPainter(progress),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetCheckPainter extends CustomPainter {
  const _SetCheckPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .27, size.height * .51)
      ..lineTo(size.width * .43, size.height * .67)
      ..lineTo(size.width * .73, size.height * .34);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
        metric.extractPath(0, metric.length * progress),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_SetCheckPainter old) => old.progress != progress;
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool selected;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? GrindColors.redTextOf(context)
        : GrindColors.textOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: GrindColors.cardOf(context),
        borderRadius: BorderRadius.circular(GrindRadii.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(GrindRadii.card),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: GrindText.body(context, color: color)
                              .copyWith(fontWeight: FontWeight.w700)),
                      Text(subtitle,
                          style: GrindText.caption(context,
                              color: GrindColors.mutedOf(context))),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle_rounded,
                      color: GrindColors.red, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ROOK number pad sheet for a set's weight or reps.
class _SetValueSheet extends StatefulWidget {
  const _SetValueSheet({
    required this.title,
    required this.unit,
    required this.initial,
    required this.allowDecimal,
    required this.step,
    required this.max,
    this.showBarbell = false,
    this.isImperial = false,
  });

  final String title;
  final String unit;
  final double initial;
  final bool allowDecimal;
  final double step;
  final double max;
  final bool showBarbell;
  final bool isImperial;

  @override
  State<_SetValueSheet> createState() => _SetValueSheetState();
}

class _SetValueSheetState extends State<_SetValueSheet> {
  late String _raw = formatWorkoutWeight(widget.initial);
  bool _fresh = true;

  double get _value =>
      (double.tryParse(_raw) ?? 0).clamp(0, widget.max).toDouble();

  void _key(String k) {
    GrindHaptics.selection();
    setState(() {
      if (k == '⌫') {
        _raw = _fresh || _raw.length <= 1
            ? '0'
            : _raw.substring(0, _raw.length - 1);
        _fresh = false;
        return;
      }
      if (k == '.') {
        if (!widget.allowDecimal || _raw.contains('.')) return;
        _raw = _fresh ? '0.' : '$_raw.';
        _fresh = false;
        return;
      }
      final next = _fresh || _raw == '0' ? k : '$_raw$k';
      if ((double.tryParse(next) ?? 0) <= widget.max && next.length <= 6) {
        _raw = next;
      }
      _fresh = false;
    });
  }

  void _nudge(double delta) {
    _setRulerValue((_value + delta).clamp(0, widget.max).toDouble());
  }

  void _setRulerValue(double value) {
    final formatted = formatWorkoutWeight(value);
    if (formatted == _raw) return;
    GrindHaptics.selection();
    setState(() {
      _raw = formatted;
      _fresh = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.title,
                      style: GrindText.sectionTitle(context)),
                ),
                Text('${formatWorkoutWeight(widget.initial)} ${widget.unit}',
                    style: GrindText.mono(context, size: 11.5, color: muted)),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: GrindColors.cardOf(context),
                borderRadius: BorderRadius.circular(GrindRadii.card),
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: GrindColors.bgOf(context),
                          foregroundColor: GrindColors.textOf(context),
                          minimumSize: const Size(48, 48),
                        ),
                        tooltip:
                            'Decrease by ${formatWorkoutWeight(widget.step)}',
                        onPressed: () => _nudge(-widget.step),
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          label: '$_raw ${widget.unit}',
                          excludeSemantics: true,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  child: Text(_raw,
                                      style:
                                          GrindText.metric(context, size: 44)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(widget.unit,
                                  style: GrindText.mono(context,
                                      size: 12, color: muted)),
                            ],
                          ),
                        ),
                      ),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: GrindColors.bgOf(context),
                          foregroundColor: GrindColors.textOf(context),
                          minimumSize: const Size(48, 48),
                        ),
                        tooltip:
                            'Increase by ${formatWorkoutWeight(widget.step)}',
                        onPressed: () => _nudge(widget.step),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  SetValueRuler(
                    value: _value,
                    step: widget.step,
                    max: widget.max,
                    unit: widget.unit,
                    onChanged: _setRulerValue,
                  ),
                  if (widget.showBarbell) ...[
                    const SizedBox(height: 8),
                    GrindBarbell(
                      weight: _value,
                      isImperial: widget.isImperial,
                      height: 40,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _platesLabel(_value, widget.isImperial),
                      style: GrindText.mono(context,
                          size: 10, color: GrindColors.redTextOf(context)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 48,
              children: [
                for (final k in keys)
                  Material(
                    color: (k == '.' && !widget.allowDecimal)
                        ? Colors.transparent
                        : GrindColors.cardOf(context),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: (k == '.' && !widget.allowDecimal)
                          ? null
                          : () => _key(k),
                      child: Center(
                        child: k == '⌫'
                            ? const Icon(Icons.backspace_outlined,
                                size: 20, semanticLabel: 'Delete digit')
                            : Text(
                                (k == '.' && !widget.allowDecimal) ? '' : k,
                                style: GrindText.metric(context, size: 22),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.pop(context, _value),
              child: const Text('Done'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

String _platesLabel(double total, bool isImperial) {
  final plates = GrindBarbell.platesPerSide(total, isImperial: isImperial);
  if (plates.isEmpty) return 'EMPTY BAR';
  String plate(double v) => v == v.roundToDouble()
      ? v.round().toString()
      : v.toString().replaceAll(RegExp(r'0+$'), '');
  return '${plates.map(plate).join(' + ')} PER SIDE';
}

class _PlanPickerSheet extends StatelessWidget {
  const _PlanPickerSheet({required this.plans});

  final List<WorkoutPlanRecord> plans;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Material(
      type: MaterialType.transparency,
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
    this.swapFrom,
    required this.exercises,
    required this.personalRecords,
    required this.onPickExercise,
    required this.onAddCustom,
  });

  final String? swapFrom;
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
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final list = _filtered;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Container(
          padding: EdgeInsets.only(bottom: bottomInset),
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
              if (widget.swapFrom case final exercise?)
                ListTile(
                  title: const Text('Swap exercise'),
                  subtitle:
                      Text('Replacing $exercise. Completed sets stay logged.'),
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: _muscles.map((m) {
                    final selected = m == _muscle;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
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
                        onSelected: GrindHaptics.choice(
                            () => setState(() => _muscle = m)),
                      ),
                    );
                  }).toList(),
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
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          size: 18),
                      label: Text('Add custom "${_query.trim()}"'),
                      style: TextButton.styleFrom(
                        foregroundColor: GrindColors.red,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Builder(
                  builder: (ctx) {
                    final isImperial =
                        ctx.read<AppState>().settings.units == 'imperial';
                    final unit = isImperial ? 'lb' : 'kg';
                    if (list.isEmpty) {
                      return ListView(
                        controller: scrollController,
                        children: [
                          GrindEmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'No matching exercises',
                            subtitle:
                                'Try another search or add a custom exercise.',
                            actionLabel: 'Clear search',
                            onAction: () => setState(() {
                              _searchCtrl.clear();
                              _query = '';
                            }),
                          ),
                        ],
                      );
                    }
                    return ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: list.length,
                      itemBuilder: (_, index) {
                        final ex = list[index];
                        final pr = widget.personalRecords[ex.name];
                        final prDisplay = pr != null
                            ? formatWorkoutWeight(isImperial
                                ? pr.maxWeight * 2.20462
                                : pr.maxWeight)
                            : null;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            onTap: () => widget.onPickExercise(ex),
                            minVerticalPadding: 8,
                            leading: ExerciseMuscleThumbnail(exercise: ex),
                            title: Text(
                              ex.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              '${ex.muscleGroup} • ${ex.equipment} • ${ex.sets}'
                              '${prDisplay != null ? ' • PR $prDisplay $unit' : ''}',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                            trailing: const Icon(
                              Icons.add_circle_rounded,
                              color: GrindColors.red,
                            ),
                          ),
                        );
                      },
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

/// Full-screen ROOK summary shown after a workout is saved.
class WorkoutCompleteScreen extends StatefulWidget {
  const WorkoutCompleteScreen({
    super.key,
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
  State<WorkoutCompleteScreen> createState() => _WorkoutCompleteScreenState();
}

class _WorkoutCompleteScreenState extends State<WorkoutCompleteScreen> {
  bool _sharing = false;
  bool _shared = false;

  String _buildCommunityPostText({required bool isImperial}) {
    final s = widget.session;
    final unit = isImperial ? 'lb' : 'kg';
    final displayVol = isImperial ? s.totalVolume * 2.20462 : s.totalVolume;
    final buf = StringBuffer()
      ..writeln('Crushed "${s.title}" on GRIND-X!')
      ..writeln(
        '${s.durationMinutes} min • ${formatWorkoutWeight(displayVol)} $unit volume • ${widget.completedSets} sets • ~${s.calories} kcal',
      );
    if (widget.unlockedPrs.isNotEmpty) {
      final prSummary = widget.unlockedPrs.map((p) {
        final w = isImperial ? p.maxWeight * 2.20462 : p.maxWeight;
        return '${p.exerciseName} (${formatWorkoutWeight(w)} $unit × ${p.maxReps})';
      }).join(', ');
      buf.writeln('New PRs: $prSummary');
    }
    buf.write(
        'Streak: ${widget.streakDays} day${widget.streakDays == 1 ? '' : 's'} strong!');
    return buf.toString();
  }

  Future<void> _shareToCommunity() async {
    if (_sharing || _shared) return;
    setState(() => _sharing = true);
    final state = context.read<AppState>();
    final isImperial = state.settings.units == 'imperial';
    try {
      await state.createCommunityPost(
          _buildCommunityPostText(isImperial: isImperial), 'PRs');
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _shared = true;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          GrindMessage(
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
          GrindMessage(content: Text('Could not share workout: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isImperial = context.read<AppState>().settings.units == 'imperial';
    final unit = isImperial ? 'lb' : 'kg';
    final s = widget.session;
    final displayVol = isImperial ? s.totalVolume * 2.20462 : s.totalVolume;
    const dim = Color(0xB3FFFFFF);
    final date = s.completedAt;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dateLabel =
        '${days[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
    final volLabel = displayVol >= 10000
        ? '${(displayVol / 1000).toStringAsFixed(1)}k $unit'
        : '${formatWorkoutWeight(displayVol)} $unit';
    final topPr = widget.unlockedPrs.isEmpty ? null : widget.unlockedPrs.first;

    return Material(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: GrindPhoto.ember.image(context),
            alignment: GrindPhoto.ember.focus,
            gaplessPlayback: true,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0xE6000000), Colors.black],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(context).pop(),
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.12),
                          ),
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.white, size: 20),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Center(child: _CompletionMedal()),
                      const SizedBox(height: 18),
                      Text(
                        'Workout complete',
                        textAlign: TextAlign.center,
                        style:
                            GrindText.pageTitle(context, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.title} · $dateLabel',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GrindText.mono(context, size: 11, color: dim),
                      ),
                      const SizedBox(height: 22),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        mainAxisExtent: math.max(80,
                            32 + MediaQuery.textScalerOf(context).scale(38)),
                        children: [
                          _SummaryStatChip(
                              label: 'Time', value: '${s.durationMinutes} min'),
                          _SummaryStatChip(label: 'Volume', value: volLabel),
                          _SummaryStatChip(
                              label: 'Sets', value: '${widget.completedSets}'),
                          _SummaryStatChip(
                            label: 'Streak',
                            value:
                                '${widget.streakDays} day${widget.streakDays == 1 ? '' : 's'}',
                          ),
                        ],
                      ),
                      if (topPr != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius:
                                BorderRadius.circular(GrindRadii.card),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: GrindColors.red,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'NEW PR',
                                      style: GrindText.mono(context,
                                          size: 10,
                                          color: Colors.white,
                                          weight: FontWeight.w800),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      widget.unlockedPrs.length > 1
                                          ? '${widget.unlockedPrs.length} personal records'
                                          : 'Personal record',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GrindText.body(context,
                                              color: Colors.white)
                                          .copyWith(
                                              fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ...widget.unlockedPrs.take(3).map((pr) {
                                final w = isImperial
                                    ? pr.maxWeight * 2.20462
                                    : pr.maxWeight;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          pr.exerciseName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GrindText.caption(context,
                                              color: dim),
                                        ),
                                      ),
                                      Text(
                                        '${formatWorkoutWeight(w)} $unit × ${pr.maxReps}',
                                        style: GrindText.mono(context,
                                            size: 11.5,
                                            color: Colors.white,
                                            weight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              const SizedBox(height: 4),
                              GrindBarbell(
                                weight: isImperial
                                    ? topPr.maxWeight * 2.20462
                                    : topPr.maxWeight,
                                isImperial: isImperial,
                                height: 40,
                                barColor: Colors.white.withValues(alpha: 0.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Text(
                        'WORKOUT SAVED',
                        textAlign: TextAlign.center,
                        style: GrindText.mono(context, size: 10, color: dim),
                      ),
                      const SizedBox(height: 18),
                      GrindGlassButton(
                        emphasis: true,
                        onPressed:
                            (_sharing || _shared) ? null : _shareToCommunity,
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
                                size: 18,
                              ),
                        label: Text(
                            _shared ? 'Shared to Community' : 'Share summary'),
                      ),
                      TextButton.icon(
                        style:
                            TextButton.styleFrom(foregroundColor: Colors.white),
                        onPressed: () => openShareToUsers(context,
                            _buildCommunityPostText(isImperial: isImperial)),
                        icon: const Icon(Icons.send_outlined),
                        label: const Text('Send to users'),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Glowing red medallion used on the workout-complete screen.
class _CompletionMedal extends StatelessWidget {
  const _CompletionMedal();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: GrindColors.red.withValues(alpha: 0.55),
            blurRadius: 48,
            spreadRadius: 6,
          ),
        ],
        gradient: const RadialGradient(
          colors: [Color(0xFFFF5A47), GrindColors.red, Color(0xFF9E1E14)],
          stops: [0, 0.6, 1],
        ),
      ),
      child: Center(
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.85), width: 3),
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}

class _SummaryStatChip extends StatelessWidget {
  const _SummaryStatChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(GrindRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label.toUpperCase(),
            style: GrindText.mono(context,
                size: 10, color: const Color(0xB3FFFFFF)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GrindText.metric(context, size: 22, color: Colors.white),
            ),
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

/// Sets from the most recent saved workout that included [exerciseName].
List<ExerciseSetLog> _previousSetsFor(AppState state, String exerciseName) {
  final target = exerciseName.trim().toLowerCase();
  WorkoutSessionRecord? latest;
  WorkoutExerciseLog? log;
  for (final w in state.workouts) {
    for (final e in w.exercises) {
      if (e.exerciseName.trim().toLowerCase() != target) continue;
      if (latest == null || w.completedAt.isAfter(latest.completedAt)) {
        latest = w;
        log = e;
      }
    }
  }
  return log?.sets ?? const [];
}

void _openFormCheck(BuildContext context, _ActiveExerciseEntry entry) {
  final name = entry.exerciseName.trim().toLowerCase();
  final catalog = context.read<AppState>().exercises;
  final match = catalog.where((e) => e.name.trim().toLowerCase() == name);
  final exercise = match.isNotEmpty
      ? match.first
      : ExerciseItem(
          id: 'custom-${entry.uid}',
          name: entry.exerciseName,
          muscleGroup: entry.muscle,
          muscleKey: entry.muscle.toLowerCase(),
          sets: '${entry.sets.length}x',
          type: 'Strength',
          difficulty: 'Intermediate',
          equipment: '',
          videoUrl: '',
          formTips: const [],
          commonMistakes: const [],
          breathingTip: '',
          restPeriodTip: '',
        );
  final done = entry.sets.where((s) => s.completed).length;
  final setNo = (done + 1).clamp(1, entry.sets.isEmpty ? 1 : entry.sets.length);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FormCheckScreen(
        exercise: exercise,
        setLabel:
            entry.sets.isEmpty ? null : 'SET $setNo OF ${entry.sets.length}',
      ),
    ),
  );
}

bool _usesBarbell(String exerciseName) {
  final n = exerciseName.toLowerCase();
  if (n.contains('dumbbell') || n.contains('machine') || n.contains('cable')) {
    return false;
  }
  return n.contains('barbell') ||
      n.contains('deadlift') ||
      n.contains('back squat') ||
      n.contains('front squat') ||
      n.contains('bench press') ||
      n.contains('overhead press') ||
      n.contains('military press');
}

class _EditableSetEntry {
  _EditableSetEntry({
    required this.weight,
    required this.reps,
    this.restSeconds = 60,
    this.completed = false,
    this.setType = 'normal',
    this.rpe,
    bool isImperial = false,
  })  : targetWeight = weight,
        targetReps = reps,
        uid = '${_counter++}-${DateTime.now().microsecondsSinceEpoch}',
        weightController = TextEditingController(
          text: formatWorkoutWeight(isImperial ? weight * 2.20462 : weight),
        ),
        repsController = TextEditingController(text: reps.toString());

  static int _counter = 0;

  final String uid;
  final double targetWeight;
  final int targetReps;
  bool ghostShattered = false;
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

Color? _supersetBadgeColor(String? group) {
  switch (group) {
    case 'SS-A':
      return GrindColors.neutralMark;
    case 'SS-B':
      return GrindColors.neutralMark;
    case 'SS-C':
      return GrindColors.neutralMark;
    default:
      return null;
  }
}

String _composeSupersetNotes(String? supersetGroup, String existingNotes) {
  final stripped = existingNotes.replaceAll(RegExp(r'\[SS-[ABC]\]'), '').trim();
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
  final clean = rawNotes.replaceAll(RegExp(r'\[SS-[ABC]\]'), '').trim();
  return (supersetGroup: group, cleanNotes: clean);
}

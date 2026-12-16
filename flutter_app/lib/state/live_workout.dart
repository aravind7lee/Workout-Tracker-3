import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_models.dart';

/// Single source for the current workout across routes and platform surfaces.
class LiveWorkout extends ValueNotifier<LiveWorkoutSnapshot?> {
  LiveWorkout() : super(null);

  Object? _editor;
  VoidCallback? _handoff;
  Completer<void>? _editorReleased;
  WorkoutSessionClock? _clock;
  WorkoutSessionClock? get clock => _clock;
  Map<String, dynamic>? draft;
  bool hasDraftCache = false;

  bool claim(Object editor,
      {WorkoutSessionClock? clock, VoidCallback? onHandoff}) {
    if (_editor != null && !identical(_editor, editor)) return false;
    if (_editor == null) _editorReleased = Completer<void>();
    _editor = editor;
    _handoff = onHandoff;
    _clock ??= clock;
    return true;
  }

  void handoff() => _handoff?.call();

  bool isEditing(Object editor) => identical(_editor, editor);

  void publish(Object editor, LiveWorkoutSnapshot snapshot) {
    if (isEditing(editor) && value != snapshot) value = snapshot;
  }

  Future<void> get editorReleased =>
      _editorReleased?.future ?? Future<void>.value();

  void release(Object editor) {
    if (isEditing(editor)) _releaseEditor();
  }

  void _releaseEditor() {
    _editor = null;
    _handoff = null;
    _editorReleased?.complete();
    _editorReleased = null;
  }

  void clear() {
    _releaseEditor();
    _clock = null;
    draft = null;
    hasDraftCache = false;
    value = null;
  }
}

/// Mutable timing state shared by a live workout and an editor that reattaches.
class WorkoutSessionClock {
  final Stopwatch elapsed = Stopwatch();
  int carriedSeconds = 0;
  int restRemainingSeconds = 60;
  int? restEndsAtMs;
  bool restRunning = false;

  int get elapsedSeconds => carriedSeconds + elapsed.elapsed.inSeconds;
}

@immutable
class LiveWorkoutSnapshot {
  const LiveWorkoutSnapshot({
    required this.id,
    required this.exercise,
    required this.setNumber,
    required this.paused,
    this.restDeadline,
    this.setCount,
  });

  final String id;
  final String? exercise;
  final int? setNumber;

  /// Sets planned for [exercise], for "Set 2 of 4".
  final int? setCount;
  final bool paused;
  final DateTime? restDeadline;

  static (String?, int?) nextSet(List<WorkoutExerciseLog> exercises) {
    final (name, set, _) = nextSetOf(exercises);
    return (name, set);
  }

  /// Next unfinished set with how many sets that exercise has.
  static (String?, int?, int?) nextSetOf(List<WorkoutExerciseLog> exercises) {
    for (final exercise in exercises) {
      final index = exercise.sets.indexWhere((set) => !set.completed);
      if (index >= 0) {
        return (exercise.exerciseName, index + 1, exercise.sets.length);
      }
    }
    return (null, null, null);
  }

  int remainingAt(DateTime now) {
    final milliseconds = restDeadline?.difference(now).inMilliseconds ?? 0;
    return milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();
  }

  @override
  bool operator ==(Object other) =>
      other is LiveWorkoutSnapshot &&
      id == other.id &&
      exercise == other.exercise &&
      setNumber == other.setNumber &&
      setCount == other.setCount &&
      paused == other.paused &&
      restDeadline == other.restDeadline;

  @override
  int get hashCode =>
      Object.hash(id, exercise, setNumber, setCount, paused, restDeadline);
}

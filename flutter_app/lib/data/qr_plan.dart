import 'dart:convert';

import '../models/app_models.dart';

abstract final class QrPlan {
  static const _prefix = 'GRINDX:';
  static const _limit = 2600;
  static final _controls = RegExp(r'[\x00-\x1F\x7F\u202A-\u202E\u2066-\u2069]');
  static final _reps = RegExp(
      r'^(?:[1-9]\d{0,2}(?:\s*[-–]\s*[1-9]\d{0,2})?|AMRAP)$',
      caseSensitive: false);

  static String encode(WorkoutPlanRecord plan) {
    final payload = '$_prefix${jsonEncode([
          1,
          plan.name,
          [
            for (final e in plan.exercises)
              [e.name, e.sets, e.reps, e.rest, e.muscle]
          ],
        ])}';
    decode(payload);
    return payload;
  }

  static WorkoutPlanRecord decode(String raw) {
    if (raw.length > _limit ||
        !raw.startsWith(_prefix) ||
        utf8.encode(raw).length > _limit) {
      throw const FormatException(
          'This QR code is not a supported GRIND-X plan or is too large.');
    }
    final decoded = jsonDecode(raw.substring(_prefix.length));
    if (decoded is! List ||
        decoded.length != 3 ||
        decoded[0] is! int ||
        decoded[0] != 1) {
      throw const FormatException('Unsupported plan version.');
    }
    final name = _text(decoded[1], 100);
    final exercises = decoded[2];
    if (exercises is! List || exercises.isEmpty || exercises.length > 32) {
      throw const FormatException('A QR plan must contain 1–32 exercises.');
    }
    final items = <PlanExerciseItem>[];
    for (final rawExercise in exercises) {
      if (rawExercise is! List || rawExercise.length != 5) {
        throw const FormatException('Invalid exercise in this plan.');
      }
      final exercise = _text(rawExercise[0], 100);
      final sets = _number(rawExercise[1], 1, 50);
      final reps = _text(rawExercise[2], 16);
      final rest = _number(rawExercise[3], 0, 3600);
      final muscle = _text(rawExercise[4], 60);
      if (!_reps.hasMatch(reps)) {
        throw const FormatException('Invalid rep target.');
      }
      final bounds =
          RegExp(r'\d+').allMatches(reps).map((m) => int.parse(m[0]!)).toList();
      if (bounds.length == 2 && bounds.first > bounds.last) {
        throw const FormatException('Invalid rep range.');
      }
      items.add(PlanExerciseItem(
          name: exercise, sets: sets, reps: reps, rest: rest, muscle: muscle));
    }
    final now = DateTime.now();
    return WorkoutPlanRecord(
        localId: 'qr-plan-${now.microsecondsSinceEpoch}',
        name: name,
        exercises: List.unmodifiable(items),
        updatedAt: now);
  }

  static String _text(Object? value, int max) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > max ||
        _controls.hasMatch(value)) {
      throw const FormatException('Invalid plan or exercise text.');
    }
    return value.trim();
  }

  static int _number(Object? value, int min, int max) {
    if (value is! int || value < min || value > max) {
      throw const FormatException(
          'Sets or rest duration are outside the supported range.');
    }
    return value;
  }
}

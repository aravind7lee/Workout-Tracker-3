import 'dart:math' as math;

import '../models/app_models.dart';

class EnergyBattery {
  const EnergyBattery(
      {required this.eaten,
      required this.lifting,
      required this.cardio,
      required this.stepCalories,
      required this.target,
      required this.weightKg});

  final double eaten, lifting, cardio, stepCalories;
  final double? target, weightKg;
  double get net => eaten - lifting - cardio - stepCalories;
  bool get hasWeight => weightKg != null && weightKg!.isFinite && weightKg! > 0;
  bool get hasTarget => target != null && target!.isFinite && target! > 0;
  double? get level =>
      hasWeight && hasTarget ? (net / target!).clamp(0.0, 1.0) : null;

  factory EnergyBattery.today({
    required DateTime now,
    required double eaten,
    required double? target,
    required double? weightKg,
    required DailyStepRecord steps,
    required Iterable<WorkoutSessionRecord> workouts,
    required Iterable<CardioSessionRecord> cardio,
  }) {
    bool today(DateTime time) {
      final day = time.toLocal();
      return day.year == now.year &&
          day.month == now.month &&
          day.day == now.day;
    }

    var recordedSteps = 0;
    var cardioCalories = 0.0;
    for (final session
        in cardio.where((session) => today(session.completedAt))) {
      if (session.source == 'measured_timer') {
        recordedSteps += math.max(0, session.steps);
      }
      cardioCalories += math.max(0, session.calories);
    }
    final extraSteps = math.max(0, steps.totalSteps - recordedSteps);
    return EnergyBattery(
      eaten: eaten,
      lifting: workouts
          .where((workout) => today(workout.completedAt))
          .fold(0.0, (sum, workout) => sum + math.max(0, workout.calories)),
      cardio: cardioCalories,
      stepCalories: weightKg == null || !weightKg.isFinite || weightKg <= 0
          ? 0
          : extraSteps * .04 * weightKg / 70,
      target: target,
      weightKg: weightKg,
    );
  }
}

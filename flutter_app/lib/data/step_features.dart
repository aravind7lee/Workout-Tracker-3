import '../models/app_models.dart';
import '../services/step_tracker_service.dart';

enum JourneyTrail {
  everest('Everest Base Camp trek', 130,
      ['Namche Bazaar', 'Dingboche', 'Base Camp']),
  camino('Camino de Santiago (Francés)', 780, ['Pamplona', 'Burgos', 'León']),
  shikoku('Shikoku Pilgrimage', 1200, ['Kōchi', 'Matsuyama', 'Takamatsu']),
  appalachian('Appalachian Trail', 3540,
      ['Great Smoky Mountains', 'Shenandoah', 'White Mountains']);

  const JourneyTrail(this.title, this.km, this.milestones);
  final String title;
  final double km;
  final List<String> milestones;
}

class StepJourney {
  const StepJourney(this.trail, this.start, this.baseline,
      {this.celebrated = 0, this.finished = false});
  final JourneyTrail trail;
  final String start;
  final double baseline;
  final int celebrated;
  final bool finished;

  double distance(Iterable<DailyStepRecord> days) {
    final unique = <String, DailyStepRecord>{};
    for (final day in days) {
      if (day.dateKey.compareTo(start) < 0) continue;
      final existing = unique[day.dateKey];
      if (existing == null || day.updatedAt.isAfter(existing.updatedAt)) {
        unique[day.dateKey] = day;
      }
    }
    return (unique.values.fold<double>(0, (sum, day) => sum + day.distanceKm) -
            baseline)
        .clamp(0.0, trail.km.toDouble());
  }

  int reached(double km) =>
      finished ? 4 : (km / trail.km * 4).floor().clamp(0, 4);

  StepJourney mark(int milestone) => StepJourney(trail, start, baseline,
      celebrated: milestone, finished: milestone == 4);

  Map<String, Object> toJson() => {
        'trail': trail.name,
        'start': start,
        'baseline': baseline,
        'celebrated': celebrated,
        'finished': finished,
      };

  static List<StepJourney> decode(Object? value) => [
        if (value is List)
          for (final item in value)
            if (item is Map &&
                JourneyTrail.values
                    .any((trail) => trail.name == item['trail']) &&
                item['start'] is String &&
                item['baseline'] is num)
              StepJourney(
                JourneyTrail.values.byName(item['trail'] as String),
                item['start'] as String,
                (item['baseline'] as num).toDouble(),
                celebrated: (item['celebrated'] as int?) ?? 0,
                finished: item['finished'] == true,
              ),
      ];
}

({int steps, int minutes})? goalRescue(
  DateTime now,
  DailyStepRecord today,
  Iterable<DailyStepRecord> history, {
  Iterable<CardioSessionRecord> recentSessions = const [],
}) {
  final remaining = today.goalSteps - today.totalSteps;
  if (now.toLocal().hour < 17 || remaining <= 0) return null;
  final since = now.subtract(const Duration(days: 7));
  var steps = 0;
  var minutes = 0.0;

  void addObservation(int count, double activeMinutes) {
    if (count <= 0 || activeMinutes <= 0) return;
    final cadence = count / activeMinutes;
    if (cadence < 45 || cadence > 230) return;
    steps += count;
    minutes += activeMinutes;
  }

  for (final session in recentSessions) {
    if (session.source != 'measured_timer' ||
        !const {'Walking', 'Hiking'}.contains(session.activityType) ||
        session.completedAt.isBefore(since) ||
        session.completedAt.isAfter(now)) {
      continue;
    }
    addObservation(
        session.steps, (session.movingSeconds ?? session.durationSeconds) / 60);
  }
  if (minutes == 0) {
    final cutoff = StepTrackerService.dateKeyFor(since);
    for (final day in history) {
      if (day.dateKey.compareTo(cutoff) >= 0) {
        addObservation(day.measuredSteps, day.activeMinutes.toDouble());
      }
    }
  }
  return (
    steps: remaining,
    minutes: (remaining / (minutes == 0 ? 110 : steps / minutes)).ceil()
  );
}

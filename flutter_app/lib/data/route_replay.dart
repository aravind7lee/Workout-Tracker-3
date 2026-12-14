import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../models/app_models.dart';

enum RoutePaceBand {
  faster('Faster'),
  average('Average'),
  slower('Slower');

  const RoutePaceBand(this.label);
  final String label;
}

class RouteReplay {
  RouteReplay(
    this.points, {
    double? sessionMeters,
    double? sessionMovingSeconds,
  }) {
    var distance = 0.0;
    var seconds = 0.0;
    var missingTime = false;
    final distances = [0.0];
    final times = [0.0];
    final segmentStarts = [0];
    for (var i = 1; i < points.length; i++) {
      final start = points[i - 1];
      final end = points[i];
      if (end.startsSegment) {
        segmentStarts.add(i);
      } else {
        final meters = _delta(start.cumulativeMeters, end.cumulativeMeters) ??
            Geolocator.distanceBetween(start.lat, start.lng, end.lat, end.lng);
        final recorded = _delta(start.movingSeconds, end.movingSeconds);
        final timestamp = _delta(
          start.timestamp?.millisecondsSinceEpoch.toDouble(),
          end.timestamp?.millisecondsSinceEpoch.toDouble(),
        );
        final duration = recorded != null && (recorded > 0 || meters == 0)
            ? recorded
            : (timestamp ?? 0) / 1000;
        missingTime |= meters > 0 && duration == 0;
        distance += meters;
        seconds += duration;
      }
      distances.add(distance);
      times.add(seconds);
    }
    meters = distance;
    hasTime = !missingTime && seconds > 0;
    movingSeconds = hasTime ? seconds : null;
    final typicalMeters =
        sessionMeters != null && sessionMeters > 0 ? sessionMeters : distance;
    final typicalSeconds =
        sessionMovingSeconds != null && sessionMovingSeconds > 0
            ? sessionMovingSeconds
            : seconds;
    final average =
        hasTime && typicalMeters > 0 ? typicalSeconds / typicalMeters : null;
    final paces = List<double?>.filled(points.length, null);
    final bands = List<RoutePaceBand?>.filled(points.length, null);
    if (average != null) {
      for (final (segment, first) in segmentStarts.indexed) {
        final last = (segment + 1 < segmentStarts.length
                ? segmentStarts[segment + 1]
                : points.length) -
            1;
        for (var i = first + 1; i <= last; i++) {
          final middle = (distances[i] + distances[i - 1]) / 2;
          final lo = math.max(distances[first], middle - 40);
          final hi = math.min(distances[last], middle + 40);
          if (hi <= lo) continue;
          final smoothed = (_interpolate(distances, times, hi, first, last) -
                  _interpolate(distances, times, lo, first, last)) /
              (hi - lo);
          if (smoothed <= 0) continue;
          paces[i] = smoothed;
          bands[i] = smoothed < average * .9
              ? RoutePaceBand.faster
              : smoothed > average * 1.1
                  ? RoutePaceBand.slower
                  : RoutePaceBand.average;
        }
      }
    }
    _distance = distances;
    _time = times;
    paceBands = List.unmodifiable(bands);
    hasPace = bands.any((band) => band != null);
    _paces = paces;
    _axis = hasTime
        ? times
        : distance > 0
            ? distances
            : [
                for (final (i, _) in distances.indexed) i.toDouble(),
              ];
  }

  final List<CardioRoutePoint> points;
  late final double meters;
  late final double? movingSeconds;
  late final bool hasTime;
  late final bool hasPace;
  late final List<RoutePaceBand?> paceBands;
  late final List<double?> _paces;
  late final List<double> _distance;
  late final List<double> _time;
  late final List<double> _axis;

  double metersAt(int edgeEnd, double fraction) =>
      _sample(_distance, edgeEnd - 1, fraction);

  double secondsAt(int edgeEnd, double fraction) =>
      _sample(_time, edgeEnd - 1, fraction);

  RouteReplayFrame frame(double progress) {
    if (points.length < 2 || progress <= 0) {
      return RouteReplayFrame(
        index: 0,
        fraction: 0,
        meters: 0,
        movingSeconds: hasTime ? 0 : null,
      );
    }
    final value = progress.clamp(0, 1) * _axis.last;
    final index = _floor(_axis, value, 0, _axis.length - 1);
    final next = index + 1;
    final offset = next < _axis.length ? _axis[next] - _axis[index] : 0;
    final fraction = offset > 0 && !points[next].startsSegment
        ? (value - _axis[index]) / offset
        : 0.0;
    final edge = fraction > 0 || points[index].startsSegment ? next : index;
    return RouteReplayFrame(
      index: index,
      fraction: fraction,
      meters: _sample(_distance, index, fraction),
      movingSeconds: hasTime ? _sample(_time, index, fraction) : null,
      secondsPerMeter: _paces.elementAtOrNull(edge),
      band: paceBands.elementAtOrNull(edge),
    );
  }

  static double? _delta(double? a, double? b) =>
      a != null && b != null && a.isFinite && b.isFinite && b >= a
          ? b - a
          : null;

  static int _floor(List<double> axis, double target, int low, int high) {
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (axis[middle] <= target) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  static double _sample(List<double> data, int index, double fraction) =>
      fraction == 0
          ? data[index]
          : data[index] + (data[index + 1] - data[index]) * fraction;

  static double _interpolate(
      List<double> axis, List<double> values, double at, int start, int end) {
    final index = _floor(axis, at, start, end);
    if (index == end) return values[index];
    return _sample(
        values, index, (at - axis[index]) / (axis[index + 1] - axis[index]));
  }
}

class RouteReplayFrame {
  const RouteReplayFrame({
    required this.index,
    required this.fraction,
    required this.meters,
    required this.movingSeconds,
    this.secondsPerMeter,
    this.band,
  });

  final int index;
  final double fraction;
  final double meters;
  final double? movingSeconds;
  final double? secondsPerMeter;
  final RoutePaceBand? band;
}

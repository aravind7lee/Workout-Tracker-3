import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../models/app_models.dart';
import 'route_replay.dart';

typedef RaceGap = ({double seconds, double meters});
typedef RaceFrame = ({CardioRoutePoint ghost, int segment, RaceGap? gap});

class GhostRace {
  GhostRace(this.points)
      : replay = RouteReplay(points),
        _routeEdges = _edges(points).toList() {
    var segment = 0;
    _segments = [
      for (final (index, point) in points.indexed)
        if (index > 0 && point.startsSegment) ++segment else segment,
    ];
  }

  final List<CardioRoutePoint> points;
  final RouteReplay replay;
  final List<_Edge> _routeEdges;
  late final List<int> _segments;

  RaceFrame? at(
      double movingSeconds, CardioRoutePoint? position, double recordedMeters) {
    final duration = replay.movingSeconds;
    if (duration == null) return null;
    final ghost = replay.frame(movingSeconds / duration);
    final ghostPoint = ghost.fraction == 0
        ? points[ghost.index]
        : _between(
            points[ghost.index], points[ghost.index + 1], ghost.fraction);
    ({double seconds, double meters})? matched;
    double bestDistance = 40;
    var bestProgress = double.infinity;
    if (position != null) {
      for (final edge in _routeEdges) {
        final fraction = _project(position, edge.start, edge.end);
        final snapped = _between(edge.start, edge.end, fraction);
        final distance = _distance(position, snapped);
        final meters = replay.metersAt(edge.endIndex, fraction);
        final progress = (meters - recordedMeters).abs();
        // Prefer the mileage match at overlapping stretches of an out-and-back.
        if (distance <= 40 &&
            (distance < bestDistance - 3 ||
                (distance <= bestDistance + 3 && progress < bestProgress))) {
          bestDistance = distance;
          bestProgress = progress;
          matched = (
            seconds: replay.secondsAt(edge.endIndex, fraction),
            meters: meters
          );
        }
      }
    }
    return (
      ghost: ghostPoint,
      segment: _segments[ghost.index],
      gap: matched == null
          ? null
          : (
              seconds: matched.seconds - movingSeconds,
              meters: matched.meters - ghost.meters
            )
    );
  }
}

class ExploredDistance {
  const ExploredDistance(this.totalMeters, this.latestMeters);

  final double totalMeters;
  final double latestMeters;

  factory ExploredDistance.fromSessions(List<CardioSessionRecord> sessions) {
    final sorted = sessions.toList()
      ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
    final grid = <(int, int, int), List<CardioRoutePoint>>{};
    var total = 0.0;
    var latest = 0.0;
    for (final session in sorted) {
      latest = 0;
      var progress = 0.0;
      final local = <(int, int, int),
          List<({CardioRoutePoint point, double progress})>>{};
      for (final edge in _edges(session.routePoints)) {
        final count = math.max(1, (edge.meters / 12.5).ceil());
        final length = edge.meters / count;
        for (var i = 0; i < count; i++) {
          final point = _between(edge.start, edge.end, (i + .5) / count);
          final (x, y, z) = _cell(point);
          final at = progress + length * (i + .5);
          var seen = false;
          for (var dx = -1; dx <= 1 && !seen; dx++) {
            for (var dy = -1; dy <= 1 && !seen; dy++) {
              for (var dz = -1; dz <= 1 && !seen; dz++) {
                final key = (x + dx, y + dy, z + dz);
                seen =
                    (grid[key]?.any((other) => _distance(point, other) <= 25) ??
                            false) ||
                        (local[key]?.any((other) =>
                                at - other.progress >= 37.5 &&
                                _distance(point, other.point) <= 25) ??
                            false);
              }
            }
          }
          if (!seen) latest += length;
          final cell = local.putIfAbsent((x, y, z), () => []);
          if (!cell.any((other) => _distance(point, other.point) < 5)) {
            cell.add((point: point, progress: at));
          }
        }
        progress += edge.meters;
      }
      for (final entry in local.entries) {
        final cell = grid.putIfAbsent(entry.key, () => []);
        for (final sample in entry.value) {
          if (!cell.any((other) => _distance(sample.point, other) < 5)) {
            cell.add(sample.point);
          }
        }
      }
      total += latest;
    }
    return ExploredDistance(total, latest);
  }

  static (int, int, int) _cell(CardioRoutePoint point) {
    const radians = math.pi / 180;
    const scale = 6371000 / 25;
    final latitude = point.lat * radians;
    final longitude = point.lng * radians;
    return (
      (scale * math.cos(latitude) * math.cos(longitude)).floor(),
      (scale * math.cos(latitude) * math.sin(longitude)).floor(),
      (scale * math.sin(latitude)).floor(),
    );
  }
}

typedef ElevationSample = ({CardioRoutePoint point, double meters});

class RouteElevation {
  RouteElevation(List<CardioRoutePoint> points) {
    final runs = <List<CardioRoutePoint>>[];
    List<CardioRoutePoint>? run;
    for (final point in points) {
      if (point.startsSegment || point.altitudeMeters?.isFinite != true) {
        run = null;
      }
      if (point.altitudeMeters?.isFinite != true) continue;
      if (run == null) {
        run = [];
        runs.add(run);
      }
      run.add(point);
    }
    for (final segment in runs) {
      if (segment.length < 2) continue;
      final smoothed = <ElevationSample>[];
      for (final (i, point) in segment.indexed) {
        final end = math.min(segment.length, i + 3);
        final start = math.max(0, i - 2);
        final window = segment
            .sublist(start, end)
            .map((sample) => sample.altitudeMeters!)
            .toList()
          ..sort();
        final middle = window.length ~/ 2;
        final value = window.length.isEven
            ? (window[middle - 1] + window[middle]) / 2
            : window[middle];
        smoothed.add((point: point, meters: value));
      }
      var anchor = smoothed.first.meters;
      for (final sample in smoothed) {
        low = math.min(low, sample.meters);
        high = math.max(high, sample.meters);
        final change = sample.meters - anchor;
        if (change.abs() >= 3) {
          if (change > 0) climb += change;
          anchor = sample.meters;
        }
      }
      segments.add(smoothed);
    }
  }

  final segments = <List<ElevationSample>>[];
  double low = double.infinity;
  double high = double.negativeInfinity;
  double climb = 0;
}

List<CardioRoutePoint> posterRoute(List<CardioRoutePoint> points,
    {required bool hideEnds}) {
  if (!hideEnds) return points;
  final edges = _edges(points).toList();
  final total = edges.fold(0.0, (sum, edge) => sum + edge.meters);
  if (total <= 400) return const [];
  final clipped = <CardioRoutePoint>[];
  var distance = 0.0;
  var priorEdge = -1;
  for (final edge in edges) {
    final from = math.max(200.0, distance);
    final until = math.min(total - 200, distance + edge.meters);
    if (from < until) {
      if (edge.endIndex != priorEdge + 1 || clipped.isEmpty) {
        clipped.add(_between(
            edge.start, edge.end, (from - distance) / edge.meters,
            startsSegment: true));
      }
      clipped.add(
          _between(edge.start, edge.end, (until - distance) / edge.meters));
      priorEdge = edge.endIndex;
    }
    distance += edge.meters;
    if (distance >= total - 200) break;
  }
  return clipped;
}

typedef _Edge = ({
  CardioRoutePoint start,
  CardioRoutePoint end,
  int endIndex,
  double meters,
});

Iterable<_Edge> _edges(List<CardioRoutePoint> points) sync* {
  for (var i = 1; i < points.length; i++) {
    final start = points[i - 1];
    final end = points[i];
    if (end.startsSegment) continue;
    final meters = _distance(start, end);
    if (meters.isFinite && meters > 0) {
      yield (start: start, end: end, endIndex: i, meters: meters);
    }
  }
}

double _distance(CardioRoutePoint a, CardioRoutePoint b) =>
    Geolocator.distanceBetween(a.lat, a.lng, b.lat, b.lng);

double _longitudeDelta(double start, double end) =>
    (end - start + 540) % 360 - 180;

double _project(
    CardioRoutePoint point, CardioRoutePoint a, CardioRoutePoint b) {
  final scale = math.cos(point.lat * math.pi / 180);
  final dx = _longitudeDelta(a.lng, b.lng) * scale;
  final dy = b.lat - a.lat;
  final px = _longitudeDelta(a.lng, point.lng) * scale;
  final py = point.lat - a.lat;
  return ((px * dx + py * dy) / (dx * dx + dy * dy)).clamp(0, 1);
}

CardioRoutePoint _between(CardioRoutePoint a, CardioRoutePoint b, double t,
        {bool startsSegment = false}) =>
    CardioRoutePoint(
      lat: a.lat + (b.lat - a.lat) * t,
      lng: (a.lng + _longitudeDelta(a.lng, b.lng) * t + 540) % 360 - 180,
      startsSegment: startsSegment,
    );

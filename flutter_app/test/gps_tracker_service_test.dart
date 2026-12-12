import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:grindx_app/services/gps_tracker_service.dart';

class _LocationPlatform extends GeolocatorPlatform {
  final fixes = StreamController<Position>.broadcast(sync: true);
  var permission = LocationPermission.whileInUse;
  var now = DateTime.utc(2026);

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      fixes.stream;

  void fix(int seconds, double longitude,
      {double accuracy = 5, double speed = 3}) {
    final timestamp = DateTime.utc(2026).add(Duration(seconds: seconds));
    if (timestamp.isAfter(now)) now = timestamp;
    fixes.add(Position(
      latitude: 0,
      longitude: longitude,
      timestamp: timestamp,
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: speed,
      speedAccuracy: 0,
    ));
  }
}

void main() {
  test('GPS skips weak fixes, stale updates and movement while paused',
      () async {
    final platform = _LocationPlatform();
    final oldPlatform = GeolocatorPlatform.instance;
    final tracker = GpsTrackerService.forTesting(() => platform.now);
    GeolocatorPlatform.instance = platform;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() async {
      await tracker.stopAndReset();
      await platform.fixes.close();
      GeolocatorPlatform.instance = oldPlatform;
      debugDefaultTargetPlatformOverride = null;
    });

    platform.permission = LocationPermission.deniedForever;
    expect(await tracker.startTracking(), isFalse);
    expect(tracker.status, GpsTrackerStatus.permissionPermanentlyDenied);

    platform.permission = LocationPermission.whileInUse;
    expect(await tracker.startTracking(), isTrue);
    platform.fix(0, 0);
    platform.fix(5, .00010);
    final firstSegmentMeters = tracker.totalDistanceMeters;
    expect(firstSegmentMeters, closeTo(11.1, .2));

    platform.fix(10, .00020, accuracy: 75);
    expect(tracker.status, GpsTrackerStatus.searching);
    expect(tracker.lastSpeedMps, isNull);
    platform.fix(8, .00030);
    expect(tracker.routePoints, hasLength(2));
    expect(tracker.status, GpsTrackerStatus.searching);

    platform.fix(70, .00300);
    expect(tracker.routePoints.last.startsSegment, isTrue);
    expect(tracker.totalDistanceMeters, firstSegmentMeters);
    platform.fix(71, .05000, speed: 90);
    expect(tracker.lastSpeedMps, isNull);
    expect(tracker.routePoints, hasLength(3));
    platform.fix(75, .00310);
    expect(tracker.totalDistanceMeters, closeTo(firstSegmentMeters * 2, .2));

    await tracker.pauseTracking();
    final pausedMeters = tracker.totalDistanceMeters;
    platform.fix(90, .00600);
    expect(tracker.routePoints, hasLength(4));
    expect(await tracker.startTracking(), isTrue);
    platform.fix(95, .00610);
    expect(tracker.routePoints.last.startsSegment, isTrue);
    expect(tracker.totalDistanceMeters, pausedMeters);
    platform.fix(100, .00620);
    expect(tracker.totalDistanceMeters, closeTo(pausedMeters + 11.1, .2));
  });
}

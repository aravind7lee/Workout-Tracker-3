import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:geolocator/geolocator.dart';

import '../models/app_models.dart';

enum GpsTrackerStatus {
  idle,
  unsupported,
  disabledService,
  permissionRequired,
  permissionPermanentlyDenied,
  searching,
  active,
  error,
}

/// Real outdoor GPS route & distance tracker backed by device location services.
/// Explicitly handles disabled GPS, permission denial, platform availability,
/// accuracy filtering, and stationary jitter suppression. Never fabricates data.
class GpsTrackerService {
  GpsTrackerService._() : _now = DateTime.now;

  @visibleForTesting
  GpsTrackerService.forTesting(this._now);

  final DateTime Function() _now;
  static final GpsTrackerService instance = GpsTrackerService._();

  StreamSubscription<Position>? _posSub;

  GpsTrackerStatus status = GpsTrackerStatus.idle;
  String? statusDetail;
  double totalDistanceMeters = 0.0;
  double? lastAccuracyMeters;
  double? lastSpeedMps;
  double movingSeconds = 0;
  DateTime? lastMovementAt;
  bool get movingNow =>
      lastMovementAt != null &&
      _now().difference(lastMovementAt!) < const Duration(seconds: 10);
  late DateTime _segmentStartedAt;
  double _maxSpeed = 16;
  final List<CardioRoutePoint> routePoints = [];

  Position? _lastAcceptedPosition;
  DateTime? _lastFixTimestamp;
  bool _isPaused = false;

  void Function()? onChanged;

  bool get isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  double get distanceKm => totalDistanceMeters / 1000.0;

  Future<bool> checkAvailabilityAndPermission(
      {required bool requestIfNeeded}) async {
    if (!isSupportedPlatform) {
      status = GpsTrackerStatus.unsupported;
      statusDetail =
          'GPS route tracking is only supported on Android & iOS mobile devices.';
      onChanged?.call();
      return false;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      status = GpsTrackerStatus.disabledService;
      statusDetail =
          'Device Location (GPS) is turned off. Enable Location Services to record routes.';
      onChanged?.call();
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestIfNeeded) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      status = GpsTrackerStatus.permissionRequired;
      statusDetail =
          'Location permission is required to measure real outdoor GPS distance.';
      onChanged?.call();
      return false;
    }

    if (permission == LocationPermission.deniedForever) {
      status = GpsTrackerStatus.permissionPermanentlyDenied;
      statusDetail =
          'Location access is permanently denied in device Settings.';
      onChanged?.call();
      return false;
    }

    if (permission == LocationPermission.unableToDetermine) {
      status = GpsTrackerStatus.error;
      statusDetail =
          'Unable to determine Location permission status on this device.';
      onChanged?.call();
      return false;
    }

    return true;
  }

  /// Gets a map preview without starting a workout or recording a route point.
  Future<CardioRoutePoint?> previewLocation() async {
    if (!await checkAvailabilityAndPermission(requestIfNeeded: true)) {
      return null;
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        !position.accuracy.isFinite ||
        position.accuracy < 0 ||
        position.accuracy > 35) {
      return null;
    }
    status = GpsTrackerStatus.active;
    statusDetail = 'GPS locked (±${position.accuracy.round()} m)';
    onChanged?.call();
    return CardioRoutePoint(lat: position.latitude, lng: position.longitude);
  }

  Future<bool> startTracking({String activityType = 'Running'}) async {
    final ok = await checkAvailabilityAndPermission(requestIfNeeded: true);
    if (!ok) return false;

    _isPaused = false;
    _segmentStartedAt = _now();
    _maxSpeed = switch (activityType.toLowerCase()) {
      'walking' || 'hiking' => 7,
      'cycling' || 'mountain biking' => 35,
      _ => 16,
    };
    status = GpsTrackerStatus.searching;
    statusDetail = 'Searching for a GPS fix';
    onChanged?.call();

    await _posSub?.cancel();
    try {
      final settings = defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 4,
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'GrindX is recording your route',
                notificationText: 'Open Cardio & Steps to pause or finish.',
                enableWakeLock: true,
                setOngoing: true,
              ),
            )
          : AppleSettings(
              accuracy: LocationAccuracy.best,
              activityType: ActivityType.fitness,
              distanceFilter: 4,
              allowBackgroundLocationUpdates: true,
              showBackgroundLocationIndicator: true,
            );
      _posSub = Geolocator.getPositionStream(locationSettings: settings).listen(
        _onPositionUpdate,
        onError: (Object err) {
          final lower = err.toString().toLowerCase();
          if (lower.contains('disabled') ||
              lower.contains('location service')) {
            status = GpsTrackerStatus.disabledService;
            statusDetail = 'Location service was disabled during session.';
          } else if (lower.contains('permission') || lower.contains('denied')) {
            status = GpsTrackerStatus.permissionRequired;
            statusDetail = 'Location permission was revoked.';
          } else {
            status = GpsTrackerStatus.error;
            statusDetail = 'GPS recording stopped. Check location access.';
          }
          _posSub = null;
          _lastAcceptedPosition = null;
          _lastFixTimestamp = null;
          lastSpeedMps = null;
          onChanged?.call();
        },
        cancelOnError: true,
      );
      return true;
    } catch (e) {
      status = GpsTrackerStatus.error;
      statusDetail = 'Unable to start GPS recording. Check location access.';
      onChanged?.call();
      return false;
    }
  }

  void _onPositionUpdate(Position pos) {
    if (_isPaused ||
        !pos.latitude.isFinite ||
        pos.latitude.abs() > 90 ||
        !pos.longitude.isFinite ||
        pos.longitude.abs() > 180 ||
        !pos.accuracy.isFinite ||
        pos.accuracy < 0) {
      return;
    }

    final now = pos.timestamp;
    if (now.isBefore(_segmentStartedAt) ||
        now.isAfter(_now().add(const Duration(seconds: 5)))) {
      return;
    }
    if (_lastFixTimestamp case final previous? when !now.isAfter(previous)) {
      return;
    }
    _lastFixTimestamp = now;
    lastAccuracyMeters = pos.accuracy;

    if (pos.accuracy > 35) {
      // The next good fix starts a new segment. The path through the gap
      // is unknown and contributes neither a map line nor distance.
      _lastAcceptedPosition = null;
      lastSpeedMps = null;
      final detail =
          'Weak GPS signal (±${pos.accuracy.round()} m). Move outdoors for lock.';
      if (status != GpsTrackerStatus.searching || statusDetail != detail) {
        status = GpsTrackerStatus.searching;
        statusDetail = detail;
        onChanged?.call();
      }
      return;
    }

    final previous = _lastAcceptedPosition;
    final seconds = previous == null
        ? 0.0
        : now.difference(previous.timestamp).inMilliseconds / 1000;
    if (previous == null || seconds > 45) {
      _lastAcceptedPosition = pos;
      lastSpeedMps = null;
      _appendRoutePoint(_routePoint(pos, startsSegment: true));
    } else {
      final meters = Geolocator.distanceBetween(
        previous.latitude,
        previous.longitude,
        pos.latitude,
        pos.longitude,
      );
      final hasSpeed = pos.speed.isFinite &&
          pos.speed >= 0 &&
          pos.speedAccuracy.isFinite &&
          pos.speedAccuracy > 0 &&
          pos.speedAccuracy < 2;
      if (acceptMovement(
          meters: meters,
          seconds: seconds,
          maxSpeed: _maxSpeed,
          accuracy: pos.accuracy,
          previousAccuracy: previous.accuracy,
          reportedSpeed: hasSpeed ? pos.speed : null)) {
        totalDistanceMeters += meters;
        movingSeconds += seconds;
        lastMovementAt = now;
        _lastAcceptedPosition = pos;
        lastSpeedMps =
            hasSpeed && pos.speed <= _maxSpeed ? pos.speed : meters / seconds;
        _appendRoutePoint(_routePoint(pos));
      } else {
        lastSpeedMps = hasSpeed && pos.speed < .4 ? 0 : null;
        // Move a stationary anchor forward in time without drawing a line.
        if (hasSpeed &&
            pos.speed < .4 &&
            meters <= pos.accuracy + previous.accuracy) {
          _lastAcceptedPosition = pos;
        }
      }
    }
    status = GpsTrackerStatus.active;
    statusDetail = 'GPS locked (±${pos.accuracy.round()} m)';
    onChanged?.call();
  }

  @visibleForTesting
  static bool acceptMovement({
    required double meters,
    required double seconds,
    required double maxSpeed,
    required double accuracy,
    required double previousAccuracy,
    required double? reportedSpeed,
  }) {
    if (seconds <= 0 ||
        seconds > 45 ||
        !meters.isFinite ||
        meters / seconds > maxSpeed) {
      return false;
    }
    final uncertainty = (accuracy + previousAccuracy) * .35;
    if (reportedSpeed != null && reportedSpeed < .4) {
      return false;
    }
    return meters >= uncertainty.clamp(4.0, 22.0) && meters / seconds >= .3;
  }

  CardioRoutePoint _routePoint(Position position,
          {bool startsSegment = false}) =>
      CardioRoutePoint(
        lat: position.latitude,
        lng: position.longitude,
        startsSegment: startsSegment,
        timestamp: position.timestamp,
        altitudeMeters: position.altitude.isFinite &&
                position.altitudeAccuracy > 0 &&
                position.altitudeAccuracy <= 20
            ? position.altitude
            : null,
        cumulativeMeters: totalDistanceMeters,
        movingSeconds: movingSeconds,
      );

  bool markLap() {
    if (routePoints.isEmpty) return false;
    final last = routePoints.last;
    if (last.endsLap ||
        last.startsSegment ||
        routePoints.where((point) => point.endsLap).length >= 100) {
      return false;
    }
    routePoints[routePoints.length - 1] = CardioRoutePoint(
      lat: last.lat,
      lng: last.lng,
      timestamp: last.timestamp,
      altitudeMeters: last.altitudeMeters,
      cumulativeMeters: last.cumulativeMeters,
      movingSeconds: last.movingSeconds,
      endsLap: true,
    );
    return true;
  }

  void _appendRoutePoint(CardioRoutePoint pt) {
    // Preserve both endpoints where a pause split the route.
    if (routePoints.length >= 500) {
      for (var i = routePoints.length - 2; i > 0; i--) {
        if (i.isEven &&
            !routePoints[i].endsLap &&
            !routePoints[i].startsSegment &&
            !routePoints[i + 1].startsSegment) {
          routePoints.removeAt(i);
        }
      }
      if (routePoints.length >= 500) {
        routePoints.removeRange(0, 2);
        final first = routePoints.first;
        routePoints[0] = CardioRoutePoint(
          lat: first.lat,
          lng: first.lng,
          startsSegment: true,
          endsLap: first.endsLap,
          timestamp: first.timestamp,
          altitudeMeters: first.altitudeMeters,
          cumulativeMeters: first.cumulativeMeters,
          movingSeconds: first.movingSeconds,
        );
      }
    }
    routePoints.add(pt);
  }

  Future<void> pauseTracking() async {
    _isPaused = true;
    lastMovementAt = null;
    lastSpeedMps = null;
    _lastAcceptedPosition = null;
    _lastFixTimestamp = null;
    await _posSub?.cancel();
    _posSub = null;
    if (status == GpsTrackerStatus.active ||
        status == GpsTrackerStatus.searching) {
      status = GpsTrackerStatus.idle;
      statusDetail = 'GPS tracking paused.';
    }
    onChanged?.call();
  }

  Future<void> stopAndReset() async {
    _isPaused = false;
    _lastAcceptedPosition = null;
    _lastFixTimestamp = null;
    lastAccuracyMeters = null;
    lastSpeedMps = null;
    totalDistanceMeters = 0.0;
    movingSeconds = 0;
    lastMovementAt = null;
    routePoints.clear();
    status = GpsTrackerStatus.idle;
    statusDetail = null;
    await _posSub?.cancel();
    _posSub = null;
    onChanged?.call();
  }

  void restorePersistedRoute({
    required double distanceMeters,
    required List<CardioRoutePoint> points,
  }) {
    totalDistanceMeters = distanceMeters.clamp(0.0, 1000000.0);
    movingSeconds = points.lastOrNull?.movingSeconds ?? 0;
    routePoints
      ..clear()
      ..addAll(points);
    status = GpsTrackerStatus.idle;
    onChanged?.call();
  }

  Future<void> openDeviceLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  Future<void> openAppPermissionSettings() async {
    await Geolocator.openAppSettings();
  }

  Future<void> dispose() async {
    await _posSub?.cancel();
    _posSub = null;
  }
}

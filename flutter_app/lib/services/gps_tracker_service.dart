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

    // Location came back after being off or blocked: clear the stale state
    // so the map searches again instead of staying on "Location off".
    if (const {
      GpsTrackerStatus.disabledService,
      GpsTrackerStatus.permissionRequired,
      GpsTrackerStatus.permissionPermanentlyDenied,
      GpsTrackerStatus.error,
    }.contains(status)) {
      status = GpsTrackerStatus.searching;
      statusDetail = 'Searching for a GPS fix';
      onChanged?.call();
    }
    return true;
  }

  /// `true` when device Location is switched on, `false` when switched off.
  Stream<bool> get serviceChanges => isSupportedPlatform
      ? _serviceStatusStream()
          .map((service) => service == ServiceStatus.enabled)
      : const Stream.empty();

  /// Location was switched off while only the map preview was showing.
  void markServiceDisabled() {
    if (_tracking) return;
    livePosition = null;
    status = GpsTrackerStatus.disabledService;
    statusDetail =
        'Device Location (GPS) is turned off. Enable Location Services to record routes.';
    onChanged?.call();
  }

  /// Latest usable fix, accepted or not. Only centres the map; it never adds
  /// distance or route points.
  CardioRoutePoint? livePosition;

  static bool _validFix(Position p, double maxAccuracy) =>
      p.latitude.isFinite &&
      p.latitude.abs() <= 90 &&
      p.longitude.isFinite &&
      p.longitude.abs() <= 180 &&
      p.accuracy.isFinite &&
      p.accuracy >= 0 &&
      p.accuracy <= maxAccuracy;

  /// The OS's cached location, returned instantly so the map can appear
  /// before a fresh satellite fix arrives. Never prompts for permission.
  Future<CardioRoutePoint?> lastKnownLocation() async {
    if (!isSupportedPlatform) return null;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return null;
      }
      final position = await Geolocator.getLastKnownPosition();
      if (position == null || !_validFix(position, 500)) return null;
      return livePosition ??=
          CardioRoutePoint(lat: position.latitude, lng: position.longitude);
    } catch (_) {
      return null;
    }
  }

  /// Gets a map preview without starting a workout or recording a route point.
  Future<CardioRoutePoint?> previewLocation(
      {bool requestIfNeeded = true}) async {
    if (!await checkAvailabilityAndPermission(
        requestIfNeeded: requestIfNeeded)) {
      return null;
    }
    final Position position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } on LocationServiceDisabledException {
      markServiceDisabled();
      return null;
    }
    // A preview only centres the map, so a network-assisted fix is fine.
    if (!_validFix(position, 100)) return null;
    livePosition =
        CardioRoutePoint(lat: position.latitude, lng: position.longitude);
    status = GpsTrackerStatus.active;
    statusDetail = 'GPS locked (±${position.accuracy.round()} m)';
    onChanged?.call();
    return livePosition;
  }

  bool _tracking = false;
  StreamSubscription<ServiceStatus>? _serviceSub;
  Timer? _watchdog;
  DateTime? _lastAnyFixAt;

  Future<bool> startTracking({String activityType = 'Running'}) async {
    final ok = await checkAvailabilityAndPermission(requestIfNeeded: true);
    final waitForService = !ok && status == GpsTrackerStatus.disabledService;
    if (!ok && !waitForService) return false;

    _isPaused = false;
    _tracking = true;
    _segmentStartedAt = _now();
    _maxSpeed = switch (activityType.toLowerCase()) {
      'walking' || 'hiking' => 7,
      'cycling' || 'mountain biking' => 35,
      _ => 16,
    };
    if (waitForService) {
      // Recording continues on steps; the route starts once Location is on.
      _watchServiceAndStalls();
      return false;
    }
    status = GpsTrackerStatus.searching;
    statusDetail = 'Searching for a GPS fix';
    onChanged?.call();
    unawaited(lastKnownLocation().then((_) => onChanged?.call()));
    _watchServiceAndStalls();
    return _openStream();
  }

  /// Location can be switched off and on again mid-activity. The position
  /// stream dies with it, so reopen it as soon as the service returns, and
  /// also reopen a stream that has gone silent.
  void _watchServiceAndStalls() {
    _serviceSub ??= _serviceStatusStream().listen((service) {
      if (!_tracking || _isPaused) return;
      if (service == ServiceStatus.disabled) {
        _breakSegment();
        status = GpsTrackerStatus.disabledService;
        statusDetail =
            'Location is off. Turn it on to keep recording the route.';
        onChanged?.call();
      } else {
        status = GpsTrackerStatus.searching;
        statusDetail = 'Location back on. Searching for a GPS fix';
        onChanged?.call();
        unawaited(_openStream());
      }
    }, onError: (Object _) {});
    _watchdog ??= Timer.periodic(const Duration(seconds: 15), (_) async {
      if (!_tracking || _isPaused) return;
      final last = _lastAnyFixAt;
      final stalled = _posSub == null ||
          last == null ||
          _now().difference(last) > const Duration(seconds: 30);
      if (!stalled) return;
      if (!await checkAvailabilityAndPermission(requestIfNeeded: false)) {
        return;
      }
      if (status != GpsTrackerStatus.searching) {
        status = GpsTrackerStatus.searching;
        statusDetail = 'Searching for a GPS fix';
        onChanged?.call();
      }
      await _openStream();
    });
  }

  Stream<ServiceStatus> _serviceStatusStream() {
    try {
      return Geolocator.getServiceStatusStream();
    } catch (_) {
      return const Stream.empty();
    }
  }

  void _stopWatching() {
    _tracking = false;
    _watchdog?.cancel();
    _watchdog = null;
    unawaited(_serviceSub?.cancel());
    _serviceSub = null;
  }

  void _breakSegment() {
    _lastAcceptedPosition = null;
    lastSpeedMps = null;
  }

  Future<bool> _openStream() async {
    await _posSub?.cancel();
    _posSub = null;
    _lastAnyFixAt = _now();
    if (!_tracking || _isPaused) return false;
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
    _lastAnyFixAt = _now();
    lastAccuracyMeters = pos.accuracy;
    if (pos.accuracy <= 150) {
      livePosition = CardioRoutePoint(lat: pos.latitude, lng: pos.longitude);
    }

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
    _stopWatching();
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
    _stopWatching();
    _isPaused = false;
    livePosition = null;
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
    _stopWatching();
    await _posSub?.cancel();
    _posSub = null;
  }
}

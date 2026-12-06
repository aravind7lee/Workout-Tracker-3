import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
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
  GpsTrackerService._();
  static final GpsTrackerService instance = GpsTrackerService._();

  StreamSubscription<Position>? _posSub;

  GpsTrackerStatus status = GpsTrackerStatus.idle;
  String? statusDetail;
  double totalDistanceMeters = 0.0;
  double? lastAccuracyMeters;
  double? lastSpeedMps;
  final List<CardioRoutePoint> routePoints = [];

  Position? _lastAcceptedPosition;
  DateTime? _lastAcceptedAt;
  bool _isPaused = false;

  void Function()? onChanged;

  bool get isSupportedPlatform {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  double get distanceKm => totalDistanceMeters / 1000.0;

  bool get isStreaming => _posSub != null && !_isPaused;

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

  Future<bool> startTracking({bool resetExisting = false}) async {
    if (resetExisting) {
      totalDistanceMeters = 0.0;
      routePoints.clear();
      _lastAcceptedPosition = null;
      _lastAcceptedAt = null;
      lastAccuracyMeters = null;
      lastSpeedMps = null;
    }

    final ok = await checkAvailabilityAndPermission(requestIfNeeded: true);
    if (!ok) return false;

    _isPaused = false;
    status = GpsTrackerStatus.searching;
    statusDetail = 'Searching for GPS signal (accuracy <= 35 m)...';
    onChanged?.call();

    await _posSub?.cancel();
    try {
      const settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 4,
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
            statusDetail = 'GPS error: ${err.toString()}';
          }
          onChanged?.call();
        },
        cancelOnError: false,
      );
      return true;
    } catch (e) {
      status = GpsTrackerStatus.error;
      statusDetail = 'Unable to start GPS stream: $e';
      onChanged?.call();
      return false;
    }
  }

  void _onPositionUpdate(Position pos) {
    if (_isPaused) return;
    if (!pos.latitude.isFinite || !pos.longitude.isFinite) return;

    lastAccuracyMeters = pos.accuracy;
    if (pos.speed.isFinite && pos.speed >= 0) {
      lastSpeedMps = pos.speed;
    }

    // Reject noisy cell-tower or indoors jumps with accuracy > 35 m.
    if (pos.accuracy > 35.0) {
      if (routePoints.isEmpty) {
        status = GpsTrackerStatus.searching;
        statusDetail =
            'Weak GPS signal (±${pos.accuracy.round()} m). Move outdoors for lock.';
        onChanged?.call();
      }
      return;
    }

    final now = DateTime.now();
    if (_lastAcceptedPosition != null) {
      final deltaMeters = Geolocator.distanceBetween(
        _lastAcceptedPosition!.latitude,
        _lastAcceptedPosition!.longitude,
        pos.latitude,
        pos.longitude,
      );

      // Ignore stationary jitter < 3m and impossible teleport spikes (> 80 m/s).
      final dtSecs = _lastAcceptedAt == null
          ? 2.0
          : (now.difference(_lastAcceptedAt!).inMilliseconds / 1000.0)
              .clamp(0.5, 3600.0);
      final impliedSpeedMps = deltaMeters / dtSecs;
      if (deltaMeters < 3.0 || impliedSpeedMps > 60.0) {
        status = GpsTrackerStatus.active;
        statusDetail = 'GPS locked (±${pos.accuracy.round()} m)';
        onChanged?.call();
        return;
      }

      totalDistanceMeters += deltaMeters;
    }

    _lastAcceptedPosition = pos;
    _lastAcceptedAt = now;
    _appendRoutePoint(CardioRoutePoint(lat: pos.latitude, lng: pos.longitude));
    status = GpsTrackerStatus.active;
    statusDetail = 'GPS locked (±${pos.accuracy.round()} m)';
    onChanged?.call();
  }

  void _appendRoutePoint(CardioRoutePoint pt) {
    if (routePoints.length < 600) {
      routePoints.add(pt);
      return;
    }
    // Keep route polyline compact by downsampling older middle points cleanly.
    final thinned = <CardioRoutePoint>[];
    for (var i = 0; i < routePoints.length; i += 2) {
      thinned.add(routePoints[i]);
    }
    thinned.add(pt);
    routePoints
      ..clear()
      ..addAll(thinned);
  }

  Future<void> pauseTracking() async {
    _isPaused = true;
    _lastAcceptedPosition = null;
    _lastAcceptedAt = null;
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
    _lastAcceptedAt = null;
    lastAccuracyMeters = null;
    lastSpeedMps = null;
    totalDistanceMeters = 0.0;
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

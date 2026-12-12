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

  Future<bool> startTracking() async {
    final ok = await checkAvailabilityAndPermission(requestIfNeeded: true);
    if (!ok) return false;

    _isPaused = false;
    status = GpsTrackerStatus.searching;
    statusDetail = 'Searching for a GPS fix';
    onChanged?.call();

    await _posSub?.cancel();
    try {
      final settings = Platform.isAndroid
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
            statusDetail = 'GPS error: ${err.toString()}';
          }
          _posSub = null;
          _lastAcceptedPosition = null;
          _lastAcceptedAt = null;
          lastSpeedMps = null;
          onChanged?.call();
        },
        cancelOnError: true,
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
    if (!pos.latitude.isFinite ||
        !pos.longitude.isFinite ||
        !pos.accuracy.isFinite ||
        pos.accuracy < 0) {
      return;
    }

    lastAccuracyMeters = pos.accuracy;

    // Reject noisy cell-tower or indoors jumps with accuracy > 35 m.
    if (pos.accuracy > 35.0) {
      lastSpeedMps = null;
      if (status != GpsTrackerStatus.searching || routePoints.isEmpty) {
        status = GpsTrackerStatus.searching;
        statusDetail =
            'Weak GPS signal (±${pos.accuracy.round()} m). Move outdoors for lock.';
        onChanged?.call();
      }
      return;
    }

    lastSpeedMps = pos.speed.isFinite && pos.speed >= 0 ? pos.speed : null;
    final now = pos.timestamp;
    if (_lastAcceptedAt != null && !now.isAfter(_lastAcceptedAt!)) return;
    final startsSegment = _lastAcceptedPosition == null;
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
    _appendRoutePoint(CardioRoutePoint(
      lat: pos.latitude,
      lng: pos.longitude,
      startsSegment: startsSegment,
    ));
    status = GpsTrackerStatus.active;
    statusDetail = 'GPS locked (±${pos.accuracy.round()} m)';
    onChanged?.call();
  }

  void _appendRoutePoint(CardioRoutePoint pt) {
    // Preserve both endpoints where a pause split the route.
    if (routePoints.length >= 500) {
      for (var i = routePoints.length - 2; i > 0; i--) {
        if (i.isEven &&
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
        );
      }
    }
    routePoints.add(pt);
  }

  Future<void> pauseTracking() async {
    _isPaused = true;
    lastSpeedMps = null;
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

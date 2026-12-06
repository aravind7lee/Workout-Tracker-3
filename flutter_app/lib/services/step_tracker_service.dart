import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

import 'local_db.dart';

enum StepSensorStatus {
  uninitialized,
  permissionRequired,
  permissionPermanentlyDenied,
  unsupported,
  active,
  error,
}

/// Real device step-counter integration using Android/iOS pedometer hardware
/// sensors, explicit runtime permission handling, reboot detection, and midnight
/// baseline rollover persisted in SQLite (`LocalDb`).
class StepTrackerService {
  StepTrackerService._();
  static final StepTrackerService instance = StepTrackerService._();

  final LocalDb _db = LocalDb.instance;

  StreamSubscription<StepCount>? _stepSub;
  StreamSubscription<PedestrianStatus>? _pedestrianSub;

  StepSensorStatus status = StepSensorStatus.uninitialized;
  String pedestrianStatus = 'unknown'; // 'walking' | 'stopped' | 'unknown'
  String? statusDetail;
  DateTime? lastSensorEventAt;

  Future<void> _eventQueue = Future<void>.value();
  int? _lastRawBootSteps;
  DateTime? _lastProcessedTimestamp;

  void Function(String dateKey, int measuredTodaySteps, DateTime timestamp)? onTodayStepsChanged;
  void Function()? onStatusChanged;

  static String dateKeyFor(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  bool get isSupportedPlatform {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  /// Checks midnight rollover & re-verifies sensor permissions when app resumes.
  Future<void> onAppResumed() async {
    if (!isSupportedPlatform) return;
    final todayKey = dateKeyFor(DateTime.now());
    final storedDate = await _db.getKV('step_baseline_date');
    final storedLastBootRaw = await _db.getKV('step_last_boot_steps');
    final lastBoot = int.tryParse(storedLastBootRaw ?? '') ?? -1;

    if (storedDate != null && storedDate != todayKey && lastBoot >= 0) {
      await _db.setKV('step_baseline_date', todayKey);
      await _db.setKV('step_baseline_boot_steps', lastBoot.toString());
      await _db.setKV('step_pre_reboot_today', '0');
      onTodayStepsChanged?.call(todayKey, 0, DateTime.now());
    }

    final permOk = await _checkOrRequestPermission(requestIfNeeded: false);
    if (permOk && status != StepSensorStatus.active) {
      await _startStreams();
    } else {
      onStatusChanged?.call();
    }
  }

  Future<void> initialize({bool requestIfNeeded = false}) async {
    if (!isSupportedPlatform) {
      status = StepSensorStatus.unsupported;
      statusDetail = 'Hardware step sensor is only supported on Android & iOS mobile devices.';
      onStatusChanged?.call();
      return;
    }

    final permOk = await _checkOrRequestPermission(requestIfNeeded: requestIfNeeded);
    if (!permOk) {
      onStatusChanged?.call();
      return;
    }

    await _startStreams();
  }

  Future<bool> requestPermissionAndStart() async {
    if (!isSupportedPlatform) {
      status = StepSensorStatus.unsupported;
      statusDetail = 'Step sensor is unavailable on this platform.';
      onStatusChanged?.call();
      return false;
    }
    final granted = await _checkOrRequestPermission(requestIfNeeded: true);
    if (!granted) {
      onStatusChanged?.call();
      return false;
    }
    await _startStreams();
    return status == StepSensorStatus.active;
  }

  Future<void> openSystemSettings() async {
    await openAppSettings();
  }

  Future<bool> _checkOrRequestPermission({required bool requestIfNeeded}) async {
    if (Platform.isAndroid) {
      var perm = await Permission.activityRecognition.status;
      if (perm.isDenied && requestIfNeeded) {
        perm = await Permission.activityRecognition.request();
      }
      if (perm.isGranted || perm.isLimited) {
        return true;
      }
      if (perm.isPermanentlyDenied || perm.isRestricted) {
        status = StepSensorStatus.permissionPermanentlyDenied;
        statusDetail = 'Physical activity permission was denied in Android settings.';
        return false;
      }
      status = StepSensorStatus.permissionRequired;
      statusDetail = 'Grant Activity Recognition permission to stream live hardware steps.';
      return false;
    }

    if (Platform.isIOS) {
      var perm = await Permission.sensors.status;
      if (perm.isDenied && requestIfNeeded) {
        perm = await Permission.sensors.request();
      }
      if (perm.isPermanentlyDenied || perm.isRestricted) {
        status = StepSensorStatus.permissionPermanentlyDenied;
        statusDetail = 'Motion & Fitness access is disabled in iOS Settings.';
        return false;
      }
      if (perm.isDenied) {
        status = StepSensorStatus.permissionRequired;
        statusDetail = 'Grant Motion & Fitness permission to track live steps.';
        return false;
      }
      return true;
    }

    return true;
  }

  Future<void> _startStreams() async {
    await _stepSub?.cancel();
    await _pedestrianSub?.cancel();

    try {
      _stepSub = Pedometer.stepCountStream.listen(
        (StepCount event) {
          if (event.steps < 0) return;
          if (_lastProcessedTimestamp != null &&
              event.timeStamp.isBefore(_lastProcessedTimestamp!)) {
            return;
          }
          if (_lastRawBootSteps == event.steps &&
              _lastProcessedTimestamp != null &&
              event.timeStamp.difference(_lastProcessedTimestamp!).inMilliseconds.abs() < 400) {
            return;
          }
          _lastRawBootSteps = event.steps;
          _lastProcessedTimestamp = event.timeStamp;
          status = StepSensorStatus.active;
          statusDetail = null;
          lastSensorEventAt = event.timeStamp;
          _eventQueue = _eventQueue
              .then((_) => _processSensorStepCountSerial(event.steps, event.timeStamp))
              .catchError((_) {});
        },
        onError: (Object err) {
          final msg = err.toString().toLowerCase();
          if (msg.contains('not available') ||
              msg.contains('unsupported') ||
              msg.contains('no step') ||
              msg.contains('missingplugin')) {
            status = StepSensorStatus.unsupported;
            statusDetail = 'This device does not expose a hardware step counter sensor.';
          } else if (msg.contains('permission') || msg.contains('denied')) {
            status = StepSensorStatus.permissionRequired;
            statusDetail = 'Activity permission is required to read the step counter.';
          } else {
            status = StepSensorStatus.error;
            statusDetail = 'Step sensor unavailable: ${err.toString()}';
          }
          onStatusChanged?.call();
        },
        cancelOnError: false,
      );

      _pedestrianSub = Pedometer.pedestrianStatusStream.listen(
        (PedestrianStatus event) {
          pedestrianStatus = event.status;
          onStatusChanged?.call();
        },
        onError: (_) {
          pedestrianStatus = 'unknown';
        },
        cancelOnError: false,
      );

      if (status != StepSensorStatus.unsupported && status != StepSensorStatus.error) {
        status = StepSensorStatus.active;
      }
      onStatusChanged?.call();
    } catch (e) {
      status = StepSensorStatus.unsupported;
      statusDetail = 'Step counter sensor could not initialize: $e';
      onStatusChanged?.call();
    }
  }

  Future<void> _processSensorStepCountSerial(int cumulativeBootSteps, DateTime timestamp) async {
    final todayKey = dateKeyFor(DateTime.now());
    final storedDate = await _db.getKV('step_baseline_date');
    final storedBaselineRaw = await _db.getKV('step_baseline_boot_steps');
    final storedLastBootRaw = await _db.getKV('step_last_boot_steps');
    final storedPreRebootRaw = await _db.getKV('step_pre_reboot_today');

    int baselineBoot = int.tryParse(storedBaselineRaw ?? '') ?? -1;
    int lastBoot = int.tryParse(storedLastBootRaw ?? '') ?? -1;
    int preRebootToday = int.tryParse(storedPreRebootRaw ?? '') ?? 0;

    if (storedDate != todayKey || baselineBoot < 0) {
      // Fresh app start today or midnight rollover: establish baseline cleanly at current boot counter
      baselineBoot = cumulativeBootSteps;
      preRebootToday = 0;
      await _db.setKV('step_baseline_date', todayKey);
      await _db.setKV('step_baseline_boot_steps', baselineBoot.toString());
      await _db.setKV('step_pre_reboot_today', '0');
    } else if (lastBoot >= 0 && cumulativeBootSteps < lastBoot) {
      // Genuine device reboot resets cumulative counter toward 0; ignore tiny 1-5 step sensor jitter.
      if (lastBoot - cumulativeBootSteps > 5 || cumulativeBootSteps <= 25) {
        final earnedBeforeReboot = (lastBoot - baselineBoot).clamp(0, 250000);
        preRebootToday += earnedBeforeReboot;
        baselineBoot = 0;
        await _db.setKV('step_baseline_boot_steps', '0');
        await _db.setKV('step_pre_reboot_today', preRebootToday.toString());
      } else {
        return;
      }
    }

    await _db.setKV('step_last_boot_steps', cumulativeBootSteps.toString());

    final todayMeasured = (preRebootToday + (cumulativeBootSteps - baselineBoot)).clamp(0, 250000);
    onTodayStepsChanged?.call(todayKey, todayMeasured, timestamp);
    onStatusChanged?.call();
  }

  Future<void> dispose() async {
    await _stepSub?.cancel();
    await _pedestrianSub?.cancel();
  }
}

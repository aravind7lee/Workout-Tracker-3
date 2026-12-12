import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

enum StepSensorStatus {
  uninitialized,
  waiting,
  permissionRequired,
  permissionPermanentlyDenied,
  unsupported,
  active,
  error,
}

/// Counts physical steps only during a recording segment.
class StepTrackerService {
  StepTrackerService._();
  static final StepTrackerService instance = StepTrackerService._();

  StreamSubscription<dynamic>? _stepSub;
  int _generation = 0;
  final _counter = StepCounterDelta();

  StepSensorStatus status = StepSensorStatus.uninitialized;
  String? statusDetail;
  DateTime? lastSensorEventAt;
  String get pedestrianStatus => lastSensorEventAt != null &&
          DateTime.now().difference(lastSensorEventAt!) <
              const Duration(seconds: 3)
      ? 'walking'
      : 'unknown';

  void Function(int steps, DateTime timestamp)? onSteps;
  void Function()? onStatusChanged;

  static String dateKeyFor(DateTime date) {
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  bool startRecording() {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _setStatus(StepSensorStatus.unsupported,
          'Step recording requires an Android or iOS device.');
      return false;
    }
    final generation = ++_generation;
    _counter.reset();
    _setStatus(StepSensorStatus.waiting, null);
    if (Platform.isAndroid) {
      // The plugin's detector channel emits a hardware event for every step.
      // A cumulative counter is used if Android exposes only that sensor.
      _stepSub = const EventChannel('step_detection')
          .receiveBroadcastStream()
          .listen((_) {
        if (_generation == generation) _emit(1, DateTime.now());
      }, onError: (Object error) {
        if (_generation != generation) return;
        if (error.toString().toLowerCase().contains('not available')) {
          _listenToCounter(generation);
        } else {
          _handleError(error);
        }
      }, cancelOnError: true);
    } else {
      _listenToCounter(generation);
    }
    return true;
  }

  void _listenToCounter(int generation) {
    _stepSub = Pedometer.stepCountStream.listen((event) {
      if (_generation != generation) return;
      _emit(_counter.add(event.steps), event.timeStamp);
    }, onError: (Object error) {
      if (_generation == generation) _handleError(error);
    }, cancelOnError: true);
  }

  void _emit(int delta, DateTime at) {
    if (delta > 0) {
      lastSensorEventAt = at;
      onSteps?.call(delta, at);
    }
    if (status != StepSensorStatus.active) {
      _setStatus(StepSensorStatus.active, null);
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _setStatus(StepSensorStatus.unsupported,
          'Step recording requires an Android or iOS device.');
      return false;
    }
    // Core Motion requests access when CMPedometer starts on iOS.
    if (Platform.isIOS) return true;
    const permission = Permission.activityRecognition;
    var result = await permission.status;
    if (result.isDenied) result = await permission.request();
    if (result.isGranted || result.isLimited) return true;
    final blocked = result.isPermanentlyDenied || result.isRestricted;
    _setStatus(
      blocked
          ? StepSensorStatus.permissionPermanentlyDenied
          : StepSensorStatus.permissionRequired,
      blocked
          ? 'Allow motion access in your device settings.'
          : 'Allow physical activity access to record steps.',
    );
    return false;
  }

  void _handleError(Object error) {
    final message = error.toString().toLowerCase();
    if (message.contains('not available') ||
        message.contains('unsupported') ||
        message.contains('missingplugin')) {
      _setStatus(StepSensorStatus.unsupported,
          'No compatible step sensor was found on this device.');
    } else if (message.contains('permission') || message.contains('denied')) {
      _setStatus(
          Platform.isIOS
              ? StepSensorStatus.permissionPermanentlyDenied
              : StepSensorStatus.permissionRequired,
          'Allow motion access to record steps.');
    } else {
      _setStatus(StepSensorStatus.error, 'The step sensor stopped responding.');
    }
  }

  void _setStatus(StepSensorStatus value, String? detail) {
    status = value;
    statusDetail = detail;
    onStatusChanged?.call();
  }

  Future<void> stopRecording() async {
    ++_generation;
    final subscription = _stepSub;
    _stepSub = null;
    lastSensorEventAt = null;
    await subscription?.cancel();
    _setStatus(StepSensorStatus.uninitialized, null);
  }

  Future<void> openSystemSettings() async => openAppSettings();

  Future<void> dispose() async {
    onSteps = null;
    onStatusChanged = null;
    await stopRecording();
  }
}

/// A fresh baseline on every start or resume excludes movement while paused.
@visibleForTesting
class StepCounterDelta {
  int? _previous;

  void reset() => _previous = null;

  int add(int total) {
    if (total < 0) return 0;
    final previous = _previous;
    _previous = total;
    return previous == null || total < previous ? 0 : total - previous;
  }
}

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum GymLocationProblem {
  unsupported('Gym Arrival is available on Android and iOS.'),
  disabled('Turn on Location Services to use Gym Arrival.'),
  denied('Allow location while using GRIND-X to enable Gym Arrival.'),
  blocked('Allow location for GRIND-X in system settings.'),
  inaccurate(
      'The location reading was too imprecise. Move to a clearer spot and try again.'),
  unavailable('Could not get a location fix. Try again.');

  const GymLocationProblem(this.message);
  final String message;
}

typedef GymPoint = ({double latitude, double longitude});

class GymArrival {
  const GymArrival(this.owner);
  final String owner;

  String get _enabledKey => 'gym_arrival_enabled_$owner';
  static const locationChannel = MethodChannel('grindx/gym_location');
  String get _pointKey => sha256.convert(utf8.encode(owner)).toString();
  String get _dayKey => 'gym_arrival_day_$owner';
  String get _breakKey => 'comeback_break_$owner';

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> enabled() async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey) ?? false;

  Future<void> setEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance()).setBool(_enabledKey, enabled);

  Future<GymPoint?> savedPoint() async {
    if (!supported) return null;
    final json = await locationChannel.invokeMethod<String>(
      'read',
      {'key': _pointKey},
    );
    if (json == null) return null;
    try {
      final point = jsonDecode(json) as List;
      return (
        latitude: (point[0] as num).toDouble(),
        longitude: (point[1] as num).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> savePoint(GymPoint point) async {
    if (!supported) throw GymLocationProblem.unsupported;
    await locationChannel.invokeMethod<void>('write', {
      'key': _pointKey,
      'location': jsonEncode([point.latitude, point.longitude]),
    });
  }

  Future<void> removePoint() async {
    if (supported) {
      await locationChannel.invokeMethod<void>('remove', {'key': _pointKey});
    }
  }

  Future<void> deleteAccountData() async {
    final prefs = await SharedPreferences.getInstance();
    await removePoint();
    for (final key in [_enabledKey, _dayKey, _breakKey]) {
      await prefs.remove(key);
    }
  }

  Future<String?> get lastComeback async =>
      (await SharedPreferences.getInstance()).getString(_breakKey);

  Future<void> markComeback(String workoutId) async =>
      (await SharedPreferences.getInstance()).setString(_breakKey, workoutId);

  static String dayKey(DateTime now) => '${now.year}-${now.month}-${now.day}';

  Future<bool> shownToday(DateTime now) async =>
      (await SharedPreferences.getInstance()).getString(_dayKey) == dayKey(now);

  Future<void> markShown(DateTime now) async =>
      (await SharedPreferences.getInstance()).setString(_dayKey, dayKey(now));

  static bool withinGym(GymPoint gym, GymPoint fix) =>
      Geolocator.distanceBetween(
          gym.latitude, gym.longitude, fix.latitude, fix.longitude) <=
      150;

  Future<GymLocationProblem?> access({bool request = false}) async {
    if (!supported) return GymLocationProblem.unsupported;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return GymLocationProblem.disabled;
      }
      var permission = await Geolocator.checkPermission();
      if (request && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return switch (permission) {
        LocationPermission.always || LocationPermission.whileInUse => null,
        LocationPermission.deniedForever => GymLocationProblem.blocked,
        _ => GymLocationProblem.denied,
      };
    } catch (_) {
      return GymLocationProblem.unavailable;
    }
  }

  Future<GymPoint> currentPoint() async {
    final problem = await access();
    if (problem != null) throw problem;
    try {
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      ).timeout(const Duration(seconds: 9));
      if (!fix.accuracy.isFinite ||
          fix.accuracy <= 0 ||
          fix.accuracy > 50 ||
          !fix.latitude.isFinite ||
          !fix.longitude.isFinite ||
          fix.latitude.abs() > 90 ||
          fix.longitude.abs() > 180) {
        throw GymLocationProblem.inaccurate;
      }
      return (latitude: fix.latitude, longitude: fix.longitude);
    } on GymLocationProblem {
      rethrow;
    } catch (_) {
      throw GymLocationProblem.unavailable;
    }
  }
}

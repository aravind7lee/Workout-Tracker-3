import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class WorkoutReminderSchedule {
  const WorkoutReminderSchedule({
    this.enabled = false,
    this.weekdays = const {1, 3, 5},
    this.hour = 18,
    this.minute = 0,
  });

  final bool enabled;
  final Set<int> weekdays;
  final int hour;
  final int minute;

  factory WorkoutReminderSchedule.fromJson(Map<String, dynamic> json) =>
      WorkoutReminderSchedule(
        enabled: json['enabled'] == true,
        weekdays: (json['weekdays'] as List? ?? const [])
            .whereType<int>()
            .where((day) => day >= 1 && day <= 7)
            .toSet(),
        hour: (json['hour'] as int? ?? 18).clamp(0, 23),
        minute: (json['minute'] as int? ?? 0).clamp(0, 59),
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'weekdays': weekdays.toList()..sort(),
        'hour': hour,
        'minute': minute,
      };
}

class WorkoutReminderPermissionException implements Exception {
  const WorkoutReminderPermissionException();
}

class WorkoutReminderScheduler {
  static const _device = MethodChannel('grindx/device_clock');
  static const _baseId = 1941453100;
  static bool _timeZonesLoaded = false;

  static Future<void> apply(
    FlutterLocalNotificationsPlugin notifications,
    WorkoutReminderSchedule schedule, {
    required String payload,
    bool requestPermissions = true,
  }) async {
    if (!schedule.enabled) {
      for (var day = 1; day <= 7; day++) {
        await notifications.cancel(_baseId + day);
      }
      return;
    }
    if (schedule.weekdays.isEmpty ||
        schedule.weekdays.any((day) => day < 1 || day > 7) ||
        schedule.hour < 0 ||
        schedule.hour > 23 ||
        schedule.minute < 0 ||
        schedule.minute > 59) {
      throw ArgumentError('Invalid weekly reminder schedule');
    }

    final android = notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ios = notifications.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (requestPermissions &&
        ((android != null &&
                await android.requestNotificationsPermission() == false) ||
            (ios != null &&
                await ios.requestPermissions(alert: true, sound: true) ==
                    false))) {
      throw const WorkoutReminderPermissionException();
    }
    final zone = await _device.invokeMethod<String>('timeZone');
    if (zone == null) throw StateError('Device time zone is unavailable');
    if (!_timeZonesLoaded) {
      tz_data.initializeTimeZones();
      _timeZonesLoaded = true;
    }
    final location = tz.getLocation(zone);
    final now = tz.TZDateTime.now(location);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'grindx_workout_reminders',
        'Workout reminders',
        channelDescription: 'Reminders for your selected training days',
        icon: '@drawable/ic_stat_grindx',
      ),
      iOS: DarwinNotificationDetails(),
    );
    for (var day = 1; day <= 7; day++) {
      if (!schedule.weekdays.contains(day)) {
        await notifications.cancel(_baseId + day);
        continue;
      }
      final days = (day - now.weekday) % 7;
      var next = tz.TZDateTime(location, now.year, now.month, now.day + days,
          schedule.hour, schedule.minute);
      if (!next.isAfter(now)) {
        next = tz.TZDateTime(location, now.year, now.month, now.day + days + 7,
            schedule.hour, schedule.minute);
      }
      await notifications.zonedSchedule(
        _baseId + day,
        'Time to train',
        'Open GrindX to start your workout.',
        next,
        details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }
}

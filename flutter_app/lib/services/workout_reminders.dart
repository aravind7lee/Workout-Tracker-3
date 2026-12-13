import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// One reminder time repeated on a set of weekdays (1 = Monday).
class ReminderSlot {
  const ReminderSlot({
    this.weekdays = const {1, 3, 5},
    this.hour = 18,
    this.minute = 0,
  });

  final Set<int> weekdays;
  final int hour;
  final int minute;

  ReminderSlot copyWith({Set<int>? weekdays, int? hour, int? minute}) =>
      ReminderSlot(
        weekdays: weekdays ?? this.weekdays,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  factory ReminderSlot.fromJson(Map<String, dynamic> json) => ReminderSlot(
        weekdays: (json['weekdays'] as List? ?? const [])
            .whereType<int>()
            .where((day) => day >= 1 && day <= 7)
            .toSet(),
        hour: (json['hour'] as int? ?? 18).clamp(0, 23),
        minute: (json['minute'] as int? ?? 0).clamp(0, 59),
      );

  Map<String, dynamic> toJson() => {
        'weekdays': weekdays.toList()..sort(),
        'hour': hour,
        'minute': minute,
      };

  bool get isValid =>
      weekdays.isNotEmpty &&
      weekdays.every((day) => day >= 1 && day <= 7) &&
      hour >= 0 &&
      hour <= 23 &&
      minute >= 0 &&
      minute <= 59;
}

class WorkoutReminderSchedule {
  /// [weekdays], [hour] and [minute] describe the first reminder; pass
  /// [slots] for several reminders.
  const WorkoutReminderSchedule({
    this.enabled = false,
    Set<int> weekdays = const {1, 3, 5},
    int hour = 18,
    int minute = 0,
    List<ReminderSlot>? slots,
  })  : _weekdays = weekdays,
        _hour = hour,
        _minute = minute,
        _slots = slots;

  static const maxSlots = 8;

  final bool enabled;
  final Set<int> _weekdays;
  final int _hour;
  final int _minute;
  final List<ReminderSlot>? _slots;

  List<ReminderSlot> get slots => _slots == null || _slots.isEmpty
      ? [ReminderSlot(weekdays: _weekdays, hour: _hour, minute: _minute)]
      : _slots;
  Set<int> get weekdays => slots.first.weekdays;
  int get hour => slots.first.hour;
  int get minute => slots.first.minute;

  factory WorkoutReminderSchedule.fromJson(Map<String, dynamic> json) {
    final raw = json['slots'];
    final slots = raw is List
        ? [
            for (final slot in raw.take(maxSlots))
              if (slot is Map)
                ReminderSlot.fromJson(Map<String, dynamic>.from(slot)),
          ]
        : <ReminderSlot>[];
    final legacy = ReminderSlot.fromJson(json);
    return WorkoutReminderSchedule(
      enabled: json['enabled'] == true,
      weekdays: legacy.weekdays,
      hour: legacy.hour,
      minute: legacy.minute,
      slots: slots.isEmpty ? null : slots,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        // Legacy single-time fields stay for older app versions.
        ...slots.first.toJson(),
        'slots': [for (final slot in slots) slot.toJson()],
      };
}

class WorkoutReminderPermissionException implements Exception {
  const WorkoutReminderPermissionException();
}

class WorkoutReminderScheduler {
  static const _device = MethodChannel('grindx/device_clock');
  static const _baseId = 1941453100;
  static bool _timeZonesLoaded = false;

  // Slot 0 keeps the original ids; slot n uses _baseId + n * 10 + day.
  static int _id(int slot, int day) => _baseId + slot * 10 + day;

  static Future<tz.Location> deviceLocation() async {
    final zone = await _device.invokeMethod<String>('timeZone');
    if (zone == null) throw StateError('Device time zone is unavailable');
    _initializeTimeZones();
    return tz.getLocation(zone);
  }

  static tz.Location get utc {
    _initializeTimeZones();
    return tz.UTC;
  }

  static void _initializeTimeZones() {
    if (_timeZonesLoaded) return;
    tz_data.initializeTimeZones();
    _timeZonesLoaded = true;
  }

  static Future<Set<int>> _pendingExtraIds(
      FlutterLocalNotificationsPlugin notifications) async {
    try {
      final pending = await notifications.pendingNotificationRequests();
      return {
        for (final request in pending)
          if (request.id > _baseId + 10 &&
              request.id < _baseId + WorkoutReminderSchedule.maxSlots * 10)
            request.id,
      };
    } catch (_) {
      return const {};
    }
  }

  static Future<void> apply(
    FlutterLocalNotificationsPlugin notifications,
    WorkoutReminderSchedule schedule, {
    required String payload,
    bool requestPermissions = true,
  }) async {
    final stale = await _pendingExtraIds(notifications);
    if (!schedule.enabled) {
      for (var day = 1; day <= 7; day++) {
        await notifications.cancel(_id(0, day));
      }
      for (final id in stale) {
        await notifications.cancel(id);
      }
      return;
    }
    final slots = schedule.slots.take(WorkoutReminderSchedule.maxSlots);
    if (slots.any((slot) => !slot.isValid)) {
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
    final location = await deviceLocation();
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
    final scheduled = <int>{};
    var index = 0;
    for (final slot in slots) {
      for (var day = 1; day <= 7; day++) {
        final id = _id(index, day);
        if (!slot.weekdays.contains(day)) {
          if (index == 0) await notifications.cancel(id);
          continue;
        }
        final days = (day - now.weekday) % 7;
        var next = tz.TZDateTime(location, now.year, now.month, now.day + days,
            slot.hour, slot.minute);
        if (!next.isAfter(now)) {
          next = tz.TZDateTime(location, now.year, now.month,
              now.day + days + 7, slot.hour, slot.minute);
        }
        scheduled.add(id);
        await notifications.zonedSchedule(
          id,
          'Time to train',
          'Open GrindX to start your workout.',
          next,
          details,
          payload: payload,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      }
      index++;
    }
    for (final id in stale.difference(scheduled)) {
      await notifications.cancel(id);
    }
  }
}

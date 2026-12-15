import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'workout_reminders.dart';

/// "Drink water" reminders every two hours from 11:00 until the evening, scheduled a
/// week ahead so they arrive even when the app isn't opened. Today's
/// remaining reminders are dropped as soon as the daily goal is reached.
class HydrationReminderScheduler {
  static const _baseId = 1941470000;
  static const firstHour = 11;
  static const everyHours = 2;
  static const lastHour = 21;
  static const _daysAhead = 7;

  static bool _isHydrationId(int id) =>
      id >= _baseId && id < _baseId + _daysAhead * 24;

  static Future<void> cancelAll(
      FlutterLocalNotificationsPlugin notifications) async {
    final pending = await notifications.pendingNotificationRequests();
    for (final request in pending) {
      if (_isHydrationId(request.id)) await notifications.cancel(request.id);
    }
  }

  static Future<void> apply(
    FlutterLocalNotificationsPlugin notifications, {
    required bool goalMetToday,
    required int targetMl,
    required String payload,
  }) async {
    await cancelAll(notifications);
    final location = await WorkoutReminderScheduler.deviceLocation();
    final now = tz.TZDateTime.now(location);
    final goal = targetMl >= 1000
        ? '${(targetMl / 1000).toStringAsFixed(targetMl % 1000 == 0 ? 0 : 1)} L'
        : '$targetMl ml';
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'grindx_hydration',
        'Hydration reminders',
        channelDescription:
            'Reminders every two hours to drink water until your goal',
        icon: '@drawable/ic_stat_grindx',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(),
    );
    for (var day = goalMetToday ? 1 : 0; day < _daysAhead; day++) {
      for (var hour = firstHour; hour <= lastHour; hour += everyHours) {
        final at =
            tz.TZDateTime(location, now.year, now.month, now.day + day, hour);
        if (!at.isAfter(now)) continue;
        await notifications.zonedSchedule(
          _baseId + day * 24 + hour,
          'Time to hydrate',
          hour == firstHour
              ? 'Start your day with a glass of water. Goal today: $goal.'
              : 'Drink a glass of water to stay on track with your $goal goal.',
          at,
          details,
          payload: payload,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }
}

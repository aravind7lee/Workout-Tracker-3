import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/services/hydration_reminders.dart';
import 'package:grindx_app/services/workout_reminders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Reminder schedules keep several times and read the old format', () {
    const schedule = WorkoutReminderSchedule(enabled: true, slots: [
      ReminderSlot(weekdays: {1, 3}, hour: 6, minute: 30),
      ReminderSlot(weekdays: {2, 4, 6}, hour: 19, minute: 15),
    ]);
    final restored = WorkoutReminderSchedule.fromJson(schedule.toJson());
    expect(restored.enabled, isTrue);
    expect(restored.slots, hasLength(2));
    expect(restored.slots[1].weekdays, {2, 4, 6});
    expect(restored.slots[1].hour, 19);
    // Fields read by earlier app versions mirror the first reminder.
    expect(schedule.toJson()['hour'], 6);

    final legacy = WorkoutReminderSchedule.fromJson({
      'enabled': true,
      'weekdays': [5],
      'hour': 7,
      'minute': 0
    });
    expect(legacy.slots, hasLength(1));
    expect(legacy.weekdays, {5});
    expect(legacy.hour, 7);
  });

  group('scheduling', () {
    late List<MethodCall> calls;
    const clock = MethodChannel('grindx/device_clock');
    const system = MethodChannel('dexterous.com/flutter/local_notifications');

    setUp(() {
      calls = [];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(clock, (_) async => 'Asia/Kolkata');
      messenger.setMockMethodCallHandler(system, (call) async {
        calls.add(call);
        if (call.method == 'pendingNotificationRequests') return <Object>[];
        return call.method == 'requestNotificationsPermission' ? true : null;
      });
      AndroidFlutterLocalNotificationsPlugin.registerWith();
    });

    tearDown(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(clock, null);
      messenger.setMockMethodCallHandler(system, null);
    });

    test('every reminder time is scheduled on its own days', () async {
      await WorkoutReminderScheduler.apply(
        FlutterLocalNotificationsPlugin(),
        const WorkoutReminderSchedule(enabled: true, slots: [
          ReminderSlot(weekdays: {1, 3}, hour: 6),
          ReminderSlot(weekdays: {1, 2, 3, 4, 5}, hour: 18, minute: 30),
        ]),
        payload: '{}',
      );
      final scheduled =
          calls.where((call) => call.method == 'zonedSchedule').toList();
      expect(scheduled, hasLength(7));
      final ids = scheduled.map((call) => call.arguments['id']).toSet();
      expect(ids, hasLength(7));
      expect(
          scheduled
              .where((call) => (call.arguments['scheduledDateTime'] as String)
                  .contains('T18:30:00'))
              .length,
          5);
    });

    test('hydration reminders skip today once the goal is met', () async {
      await HydrationReminderScheduler.apply(FlutterLocalNotificationsPlugin(),
          goalMetToday: true, targetMl: 3000, payload: '{}');
      final scheduled =
          calls.where((call) => call.method == 'zonedSchedule').toList();
      // Six days ahead, every two hours from 11:00 to 21:00 (11, 13, 15, 17, 19, 21).
      expect(scheduled, hasLength(6 * 6));
      for (final call in scheduled) {
        final at = call.arguments['scheduledDateTime'] as String;
        final hour = int.parse(at.split('T')[1].substring(0, 2));
        expect(hour, inInclusiveRange(11, 21));
        expect((hour - 11) % 2, 0);
      }
    });
  });
}

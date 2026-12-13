import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../state/live_workout.dart';

class WorkoutPlatform {
  static const channel = MethodChannel('grindx/workout');

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<T?> invoke<T>(String method, [Object? arguments]) async {
    if (!supported) return null;
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('Workout platform $method failed: ${error.code}');
      return null;
    }
  }

  static Future<void> publish(LiveWorkoutSnapshot? workout) async {
    await invoke<void>(
        'liveWorkout',
        workout == null
            ? null
            : {
                'id': workout.id,
                'exercise': workout.exercise,
                'set': workout.setNumber,
                'paused': workout.paused,
                'deadline': workout.restDeadline?.millisecondsSinceEpoch,
              });
  }
}

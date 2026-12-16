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

  /// The water widget's "+250 ml" was tapped while the app is running.
  static VoidCallback? onWidgetWater;

  static final List<String> _pendingActions = [];
  static void Function(String action)? _actionListener;
  static bool _listening = false;

  /// Receives "Skip rest" and "Done set" taps from the lock-screen
  /// notification while the app runs in the background.
  static void listenForActions() {
    if (!supported || _listening) return;
    _listening = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'workoutAction' && call.arguments is String) {
        deliverAction(call.arguments as String);
      }
      if (call.method == 'widgetWater') onWidgetWater?.call();
      return null;
    });
  }

  @visibleForTesting
  static void deliverAction(String action) {
    if (action != 'skip' && action != 'done') return;
    final listener = _actionListener;
    if (listener == null) {
      _pendingActions.add(action);
    } else {
      listener(action);
    }
  }

  /// The open workout handles actions; ones that arrived without it wait.
  static void setActionListener(void Function(String action)? listener) {
    _actionListener = listener;
    if (listener == null) return;
    final waiting = List.of(_pendingActions);
    _pendingActions.clear();
    waiting.forEach(listener);
  }

  /// Actions tapped while the app process was not running.
  static Future<void> takeQueuedActions() async {
    final queued = await invoke<List<Object?>>('takeWorkoutActions');
    for (final action in queued ?? const <Object?>[]) {
      if (action is String) deliverAction(action);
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
                'total': workout.setCount,
                'paused': workout.paused,
                'deadline': workout.restDeadline?.millisecondsSinceEpoch,
              });
  }
}

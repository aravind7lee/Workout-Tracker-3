import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'workout_platform.dart';

enum WorkoutSound {
  set('Set completed'),
  tick('Rest countdown'),
  restOver('Rest over'),
  record('Personal record'),
  finish('Workout finished'),
  streak('Streak check-in');

  const WorkoutSound(this.label);
  final String label;
}

abstract final class WorkoutSounds {
  static const key = 'workoutSounds';
  static const volumeKey = 'workoutVolume';

  /// 0 to 1, from Settings › Sounds and vibration.
  static double volume = 1;

  static bool nearRestCue(DateTime? deadline, DateTime now) {
    if (deadline == null) return false;
    final milliseconds = deadline.difference(now).inMilliseconds;
    return milliseconds.abs() <= 1500 || (milliseconds - 10000).abs() <= 1500;
  }

  static Object? _owner;
  static Completer<void>? _released;
  static Completer<void>? _stop;

  static Future<void> stopFor(Object owner) async {
    if (_owner != owner || _stop == null || _stop!.isCompleted) return;
    final released = _released;
    _stop!.complete();
    await released?.future;
  }

  static Future<bool> play(
    WorkoutSound cue, {
    required bool Function() canPlay,
  }) =>
      playAsset('audio/${cue.name}.wav', canPlay: canPlay);

  static Future<bool> playAsset(String asset,
      {required bool Function() canPlay, Object? owner}) async {
    if (_released != null || !canPlay()) return false;
    final stop = _stop = Completer<void>();
    final release = _released = Completer<void>();
    _owner = owner;
    AudioPlayer? player;
    StreamSubscription<void>? completedListener;
    try {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
        return false;
      }
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final audible =
            await WorkoutPlatform.invoke<bool>('workoutSoundsAudible');
        if (audible != true) return false;
      }
      if (stop.isCompleted || !canPlay()) return false;
      player = AudioPlayer();
      final completed = Completer<void>();
      completedListener = player.onPlayerComplete.listen((_) {
        if (!completed.isCompleted) completed.complete();
      });
      await player.play(
        AssetSource(asset),
        volume: volume.clamp(0.0, 1.0),
        ctx: AudioContext(
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.assistanceSonification,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
      await Future.any([completed.future, stop.future])
          .timeout(const Duration(seconds: 1), onTimeout: () {});
      if (stop.isCompleted) await player.stop();
      return !stop.isCompleted;
    } catch (_) {
      return false;
    } finally {
      try {
        await completedListener?.cancel();
        await player?.dispose();
      } catch (_) {
        // Playback is optional and cannot interrupt a saved action.
      } finally {
        _owner = null;
        _stop = null;
        _released = null;
        release.complete();
      }
    }
  }
}

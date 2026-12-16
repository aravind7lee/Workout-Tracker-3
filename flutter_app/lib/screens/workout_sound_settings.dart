import '../widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/grind_haptics.dart';
import '../services/workout_sounds.dart';
import '../state/app_state.dart';
import '../widgets/grindx_widgets.dart';

class WorkoutSoundSettings extends StatefulWidget {
  const WorkoutSoundSettings({super.key});

  @override
  State<WorkoutSoundSettings> createState() => _WorkoutSoundSettingsState();
}

class _WorkoutSoundSettingsState extends State<WorkoutSoundSettings> {
  late Future<bool> _value = _load(context.read<AppState>());
  bool _saving = false;

  Future<bool> _load(AppState state) async =>
      (await state.loadFeatureData())[WorkoutSounds.key] == true;

  Future<void> _update(AppState state, bool enabled) async {
    if (_saving) return;
    GrindHaptics.selection();
    setState(() => _saving = true);
    try {
      await state.updateFeatureData(WorkoutSounds.key, (_) => enabled);
      if (mounted) {
        setState(() {
          _value = Future.value(enabled);
        });
      }
    } catch (_) {
      if (mounted) _message('Could not save Sounds. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Slider position while dragging, before it is saved.
  double? _volume;

  Future<void> _save(AppState state, String key, Object value) async {
    GrindHaptics.selection();
    try {
      await state.updateFeatureData(key, (_) => value);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) _message('Could not save this setting. Try again.');
    }
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(GrindMessage(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Sounds and vibration')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GrindSurfaceCard(
            padding: EdgeInsets.zero,
            child: FutureBuilder<bool>(
              future: _value,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ListTile(
                    title: const Text('Could not load Sounds'),
                    trailing: IconButton(
                      tooltip: 'Retry',
                      onPressed: () => setState(() {
                        _value = _load(state);
                      }),
                      icon: const Icon(Icons.refresh),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const GrindSkeletonState(
                      label: 'Loading sound preference',
                      layout: GrindSkeletonLayout.reminders);
                }
                return SwitchListTile(
                  title: const Text('Sounds'),
                  subtitle: const Text(
                      'Set done, rest countdown, records, finishing and streaks. Silent mode is respected.'),
                  value: snapshot.data!,
                  onChanged: _saving ? null : (value) => _update(state, value),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          GrindSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Vibration'),
                  subtitle: const Text(
                      'Taps for set done, rest countdown, records and finishing.'),
                  value: state.workoutHaptics,
                  onChanged: _saving
                      ? null
                      : (value) => _save(state, GrindHaptics.key, value),
                ),
                ListTile(
                  title: const Text('Volume'),
                  subtitle: Slider(
                    value: _volume ?? state.workoutVolume,
                    divisions: 10,
                    label:
                        '${((_volume ?? state.workoutVolume) * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        '${(value * 100).round()} percent',
                    onChanged: (value) => setState(() => _volume = value),
                    onChangeEnd: (value) async {
                      await _save(state, WorkoutSounds.volumeKey, value);
                      if (mounted) setState(() => _volume = null);
                      await state.playWorkoutSound(WorkoutSound.set,
                          preview: true);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GrindSurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final sound in WorkoutSound.values)
                  ListTile(
                    title: Text(sound.label),
                    trailing: IconButton(
                      tooltip: 'Preview ${sound.label.toLowerCase()} sound',
                      icon: const Icon(Icons.play_arrow_rounded),
                      onPressed: () async {
                        final played =
                            await state.playWorkoutSound(sound, preview: true);
                        if (mounted && !played) {
                          _message(
                              'Preview unavailable. Check silent mode or wait for the rest cue.');
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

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

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(GrindMessage(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Workout sounds')),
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
                  return const ListTile(
                      title: Text('Loading sound preference'));
                }
                return SwitchListTile(
                  title: const Text('Sounds'),
                  subtitle: const Text('Play workout and streak feedback.'),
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

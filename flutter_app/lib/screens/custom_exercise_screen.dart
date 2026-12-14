import '../services/grind_haptics.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class CustomExerciseScreen extends StatefulWidget {
  const CustomExerciseScreen({super.key});

  @override
  State<CustomExerciseScreen> createState() => _CustomExerciseScreenState();
}

class _CustomExerciseScreenState extends State<CustomExerciseScreen> {
  static const _muscles = {
    'Chest': 'chest',
    'Back': 'back',
    'Legs': 'legs',
    'Shoulders': 'shoulders',
    'Arms': 'arms',
    'Abs / Core': 'abs',
  };
  static const _equipment = [
    'Barbell',
    'Dumbbell',
    'Cable',
    'Machine',
    'Bodyweight',
  ];
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  String? _muscle;
  String? _equipmentChoice;
  String _type = 'compound';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final exercise = ExerciseItem(
      id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
      name: _name.text.trim(),
      muscleGroup: _muscle!,
      muscleKey: _muscles[_muscle]!,
      sets: '3x10',
      type: _type,
      difficulty: 'beginner',
      equipment: _equipmentChoice!,
      videoUrl: '',
      formTips: const [],
      commonMistakes: const [],
      breathingTip: '',
      restPeriodTip: '',
    );
    try {
      await context.read<AppState>().createCustomExercise(exercise);
      if (mounted) Navigator.pop(context, exercise);
    } on ArgumentError {
      _error = 'An exercise already uses that name.';
    } catch (_) {
      _error = 'Could not save the exercise. Try again.';
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New exercise')),
        body: GrindPageContainer(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const GrindDataNotice(),
                TextFormField(
                  controller: _name,
                  enabled: !_saving,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Exercise name'),
                  validator: (name) => name?.trim().isNotEmpty == true
                      ? null
                      : 'Enter an exercise name.',
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _muscle,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Muscle group'),
                  items: [
                    for (final muscle in _muscles.keys)
                      DropdownMenuItem(value: muscle, child: Text(muscle)),
                  ],
                  onChanged: _saving ? null : (value) => _muscle = value,
                  validator: (value) =>
                      value == null ? 'Choose a muscle group.' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _equipmentChoice,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Equipment'),
                  items: [
                    for (final equipment in _equipment)
                      DropdownMenuItem(
                          value: equipment, child: Text(equipment)),
                  ],
                  onChanged:
                      _saving ? null : (value) => _equipmentChoice = value,
                  validator: (value) =>
                      value == null ? 'Choose equipment.' : null,
                ),
                const SizedBox(height: 12),
                Text('Movement type', style: GrindText.body(context)),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (key, caption) in [
                      ('compound', 'Compound'),
                      ('isolation', 'Isolation')
                    ])
                      ChoiceChip(
                        label: Text(caption),
                        selected: _type == key,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onSelected: GrindHaptics.choice(
                            _saving ? null : () => setState(() => _type = key)),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  GrindErrorState(message: _error!),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(_saving ? 'Saving…' : 'Save exercise'),
                ),
              ],
            ),
          ),
        ),
      );
}

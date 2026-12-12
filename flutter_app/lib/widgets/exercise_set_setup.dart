import 'package:flutter/material.dart';

import '../data/muscle_focus.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'muscle_focus_diagram.dart';

class ExerciseSetSetup extends StatefulWidget {
  const ExerciseSetSetup({
    super.key,
    required this.name,
    required this.regions,
    required this.initialSets,
    required this.imperial,
    required this.editing,
  });

  final String name;
  final Set<MuscleRegion> regions;
  final List<ExerciseSetLog> initialSets;
  final bool imperial;
  final bool editing;

  @override
  State<ExerciseSetSetup> createState() => _ExerciseSetSetupState();
}

class _ExerciseSetSetupState extends State<ExerciseSetSetup> {
  final _form = GlobalKey<FormState>();
  late final _rows = (widget.initialSets.isEmpty
          ? const [ExerciseSetLog(reps: 10, weight: 0, completed: false)]
          : widget.initialSets)
      .map((set) => _SetFields(set, widget.imperial))
      .toList();
  double get _factor => widget.imperial ? 2.20462 : 1;

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop([
      for (final row in _rows)
        if (row.original.completed)
          row.original
        else
          row.original.copyWith(
            weight: row.weight == row.initialWeight
                ? row.original.weight
                : double.parse(row.weight.replaceAll(',', '.')) / _factor,
            reps: int.parse(row.reps),
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.imperial ? 'lb' : 'kg';
    final muted = GrindColors.mutedOf(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: FractionallySizedBox(
          heightFactor: .94,
          child: Column(
            children: [
              Expanded(
                child: Form(
                  key: _form,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    children: [
                      Text(widget.name, style: GrindText.pageTitle(context)),
                      if (widget.regions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            SizedBox(
                                width: 86,
                                child: MuscleFocusDiagram(
                                    regions: widget.regions)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(
                              widget.regions
                                  .map((region) => region.label)
                                  .join(' · '),
                              style: GrindText.sectionTitle(context),
                            )),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                          '${_rows.length} ${_rows.length == 1 ? 'set' : 'sets'}',
                          style: GrindText.sectionTitle(context)),
                      const SizedBox(height: 4),
                      Text(
                          'Choose how many sets, then enter reps and weight for each.',
                          style: TextStyle(color: muted)),
                      const SizedBox(height: 12),
                      for (var i = 0; i < _rows.length; i++) _buildRow(i, unit),
                      if (_rows.length < 100)
                        TextButton.icon(
                          onPressed: () => setState(() {
                            final last = _rows.last;
                            final newRow = _SetFields(
                                last.original.copyWith(completed: false),
                                widget.imperial)
                              ..weightValue = last.weight
                              ..repsValue = last.reps;
                            _rows.add(newRow);
                          }),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add set'),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: Text(widget.editing ? 'Save sets' : 'Add exercise'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(int index, String unit) {
    final row = _rows[index];
    return Padding(
      key: ObjectKey(row),
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 32,
              height: 48,
              child: Center(child: Text('${index + 1}'))),
          Expanded(
            child: TextFormField(
              initialValue: row.reps,
              enabled: !row.original.completed,
              decoration: const InputDecoration(labelText: 'Reps'),
              keyboardType: TextInputType.number,
              onChanged: (value) => row.repsValue = value.trim(),
              validator: (_) {
                if (row.original.completed) return null;
                final value = int.tryParse(row.reps);
                return value == null || value < 1 || value > 200
                    ? '1–200'
                    : null;
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              initialValue: row.weight,
              enabled: !row.original.completed,
              decoration: InputDecoration(labelText: 'Weight ($unit)'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (value) => row.weightValue = value.trim(),
              validator: (_) {
                if (row.original.completed) return null;
                final value = double.tryParse(row.weight.replaceAll(',', '.'));
                return value == null ||
                        !value.isFinite ||
                        value < 0 ||
                        value > 2000 * _factor
                    ? 'Enter weight'
                    : null;
              },
            ),
          ),
          if (row.original.completed)
            const SizedBox(
                width: 48, height: 48, child: Icon(Icons.check_rounded))
          else
            IconButton(
              tooltip: 'Remove set ${index + 1}',
              onPressed: index != _rows.length - 1 || _rows.length == 1
                  ? null
                  : () => setState(_rows.removeLast),
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
        ],
      ),
    );
  }
}

class _SetFields {
  _SetFields(this.original, this.imperial);

  final ExerciseSetLog original;
  String? weightValue;
  String? repsValue;
  final bool imperial;
  String get reps => repsValue ?? original.reps.toString();
  String get weight => weightValue ?? initialWeight;

  String get initialWeight {
    return (original.weight * (imperial ? 2.20462 : 1))
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

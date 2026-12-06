import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'workout_session_screen.dart';

class PlansSplitsScreen extends StatelessWidget {
  const PlansSplitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('PLANS & SPLITS'),
          bottom: TabBar(
            indicatorColor: GrindColors.red,
            indicatorWeight: 3,
            labelColor: GrindColors.red,
            unselectedLabelColor: muted,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 0.4,
            ),
            tabs: [
              Tab(text: 'My Plans (${state.plans.length})'),
              Tab(text: 'Pro Splits (${state.splitsCatalog.length})'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _MyPlansTab(),
            _ProSplitsTab(),
          ],
        ),
      ),
    );
  }
}

class _MyPlansTab extends StatelessWidget {
  const _MyPlansTab();

  Future<void> _openCreatePlanSheet(BuildContext context) async {
    final appState = context.read<AppState>();
    final created = await showModalBottomSheet<WorkoutPlanRecord>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreatePlanSheet(exercises: appState.exercises),
    );

    if (created == null || !context.mounted) return;
    await appState.savePlan(created);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved plan "${created.name}"')),
      );
    }
  }

  Future<void> _confirmDeletePlan(
    BuildContext context,
    WorkoutPlanRecord plan,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Plan?'),
        content: Text('Remove "${plan.name}" from your saved plans?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: GrindColors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await context.read<AppState>().deletePlan(plan);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${plan.name}"')),
      );
    }
  }

  void _startWorkout(BuildContext context, WorkoutPlanRecord plan) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => WorkoutSessionScreen(initialPlan: plan),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SAVED ROUTINES',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Works 100% offline • Tap Start to launch',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openCreatePlanSheet(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create Plan'),
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: state.plans.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.event_note_rounded,
                          size: 48,
                          color: muted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No workout plans yet',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Build a custom routine or clone any day from Pro Splits.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _openCreatePlanSheet(context),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Create Plan'),
                              style: FilledButton.styleFrom(
                                backgroundColor: GrindColors.red,
                                foregroundColor: Colors.white,
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  DefaultTabController.maybeOf(context)
                                      ?.animateTo(1),
                              icon: const Icon(Icons.auto_awesome_rounded,
                                  size: 18),
                              label: const Text('Browse Pro Splits'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: state.plans.length,
                  itemBuilder: (context, index) {
                    final plan = state.plans[index];
                    return _PlanCard(
                      plan: plan,
                      onDelete: () => _confirmDeletePlan(context, plan),
                      onStart: () => _startWorkout(context, plan),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.onDelete,
    required this.onStart,
  });

  final WorkoutPlanRecord plan;
  final VoidCallback onDelete;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final previewBg = isDark ? GrindColors.darkSurface : GrindColors.lightBg;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _TagPill(
                            label: plan.category,
                            color: GrindColors.red,
                          ),
                          _TagPill(
                            label:
                                '${plan.exercises.length} exercise${plan.exercises.length == 1 ? '' : 's'}',
                            color: GrindColors.blue,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        plan.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (plan.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          plan.description,
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete plan',
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: muted,
                    size: 21,
                  ),
                ),
              ],
            ),
            if (plan.exercises.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: previewBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < plan.exercises.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: i == plan.exercises.length - 1 ? 0 : 6,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                plan.exercises[i].name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${plan.exercises[i].sets}×${plan.exercises[i].reps}'
                              '${plan.exercises[i].weight > 0 ? ' • ${_formatWeight(plan.exercises[i].weight)} kg' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text(
                'Start Workout',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: GrindColors.red,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatePlanSheet extends StatefulWidget {
  const _CreatePlanSheet({required this.exercises});

  final List<ExerciseItem> exercises;

  @override
  State<_CreatePlanSheet> createState() => _CreatePlanSheetState();
}

class _CreatePlanSheetState extends State<_CreatePlanSheet> {
  static const List<String> _categories = [
    'Strength',
    'Hypertrophy',
    'Powerlifting',
    'Cutting',
    'Bulking',
    'Full Body',
    'Cardio',
  ];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final List<_DraftPlanExercise> _draftExercises = [];
  String _category = 'Strength';
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    for (final item in _draftExercises) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _pickExercises() async {
    final alreadyAdded = _draftExercises.map((e) => e.name).toSet();
    final picked = await showModalBottomSheet<List<ExerciseItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MultiExercisePickerSheet(
        exercises: widget.exercises,
        alreadySelectedNames: alreadyAdded,
      ),
    );

    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      _error = null;
      for (final ex in picked) {
        final parsed = _parseSplitTarget(ex.sets);
        _draftExercises.add(
          _DraftPlanExercise(
            name: ex.name,
            muscle: ex.muscleGroup,
            sets: parsed.sets,
            reps: parsed.reps,
            weight: 0,
          ),
        );
      }
    });
  }

  void _removeDraft(int index) {
    setState(() {
      final removed = _draftExercises.removeAt(index);
      removed.dispose();
    });
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a plan name.');
      return;
    }
    if (_draftExercises.isEmpty) {
      setState(() => _error = 'Pick at least one exercise for your plan.');
      return;
    }

    final items = _draftExercises.map((d) {
      final sets = (int.tryParse(d.setsCtrl.text.trim()) ?? 3).clamp(1, 20);
      final reps = d.repsCtrl.text.trim().isEmpty ? '10' : d.repsCtrl.text.trim();
      final weight =
          (double.tryParse(d.weightCtrl.text.trim()) ?? 0).clamp(0.0, 999.0);
      return PlanExerciseItem(
        name: d.name,
        sets: sets,
        reps: reps,
        weight: weight,
        rest: 60,
        muscle: d.muscle,
      );
    }).toList();

    final plan = WorkoutPlanRecord(
      localId: 'plan-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      description: _descController.text.trim(),
      category: _category,
      exercises: items,
      updatedAt: DateTime.now(),
    );

    Navigator.of(context).pop(plan);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final card = isDark ? GrindColors.darkCard : GrindColors.lightBg;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (_, scrollController) {
        return Container(
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: border)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'CREATE WORKOUT PLAN',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Plan Name *',
                        hintText: 'e.g. Upper Body Power',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: _categories
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes / Description (optional)',
                        hintText: 'Focus, tempo, or progression goal...',
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          'EXERCISES (${_draftExercises.length})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.7,
                            color: muted,
                          ),
                        ),
                        const Spacer(),
                        FilledButton.tonalIcon(
                          onPressed: _pickExercises,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Pick Exercises'),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                GrindColors.red.withValues(alpha: 0.16),
                            foregroundColor: GrindColors.red,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_draftExercises.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Tap "Pick Exercises" to select one or more movements from your 170+ exercise library.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: muted),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _pickExercises,
                              icon: const Icon(Icons.fitness_center_rounded,
                                  size: 17),
                              label: const Text('Select Exercises'),
                            ),
                          ],
                        ),
                      )
                    else
                      ...List.generate(_draftExercises.length, (index) {
                        final item = _draftExercises[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => _removeDraft(index),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: muted,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: item.setsCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Sets',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: item.repsCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Reps',
                                        hintText: '8-10',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: item.weightCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Weight (kg)',
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: GrindColors.red,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text(
                      'Save Plan Offline & Sync',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MultiExercisePickerSheet extends StatefulWidget {
  const _MultiExercisePickerSheet({
    required this.exercises,
    required this.alreadySelectedNames,
  });

  final List<ExerciseItem> exercises;
  final Set<String> alreadySelectedNames;

  @override
  State<_MultiExercisePickerSheet> createState() =>
      _MultiExercisePickerSheetState();
}

class _MultiExercisePickerSheetState extends State<_MultiExercisePickerSheet> {
  static const List<String> _muscles = [
    'All',
    'Chest',
    'Back',
    'Legs',
    'Shoulders',
    'Arms',
    'Abs / Core',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  final Map<String, ExerciseItem> _selected = {};
  String _query = '';
  String _muscle = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ExerciseItem> get _filtered {
    final q = _query.trim().toLowerCase();
    return widget.exercises.where((ex) {
      if (_muscle != 'All') {
        if (_muscle == 'Abs / Core') {
          final key = ex.muscleKey.toLowerCase();
          final grp = ex.muscleGroup.toLowerCase();
          if (key != 'abs' && !grp.contains('ab') && !grp.contains('core')) {
            return false;
          }
        } else if (ex.muscleGroup.toLowerCase() != _muscle.toLowerCase()) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${ex.name} ${ex.muscleGroup} ${ex.equipment}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final list = _filtered;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Container(
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: border)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search exercises to add...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _muscles.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final m = _muscles[idx];
                    final active = m == _muscle;
                    return ChoiceChip(
                      label: Text(
                        m,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                          color: active ? Colors.white : null,
                        ),
                      ),
                      selected: active,
                      selectedColor: GrindColors.red,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _muscle = m),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: list.length,
                  itemBuilder: (_, index) {
                    final ex = list[index];
                    final alreadyInPlan =
                        widget.alreadySelectedNames.contains(ex.name);
                    final isChecked = _selected.containsKey(ex.name);

                    return CheckboxListTile(
                      value: isChecked,
                      activeColor: GrindColors.red,
                      title: Text(
                        ex.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${ex.muscleGroup} • ${ex.equipment} • ${ex.sets}'
                        '${alreadyInPlan ? ' (already added)' : ''}',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selected[ex.name] = ex;
                          } else {
                            _selected.remove(ex.name);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () =>
                            Navigator.of(context).pop(_selected.values.toList()),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _selected.isEmpty
                          ? 'Select exercises above'
                          : 'Add ${_selected.length} Exercise${_selected.length == 1 ? '' : 's'}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProSplitsTab extends StatelessWidget {
  const _ProSplitsTab();

  Future<void> _cloneDayToPlan(
    BuildContext context, {
    required String splitName,
    required String dayName,
    required String dayMuscles,
    required List<String> lines,
  }) async {
    final appState = context.read<AppState>();
    final tabController = DefaultTabController.maybeOf(context);

    final planExercises = lines
        .map((line) => _parseSampleLineToExercise(
              line: line,
              fallbackMuscle: dayMuscles,
              catalog: appState.exercises,
            ))
        .toList();

    final plan = WorkoutPlanRecord(
      localId:
          'split-${DateTime.now().millisecondsSinceEpoch}-${dayName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
      name: '$splitName — $dayName',
      description: dayMuscles.isNotEmpty
          ? 'Cloned from $splitName ($dayMuscles)'
          : 'Cloned from $splitName',
      category: 'Strength',
      exercises: planExercises,
      updatedAt: DateTime.now(),
    );

    await appState.savePlan(plan);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saved "$dayName" to My Plans!'),
        action: tabController == null
            ? null
            : SnackBarAction(
                label: 'View',
                textColor: GrindColors.amber,
                onPressed: () => tabController.animateTo(0),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    if (state.splitsCatalog.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No training splits available.',
            style: TextStyle(color: muted, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: state.splitsCatalog.length,
      itemBuilder: (context, index) {
        final split = state.splitsCatalog[index];
        return _ProSplitCard(
          split: split,
          onSaveDay: (dayName, dayMuscles, lines) => _cloneDayToPlan(
            context,
            splitName: (split['name'] ?? 'Training Split').toString(),
            dayName: dayName,
            dayMuscles: dayMuscles,
            lines: lines,
          ),
        );
      },
    );
  }
}

class _ProSplitCard extends StatelessWidget {
  const _ProSplitCard({
    required this.split,
    required this.onSaveDay,
  });

  final Map<String, dynamic> split;
  final void Function(String dayName, String dayMuscles, List<String> lines)
      onSaveDay;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final innerBg = isDark ? GrindColors.darkSurface : GrindColors.lightBg;

    final name = (split['name'] ?? 'Workout Split').toString();
    final description = (split['description'] ?? '').toString();
    final frequency = (split['frequency'] ?? '').toString();
    final difficulty = (split['difficulty'] ?? '').toString();
    final duration = (split['duration'] ?? '').toString();
    final bestFor = (split['bestFor'] ?? '').toString();

    final categories = (split['category'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final benefits = (split['benefits'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final musclesMap = split['muscles'] is Map
        ? Map<String, dynamic>.from(split['muscles'] as Map)
        : <String, dynamic>{};
    final sampleWorkoutsMap = split['sampleWorkouts'] is Map
        ? Map<String, dynamic>.from(split['sampleWorkouts'] as Map)
        : <String, dynamic>{};

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (frequency.isNotEmpty)
                  _TagPill(label: frequency, color: GrindColors.red),
                if (difficulty.isNotEmpty)
                  _TagPill(label: difficulty, color: GrindColors.amber),
                if (duration.isNotEmpty)
                  _TagPill(label: duration, color: GrindColors.blue),
                ...categories.map(
                  (c) => _TagPill(
                    label: _capitalize(c),
                    color: GrindColors.emerald,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              name,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(fontSize: 13.5, color: muted, height: 1.35),
              ),
            ],
            if (bestFor.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: GrindColors.blue.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Best for: $bestFor',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GrindColors.blue,
                  ),
                ),
              ),
            ],
            if (musclesMap.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'MUSCLE FOCUS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: muted,
                ),
              ),
              const SizedBox(height: 6),
              ...musclesMap.entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${entry.key}: ',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          entry.value.toString(),
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (benefits.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'BENEFITS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: muted,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: benefits
                    .map(
                      (b) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: GrindColors.emerald.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: GrindColors.emerald,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                b,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: GrindColors.emerald,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (sampleWorkoutsMap.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'SAMPLE WORKOUT DAYS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  color: muted,
                ),
              ),
              const SizedBox(height: 8),
              ...sampleWorkoutsMap.entries.map((entry) {
                final dayName = entry.key;
                final dayMuscles = (musclesMap[dayName] ?? '').toString();
                final lines = (entry.value as List? ?? const [])
                    .map((e) => e.toString())
                    .where((e) => e.trim().isNotEmpty)
                    .toList();

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: innerBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              dayName,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (dayMuscles.isNotEmpty)
                            Flexible(
                              child: Text(
                                dayMuscles,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...lines.map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: GrindColors.red,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  line,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () =>
                              onSaveDay(dayName, dayMuscles, lines),
                          icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                          label: const Text(
                            'Save Day to My Plans',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                GrindColors.red.withValues(alpha: 0.16),
                            foregroundColor: GrindColors.red,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _DraftPlanExercise {
  _DraftPlanExercise({
    required this.name,
    required this.muscle,
    required int sets,
    required String reps,
    required double weight,
  })  : setsCtrl = TextEditingController(text: sets.toString()),
        repsCtrl = TextEditingController(text: reps),
        weightCtrl = TextEditingController(text: _formatWeight(weight));

  final String name;
  final String muscle;
  final TextEditingController setsCtrl;
  final TextEditingController repsCtrl;
  final TextEditingController weightCtrl;

  void dispose() {
    setsCtrl.dispose();
    repsCtrl.dispose();
    weightCtrl.dispose();
  }
}

({int sets, String reps}) _parseSplitTarget(String raw) {
  final match = RegExp(r'^(\d+)\s*[xX×]\s*(.+)$').firstMatch(raw.trim());
  if (match != null) {
    final s = (int.tryParse(match.group(1)!) ?? 3).clamp(1, 20);
    final r = match.group(2)!.trim();
    return (sets: s, reps: r.isEmpty ? '10' : r);
  }
  return (sets: 3, reps: '10');
}

PlanExerciseItem _parseSampleLineToExercise({
  required String line,
  required String fallbackMuscle,
  required List<ExerciseItem> catalog,
}) {
  var rawName = line.trim();
  var targetStr = '3x10';
  final colonIndex = line.lastIndexOf(':');
  if (colonIndex > 0) {
    rawName = line.substring(0, colonIndex).trim();
    targetStr = line.substring(colonIndex + 1).trim();
  }

  final parsed = _parseSplitTarget(targetStr);
  final matched = _matchCatalogExercise(rawName, catalog);

  return PlanExerciseItem(
    name: matched?.name ?? rawName,
    sets: parsed.sets,
    reps: parsed.reps,
    weight: 0,
    rest: 60,
    muscle: matched?.muscleGroup ?? _inferMuscleFromName(rawName, fallbackMuscle),
  );
}

ExerciseItem? _matchCatalogExercise(
  String rawName,
  List<ExerciseItem> catalog,
) {
  final target = rawName.toLowerCase().trim();
  for (final ex in catalog) {
    if (ex.name.toLowerCase() == target) return ex;
  }
  // Check substring / singular match (e.g. "Bench Press" -> "Barbell Bench Press")
  final normalized = target.endsWith('s') ? target.substring(0, target.length - 1) : target;
  for (final ex in catalog) {
    final exLower = ex.name.toLowerCase();
    if (exLower.contains(target) || exLower.contains(normalized)) {
      return ex;
    }
  }
  return null;
}

String _inferMuscleFromName(String name, String fallback) {
  final lower = name.toLowerCase();
  if (lower.contains('bench') || lower.contains('chest') || lower.contains('fly')) {
    return 'Chest';
  }
  if (lower.contains('squat') ||
      lower.contains('leg') ||
      lower.contains('calf') ||
      lower.contains('glute') ||
      lower.contains('romanian')) {
    return 'Legs';
  }
  if (lower.contains('row') ||
      lower.contains('pull') ||
      lower.contains('deadlift') ||
      lower.contains('lat')) {
    return 'Back';
  }
  if (lower.contains('overhead') ||
      lower.contains('lateral') ||
      lower.contains('face pull') ||
      lower.contains('shoulder')) {
    return 'Shoulders';
  }
  if (lower.contains('curl') ||
      lower.contains('tricep') ||
      lower.contains('dip')) {
    return 'Arms';
  }
  return fallback.isNotEmpty ? fallback : 'Strength';
}

String _capitalize(String raw) {
  if (raw.isEmpty) return raw;
  return '${raw[0].toUpperCase()}${raw.substring(1)}';
}

String _formatWeight(double value) {
  if (value.truncateToDouble() == value) {
    return value.toInt().toString();
  }
  return value.toStringAsFixed(1);
}

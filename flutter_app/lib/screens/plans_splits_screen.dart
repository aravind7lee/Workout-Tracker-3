import 'activity_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'plan_week_calendar_screen.dart';
import 'program_schedule_screen.dart';
import 'workout_session_screen.dart';

class PlansSplitsScreen extends StatelessWidget {
  final int initialTab;
  final bool openCreateOnStart;
  final VoidCallback? onOpenWorkout;
  final VoidCallback? onOpenExercises;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onOpenSearch;

  const PlansSplitsScreen({
    super.key,
    this.initialTab = 0,
    this.openCreateOnStart = false,
    this.onOpenWorkout,
    this.onOpenExercises,
    this.onOpenMenu,
    this.onOpenSearch,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return DefaultTabController(
      initialIndex: initialTab.clamp(0, 2),
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: onOpenMenu == null
              ? const Text('Workouts')
              : const GrindBrandedTitle('Workouts'),
          actions: [
            IconButton(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const PlanWeekCalendarScreen(),
              )),
              tooltip: 'Week calendar',
              icon: const Icon(Icons.calendar_view_week_outlined),
            ),
            if (onOpenExercises != null)
              IconButton(
                onPressed: onOpenSearch ?? onOpenExercises,
                tooltip: onOpenSearch == null ? 'Exercises' : 'Search',
                icon: const Icon(Icons.search_rounded),
              ),
            const HistoryCalendarButton(area: HistoryArea.workout),
            if (onOpenMenu != null)
              IconButton(
                onPressed: onOpenMenu,
                tooltip: 'More',
                icon: const Icon(Icons.more_horiz_rounded),
              ),
          ],
          bottom: TabBar(
            indicatorColor: GrindColors.red,
            indicatorWeight: 3,
            labelColor: GrindColors.red,
            unselectedLabelColor: muted,
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.3,
            ),
            tabs: [
              Tab(text: 'Routines'),
              Tab(text: 'Programs'),
              Tab(text: 'Custom splits'),
            ],
          ),
        ),
        body: GrindPageContainer(
          child: TabBarView(
            children: [
              _MyPlansTab(
                openCreateOnStart: openCreateOnStart,
                onOpenWorkout: onOpenWorkout,
              ),
              const _ProSplitsTab(),
              const _CustomSplitsTab(),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyPlansTab extends StatefulWidget {
  final bool openCreateOnStart;
  final VoidCallback? onOpenWorkout;

  const _MyPlansTab({this.openCreateOnStart = false, this.onOpenWorkout});

  @override
  State<_MyPlansTab> createState() => _MyPlansTabState();
}

class _MyPlansTabState extends State<_MyPlansTab> {
  bool _openedInitialBuilder = false;

  @override
  void initState() {
    super.initState();
    if (widget.openCreateOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _openedInitialBuilder) return;
        _openedInitialBuilder = true;
        _openCreateOrEditPlanSheet(context);
      });
    }
  }

  Future<void> _openCreateOrEditPlanSheet(
    BuildContext context, {
    WorkoutPlanRecord? existingPlan,
  }) async {
    final appState = context.read<AppState>();
    final savedPlan = await showModalBottomSheet<WorkoutPlanRecord>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreatePlanSheet(
        exercises: appState.exercises,
        existingPlan: existingPlan,
      ),
    );

    if (savedPlan == null || !context.mounted) return;
    await appState.savePlan(savedPlan);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingPlan != null
                ? 'Updated plan "${savedPlan.name}"'
                : 'Saved plan "${savedPlan.name}"',
          ),
        ),
      );
    }
  }

  Future<void> _duplicatePlan(
      BuildContext context, WorkoutPlanRecord plan) async {
    await context.read<AppState>().duplicatePlan(plan);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Duplicated "${plan.name}"')),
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
        if (widget.onOpenWorkout != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: GrindSurfaceCard(
              padding: EdgeInsets.zero,
              backgroundColor: GrindColors.actionOf(context),
              onTap: widget.onOpenWorkout,
              child: ListTile(
                textColor: GrindColors.onActionOf(context),
                iconColor: GrindColors.onActionOf(context),
                title: const Text('Start a workout'),
                subtitle: Text(
                  'Open session setup',
                  style: TextStyle(
                      color: GrindColors.onActionOf(context)
                          .withValues(alpha: 0.78)),
                ),
                trailing: const CircleAvatar(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.play_arrow_rounded),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final textScale = MediaQuery.textScalerOf(ctx).scale(14) / 14;
              final stackHeader =
                  constraints.maxWidth < 340 && textScale > 1.25;
              final headerCopy = Column(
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
                    'Works 100% offline • Edit, duplicate, or start',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              );
              final createBtn = FilledButton.icon(
                onPressed: () => _openCreateOrEditPlanSheet(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create Plan'),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
              if (stackHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerCopy,
                    const SizedBox(height: 10),
                    createBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: headerCopy),
                  const SizedBox(width: 8),
                  createBtn,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: state.plans.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      24,
                      24,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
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
                          textAlign: TextAlign.center,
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
                              onPressed: () =>
                                  _openCreateOrEditPlanSheet(context),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Create Plan'),
                              style: FilledButton.styleFrom(),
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
                  padding: EdgeInsets.fromLTRB(
                      16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
                  itemCount: state.plans.length,
                  itemBuilder: (context, index) {
                    final plan = state.plans[index];
                    return _PlanCard(
                      plan: plan,
                      onEdit: () => _openCreateOrEditPlanSheet(context,
                          existingPlan: plan),
                      onDuplicate: () => _duplicatePlan(context, plan),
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
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
    required this.onStart,
  });

  final WorkoutPlanRecord plan;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onStart;

  Future<void> _openPreview(BuildContext context) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: 0.85,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    GrindTrainingHero(
                      asset: 'assets/images/strength-equipment.jpg',
                      minimumHeight: 152,
                      child: Text(plan.name,
                          style: GrindText.heroDisplay(sheet,
                              color: Colors.white)),
                    ),
                    if (plan.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(plan.description, style: GrindText.body(sheet)),
                    ],
                    const SizedBox(height: 16),
                    const GrindSectionHeader(title: 'Exercises'),
                    for (final exercise in plan.exercises)
                      ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 4),
                        leading:
                            const Icon(Icons.fitness_center_rounded, size: 19),
                        title: Text(exercise.name),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(sheet, 'start'),
                        child: const Text('Start workout'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(sheet, 'edit'),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (action == 'start') onStart();
    if (action == 'edit') onEdit();
  }

  @override
  Widget build(BuildContext context) {
    return GrindSurfaceCard(
      margin: const EdgeInsets.only(bottom: 7),
      padding: EdgeInsets.zero,
      onTap: () => _openPreview(context),
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 12, right: 4),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Image.asset(
            'assets/images/strength-equipment.jpg',
            width: 40,
            height: 40,
            cacheWidth: 160,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        title: Text(plan.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text('${plan.exercises.length} exercises · ${plan.category}'),
        trailing: PopupMenuButton<String>(
          tooltip: 'Options for ${plan.name}',
          onSelected: (action) => switch (action) {
            'start' => onStart(),
            'edit' => onEdit(),
            'duplicate' => onDuplicate(),
            _ => onDelete(),
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'start', child: Text('Start workout')),
            PopupMenuItem(value: 'edit', child: Text('Edit routine')),
            PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
    );
  }
}

class _CreatePlanSheet extends StatefulWidget {
  const _CreatePlanSheet({
    required this.exercises,
    this.existingPlan,
  });

  final List<ExerciseItem> exercises;
  final WorkoutPlanRecord? existingPlan;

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
  void initState() {
    super.initState();
    final existing = widget.existingPlan;
    if (existing != null) {
      _nameController.text = existing.name;
      _descController.text = existing.description;
      for (final c in _categories) {
        if (c.toLowerCase() == existing.category.toLowerCase()) {
          _category = c;
          break;
        }
      }
      for (final item in existing.exercises) {
        _draftExercises.add(
          _DraftPlanExercise(
            name: item.name,
            muscle: item.muscle,
            sets: item.sets,
            reps: item.reps,
            weight: item.weight,
            rest: item.rest,
          ),
        );
      }
    }
  }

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
      final reps =
          d.repsCtrl.text.trim().isEmpty ? '10' : d.repsCtrl.text.trim();
      final weight =
          (double.tryParse(d.weightCtrl.text.trim()) ?? 0).clamp(0.0, 999.0);
      return PlanExerciseItem(
        name: d.name,
        sets: sets,
        reps: reps,
        weight: weight,
        rest: d.rest,
        muscle: d.muscle,
      );
    }).toList();

    final existing = widget.existingPlan;
    final plan = WorkoutPlanRecord(
      localId:
          existing?.localId ?? 'plan-${DateTime.now().millisecondsSinceEpoch}',
      remoteId: existing?.remoteId,
      name: name,
      description: _descController.text.trim(),
      category: _category,
      exercises: items,
      updatedAt: DateTime.now(),
      synced: false,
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
    final isEditing = widget.existingPlan != null;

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
                    Expanded(
                      child: Text(
                        isEditing ? 'EDIT WORKOUT PLAN' : 'CREATE WORKOUT PLAN',
                        style: const TextStyle(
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
                      isExpanded: true,
                      key: ValueKey(_category),
                      initialValue: _category,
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
                            foregroundColor: GrindColors.redTextOf(context),
                            minimumSize: const Size(120, 48),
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
                        return _DraftExerciseEditorTile(
                          item: item,
                          cardColor: card,
                          borderColor: border,
                          mutedColor: muted,
                          onRemove: () => _removeDraft(index),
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
                    label: Text(
                      isEditing ? 'Update Plan' : 'Save Plan Offline & Sync',
                      style: const TextStyle(fontWeight: FontWeight.w800),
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

class _DraftExerciseEditorTile extends StatelessWidget {
  const _DraftExerciseEditorTile({
    required this.item,
    required this.cardColor,
    required this.borderColor,
    required this.mutedColor,
    required this.onRemove,
  });

  final _DraftPlanExercise item;
  final Color cardColor;
  final Color borderColor;
  final Color mutedColor;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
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
                tooltip: 'Remove exercise',
                onPressed: onRemove,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: mutedColor,
                ),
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
                      const TextInputType.numberWithOptions(decimal: true),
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
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (var idx = 0; idx < _muscles.length; idx++) ...[
                      Builder(
                        builder: (_) {
                          final m = _muscles[idx];
                          final active = m == _muscle;
                          return ChoiceChip(
                            label: Text(
                              m,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    active ? FontWeight.w800 : FontWeight.w600,
                                color: active ? Colors.white : null,
                              ),
                            ),
                            selected: active,
                            selectedColor: GrindColors.red,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _muscle = m),
                          );
                        },
                      ),
                      if (idx < _muscles.length - 1) const SizedBox(width: 8),
                    ],
                  ],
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
                        : () => Navigator.of(context)
                            .pop(_selected.values.toList()),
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

class _ProSplitsTab extends StatefulWidget {
  const _ProSplitsTab();

  @override
  State<_ProSplitsTab> createState() => _ProSplitsTabState();
}

class _ProSplitsTabState extends State<_ProSplitsTab> {
  static const List<String> _filters = [
    'All',
    'Bulking',
    'Cutting',
    'Recomp',
    'Beginner',
    'Advanced',
    'Favorites',
  ];

  String _selectedFilter = 'All';

  int _splitIdFor(Map<String, dynamic> split) {
    final raw = split['id'];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  List<Map<String, dynamic>> _filteredSplits(AppState state) {
    if (_selectedFilter == 'All') return state.splitsCatalog;
    if (_selectedFilter == 'Favorites') {
      return state.splitsCatalog
          .where((s) => state.favoriteSplitIds.contains(_splitIdFor(s)))
          .toList();
    }
    final target = _selectedFilter.toLowerCase();
    return state.splitsCatalog.where((s) {
      final cats = (s['category'] as List? ?? const [])
          .map((e) => e.toString().toLowerCase());
      return cats.contains(target);
    }).toList();
  }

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
    final filtered = _filteredSplits(state);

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

    return Column(
      children: [
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var idx = 0; idx < _filters.length; idx++) ...[
                Builder(
                  builder: (_) {
                    final f = _filters[idx];
                    final active = f == _selectedFilter;
                    final label = f == 'Favorites'
                        ? 'Favorites (${state.favoriteSplitIds.length})'
                        : f;
                    return ChoiceChip(
                      avatar: f == 'Favorites'
                          ? Icon(
                              active
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 16,
                              color: active ? Colors.white : GrindColors.red,
                            )
                          : null,
                      label: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w600,
                          color: active ? Colors.white : null,
                        ),
                      ),
                      selected: active,
                      selectedColor: GrindColors.red,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedFilter = f),
                    );
                  },
                ),
                if (idx < _filters.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      28,
                      28,
                      28,
                      28 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _selectedFilter == 'Favorites'
                              ? Icons.favorite_border_rounded
                              : Icons.filter_list_off_rounded,
                          size: 44,
                          color: muted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedFilter == 'Favorites'
                              ? 'No favorite splits yet'
                              : 'No splits in $_selectedFilter',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _selectedFilter == 'Favorites'
                              ? 'Tap the heart icon on any Pro Split to save it here.'
                              : 'Try another category filter.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () =>
                              setState(() => _selectedFilter = 'All'),
                          child: const Text('Show All Splits'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                      16, 6, 16, 24 + MediaQuery.paddingOf(context).bottom),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final split = filtered[index];
                    final splitId = _splitIdFor(split);
                    final isFav = state.favoriteSplitIds.contains(splitId);
                    return _ProSplitCard(
                      split: split,
                      isFavorite: isFav,
                      onToggleFavorite: splitId > 0
                          ? () => state.toggleFavoriteSplit(splitId)
                          : null,
                      onSaveDay: (dayName, dayMuscles, lines) =>
                          _cloneDayToPlan(
                        context,
                        splitName:
                            (split['name'] ?? 'Training Split').toString(),
                        dayName: dayName,
                        dayMuscles: dayMuscles,
                        lines: lines,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ProSplitCard extends StatelessWidget {
  const _ProSplitCard({
    required this.split,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onSaveDay,
  });

  final Map<String, dynamic> split;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final void Function(String dayName, String dayMuscles, List<String> lines)
      onSaveDay;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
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

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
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
                ),
                if (onToggleFavorite != null)
                  IconButton(
                    tooltip: isFavorite ? 'Remove favorite' : 'Favorite split',
                    onPressed: onToggleFavorite,
                    icon: Icon(
                      isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFavorite ? GrindColors.red : muted,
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
                  ),
                ),
              ),
            ],
            if (sampleWorkoutsMap.isNotEmpty)
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_view_week_rounded),
                label: const Text('View program weeks'),
                onPressed: () {
                  final templates = sampleWorkoutsMap.entries
                      .where((entry) => entry.value is List)
                      .toList();
                  final count = (int.tryParse(
                              RegExp(r'^\d+').stringMatch(frequency) ?? '') ??
                          templates.length)
                      .clamp(1, 7);
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => ProgramScheduleScreen(
                      title: name,
                      program: true,
                      sessions: [
                        for (var index = 0;
                            templates.isNotEmpty && index < count;
                            index++)
                          (
                            weekday: 1 + (index * 7 ~/ count),
                            name: templates[index % templates.length].key,
                            detail: musclesMap[
                                        templates[index % templates.length].key]
                                    ?.toString() ??
                                '',
                            exercises: (templates[index % templates.length]
                                    .value as List)
                                .map((line) => line.toString())
                                .toList(),
                            onOpen: () {
                              final template =
                                  templates[index % templates.length];
                              onSaveDay(
                                  template.key,
                                  musclesMap[template.key]?.toString() ?? '',
                                  (template.value as List)
                                      .map((line) => line.toString())
                                      .toList());
                            },
                            actionLabel: 'Save to routines',
                          ),
                      ],
                    ),
                  ));
                },
              ),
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
                          icon:
                              const Icon(Icons.bookmark_add_rounded, size: 18),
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

class _CustomSplitsTab extends StatelessWidget {
  const _CustomSplitsTab();

  Future<void> _openSplitBuilder(
    BuildContext context, {
    CustomSplitRecord? existingSplit,
  }) async {
    final appState = context.read<AppState>();
    final saved = await showModalBottomSheet<CustomSplitRecord>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CustomSplitBuilderSheet(
        exercises: appState.exercises,
        existingSplit: existingSplit,
      ),
    );

    if (saved == null || !context.mounted) return;
    await appState.saveCustomSplit(saved);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingSplit != null
                ? 'Updated custom split "${saved.name}"'
                : 'Saved custom split "${saved.name}"',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteSplit(
    BuildContext context,
    CustomSplitRecord split,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Custom Split?'),
        content: Text('Remove "${split.name}" from your custom weekly splits?'),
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
    await context.read<AppState>().deleteCustomSplit(split);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${split.name}"')),
      );
    }
  }

  void _startDayWorkout(
    BuildContext context,
    CustomSplitRecord split,
    CustomSplitDaySchedule day,
  ) {
    final focusSuffix =
        day.focusLabel.trim().isNotEmpty ? ' (${day.focusLabel.trim()})' : '';
    final dayPlan = WorkoutPlanRecord(
      localId: 'csplit-day-${split.localId}-${day.day.toLowerCase()}',
      name: '${split.name} — ${day.day}$focusSuffix',
      description: split.description,
      category: split.category,
      exercises: day.exercises,
      updatedAt: DateTime.now(),
    );
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => WorkoutSessionScreen(initialPlan: dayPlan),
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
                      '7-DAY WEEKLY SPLITS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Monday–Sunday schedule • Launch any training day',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openSplitBuilder(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Split'),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: state.customSplits.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      28,
                      28,
                      28,
                      28 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_month_rounded,
                            size: 48, color: muted),
                        const SizedBox(height: 12),
                        const Text(
                          'No custom weekly splits yet',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Design your Monday–Sunday training week with rest days, focus labels, and library exercises.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => _openSplitBuilder(context),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Build 7-Day Split'),
                          style: FilledButton.styleFrom(),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                      16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
                  itemCount: state.customSplits.length,
                  itemBuilder: (context, index) {
                    final split = state.customSplits[index];
                    return _CustomSplitCard(
                      split: split,
                      onEdit: () =>
                          _openSplitBuilder(context, existingSplit: split),
                      onDelete: () => _confirmDeleteSplit(context, split),
                      onStartDay: (day) =>
                          _startDayWorkout(context, split, day),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CustomSplitCard extends StatelessWidget {
  const _CustomSplitCard({
    required this.split,
    required this.onEdit,
    required this.onDelete,
    required this.onStartDay,
  });

  final CustomSplitRecord split;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<CustomSplitDaySchedule> onStartDay;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final innerBg = isDark ? GrindColors.darkSurface : GrindColors.lightBg;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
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
                              label: split.category, color: GrindColors.red),
                          _TagPill(
                            label: '${split.trainingDaysCount} Training Days',
                            color: GrindColors.emerald,
                          ),
                          _TagPill(
                            label: '${7 - split.trainingDaysCount} Rest',
                            color: GrindColors.blue,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        split.name,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      if (split.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          split.description,
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit Split',
                  onPressed: onEdit,
                  icon: Icon(Icons.edit_rounded, color: muted, size: 20),
                ),
                IconButton(
                  tooltip: 'Delete Split',
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline_rounded,
                      color: muted, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_view_week_rounded),
              label: const Text('Week calendar'),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ProgramScheduleScreen(
                  title: split.name,
                  sessions: [
                    for (final day in split.schedule)
                      (
                        weekday: _CustomSplitBuilderSheetState._weekdays
                                .indexOf(day.day) +
                            1,
                        name: day.isRestDay ? 'Rest day' : day.day,
                        detail: day.focusLabel,
                        exercises: day.isRestDay
                            ? []
                            : [
                                for (final exercise in day.exercises)
                                  exercise.name,
                              ],
                        onOpen: day.isRestDay || day.exercises.isEmpty
                            ? null
                            : () => onStartDay(day),
                        actionLabel: 'Open workout',
                      ),
                  ],
                ),
              )),
            ),
            ...split.schedule.map((day) {
              final hasExercises = !day.isRestDay && day.exercises.isNotEmpty;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: innerBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          day.day,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (day.isRestDay)
                          const _TagPill(
                              label: 'Rest Day', color: GrindColors.amber)
                        else if (day.focusLabel.trim().isNotEmpty)
                          Flexible(
                            child: Text(
                              '• ${day.focusLabel.trim()}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        const Spacer(),
                        if (!day.isRestDay)
                          Text(
                            '${day.exercises.length} ex',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: muted,
                            ),
                          ),
                      ],
                    ),
                    if (!day.isRestDay && day.exercises.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ...day.exercises.take(3).map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      e.name,
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${e.sets}×${e.reps}'
                                    '${e.weight > 0 ? ' • ${_formatWeight(e.weight)}kg' : ''}',
                                    style:
                                        TextStyle(fontSize: 11.5, color: muted),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      if (day.exercises.length > 3)
                        Text(
                          '+${day.exercises.length - 3} more exercises',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed:
                              hasExercises ? () => onStartDay(day) : null,
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text(
                            'Start Day Workout',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(96, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ] else if (!day.isRestDay) ...[
                      const SizedBox(height: 4),
                      Text(
                        'No exercises added yet — tap Edit to add movements.',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _CustomSplitBuilderSheet extends StatefulWidget {
  const _CustomSplitBuilderSheet({
    required this.exercises,
    this.existingSplit,
  });

  final List<ExerciseItem> exercises;
  final CustomSplitRecord? existingSplit;

  @override
  State<_CustomSplitBuilderSheet> createState() =>
      _CustomSplitBuilderSheetState();
}

class _CustomSplitBuilderSheetState extends State<_CustomSplitBuilderSheet> {
  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _categories = [
    'Hypertrophy',
    'Strength',
    'Powerlifting',
    'Cutting',
    'Bulking',
    'Full Body',
    'Athletic',
  ];

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  late final List<_DraftSplitDay> _days;
  String _category = 'Hypertrophy';
  int _selectedDayIndex = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSplit;
    if (existing != null) {
      _nameCtrl.text = existing.name;
      _descCtrl.text = existing.description;
      for (final c in _categories) {
        if (c.toLowerCase() == existing.category.toLowerCase()) {
          _category = c;
          break;
        }
      }
      _days = _weekdays.map((dayName) {
        CustomSplitDaySchedule? found;
        for (final s in existing.schedule) {
          if (s.day.toLowerCase() == dayName.toLowerCase()) {
            found = s;
            break;
          }
        }
        return _DraftSplitDay(
          day: dayName,
          isRestDay: found?.isRestDay ?? false,
          focusLabel: found?.focusLabel ?? '',
          exercises: (found?.exercises ?? const [])
              .map((e) => _DraftPlanExercise(
                    name: e.name,
                    muscle: e.muscle,
                    sets: e.sets,
                    reps: e.reps,
                    weight: e.weight,
                    rest: e.rest,
                  ))
              .toList(),
        );
      }).toList();
    } else {
      _days = _weekdays
          .map((d) => _DraftSplitDay(
                day: d,
                isRestDay: d == 'Sunday',
                focusLabel: d == 'Sunday' ? 'Recovery' : '',
                exercises: [],
              ))
          .toList();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    for (final d in _days) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _pickExercisesForDay(int dayIndex) async {
    final day = _days[dayIndex];
    final already = day.exercises.map((e) => e.name).toSet();
    final picked = await showModalBottomSheet<List<ExerciseItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MultiExercisePickerSheet(
        exercises: widget.exercises,
        alreadySelectedNames: already,
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      _error = null;
      for (final ex in picked) {
        final parsed = _parseSplitTarget(ex.sets);
        day.exercises.add(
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

  void _saveSplit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a name for your weekly split.');
      return;
    }
    final hasActiveExercises =
        _days.any((d) => !d.isRestDay && d.exercises.isNotEmpty);
    if (!hasActiveExercises) {
      setState(() => _error = 'Add exercises to at least one training day.');
      return;
    }

    final schedule = _days.map((d) {
      final items = d.isRestDay
          ? const <PlanExerciseItem>[]
          : d.exercises.map((e) {
              final sets =
                  (int.tryParse(e.setsCtrl.text.trim()) ?? 3).clamp(1, 20);
              final reps = e.repsCtrl.text.trim().isEmpty
                  ? '10'
                  : e.repsCtrl.text.trim();
              final weight = (double.tryParse(e.weightCtrl.text.trim()) ?? 0)
                  .clamp(0.0, 999.0);
              return PlanExerciseItem(
                name: e.name,
                sets: sets,
                reps: reps,
                weight: weight,
                rest: e.rest,
                muscle: e.muscle,
              );
            }).toList();
      return CustomSplitDaySchedule(
        day: d.day,
        isRestDay: d.isRestDay,
        focusLabel: d.focusCtrl.text.trim(),
        exercises: items,
      );
    }).toList();

    final split = CustomSplitRecord(
      localId: widget.existingSplit?.localId ??
          'csplit-${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      description: _descCtrl.text.trim(),
      category: _category,
      schedule: schedule,
      updatedAt: DateTime.now(),
    );

    Navigator.of(context).pop(split);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final card = isDark ? GrindColors.darkCard : GrindColors.lightBg;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final activeDay = _days[_selectedDayIndex];
    final isEditing = widget.existingSplit != null;

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.55,
      maxChildSize: 0.97,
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
                padding: const EdgeInsets.fromLTRB(20, 12, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isEditing ? 'EDIT 7-DAY SPLIT' : '7-DAY SPLIT BUILDER',
                        style: const TextStyle(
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
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Split Name *',
                        hintText: 'e.g. Lean Bulk 5-Day PPL/UL',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      key: ValueKey(_category),
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: _categories
                          .map(
                              (c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                        hintText:
                            'Goals, volume notes, or progression rules...',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'WEEKLY SCHEDULE (SELECT A DAY)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 54,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _days.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final d = _days[i];
                          final selected = i == _selectedDayIndex;
                          final statusColor = d.isRestDay
                              ? GrindColors.amber
                              : (d.exercises.isNotEmpty
                                  ? GrindColors.emerald
                                  : muted);
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _selectedDayIndex = i),
                            child: Container(
                              width: 68,
                              padding: const EdgeInsets.symmetric(
                                  vertical: 6, horizontal: 6),
                              decoration: BoxDecoration(
                                color: selected
                                    ? GrindColors.red.withValues(alpha: 0.16)
                                    : card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected ? GrindColors.red : border,
                                  width: selected ? 1.6 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    d.day.substring(0, 3),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      color: selected ? GrindColors.red : null,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    d.isRestDay
                                        ? 'Rest'
                                        : '${d.exercises.length} ex',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                activeDay.day.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Rest Day',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Switch(
                                value: activeDay.isRestDay,
                                activeTrackColor: GrindColors.amber,
                                onChanged: (val) =>
                                    setState(() => activeDay.isRestDay = val),
                              ),
                            ],
                          ),
                          if (activeDay.isRestDay) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color:
                                    GrindColors.amber.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Scheduled for active recovery, stretching & sleep.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ] else ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: activeDay.focusCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Day Focus Label',
                                hintText:
                                    'e.g. Push — Chest, Shoulders, Triceps',
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text(
                                  'EXERCISES (${activeDay.exercises.length})',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: muted,
                                  ),
                                ),
                                const Spacer(),
                                FilledButton.tonalIcon(
                                  onPressed: () =>
                                      _pickExercisesForDay(_selectedDayIndex),
                                  icon: const Icon(Icons.add_rounded, size: 17),
                                  label: const Text('Add Exercises'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        GrindColors.red.withValues(alpha: 0.16),
                                    foregroundColor:
                                        GrindColors.redTextOf(context),
                                    minimumSize: const Size(120, 48),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (activeDay.exercises.isEmpty)
                              Text(
                                'Tap "Add Exercises" to choose movements from the 170+ library.',
                                style: TextStyle(fontSize: 12.5, color: muted),
                              )
                            else
                              ...List.generate(activeDay.exercises.length, (i) {
                                final item = activeDay.exercises[i];
                                return _DraftExerciseEditorTile(
                                  item: item,
                                  cardColor: surface,
                                  borderColor: border,
                                  mutedColor: muted,
                                  onRemove: () {
                                    setState(() {
                                      final removed =
                                          activeDay.exercises.removeAt(i);
                                      removed.dispose();
                                    });
                                  },
                                );
                              }),
                          ],
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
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
                    onPressed: _saveSplit,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      isEditing ? 'Update 7-Day Split' : 'Save 7-Day Split',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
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

class _DraftSplitDay {
  _DraftSplitDay({
    required this.day,
    required this.isRestDay,
    required String focusLabel,
    required this.exercises,
  }) : focusCtrl = TextEditingController(text: focusLabel);

  final String day;
  bool isRestDay;
  final TextEditingController focusCtrl;
  final List<_DraftPlanExercise> exercises;

  void dispose() {
    focusCtrl.dispose();
    for (final e in exercises) {
      e.dispose();
    }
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
    this.rest = 60,
  })  : setsCtrl = TextEditingController(text: sets.toString()),
        repsCtrl = TextEditingController(text: reps),
        weightCtrl = TextEditingController(text: _formatWeight(weight));

  final String name;
  final String muscle;
  final int rest;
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
    muscle:
        matched?.muscleGroup ?? _inferMuscleFromName(rawName, fallbackMuscle),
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
  final normalized =
      target.endsWith('s') ? target.substring(0, target.length - 1) : target;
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
  if (lower.contains('bench') ||
      lower.contains('chest') ||
      lower.contains('fly')) {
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

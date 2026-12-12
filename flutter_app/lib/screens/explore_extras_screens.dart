import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/legends_data.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

// ============================================================================
// 1. LEGENDS & INFLUENCERS SCREEN
// ============================================================================

class LegendsScreen extends StatefulWidget {
  final void Function(WorkoutPlanRecord plan)? onPlanCloned;

  const LegendsScreen({super.key, this.onPlanCloned});

  @override
  State<LegendsScreen> createState() => _LegendsScreenState();
}

class _LegendsScreenState extends State<LegendsScreen> {
  static const List<String> _filters = [
    'All Champs',
    'Classic Legends',
    'Modern Influencers',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedFilter = 'All Champs';
  final Set<String> _cloningIds = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LegendProfile> _filteredLegends() {
    final q = _query.trim().toLowerCase();
    return kLegendsCatalog.where((legend) {
      if (_selectedFilter == 'Classic Legends' &&
          legend.category != 'Classic Legend') {
        return false;
      }
      if (_selectedFilter == 'Modern Influencers' &&
          legend.category != 'Modern Influencer') {
        return false;
      }
      if (q.isEmpty) return true;
      final inMoves =
          legend.signatureMoves.any((m) => m.toLowerCase().contains(q));
      final inExercises = legend.sampleWorkout.any(
        (e) =>
            e.name.toLowerCase().contains(q) ||
            e.muscle.toLowerCase().contains(q),
      );
      return legend.name.toLowerCase().contains(q) ||
          legend.titleTag.toLowerCase().contains(q) ||
          legend.achievement.toLowerCase().contains(q) ||
          legend.era.toLowerCase().contains(q) ||
          legend.quote.toLowerCase().contains(q) ||
          inMoves ||
          inExercises;
    }).toList();
  }

  Future<void> _cloneLegend(AppState state, LegendProfile legend) async {
    if (_cloningIds.contains(legend.id)) return;
    setState(() => _cloningIds.add(legend.id));
    try {
      final plan = await state.cloneLegendWorkoutToPlan(legend);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cloned "${plan.name}" to My Plans!'),
          duration: const Duration(seconds: 2),
        ),
      );
      widget.onPlanCloned?.call(plan);
    } finally {
      if (mounted) setState(() => _cloningIds.remove(legend.id));
    }
  }

  Color _borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkBorder
          : GrindColors.lightBorder;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkMuted
          : GrindColors.lightMuted;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final legends = _filteredLegends();

    final bodyContent = Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(bottom: BorderSide(color: _borderColor(context))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search legends, era, signature moves, lifts...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ..._filters.map((f) {
                      final selected = _selectedFilter == f;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: selected,
                          selectedColor: GrindColors.red,
                          backgroundColor: Theme.of(context).cardTheme.color,
                          side: BorderSide(
                            color: selected ? GrindColors.red : _borderColor(context),
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = f),
                        ),
                      );
                    }),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: GrindColors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${legends.length} Champs',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: GrindColors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: legends.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.military_tech_outlined,
                          size: 44,
                          color: _mutedColor(context),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No legends matched your search',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Try clearing the filter or searching another era or lift.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                  itemCount: legends.length,
                  itemBuilder: (context, index) =>
                      _buildLegendCard(context, state, legends[index]),
                ),
        ),
      ],
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            color: Theme.of(context).colorScheme.surface,
            alignment: Alignment.centerLeft,
            child: const Text(
              'Hall of legends',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
          ),
          Expanded(child: bodyContent),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Hall of legends')),
      body: GrindPageContainer(child: bodyContent),
    );
  }

  Widget _buildLegendCard(
    BuildContext context,
    AppState state,
    LegendProfile legend,
  ) {
    final isClassic = legend.category == 'Classic Legend';
    final catColor = isClassic ? GrindColors.amber : GrindColors.blue;
    final cloning = _cloningIds.contains(legend.id);
    final parts = legend.name.trim().split(RegExp(r'\s+'));
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts[1][0]}'.toUpperCase()
        : (parts.isNotEmpty && parts.first.isNotEmpty
            ? parts.first[0].toUpperCase()
            : 'L');

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(GrindColors.darkCardElevated, catColor, 0.12)!,
                  GrindColors.darkCard,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? catColor.withValues(alpha: 0.36) : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 23,
                  backgroundColor: catColor.withValues(alpha: 0.16),
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: catColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        legend.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        legend.titleTag,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _mutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _badgePill(
                  legend.category,
                  catColor,
                  icon: isClassic
                      ? Icons.workspace_premium_rounded
                      : Icons.bolt_rounded,
                ),
                _badgePill(
                  legend.era,
                  _mutedColor(context),
                  icon: Icons.history_rounded,
                ),
                _badgePill(
                  legend.achievement,
                  GrindColors.red,
                  icon: Icons.emoji_events_rounded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor(context)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 3.5,
                    height: 36,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: GrindColors.red,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '"${legend.quote}"',
                      style: const TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'SIGNATURE MOVES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
                color: _mutedColor(context),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: legend.signatureMoves.map((move) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: GrindColors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: GrindColors.red.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    move,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: GrindColors.red,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Text(
              'SAMPLE WORKOUT ROUTINE (${legend.sampleWorkout.length} EXERCISES)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
                color: _mutedColor(context),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderColor(context)),
              ),
              child: Column(
                children: legend.sampleWorkout.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final ex = entry.value;
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: idx == legend.sampleWorkout.length - 1 ? 0 : 7,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: GrindColors.red.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${idx + 1}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: GrindColors.red,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            ex.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${ex.sets} × ${ex.reps}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: GrindColors.emerald,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _mutedColor(context).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            ex.muscle,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: _mutedColor(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: cloning ? null : () => _cloneLegend(state, legend),
                icon: cloning
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.content_copy_rounded, size: 18),
                label: Text(
                  cloning ? 'Cloning Routine...' : 'Clone Routine to My Plans',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgePill(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. GLOBAL UNIFIED SEARCH SCREEN
// ============================================================================

class GlobalSearchScreen extends StatefulWidget {
  final void Function(ExerciseItem exercise)? onSelectExercise;
  final void Function(WorkoutSessionRecord workout)? onSelectWorkout;
  final VoidCallback? onOpenPlans;
  final VoidCallback? onOpenNutrition;
  final VoidCallback? onOpenLegends;

  const GlobalSearchScreen({
    super.key,
    this.onSelectExercise,
    this.onSelectWorkout,
    this.onOpenPlans,
    this.onOpenNutrition,
    this.onOpenLegends,
  });

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  static const List<String> _scopes = [
    'All',
    'Exercises',
    'Plans',
    'Splits',
    'Workouts',
    'Foods',
    'Legends',
  ];

  static const List<String> _quickQueries = [
    'Bench Press',
    'Squat',
    'Chicken',
    'Push/Pull/Legs',
    'Arnold',
    'Oats',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedScope = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkBorder
          : GrindColors.lightBorder;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkMuted
          : GrindColors.lightMuted;

  String _formatNumber(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final q = _query.trim().toLowerCase();

    final exMatches = state.exercises.where((e) {
      if (q.isEmpty) return _selectedScope == 'Exercises';
      return e.name.toLowerCase().contains(q) ||
          e.muscleGroup.toLowerCase().contains(q) ||
          e.equipment.toLowerCase().contains(q) ||
          e.type.toLowerCase().contains(q) ||
          e.difficulty.toLowerCase().contains(q);
    }).toList();

    final planMatches = state.plans.where((p) {
      if (q.isEmpty) return _selectedScope == 'Plans';
      return p.name.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.exercises.any((e) => e.name.toLowerCase().contains(q));
    }).toList();

    final proSplitMatches = state.splitsCatalog.where((s) {
      if (q.isEmpty) return _selectedScope == 'Splits';
      final name = (s['name'] ?? '').toString().toLowerCase();
      final desc = (s['description'] ?? '').toString().toLowerCase();
      final freq = (s['frequency'] ?? '').toString().toLowerCase();
      final diff = (s['difficulty'] ?? '').toString().toLowerCase();
      final cats = (s['category'] as List? ?? const [])
          .map((e) => e.toString().toLowerCase())
          .join(' ');
      return name.contains(q) ||
          desc.contains(q) ||
          freq.contains(q) ||
          diff.contains(q) ||
          cats.contains(q);
    }).toList();

    final customSplitMatches = state.customSplits.where((s) {
      if (q.isEmpty) return _selectedScope == 'Splits';
      return s.name.toLowerCase().contains(q) ||
          s.description.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q) ||
          s.schedule.any((d) =>
              d.focusLabel.toLowerCase().contains(q) ||
              d.exercises.any((e) => e.name.toLowerCase().contains(q)));
    }).toList();

    final workoutMatches = state.workouts.where((w) {
      if (q.isEmpty) return _selectedScope == 'Workouts';
      return w.title.toLowerCase().contains(q) ||
          w.category.toLowerCase().contains(q) ||
          w.muscle.toLowerCase().contains(q) ||
          w.notes.toLowerCase().contains(q) ||
          w.exercises.any((e) => e.exerciseName.toLowerCase().contains(q));
    }).toList();

    final foodMatches = state.foodCatalog.where((f) {
      if (q.isEmpty) return _selectedScope == 'Foods';
      return f.name.toLowerCase().contains(q) ||
          f.category.toLowerCase().contains(q) ||
          f.serving.toLowerCase().contains(q);
    }).toList();

    final legendMatches = kLegendsCatalog.where((l) {
      if (q.isEmpty) return _selectedScope == 'Legends';
      return l.name.toLowerCase().contains(q) ||
          l.titleTag.toLowerCase().contains(q) ||
          l.achievement.toLowerCase().contains(q) ||
          l.category.toLowerCase().contains(q) ||
          l.signatureMoves.any((m) => m.toLowerCase().contains(q)) ||
          l.sampleWorkout.any((e) => e.name.toLowerCase().contains(q));
    }).toList();

    final showExercises =
        (_selectedScope == 'All' || _selectedScope == 'Exercises') &&
            exMatches.isNotEmpty;
    final showPlans =
        (_selectedScope == 'All' || _selectedScope == 'Plans') &&
            planMatches.isNotEmpty;
    final showSplits =
        (_selectedScope == 'All' || _selectedScope == 'Splits') &&
            (proSplitMatches.isNotEmpty || customSplitMatches.isNotEmpty);
    final showWorkouts =
        (_selectedScope == 'All' || _selectedScope == 'Workouts') &&
            workoutMatches.isNotEmpty;
    final showFoods =
        (_selectedScope == 'All' || _selectedScope == 'Foods') &&
            foodMatches.isNotEmpty;
    final showLegends =
        (_selectedScope == 'All' || _selectedScope == 'Legends') &&
            legendMatches.isNotEmpty;

    final totalCount = (showExercises ? exMatches.length : 0) +
        (showPlans ? planMatches.length : 0) +
        (showSplits ? proSplitMatches.length + customSplitMatches.length : 0) +
        (showWorkouts ? workoutMatches.length : 0) +
        (showFoods ? foodMatches.length : 0) +
        (showLegends ? legendMatches.length : 0);

    final showDiscoveryOverview = q.isEmpty && _selectedScope == 'All';

    final bodyContent = Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(bottom: BorderSide(color: _borderColor(context))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _searchCtrl,
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search exercises, plans, splits, workouts, foods, legends...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _scopes.map((scope) {
                    final selected = _selectedScope == scope;
                    return Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: ChoiceChip(
                        label: Text(scope),
                        selected: selected,
                        selectedColor: GrindColors.red,
                        backgroundColor: Theme.of(context).cardTheme.color,
                        side: BorderSide(
                          color: selected ? GrindColors.red : _borderColor(context),
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                        onSelected: (_) => setState(() => _selectedScope = scope),
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (!showDiscoveryOverview) ...[
                const SizedBox(height: 8),
                Text(
                  '$totalCount result${totalCount == 1 ? '' : 's'} found',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _mutedColor(context),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: showDiscoveryOverview
              ? _buildDiscoveryHome(context, state)
              : totalCount == 0
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 46,
                              color: _mutedColor(context),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No matches for "${_query.trim()}"',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try another keyword or switch category filter above.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: _mutedColor(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                      children: [
                        if (showExercises)
                          _buildGroupSection(
                            context,
                            title: 'EXERCISES',
                            count: exMatches.length,
                            color: GrindColors.red,
                            children: (_selectedScope == 'Exercises'
                                    ? exMatches
                                    : exMatches.take(12))
                                .map((ex) {
                              return _resultTile(
                                context,
                                icon: Icons.fitness_center_rounded,
                                accent: GrindColors.red,
                                title: ex.name,
                                subtitle:
                                    '${ex.muscleGroup} • ${ex.equipment} • ${ex.difficulty}',
                                trailing: ex.sets,
                                onTap: () {
                                  final cb = widget.onSelectExercise;
                                  if (cb != null) {
                                    cb(ex);
                                  } else {
                                    _openExerciseDetailSheet(ex);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        if (showPlans)
                          _buildGroupSection(
                            context,
                            title: 'SAVED PLANS',
                            count: planMatches.length,
                            color: GrindColors.blue,
                            children: planMatches.map((plan) {
                              return _resultTile(
                                context,
                                icon: Icons.assignment_rounded,
                                accent: GrindColors.blue,
                                title: plan.name,
                                subtitle:
                                    '${plan.category} • ${plan.exercises.length} exercises',
                                trailing: plan.synced ? 'Synced' : 'Local',
                                onTap: () {
                                  final cb = widget.onOpenPlans;
                                  if (cb != null) {
                                    cb();
                                  } else {
                                    _openPlanPreviewSheet(state, plan);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        if (showSplits)
                          _buildGroupSection(
                            context,
                            title: 'PRO & CUSTOM SPLITS',
                            count: proSplitMatches.length +
                                customSplitMatches.length,
                            color: GrindColors.emerald,
                            children: [
                              ...customSplitMatches.map((cs) {
                                return _resultTile(
                                  context,
                                  icon: Icons.calendar_view_week_rounded,
                                  accent: GrindColors.emerald,
                                  title: cs.name,
                                  subtitle:
                                      'Custom Split • ${cs.category} • ${cs.trainingDaysCount} days/wk',
                                  trailing: 'CUSTOM',
                                  onTap: () {
                                    final cb = widget.onOpenPlans;
                                    if (cb != null) {
                                      cb();
                                    } else {
                                      _openCustomSplitSheet(cs);
                                    }
                                  },
                                );
                              }),
                              ...proSplitMatches.map((sp) {
                                final sName = (sp['name'] ?? 'Split').toString();
                                final freq = (sp['frequency'] ?? '').toString();
                                final diff = (sp['difficulty'] ?? '').toString();
                                return _resultTile(
                                  context,
                                  icon: Icons.auto_awesome_rounded,
                                  accent: GrindColors.emerald,
                                  title: sName,
                                  subtitle: '$freq • $diff',
                                  trailing: 'PRO',
                                  onTap: () {
                                    final cb = widget.onOpenPlans;
                                    if (cb != null) {
                                      cb();
                                    } else {
                                      _openProSplitSheet(sp);
                                    }
                                  },
                                );
                              }),
                            ],
                          ),
                        if (showWorkouts)
                          _buildGroupSection(
                            context,
                            title: 'LOGGED WORKOUTS',
                            count: workoutMatches.length,
                            color: GrindColors.amber,
                            children: (_selectedScope == 'Workouts'
                                    ? workoutMatches
                                    : workoutMatches.take(12))
                                .map((w) {
                              final d = w.completedAt.toLocal();
                              return _resultTile(
                                context,
                                icon: Icons.history_rounded,
                                accent: GrindColors.amber,
                                title: w.title,
                                subtitle:
                                    '${w.durationMinutes} min • ${_formatNumber(w.totalVolume)} kg • ${d.day}/${d.month}/${d.year}',
                                trailing: '${w.exercises.length} ex',
                                onTap: () {
                                  final cb = widget.onSelectWorkout;
                                  if (cb != null) {
                                    cb(w);
                                  } else {
                                    _openWorkoutDetailSheet(w);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        if (showFoods)
                          _buildGroupSection(
                            context,
                            title: 'FOOD CATALOG',
                            count: foodMatches.length,
                            color: GrindColors.emerald,
                            children: (_selectedScope == 'Foods'
                                    ? foodMatches
                                    : foodMatches.take(12))
                                .map((f) {
                              return _resultTile(
                                context,
                                icon: Icons.restaurant_rounded,
                                accent: GrindColors.emerald,
                                title: f.name,
                                subtitle:
                                    '${f.serving} • P ${_formatNumber(f.protein)}g • C ${_formatNumber(f.carbs)}g • F ${_formatNumber(f.fat)}g',
                                trailing: '${f.calories.round()} kcal',
                                onTap: () {
                                  final cb = widget.onOpenNutrition;
                                  if (cb != null) {
                                    cb();
                                  } else {
                                    _openFoodDetailSheet(state, f);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        if (showLegends)
                          _buildGroupSection(
                            context,
                            title: 'LEGENDS & CHAMPS',
                            count: legendMatches.length,
                            color: GrindColors.amber,
                            children: legendMatches.map((l) {
                              return _resultTile(
                                context,
                                icon: Icons.emoji_events_rounded,
                                accent: GrindColors.amber,
                                title: l.name,
                                subtitle: '${l.titleTag} • ${l.achievement}',
                                trailing: l.era,
                                onTap: () {
                                  final cb = widget.onOpenLegends;
                                  if (cb != null) {
                                    cb();
                                  } else {
                                    _openLegendSheet(state, l);
                                  }
                                },
                              );
                            }).toList(),
                          ),
                      ],
                    ),
        ),
      ],
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            color: Theme.of(context).colorScheme.surface,
            alignment: Alignment.centerLeft,
            child: const Text(
              'Search',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
          ),
          Expanded(child: bodyContent),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: GrindPageContainer(child: bodyContent),
    );
  }

  Widget _buildDiscoveryHome(BuildContext context, AppState state) {
    final items = <({
      String scope,
      String label,
      int count,
      IconData icon,
      Color color,
    })>[
      (
        scope: 'Exercises',
        label: 'Exercises',
        count: state.exercises.length,
        icon: Icons.fitness_center_rounded,
        color: GrindColors.red,
      ),
      (
        scope: 'Plans',
        label: 'Saved Plans',
        count: state.plans.length,
        icon: Icons.assignment_rounded,
        color: GrindColors.blue,
      ),
      (
        scope: 'Splits',
        label: 'Pro & Custom Splits',
        count: state.splitsCatalog.length + state.customSplits.length,
        icon: Icons.calendar_view_week_rounded,
        color: GrindColors.emerald,
      ),
      (
        scope: 'Workouts',
        label: 'Logged Workouts',
        count: state.workouts.length,
        icon: Icons.history_rounded,
        color: GrindColors.amber,
      ),
      (
        scope: 'Foods',
        label: 'Food Database',
        count: state.foodCatalog.length,
        icon: Icons.restaurant_rounded,
        color: GrindColors.emerald,
      ),
      (
        scope: 'Legends',
        label: 'Legends & Pros',
        count: kLegendsCatalog.length,
        icon: Icons.emoji_events_rounded,
        color: GrindColors.amber,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        const Text(
          'POPULAR SEARCHES',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickQueries.map((term) {
            return ActionChip(
              avatar: const Icon(Icons.bolt_rounded, size: 15, color: GrindColors.red),
              label: Text(term),
              backgroundColor: Theme.of(context).cardTheme.color,
              side: BorderSide(color: _borderColor(context)),
              labelStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              onPressed: () {
                _searchCtrl.text = term;
                setState(() => _query = term);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        const Text(
          'BROWSE ALL CATEGORIES',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.75,
          ),
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => setState(() => _selectedScope = item.scope),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(item.icon, size: 20, color: item.color),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: item.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${item.count}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: item.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        item.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildGroupSection(
    BuildContext context, {
    required String title,
    required int count,
    required Color color,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _resultTile(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required String trailing,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onTap: onTap,
        leading: CircleAvatar(
          radius: 19,
          backgroundColor: accent.withValues(alpha: 0.15),
          child: Icon(icon, size: 19, color: accent),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 12, color: _mutedColor(context)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            trailing,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ),
      ),
    );
  }

  void _openExerciseDetailSheet(ExerciseItem ex) {
    final weightCtrl = TextEditingController(text: '40');
    final repsCtrl = TextEditingController(text: '10');
    bool logging = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Consumer<AppState>(
              builder: (ctx, liveState, _) {
                final isFav = liveState.favorites.contains(ex.name);
                final inset = MediaQuery.of(ctx).viewInsets.bottom;
                return Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + inset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.82,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 42,
                              height: 4.5,
                              decoration: BoxDecoration(
                                color: Theme.of(ctx).brightness == Brightness.dark
                                    ? GrindColors.darkBorderBright
                                    : GrindColors.lightBorder,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ex.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => liveState.toggleFavorite(ex.name),
                                icon: Icon(
                                  isFav
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: isFav
                                      ? GrindColors.red
                                      : _mutedColor(ctx),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${ex.muscleGroup} • ${ex.equipment} • ${ex.difficulty} • ${ex.sets}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _mutedColor(ctx),
                            ),
                          ),
                          if (ex.formTips.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'FORM TIPS',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...ex.formTips.map(
                              (t) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• $t',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                          if (ex.commonMistakes.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            const Text(
                              'COMMON MISTAKES',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                                color: GrindColors.amber,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ...ex.commonMistakes.map(
                              (m) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• $m',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                          ],
                          if (ex.breathingTip.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Breathing: ${ex.breathingTip}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: _mutedColor(ctx),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          const Text(
                            'QUICK LOG SET',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: weightCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Weight (kg)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: repsCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Reps',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: GrindColors.red,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: logging
                                  ? null
                                  : () async {
                                      final w = double.tryParse(
                                            weightCtrl.text.trim(),
                                          ) ??
                                          0;
                                      final r = int.tryParse(
                                            repsCtrl.text.trim(),
                                          ) ??
                                          0;
                                      if (r <= 0) {
                                        _showSnack('Enter valid reps (> 0).');
                                        return;
                                      }
                                      setSheetState(() => logging = true);
                                      await liveState.quickLogExerciseSet(
                                        ex,
                                        w,
                                        r,
                                      );
                                      if (!ctx.mounted) return;
                                      Navigator.of(ctx).pop();
                                      _showSnack(
                                        'Logged ${ex.name} (${_formatNumber(w)}kg x $r)!',
                                      );
                                    },
                              icon: const Icon(Icons.add_task_rounded, size: 18),
                              label: const Text(
                                'Quick Log Exercise',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    ).whenComplete(() {
      weightCtrl.dispose();
      repsCtrl.dispose();
    });
  }

  void _openPlanPreviewSheet(AppState state, WorkoutPlanRecord plan) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  '${plan.category} • ${plan.exercises.length} exercises',
                  style: TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
                ),
                if (plan.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(plan.description, style: const TextStyle(fontSize: 13)),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: plan.exercises.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final ex = plan.exercises[idx];
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _borderColor(ctx)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                ex.name,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              '${ex.sets} × ${ex.reps}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: GrindColors.red,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      await state.duplicatePlan(plan);
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      _showSnack('Duplicated "${plan.name}"!');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text(
                      'Duplicate Plan',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openProSplitSheet(Map<String, dynamic> split) {
    final splitId = (split['id'] as num?)?.toInt() ?? 0;
    final name = (split['name'] ?? 'Pro Split').toString();
    final desc = (split['description'] ?? '').toString();
    final freq = (split['frequency'] ?? '').toString();
    final diff = (split['difficulty'] ?? '').toString();
    final sampleWorkouts = split['sampleWorkouts'] is Map
        ? Map<String, dynamic>.from(split['sampleWorkouts'] as Map)
        : <String, dynamic>{};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Consumer<AppState>(
          builder: (ctx, liveState, _) {
            final isFav = splitId > 0 && liveState.favoriteSplitIds.contains(splitId);
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.8,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (splitId > 0)
                            IconButton(
                              onPressed: () => liveState.toggleFavoriteSplit(splitId),
                              icon: Icon(
                                isFav
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                color: isFav
                                    ? GrindColors.amber
                                    : _mutedColor(ctx),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        '$freq • $diff',
                        style: TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
                      ),
                      if (desc.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(desc, style: const TextStyle(fontSize: 13.5)),
                      ],
                      if (sampleWorkouts.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ...sampleWorkouts.entries.map((entry) {
                          final items = (entry.value as List? ?? const [])
                              .map((e) => e.toString())
                              .toList();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.key,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: GrindColors.red,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                ...items.map(
                                  (line) => Text(
                                    '• $line',
                                    style: const TextStyle(fontSize: 13),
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
              ),
            );
          },
        );
      },
    );
  }

  void _openCustomSplitSheet(CustomSplitRecord split) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.78,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    split.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${split.category} • ${split.trainingDaysCount} active days',
                    style: TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
                  ),
                  const SizedBox(height: 12),
                  ...split.schedule.map((d) {
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderColor(ctx)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${d.day} ${d.isRestDay ? '(Rest Day)' : (d.focusLabel.isNotEmpty ? '• ${d.focusLabel}' : '')}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          if (!d.isRestDay && d.exercises.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            ...d.exercises.map(
                              (e) => Text(
                                '• ${e.name} (${e.sets} × ${e.reps})',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openWorkoutDetailSheet(WorkoutSessionRecord w) {
    final d = w.completedAt.toLocal();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.78,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${d.day}/${d.month}/${d.year} • ${w.durationMinutes} min • ${_formatNumber(w.totalVolume)} kg • ${w.calories} kcal',
                    style: TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
                  ),
                  const SizedBox(height: 12),
                  if (w.exercises.isEmpty)
                    const Text('No detailed exercise sets recorded.')
                  else
                    ...w.exercises.map((ex) {
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _borderColor(ctx)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex.exerciseName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: ex.sets.asMap().entries.map((entry) {
                                final s = entry.value;
                                return Chip(
                                  label: Text(
                                    'S${entry.key + 1}: ${_formatNumber(s.weight)}kg × ${s.reps}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openFoodDetailSheet(AppState state, FoodCatalogItem food) {
    String mealType = 'lunch';
    bool logging = false;
    const mealTypes = ['breakfast', 'lunch', 'dinner', 'snack'];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Serving: ${food.serving} • ${food.category}',
                    style: TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _macroStat('Calories', '${food.calories.round()} kcal', GrindColors.red),
                      _macroStat('Protein', '${_formatNumber(food.protein)}g', GrindColors.emerald),
                      _macroStat('Carbs', '${_formatNumber(food.carbs)}g', GrindColors.blue),
                      _macroStat('Fat', '${_formatNumber(food.fat)}g', GrindColors.amber),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    children: mealTypes.map((mt) {
                      final sel = mealType == mt;
                      return ChoiceChip(
                        label: Text(mt[0].toUpperCase() + mt.substring(1)),
                        selected: sel,
                        selectedColor: GrindColors.red,
                        onSelected: (_) => setSheetState(() => mealType = mt),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: sel
                              ? Colors.white
                              : Theme.of(ctx).colorScheme.onSurface,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: GrindColors.red,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: logging
                          ? null
                          : () async {
                              setSheetState(() => logging = true);
                              final now = DateTime.now();
                              await state.logMeal(
                                MealLogRecord(
                                  localId: 'meal-${now.millisecondsSinceEpoch}',
                                  name: food.name,
                                  calories: food.calories,
                                  protein: food.protein,
                                  carbs: food.carbs,
                                  fat: food.fat,
                                  mealType: mealType,
                                  consumedAt: now,
                                ),
                              );
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              _showSnack('Logged "${food.name}" ($mealType)!');
                            },
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text(
                        'Log Food to Today',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _macroStat(String label, String val, Color color) {
    return Column(
      children: [
        Text(
          val,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  void _openLegendSheet(AppState state, LegendProfile legend) {
    bool cloning = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.78,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        legend.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${legend.titleTag} • ${legend.achievement} (${legend.era})',
                        style: TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '"${legend.quote}"',
                        style: const TextStyle(fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 12),
                      ...legend.sampleWorkout.map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.name,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${e.sets} × ${e.reps}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: GrindColors.emerald,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: GrindColors.red,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: cloning
                              ? null
                              : () async {
                                  setSheetState(() => cloning = true);
                                  final plan = await state.cloneLegendWorkoutToPlan(
                                    legend,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  _showSnack('Cloned "${plan.name}" to My Plans!');
                                },
                          icon: const Icon(Icons.content_copy_rounded, size: 18),
                          label: const Text(
                            'Clone Routine to My Plans',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================================
// 3. CONTACT & SUPPORT SCREEN
// ============================================================================

class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key});

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  static const List<({String title, String body, IconData icon})> _faqItems = [
    (
      title: 'Offline SQLite Logging',
      body:
          'Every workout session, set, meal log, body metric, workout plan, and chat draft is saved immediately to your local SQLite database. You can train in basement gyms or airplane mode with zero lag.',
      icon: Icons.storage_rounded,
    ),
    (
      title: 'Auto Cloud Sync Queue',
      body:
          'When logged into a cloud account without internet, GRIND-X queues your changes locally (shown by the amber pending badge). As soon as connectivity returns—or when you tap Force Cloud Sync Now in Profile & Settings—queued items sync automatically.',
      icon: Icons.cloud_sync_rounded,
    ),
    (
      title: 'Live Gym Socket Chats',
      body:
          'Real-time Socket.IO powers #General, #PRs, #Nutrition, and #Form Check rooms with live athlete counts, typing indicators, and instant PR or Last Workout sharing. Offline messages stay cached and transmit once reconnected.',
      icon: Icons.forum_rounded,
    ),
    (
      title: 'Rest Timer & PR Detection',
      body:
          'Any completed weighted set (> 0 kg) automatically checks your Personal Record history and updates your PR trophy wall locally and in the cloud. Customize your default rest timer (45s, 60s, 90s, or 120s) under Profile & Settings.',
      icon: Icons.timer_rounded,
    ),
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _subjectCtrl = TextEditingController();
  final TextEditingController _messageCtrl = TextEditingController();

  bool _checkingHealth = true;
  bool? _backendOnline;
  DateTime? _lastCheckedAt;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppState>().currentUser;
    if (user != null) {
      _nameCtrl.text = user.name;
      _emailCtrl.text = user.email;
    }
    _checkHealth();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _subjectCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkHealth() async {
    setState(() => _checkingHealth = true);
    final ok = await ApiService.instance.checkHealth();
    if (!mounted) return;
    setState(() {
      _backendOnline = ok;
      _checkingHealth = false;
      _lastCheckedAt = DateTime.now();
    });
  }

  Future<void> _submitSupport(AppState state) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!state.isOnline) {
      _showSnack(
        'You are offline. Connect to the internet to submit a support message.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final ok = await ApiService.instance.submitSupportMessage(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        subject: _subjectCtrl.text.trim(),
        message: _messageCtrl.text.trim(),
      );
      if (!mounted) return;
      if (ok) {
        _subjectCtrl.clear();
        _messageCtrl.clear();
        FocusScope.of(context).unfocus();
        _showSnack('Support message sent! We will reply to your email soon.');
      } else {
        _showSnack('Support gateway returned an error. Please try again.');
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack('Could not send message: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  Color _borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkBorder
          : GrindColors.lightBorder;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkMuted
          : GrindColors.lightMuted;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;

    final listContent = GrindPageContainer(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          GrindLayout.gutter(context),
          12,
          GrindLayout.gutter(context),
          28,
        ),
        children: [
          _buildHealthStatusCard(context, state),
          const SizedBox(height: 14),
          _buildSupportFormCard(context, state),
          const SizedBox(height: 14),
          _buildFaqAccordionCard(context),
        ],
      ),
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            color: Theme.of(context).colorScheme.surface,
            alignment: Alignment.centerLeft,
            child: const Text(
              'Help and support',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
          ),
          Expanded(child: listContent),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Help and support')),
      body: listContent,
    );
  }

  Widget _buildHealthStatusCard(BuildContext context, AppState state) {
    final bool isOnline = _backendOnline == true;
    final Color statusColor = _checkingHealth
        ? GrindColors.blue
        : (isOnline ? GrindColors.emerald : GrindColors.amber);
    final String statusTitle = _checkingHealth
        ? 'Checking Render Backend...'
        : (isOnline
            ? 'Connected • Render Backend Online'
            : 'Offline Mode • Backend Unreachable');
    final checkedAt = _lastCheckedAt;
    final checkedText = checkedAt != null
        ? '${checkedAt.hour.toString().padLeft(2, '0')}:${checkedAt.minute.toString().padLeft(2, '0')}:${checkedAt.second.toString().padLeft(2, '0')}'
        : 'Pending';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(GrindColors.darkCardElevated, statusColor, 0.12)!,
                  GrindColors.darkCard,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? statusColor.withValues(alpha: 0.38) : GrindColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'BACKEND LIVE HEALTH STATUS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    side: BorderSide(color: _borderColor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _checkingHealth ? null : _checkHealth,
                  icon: _checkingHealth
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 15),
                  label: const Text(
                    'Refresh',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusColor.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          statusTitle,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Device: ${state.isOnline ? 'Online' : 'Offline'} • Socket: ${state.socketConnected ? 'Live' : 'Standby'} • Last check: $checkedText',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _mutedColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSupportFormCard(BuildContext context, AppState state) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CONSULTATION & SUPPORT',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Questions on splits, sync issues, or coaching? Drop us a message.',
                style: TextStyle(fontSize: 12.5, color: _mutedColor(context)),
              ),
              if (!state.isOnline) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GrindColors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: GrindColors.amber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 16,
                        color: GrindColors.amber,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'You are currently offline. Internet connection is required to send support requests.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: GrindColors.amber,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Your Name',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Reply Email',
                  prefixIcon: Icon(Icons.email_outlined, size: 19),
                ),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty || !text.contains('@') || !text.contains('.')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _subjectCtrl,
                decoration: const InputDecoration(
                  labelText: 'Subject',
                  hintText: 'Training inquiry, bug report, feature request...',
                  prefixIcon: Icon(Icons.subject_rounded, size: 19),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a subject' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _messageCtrl,
                minLines: 4,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  hintText: 'Describe how we can help...',
                  alignLabelWithHint: true,
                ),
                validator: (v) => (v == null || v.trim().length < 8)
                    ? 'Please enter at least 8 characters'
                    : null,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed:
                      _submitting ? null : () => _submitSupport(state),
                  icon: _submitting
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _submitting ? 'Sending...' : 'Send Support Message',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFaqAccordionCard(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'OFFLINE-FIRST ATHLETE QUICK GUIDE & FAQ',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            ..._faqItems.map((item) {
              return ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                shape: const Border(),
                collapsedShape: const Border(),
                iconColor: GrindColors.red,
                collapsedIconColor: _mutedColor(context),
                leading: Icon(item.icon, size: 20, color: GrindColors.red),
                title: Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                children: [
                  Text(
                    item.body,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: _mutedColor(context),
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

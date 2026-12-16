import 'dart:async';
import '../widgets/grind_photo.dart';
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'activity_history_screen.dart';
import 'chats_community_screen.dart' show ChatsCommunityScreen, openChatRoom;
import 'search_destinations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/legends_data.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/muscle_focus_diagram.dart';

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
        GrindMessage(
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
                            color: selected
                                ? GrindColors.red
                                : _borderColor(context),
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                          onSelected: GrindHaptics.choice(
                              () => setState(() => _selectedFilter = f)),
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
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Try clearing the filter or searching another era or lift.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13, color: _mutedColor(context)),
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
    final catColor = GrindColors.mutedOf(context);
    final cloning = _cloningIds.contains(legend.id);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LegendGallery(legend: legend),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: GrindColors.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${ex.sets} × ${ex.reps}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _mutedColor(context)
                                          .withValues(alpha: 0.12),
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
                            ],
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
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
              child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          )),
        ],
      ),
    );
  }
}

/// Portraits of one champion. Swipe sideways for more.
class _LegendGallery extends StatefulWidget {
  const _LegendGallery({required this.legend});

  final LegendProfile legend;

  @override
  State<_LegendGallery> createState() => _LegendGalleryState();
}

class _LegendGalleryState extends State<_LegendGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final photos = GrindPhoto.forLegend(widget.legend.id);
    return ClipRRect(
      borderRadius: BorderRadius.circular(GrindRadii.card),
      child: AspectRatio(
        aspectRatio: MediaQuery.sizeOf(context).width >= 600 ? 1.5 : 1.06,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              itemCount: photos.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (_, index) => GrindPhotoView(photos[index]),
            ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xE6000000)],
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The frame is fixed, so very large text stops growing here.
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.legend.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GrindText.pageTitle(context,
                                  color: Colors.white)),
                          Text(widget.legend.titleTag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GrindText.caption(context,
                                  color: const Color(0xFFE6E1DE))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ExcludeSemantics(
                      child: Row(
                        children: [
                          for (var i = 0; i < photos.length; i++)
                            AnimatedContainer(
                              duration: GrindLayout.motionDuration(
                                  context, const Duration(milliseconds: 180)),
                              width: i == _page ? 18 : 6,
                              height: 4,
                              margin: const EdgeInsetsDirectional.only(end: 5),
                              decoration: BoxDecoration(
                                color: i == _page
                                    ? GrindColors.red
                                    : const Color(0x80FFFFFF),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
  final ValueChanged<int>? onNavigateTab;

  const GlobalSearchScreen({
    super.key,
    this.onSelectExercise,
    this.onSelectWorkout,
    this.onOpenPlans,
    this.onOpenNutrition,
    this.onOpenLegends,
    this.onNavigateTab,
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
    'Community',
    'Pages',
    'Activity',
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
  Timer? _debounce;

  /// Last 10 searches for this account, newest first. Kept on this device.
  static const _recentKey = 'recentSearches';
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecent());
  }

  Future<void> _loadRecent() async {
    try {
      final saved =
          (await context.read<AppState>().loadFeatureData())[_recentKey];
      if (mounted && saved is List) {
        setState(() => _recent = [for (final item in saved) '$item']);
      }
    } catch (_) {}
  }

  Future<void> _saveRecent(List<String> next) async {
    setState(() => _recent = next);
    try {
      await context
          .read<AppState>()
          .updateFeatureData(_recentKey, (_) => next.isEmpty ? null : next);
    } catch (_) {}
  }

  void _remember() {
    final text = _searchCtrl.text.trim();
    if (text.length < 2) return;
    unawaited(_saveRecent([
      text,
      ..._recent.where((item) => item.toLowerCase() != text.toLowerCase()),
    ].take(10).toList()));
  }

  void _search(String text) {
    _debounce?.cancel();
    _searchCtrl.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
    setState(() => _query = text);
  }

  /// Title with the words being searched for picked out.
  Widget _highlighted(String text, TextStyle style) {
    final terms = _query
        .trim()
        .toLowerCase()
        .split(RegExp(r'[\s/–-]+'))
        .where((term) => term.isNotEmpty)
        .toList();
    if (terms.isEmpty) {
      return Text(text,
          style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    final lower = text.toLowerCase();
    final marked = List<bool>.filled(text.length, false);
    for (final term in terms) {
      var from = lower.indexOf(term);
      while (from >= 0) {
        for (var i = from; i < from + term.length && i < text.length; i++) {
          marked[i] = true;
        }
        from = lower.indexOf(term, from + term.length);
      }
    }
    final spans = <TextSpan>[];
    var start = 0;
    for (var i = 1; i <= text.length; i++) {
      if (i == text.length || marked[i] != marked[start]) {
        spans.add(TextSpan(
          text: text.substring(start, i),
          style: marked[start]
              ? TextStyle(
                  color: GrindColors.redTextOf(context),
                  backgroundColor: GrindColors.red.withValues(alpha: .12),
                  fontWeight: FontWeight.w900)
              : null,
        ));
        start = i;
      }
    }
    return Text.rich(TextSpan(style: style, children: spans),
        maxLines: 1, overflow: TextOverflow.ellipsis);
  }

  @override
  void dispose() {
    _debounce?.cancel();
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
      GrindMessage(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final q = _query.trim().toLowerCase();

    final terms =
        q.split(RegExp(r'[\s/–-]+')).where((term) => term.isNotEmpty).toList();
    bool matches(String value) {
      final text = value.toLowerCase();
      return terms.every(text.contains);
    }

    final pages = searchDestinations
        .where((destination) =>
            (q.isNotEmpty || _selectedScope == 'Pages') &&
            matches('${destination.title} ${destination.keywords}'))
        .toList();
    final allActivity =
        <({String title, String detail, DateTime date, HistoryArea area})>[
      for (final m in state.meals)
        (
          title: m.name,
          detail: '${m.mealType} · ${m.calories.round()} kcal',
          date: m.consumedAt,
          area: HistoryArea.meals
        ),
      for (final c in state.cardioSessions)
        (
          title: c.title.isEmpty ? c.activityType : c.title,
          detail: '${c.activityType} · ${c.durationMinutes} min ${c.notes}',
          date: c.completedAt,
          area: HistoryArea.cardio
        ),
      for (final p in state.personalRecords.values)
        (
          title: p.exerciseName,
          detail: 'Personal record · ${p.maxWeight} kg · ${p.maxReps} reps',
          date: p.achievedAt,
          area: HistoryArea.records
        ),
      for (final steps in state.dailySteps)
        if (DateTime.tryParse(steps.dateKey) case final DateTime date)
          (
            title: 'Daily steps',
            detail: '${steps.totalSteps} steps',
            date: date,
            area: HistoryArea.steps
          ),
      for (final metric in state.bodyMetrics)
        (
          title: 'Body weight',
          detail: '${metric.weight} kg ${metric.notes}',
          date: metric.date,
          area: HistoryArea.body
        ),
      for (final dateKey in state.streakCheckInDates)
        if (DateTime.tryParse(dateKey) case final DateTime date)
          (
            title: 'Training streak check-in',
            detail: 'Streak',
            date: date,
            area: HistoryArea.streak
          ),
    ];
    final activity = allActivity
        .where((entry) =>
            (q.isNotEmpty || _selectedScope == 'Activity') &&
            matches(
                '${entry.title} ${entry.detail} ${entry.date.toLocal().toIso8601String()} ${MaterialLocalizations.of(context).formatFullDate(entry.date.toLocal())}'))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final showPages = (_selectedScope == 'All' || _selectedScope == 'Pages') &&
        pages.isNotEmpty;
    final showActivity =
        (_selectedScope == 'All' || _selectedScope == 'Activity') &&
            activity.isNotEmpty;

    // Every term must appear somewhere in the record ("bench chest" works).
    bool hit(String scope, Iterable<Object?> fields) =>
        q.isEmpty ? _selectedScope == scope : matches(fields.join(' '));

    final exMatches = state.exercises
        .where((e) => hit('Exercises', [
              e.name,
              e.muscleGroup,
              e.equipment,
              e.type,
              e.difficulty,
            ]))
        .toList();

    final planMatches = state.plans
        .where((p) => hit('Plans', [
              p.name,
              p.description,
              p.category,
              ...p.exercises.map((e) => e.name),
            ]))
        .toList();

    final proSplitMatches = state.splitsCatalog
        .where((s) => hit('Splits', [
              s['name'],
              s['description'],
              s['frequency'],
              s['difficulty'],
              ...(s['category'] as List? ?? const []),
            ]))
        .toList();

    final customSplitMatches = state.customSplits
        .where((s) => hit('Splits', [
              s.name,
              s.description,
              s.category,
              for (final d in s.schedule) ...[
                d.focusLabel,
                ...d.exercises.map((e) => e.name),
              ],
            ]))
        .toList();

    final workoutMatches = state.workouts.where((w) {
      final d = w.completedAt.toLocal();
      return hit('Workouts', [
        w.title,
        w.category,
        w.muscle,
        w.notes,
        '${d.day}/${d.month}/${d.year}',
        MaterialLocalizations.of(context).formatFullDate(d),
        ...w.exercises.map((e) => e.exerciseName),
      ]);
    }).toList();

    final foodMatches = state.foodCatalog
        .where((f) => hit('Foods', [f.name, f.category, f.serving]))
        .toList();

    final legendMatches = kLegendsCatalog
        .where((l) => hit('Legends', [
              l.name,
              l.titleTag,
              l.achievement,
              l.category,
              ...l.signatureMoves,
              ...l.sampleWorkout.map((e) => e.name),
            ]))
        .toList();

    final postMatches = state.communityPosts
        .where((p) => hit('Community', [
              p.authorName,
              p.category,
              p.content,
              ...p.comments.map((c) => c.content),
            ]))
        .toList();

    final roomMatches = state.chatRooms
        .where((r) => hit('Community', [r.name, r.description]))
        .toList();

    final showExercises =
        (_selectedScope == 'All' || _selectedScope == 'Exercises') &&
            exMatches.isNotEmpty;
    final showPlans = (_selectedScope == 'All' || _selectedScope == 'Plans') &&
        planMatches.isNotEmpty;
    final showSplits =
        (_selectedScope == 'All' || _selectedScope == 'Splits') &&
            (proSplitMatches.isNotEmpty || customSplitMatches.isNotEmpty);
    final showWorkouts =
        (_selectedScope == 'All' || _selectedScope == 'Workouts') &&
            workoutMatches.isNotEmpty;
    final showFoods = (_selectedScope == 'All' || _selectedScope == 'Foods') &&
        foodMatches.isNotEmpty;
    final showLegends =
        (_selectedScope == 'All' || _selectedScope == 'Legends') &&
            legendMatches.isNotEmpty;
    final showCommunity =
        (_selectedScope == 'All' || _selectedScope == 'Community') &&
            (postMatches.isNotEmpty || roomMatches.isNotEmpty);

    final totalCount = (showPages ? pages.length : 0) +
        (showActivity ? activity.length : 0) +
        (showExercises ? exMatches.length : 0) +
        (showPlans ? planMatches.length : 0) +
        (showSplits ? proSplitMatches.length + customSplitMatches.length : 0) +
        (showWorkouts ? workoutMatches.length : 0) +
        (showFoods ? foodMatches.length : 0) +
        (showLegends ? legendMatches.length : 0) +
        (showCommunity ? postMatches.length + roomMatches.length : 0);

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
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _remember(),
                // Wait for a short pause in typing before searching.
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 180), () {
                    if (mounted) setState(() => _query = v);
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search GrindX',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => _search(''),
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
                          color: selected
                              ? GrindColors.red
                              : _borderColor(context),
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                        onSelected: GrindHaptics.choice(
                            () => setState(() => _selectedScope = scope)),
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
                        if (showPages)
                          _buildGroupSection(
                            context,
                            title: 'PAGES',
                            count: pages.length,
                            color: GrindColors.red,
                            children: [
                              for (final destination in pages)
                                _resultTile(context,
                                    icon: Icons.arrow_outward_rounded,
                                    accent: GrindColors.red,
                                    title: destination.title,
                                    subtitle: 'Go to page',
                                    trailing: '', onTap: () {
                                  final tab = destination.tab;
                                  if (tab != null &&
                                      widget.onNavigateTab != null) {
                                    Navigator.of(context).pop();
                                    widget.onNavigateTab!(tab);
                                  } else {
                                    Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                            builder: (_) => destination.page));
                                  }
                                }),
                            ],
                          ),
                        if (showActivity)
                          _buildGroupSection(
                            context,
                            title: 'ACTIVITY',
                            count: activity.length,
                            color: GrindColors.neutralMark,
                            children: [
                              for (final entry in activity)
                                _resultTile(context,
                                    icon: entry.area.icon,
                                    accent: GrindColors.neutralMark,
                                    title: entry.title,
                                    subtitle: entry.detail,
                                    trailing: MaterialLocalizations.of(context)
                                        .formatShortMonthDay(
                                            entry.date.toLocal()),
                                    onTap: () => Navigator.of(context)
                                            .push(MaterialPageRoute<void>(
                                          builder: (_) => ActivityHistoryScreen(
                                              initialArea: entry.area,
                                              initialDate: entry.date),
                                        ))),
                            ],
                          ),
                        if (showExercises)
                          _buildGroupSection(
                            context,
                            title: 'EXERCISES',
                            count: exMatches.length,
                            color: GrindColors.red,
                            children: (_selectedScope == 'Exercises'
                                    ? exMatches
                                    : exMatches)
                                .map((ex) {
                              return _resultTile(
                                context,
                                icon: Icons.fitness_center_rounded,
                                accent: GrindColors.red,
                                thumbnail:
                                    ExerciseMuscleThumbnail(exercise: ex),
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
                            color: GrindColors.neutralMark,
                            children: planMatches.map((plan) {
                              return _resultTile(
                                context,
                                icon: Icons.assignment_rounded,
                                accent: GrindColors.neutralMark,
                                title: plan.name,
                                subtitle:
                                    '${plan.category} • ${plan.exercises.length} exercises',
                                trailing: '',
                                onTap: () {
                                  _openPlanPreviewSheet(state, plan);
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
                            color: GrindColors.neutralMark,
                            children: [
                              ...customSplitMatches.map((cs) {
                                return _resultTile(
                                  context,
                                  icon: Icons.calendar_view_week_rounded,
                                  accent: GrindColors.neutralMark,
                                  title: cs.name,
                                  subtitle:
                                      'Custom Split • ${cs.category} • ${cs.trainingDaysCount} days/wk',
                                  trailing: 'CUSTOM',
                                  onTap: () {
                                    _openCustomSplitSheet(cs);
                                  },
                                );
                              }),
                              ...proSplitMatches.map((sp) {
                                final sName =
                                    (sp['name'] ?? 'Split').toString();
                                final freq = (sp['frequency'] ?? '').toString();
                                final diff =
                                    (sp['difficulty'] ?? '').toString();
                                return _resultTile(
                                  context,
                                  icon: Icons.auto_awesome_rounded,
                                  accent: GrindColors.neutralMark,
                                  title: sName,
                                  subtitle: '$freq • $diff',
                                  trailing: 'PRO',
                                  onTap: () {
                                    _openProSplitSheet(sp);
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
                            color: GrindColors.neutralMark,
                            children: (_selectedScope == 'Workouts'
                                    ? workoutMatches
                                    : workoutMatches)
                                .map((w) {
                              final d = w.completedAt.toLocal();
                              return _resultTile(
                                context,
                                icon: Icons.history_rounded,
                                accent: GrindColors.neutralMark,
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
                            color: GrindColors.neutralMark,
                            children: (_selectedScope == 'Foods'
                                    ? foodMatches
                                    : foodMatches)
                                .map((f) {
                              return _resultTile(
                                context,
                                icon: Icons.restaurant_rounded,
                                accent: GrindColors.neutralMark,
                                title: f.name,
                                subtitle:
                                    '${f.serving} • P ${_formatNumber(f.protein)}g • C ${_formatNumber(f.carbs)}g • F ${_formatNumber(f.fat)}g',
                                trailing: '${f.calories.round()} kcal',
                                onTap: () {
                                  _openFoodDetailSheet(state, f);
                                },
                              );
                            }).toList(),
                          ),
                        if (showLegends)
                          _buildGroupSection(
                            context,
                            title: 'LEGENDS & CHAMPS',
                            count: legendMatches.length,
                            color: GrindColors.neutralMark,
                            children: legendMatches.map((l) {
                              return _resultTile(
                                context,
                                icon: Icons.emoji_events_rounded,
                                accent: GrindColors.neutralMark,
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
                        if (showCommunity)
                          _buildGroupSection(
                            context,
                            title: 'CHATS & COMMUNITY',
                            count: postMatches.length + roomMatches.length,
                            color: GrindColors.neutralMark,
                            children: [
                              for (final room in roomMatches)
                                _resultTile(
                                  context,
                                  icon: room.id.startsWith('dm:')
                                      ? Icons.person_outline_rounded
                                      : Icons.forum_outlined,
                                  accent: GrindColors.neutralMark,
                                  title: room.name,
                                  subtitle: room.description,
                                  trailing: '',
                                  onTap: () => openChatRoom(context, room),
                                ),
                              for (final post in postMatches)
                                _resultTile(
                                  context,
                                  icon: Icons.article_outlined,
                                  accent: GrindColors.neutralMark,
                                  title: post.authorName,
                                  subtitle: post.content,
                                  trailing: MaterialLocalizations.of(context)
                                      .formatShortMonthDay(
                                          post.createdAt.toLocal()),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const ChatsCommunityScreen(),
                                    ),
                                  ),
                                ),
                            ],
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
        color: GrindColors.neutralMark,
      ),
      (
        scope: 'Splits',
        label: 'Pro & Custom Splits',
        count: state.splitsCatalog.length + state.customSplits.length,
        icon: Icons.calendar_view_week_rounded,
        color: GrindColors.neutralMark,
      ),
      (
        scope: 'Workouts',
        label: 'Logged Workouts',
        count: state.workouts.length,
        icon: Icons.history_rounded,
        color: GrindColors.neutralMark,
      ),
      (
        scope: 'Foods',
        label: 'Food Database',
        count: state.foodCatalog.length,
        icon: Icons.restaurant_rounded,
        color: GrindColors.neutralMark,
      ),
      (
        scope: 'Legends',
        label: 'Legends & Pros',
        count: kLegendsCatalog.length,
        icon: Icons.emoji_events_rounded,
        color: GrindColors.neutralMark,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        if (_recent.isNotEmpty) ...[
          Row(children: [
            const Expanded(
              child: Text(
                'RECENT SEARCHES',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                GrindHaptics.selection();
                unawaited(_saveRecent(const []));
              },
              child: const Text('Clear all'),
            ),
          ]),
          for (final term in _recent)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_rounded),
              title: Text(term, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => _search(term),
              trailing: IconButton(
                tooltip: 'Remove $term from recent searches',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () => unawaited(_saveRecent(
                    _recent.where((item) => item != term).toList())),
              ),
            ),
          const SizedBox(height: 14),
        ],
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
              avatar: const Icon(Icons.bolt_rounded,
                  size: 15, color: GrindColors.red),
              label: Text(term),
              backgroundColor: Theme.of(context).cardTheme.color,
              side: BorderSide(color: _borderColor(context)),
              labelStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              onPressed: () => _search(term),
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
                onTap: () => GrindHaptics.select(_selectedScope, item.scope,
                    (next) => setState(() => _selectedScope = next)),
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
    Widget? thumbnail,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onTap: () {
          _remember();
          onTap();
        },
        minVerticalPadding: thumbnail == null ? null : 8,
        leading: thumbnail ??
            CircleAvatar(
              radius: 19,
              backgroundColor: accent.withValues(alpha: 0.15),
              child: Icon(icon, size: 19, color: accent),
            ),
        title: _highlighted(
          title,
          const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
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

    showGlassSheet<void>(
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
                                color:
                                    Theme.of(ctx).brightness == Brightness.dark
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
                                onPressed: () {
                                  GrindHaptics.selection();
                                  liveState.toggleFavorite(ex.name);
                                },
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
                              icon:
                                  const Icon(Icons.add_task_rounded, size: 18),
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
    showGlassSheet<void>(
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
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900),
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
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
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

    showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Consumer<AppState>(
          builder: (ctx, liveState, _) {
            final isFav =
                splitId > 0 && liveState.favoriteSplitIds.contains(splitId);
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
                              onPressed: () {
                                GrindHaptics.selection();
                                liveState.toggleFavoriteSplit(splitId);
                              },
                              icon: Icon(
                                isFav
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                color: isFav
                                    ? GrindColors.neutralMark
                                    : _mutedColor(ctx),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        '$freq • $diff',
                        style:
                            TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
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
    showGlassSheet<void>(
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
    showGlassSheet<void>(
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

    showGlassSheet<void>(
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
                      _macroStat('Calories', '${food.calories.round()} kcal',
                          GrindColors.red),
                      _macroStat('Protein', '${_formatNumber(food.protein)}g',
                          GrindColors.neutralMark),
                      _macroStat('Carbs', '${_formatNumber(food.carbs)}g',
                          GrindColors.neutralMark),
                      _macroStat('Fat', '${_formatNumber(food.fat)}g',
                          GrindColors.neutralMark),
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
                        onSelected: GrindHaptics.choice(
                            () => setSheetState(() => mealType = mt)),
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
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          size: 18),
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
    showGlassSheet<void>(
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
                        style:
                            TextStyle(fontSize: 12.5, color: _mutedColor(ctx)),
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
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${e.sets} × ${e.reps}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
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
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: cloning
                              ? null
                              : () async {
                                  setSheetState(() => cloning = true);
                                  final plan =
                                      await state.cloneLegendWorkoutToPlan(
                                    legend,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  _showSnack(
                                      'Cloned "${plan.name}" to My Plans!');
                                },
                          icon:
                              const Icon(Icons.content_copy_rounded, size: 18),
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
      title: 'Messages and community',
      body:
          'Open Users to message another athlete. Messages expire after 14 days. Use Feed to publish a community update.',
      icon: Icons.forum_rounded,
    ),
    (
      title: 'Rest Timer & PR Detection',
      body:
          'Any completed weighted set (> 0 kg) automatically checks your Personal Record history and updates your PR trophy wall. Customize your default rest timer (45s, 60s, 90s, or 120s) under Profile & Settings.',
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
      _showSnack(
          'Could not send message: ${e.toString().replaceFirst('Exception: ', '')}');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      GrindMessage(content: Text(msg), duration: const Duration(seconds: 2)),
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
    final statusColor = GrindColors.mutedOf(context);
    final String statusTitle = _checkingHealth
        ? 'Checking connection...'
        : (isOnline ? 'Connected' : 'Offline');
    final checkedAt = _lastCheckedAt;
    final checkedText = checkedAt != null
        ? '${checkedAt.hour.toString().padLeft(2, '0')}:${checkedAt.minute.toString().padLeft(2, '0')}:${checkedAt.second.toString().padLeft(2, '0')}'
        : 'Pending';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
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
              children: [
                const Expanded(
                  child: Text(
                    'CONNECTION STATUS',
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
                'Questions on splits, the app, or coaching? Drop us a message.',
                style: TextStyle(fontSize: 12.5, color: _mutedColor(context)),
              ),
              if (!state.isOnline) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: GrindColors.neutralMark.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 16,
                        color: GrindColors.neutralMark,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'You are currently offline. Internet connection is required to send support requests.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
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
                  if (text.isEmpty ||
                      !text.contains('@') ||
                      !text.contains('.')) {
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
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _submitting ? null : () => _submitSupport(state),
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
              'ATHLETE QUICK GUIDE & FAQ',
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

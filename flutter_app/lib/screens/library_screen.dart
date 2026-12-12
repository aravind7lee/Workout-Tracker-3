import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'workout_session_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  static const List<String> _muscleOptions = [
    'All',
    'Chest',
    'Back',
    'Legs',
    'Shoulders',
    'Arms',
    'Abs / Core',
  ];

  static const List<String> _equipmentOptions = [
    'All',
    'Barbell',
    'Dumbbell',
    'Cable',
    'Machine',
    'Bodyweight',
  ];

  static const List<String> _mechanicOptions = [
    'all',
    'compound',
    'isolation',
  ];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedMuscle = 'All';
  String _selectedEquipment = 'All';
  String _selectedMechanic = 'all';
  bool _favoritesOnly = false;
  bool _hasPrOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _selectedMuscle != 'All' ||
      _selectedEquipment != 'All' ||
      _selectedMechanic != 'all' ||
      _favoritesOnly ||
      _hasPrOnly;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedMuscle = 'All';
      _selectedEquipment = 'All';
      _selectedMechanic = 'all';
      _favoritesOnly = false;
      _hasPrOnly = false;
    });
  }

  bool _matchesMuscle(ExerciseItem ex) {
    if (_selectedMuscle == 'All') return true;
    if (_selectedMuscle == 'Abs / Core') {
      final key = ex.muscleKey.toLowerCase();
      final grp = ex.muscleGroup.toLowerCase();
      return key == 'abs' || grp.contains('ab') || grp.contains('core');
    }
    return ex.muscleGroup.toLowerCase() == _selectedMuscle.toLowerCase();
  }

  List<ExerciseItem> _filteredExercises(AppState state) {
    final q = _searchQuery.trim().toLowerCase();
    return state.exercises.where((ex) {
      if (!_matchesMuscle(ex)) return false;
      if (_selectedEquipment != 'All' &&
          ex.equipment.toLowerCase() != _selectedEquipment.toLowerCase()) {
        return false;
      }
      if (_selectedMechanic != 'all' &&
          ex.type.toLowerCase() != _selectedMechanic) {
        return false;
      }
      if (_favoritesOnly && !state.favorites.contains(ex.name)) return false;
      if (_hasPrOnly && !state.personalRecords.containsKey(ex.name)) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack =
            '${ex.name} ${ex.muscleGroup} ${ex.equipment} ${ex.type} ${ex.difficulty}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  void _openDetails(BuildContext context, ExerciseItem ex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExerciseDetailScreen(exercise: ex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final filtered = _filteredExercises(state);
    final hasParentScaffold = Scaffold.maybeOf(context) != null;
    final isImperial = state.settings.units == 'imperial';
    final isTablet = GrindLayout.isTablet(context);
    final gutter = GrindLayout.gutter(context);

    Widget buildCard(ExerciseItem ex) {
      final isFav = state.favorites.contains(ex.name);
      final pr = state.personalRecords[ex.name];
      return _ExerciseCard(
        exercise: ex,
        isFavorite: isFav,
        personalRecord: pr,
        isImperial: isImperial,
        onToggleFavorite: () => context.read<AppState>().toggleFavorite(ex.name),
        onOpenDetails: () => _openDetails(context, ex),
        onAddToPlan: () => _openAddToPlanSheet(context, ex),
        onWatchVideo: () => _launchExerciseVideo(context, ex),
        onQuickLog: () => _openQuickLogSetDialog(context, ex),
      );
    }

    final bodyContent = GrindPageContainer(
      child: Column(
        children: [
        if (hasParentScaffold)
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 4),
            child: Row(
              children: [
                Semantics(
                  header: true,
                  child: const Text(
                    'EXERCISE LIBRARY',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                const Spacer(),
                if (_hasActiveFilters)
                  TextButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                    label: const Text('Reset'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: GrindColors.redTextOf(context),
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText:
                  'Search ${state.exercises.length} exercises, muscles, gear...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
            ),
          ),
        ),
        _HorizontalFilterBar(
          items: _muscleOptions,
          selected: _selectedMuscle,
          onSelected: (val) => setState(() => _selectedMuscle = val),
        ),
        const SizedBox(height: 6),
        _HorizontalFilterBar(
          items: _equipmentOptions,
          selected: _selectedEquipment,
          onSelected: (val) => setState(() => _selectedEquipment = val),
          accentColor: GrindColors.blue,
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Row(
            children: [
              ..._mechanicOptions.map((mech) {
                final selected = _selectedMechanic == mech;
                final label = mech == 'all'
                    ? 'All Mechanics'
                    : '${mech[0].toUpperCase()}${mech.substring(1)}';
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedMechanic = mech),
                  ),
                );
              }),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  avatar: Icon(
                    _favoritesOnly
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 17,
                    color: _favoritesOnly ? GrindColors.amberTextOf(context) : muted,
                  ),
                  label: Text('Favorites (${state.favorites.length})'),
                  selected: _favoritesOnly,
                  selectedColor: GrindColors.amber.withValues(alpha: 0.18),
                  onSelected: (val) => setState(() => _favoritesOnly = val),
                ),
              ),
              FilterChip(
                avatar: Icon(
                  Icons.emoji_events_rounded,
                  size: 16,
                  color: _hasPrOnly ? GrindColors.emeraldTextOf(context) : muted,
                ),
                label: Text('Has PR (${state.personalRecords.length})'),
                selected: _hasPrOnly,
                selectedColor: GrindColors.emerald.withValues(alpha: 0.18),
                onSelected: (val) => setState(() => _hasPrOnly = val),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Showing ${filtered.length} of ${state.exercises.length} exercises',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_hasActiveFilters)
                TextButton(
                  onPressed: _clearFilters,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: GrindColors.redTextOf(context),
                  ),
                  child: const Text(
                    'Clear all',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _EmptyLibraryState(
                  hasFilters: _hasActiveFilters,
                  onReset: _clearFilters,
                )
              : isTablet
                  ? ListView.builder(
                      padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 24),
                      itemCount: (filtered.length / 2).ceil(),
                      itemBuilder: (_, rowIdx) {
                        final left = filtered[rowIdx * 2];
                        final rightIdx = rowIdx * 2 + 1;
                        final right =
                            rightIdx < filtered.length ? filtered[rightIdx] : null;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: buildCard(left)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: right != null
                                  ? buildCard(right)
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        );
                      },
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, index) => buildCard(filtered[index]),
                    ),
        ),
      ],
      ),
    );

    if (hasParentScaffold) {
      return bodyContent;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('EXERCISE LIBRARY'),
        actions: [
          if (_hasActiveFilters)
            TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
              label: const Text('Reset'),
            ),
        ],
      ),
      body: bodyContent,
    );
  }
}

class ExerciseDetailScreen extends StatefulWidget {
  const ExerciseDetailScreen({super.key, required this.exercise});

  final ExerciseItem exercise;

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  final TextEditingController _commentCtrl = TextEditingController();
  int _selectedRating = 5;
  bool _submittingReview = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppState>().loadExerciseReviews(widget.exercise.id);
      }
    });
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitReview(AppState state) async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write a brief form cue or review comment first.')),
      );
      return;
    }
    setState(() => _submittingReview = true);
    try {
      await state.submitExerciseReview(widget.exercise.id, _selectedRating, text);
      if (!mounted) return;
      _commentCtrl.clear();
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.isCloudUser && state.isOnline
                ? 'Review published!'
                : 'Review saved offline & queued for sync!',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _submittingReview = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ex = widget.exercise;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final cardBg = isDark ? GrindColors.darkCard : GrindColors.lightBg;
    final isFav = state.favorites.contains(ex.name);
    final pr = state.personalRecords[ex.name];
    final prevHint = state.previousPerformanceHint(ex.name);
    final history = state.exerciseHistoryFor(ex.name);
    final reviews = state.reviewsForExercise(ex.id);
    final avgRating = reviews.isEmpty
        ? 0.0
        : reviews.fold<int>(0, (s, r) => s + r.rating) / reviews.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EXERCISE DETAILS'),
        actions: [
          IconButton(
            tooltip: isFav ? 'Remove from favorites' : 'Add to favorites',
            onPressed: () => state.toggleFavorite(ex.name),
            icon: Icon(
              isFav ? Icons.star_rounded : Icons.star_outline_rounded,
              color: isFav ? GrindColors.amber : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
              gradient: isDark
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(GrindColors.darkCardElevated, _muscleAccent(ex.muscleGroup), 0.12)!,
                        GrindColors.darkCard,
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? _muscleAccent(ex.muscleGroup).withValues(alpha: 0.40) : border,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _BadgePill(
                        label: ex.muscleGroup,
                        color: _muscleAccent(ex.muscleGroup),
                      ),
                      _BadgePill(
                        label: ex.equipment,
                        color: GrindColors.blue,
                      ),
                      _BadgePill(
                        label: _capitalize(ex.type),
                        color: muted,
                        neutral: true,
                      ),
                      _BadgePill(
                        label: _capitalize(ex.difficulty),
                        color: GrindColors.amber,
                      ),
                      _BadgePill(
                        label: 'Target ${ex.sets}',
                        color: GrindColors.emerald,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ex.name,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  if (pr != null || prevHint != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (pr != null)
                          _BadgePill(
                            label: 'PR ${_formatWeight(pr.maxWeight)} kg × ${pr.maxReps}',
                            color: GrindColors.emerald,
                          ),
                        if (prevHint != null)
                          _BadgePill(
                            label: prevHint,
                            color: GrindColors.blue,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<bool>(
                          builder: (_) => WorkoutSessionScreen(initialExercise: ex),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      'Start Workout with Exercise',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openAddToPlanSheet(context, ex),
                          icon: const Icon(Icons.playlist_add_rounded, size: 17),
                          label: const Text('+ Plan', overflow: TextOverflow.ellipsis),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _launchExerciseVideo(context, ex),
                          icon: const Icon(
                            Icons.play_circle_outline_rounded,
                            size: 17,
                            color: GrindColors.red,
                          ),
                          label: const Text('Video', overflow: TextOverflow.ellipsis),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openQuickLogSetDialog(context, ex),
                          icon: const Icon(Icons.bolt_rounded, size: 17, color: GrindColors.emerald),
                          label: const Text('Log Set', overflow: TextOverflow.ellipsis),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _ProgressionChartCard(
            exercise: ex,
            history: history,
            onQuickLog: () => _openQuickLogSetDialog(context, ex),
          ),
          const SizedBox(height: 14),
          if (ex.formTips.isNotEmpty) ...[
            const _SectionHeader(
              icon: Icons.check_circle_outline_rounded,
              title: 'PROPER FORM CUES',
              color: GrindColors.emerald,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < ex.formTips.length; i++)
                    Padding(
                      padding: EdgeInsets.only(bottom: i == ex.formTips.length - 1 ? 0 : 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: GrindColors.emerald.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: GrindColors.emerald,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              ex.formTips[i],
                              style: const TextStyle(fontSize: 14, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (ex.commonMistakes.isNotEmpty) ...[
            const _SectionHeader(
              icon: Icons.warning_amber_rounded,
              title: 'COMMON MISTAKES TO AVOID',
              color: GrindColors.red,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: GrindColors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: GrindColors.red.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: ex.commonMistakes
                    .map(
                      (mistake) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.close_rounded, size: 18, color: GrindColors.red),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                mistake,
                                style: const TextStyle(fontSize: 14, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (ex.breathingTip.trim().isNotEmpty) ...[
            _TipBox(
              icon: Icons.air_rounded,
              title: 'BREATHING TECHNIQUE',
              body: ex.breathingTip,
              color: GrindColors.blue,
            ),
            const SizedBox(height: 10),
          ],
          if (ex.restPeriodTip.trim().isNotEmpty) ...[
            _TipBox(
              icon: Icons.timer_outlined,
              title: 'REST & FOCUS TIP',
              body: ex.restPeriodTip,
              color: GrindColors.amber,
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              const _SectionHeader(
                icon: Icons.reviews_rounded,
                title: 'COMMUNITY REVIEWS & FORM NOTES',
                color: GrindColors.amber,
              ),
              const Spacer(),
              if (reviews.isNotEmpty)
                Text(
                  '★ ${avgRating.toStringAsFixed(1)} (${reviews.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.amber,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rate & Share Your Tip',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(5, (idx) {
                      final star = idx + 1;
                      final active = star <= _selectedRating;
                      return IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        onPressed: () => setState(() => _selectedRating = star),
                        icon: Icon(
                          active ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: active ? GrindColors.amber : muted,
                          size: 28,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _commentCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Share grip width, tempo, or setup tips...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _submittingReview ? null : () => _submitReview(state),
                    icon: _submittingReview
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, size: 17),
                    label: Text(_submittingReview ? 'Submitting...' : 'Submit Review'),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (reviews.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  'No reviews yet for ${ex.name}. Be the first to leave a cue!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ),
            )
          else
            ...reviews.map((rev) {
              final d = rev.createdAt.toLocal();
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              rev.author,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (rev.pending)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _BadgePill(label: 'Pending', color: GrindColors.amber),
                            ),
                          Text(
                            '${d.day}/${d.month}/${d.year}',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < rev.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                            size: 15,
                            color: i < rev.rating ? GrindColors.amber : muted,
                          ),
                        ),
                      ),
                      if (rev.comment.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          rev.comment,
                          style: const TextStyle(fontSize: 13.5, height: 1.35),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => state.voteReviewHelpful(rev),
                          icon: const Icon(Icons.thumb_up_alt_outlined, size: 15),
                          label: Text('Helpful (${rev.helpful})'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ProgressionChartCard extends StatelessWidget {
  const _ProgressionChartCard({
    required this.exercise,
    required this.history,
    required this.onQuickLog,
  });

  final ExerciseItem exercise;
  final List<({DateTime date, double bestWeight, double volume, int reps})> history;
  final VoidCallback onQuickLog;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;

    double bestLift = 0;
    double peakVol = 0;
    for (final pt in history) {
      bestLift = math.max(bestLift, pt.bestWeight);
      peakVol = math.max(peakVol, pt.volume);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'STRENGTH PROGRESSION',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                if (history.isNotEmpty)
                  Text(
                    '${history.length} session${history.length == 1 ? '' : 's'}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted),
                  ),
              ],
            ),
            if (history.isEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
                decoration: BoxDecoration(
                  color: isDark ? GrindColors.darkSurface : GrindColors.lightBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    Icon(Icons.show_chart_rounded, size: 34, color: muted),
                    const SizedBox(height: 8),
                    const Text(
                      'No progression data yet',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Log sets of ${exercise.name} to track weight & volume gains.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: onQuickLog,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Log First Set'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _BadgePill(
                    label: 'Peak Weight: ${_formatWeight(bestLift)} kg',
                    color: GrindColors.red,
                  ),
                  _BadgePill(
                    label: 'Peak Vol: ${_formatWeight(peakVol)} kg',
                    color: GrindColors.blue,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildChart(context, history, border, muted),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChart(
    BuildContext context,
    List<({DateTime date, double bestWeight, double volume, int reps})> pts,
    Color border,
    Color muted,
  ) {
    final weights = pts.map((p) => p.bestWeight).toList();
    final minW = weights.reduce(math.min);
    final maxW = weights.reduce(math.max);
    final minY = math.max(0.0, (minW - 5).floorToDouble());
    final rawMaxY = math.max(minY + 10.0, (maxW + 5).ceilToDouble());
    final yInterval = math.max(2.0, ((rawMaxY - minY) / 4).ceilToDouble());
    final maxY = minY + (yInterval * 4);

    final spots = List<FlSpot>.generate(
      pts.length,
      (i) => FlSpot(i.toDouble(), pts[i].bestWeight),
    );

    final minX = pts.length == 1 ? -0.5 : 0.0;
    final maxX = pts.length == 1 ? 0.5 : (pts.length - 1).toDouble();
    final xInterval = pts.length <= 5 ? 1.0 : ((pts.length - 1) / 4).ceilToDouble();

    return SizedBox(
      height: 185,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: minY,
          maxY: maxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (_) => FlLine(color: border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => GrindColors.darkSurface,
              getTooltipItems: (touchedSpots) {
                return touchedSpots.map((spot) {
                  final idx = spot.x.round().clamp(0, pts.length - 1);
                  final p = pts[idx];
                  final d = p.date.toLocal();
                  return LineTooltipItem(
                    '${_formatWeight(p.bestWeight)} kg × ${p.reps}\n${d.day}/${d.month}',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 38,
                interval: yInterval,
                getTitlesWidget: (value, meta) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    value.round().toString(),
                    style: TextStyle(fontSize: 11, color: muted, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.right,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: xInterval,
                getTitlesWidget: (value, meta) {
                  if ((value - value.roundToDouble()).abs() > 0.01) {
                    return const SizedBox.shrink();
                  }
                  final idx = value.round();
                  if (idx < 0 || idx >= pts.length) return const SizedBox.shrink();
                  final d = pts[idx].date.toLocal();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${d.day}/${d.month}',
                      style: TextStyle(fontSize: 10.5, color: muted, fontWeight: FontWeight.w600),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: pts.length > 2,
              preventCurveOverShooting: true,
              color: GrindColors.red,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: GrindColors.red.withValues(alpha: 0.14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _launchExerciseVideo(BuildContext context, ExerciseItem ex) async {
  final raw = ex.videoUrl.trim();
  if (raw.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Search YouTube for "${ex.name} proper form"')),
    );
    return;
  }

  final uri = Uri.tryParse(raw);
  if (uri == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Search YouTube for "${ex.name} proper form"')),
    );
    return;
  }

  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open link — search YouTube for "${ex.name}"')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open link — search YouTube for "${ex.name}"')),
      );
    }
  }
}

Future<void> _openQuickLogSetDialog(BuildContext context, ExerciseItem ex) async {
  final appState = context.read<AppState>();
  final existingPr = appState.personalRecords[ex.name];
  final initialWeight = existingPr?.maxWeight ??
      (ex.equipment.toLowerCase() == 'bodyweight' ? 0.0 : 20.0);
  final initialReps = existingPr != null && existingPr.maxReps > 0
      ? existingPr.maxReps
      : 10;

  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => _QuickLogSetDialog(
      exercise: ex,
      existingPr: existingPr,
      initialWeight: initialWeight,
      initialReps: initialReps,
      onSave: (weight, reps) => appState.quickLogExerciseSet(ex, weight, reps),
    ),
  );

  if (saved == true && context.mounted) {
    final updatedPr = appState.personalRecords[ex.name];
    var message = 'Quick set logged for ${ex.name}';
    if (updatedPr != null &&
        (existingPr == null ||
            updatedPr.maxWeight > existingPr.maxWeight ||
            (updatedPr.maxWeight == existingPr.maxWeight &&
                updatedPr.maxReps > existingPr.maxReps))) {
      message =
          'New PR logged for ${ex.name}! (${_formatWeight(updatedPr.maxWeight)} kg × ${updatedPr.maxReps})';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

Future<void> _openAddToPlanSheet(BuildContext context, ExerciseItem ex) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddToPlanBottomSheet(exercise: ex),
  );
}

class _AddToPlanBottomSheet extends StatelessWidget {
  const _AddToPlanBottomSheet({required this.exercise});

  final ExerciseItem exercise;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ADD TO EXISTING PLAN',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        exercise.name,
                        style: TextStyle(fontSize: 13, color: muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          if (state.plans.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                children: [
                  Text(
                    'You have no saved workout plans yet.',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      final newPlan = WorkoutPlanRecord(
                        localId: 'plan-${DateTime.now().millisecondsSinceEpoch}',
                        name: '${exercise.muscleGroup} Plan',
                        description: 'Created from Exercise Library',
                        category: 'Strength',
                        exercises: [
                          PlanExerciseItem(
                            name: exercise.name,
                            sets: 3,
                            reps: '8-12',
                            weight: state.personalRecords[exercise.name]?.maxWeight ?? 0,
                            rest: state.settings.defaultRestSeconds,
                            muscle: exercise.muscleGroup,
                          ),
                        ],
                        updatedAt: DateTime.now(),
                      );
                      await state.savePlan(newPlan);
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Created "${newPlan.name}" with ${exercise.name}!')),
                        );
                      }
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text('Create "${exercise.muscleGroup} Plan"'),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: state.plans.length,
                itemBuilder: (ctx, index) {
                  final plan = state.plans[index];
                  final exists = plan.exercises
                      .any((e) => e.name.toLowerCase() == exercise.name.toLowerCase());
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      onTap: exists
                          ? null
                          : () async {
                              await state.addExerciseToExistingPlan(plan, exercise);
                              if (context.mounted) {
                                Navigator.of(context).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Added ${exercise.name} to "${plan.name}"!'),
                                  ),
                                );
                              }
                            },
                      title: Text(
                        plan.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${plan.category} • ${plan.exercises.length} exercise${plan.exercises.length == 1 ? '' : 's'}',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: exists
                          ? const _BadgePill(label: 'Added', color: GrindColors.emerald)
                          : const Icon(Icons.add_circle_rounded, color: GrindColors.red),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _HorizontalFilterBar extends StatelessWidget {
  const _HorizontalFilterBar({
    required this.items,
    required this.selected,
    required this.onSelected,
    this.accentColor = GrindColors.red,
  });

  final List<String> items;
  final String selected;
  final ValueChanged<String> onSelected;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? GrindColors.darkCard : GrindColors.lightSurface;
    final borderColor =
        isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final textColor = isDark ? GrindColors.darkText : GrindColors.lightText;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: GrindLayout.gutter(context)),
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            Builder(
              builder: (_) {
                final item = items[index];
                final isSelected = item == selected;
                return ChoiceChip(
                  label: Text(
                    item,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected ? Colors.white : textColor,
                    ),
                  ),
                  selected: isSelected,
                  showCheckmark: false,
                  backgroundColor: cardColor,
                  selectedColor: accentColor,
                  side: BorderSide(
                    color: isSelected ? accentColor : borderColor,
                  ),
                  onSelected: (_) => onSelected(item),
                );
              },
            ),
            if (index < items.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.isFavorite,
    required this.personalRecord,
    required this.isImperial,
    required this.onToggleFavorite,
    required this.onOpenDetails,
    required this.onAddToPlan,
    required this.onWatchVideo,
    required this.onQuickLog,
  });

  final ExerciseItem exercise;
  final bool isFavorite;
  final PersonalRecord? personalRecord;
  final bool isImperial;
  final VoidCallback onToggleFavorite;
  final VoidCallback onOpenDetails;
  final VoidCallback onAddToPlan;
  final VoidCallback onWatchVideo;
  final VoidCallback onQuickLog;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final borderColor =
        isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muscleColor = _muscleAccent(exercise.muscleGroup);
    final pr = personalRecord;
    final emeraldText = GrindColors.emeraldTextOf(context);
    final unit = isImperial ? 'lb' : 'kg';
    final prWeight = pr != null
        ? (isImperial ? pr.maxWeight * 2.20462 : pr.maxWeight)
        : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(GrindColors.darkCardElevated, muscleColor, 0.08)!,
                  GrindColors.darkCard,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? GrindColors.darkBorderBright : borderColor,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpenDetails,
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
                            _BadgePill(
                              label: exercise.muscleGroup,
                              color: muscleColor,
                            ),
                            _BadgePill(
                              label: exercise.equipment,
                              color: GrindColors.blue,
                            ),
                            _BadgePill(
                              label: _capitalize(exercise.type),
                              color: muted,
                              neutral: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          exercise.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip:
                        isFavorite ? 'Remove from favorites' : 'Add to favorites',
                    onPressed: onToggleFavorite,
                    icon: Icon(
                      isFavorite
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: isFavorite ? GrindColors.amber : muted,
                      size: 26,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Recommended: ${exercise.sets}  •  ${_capitalize(exercise.difficulty)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (pr != null)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: GrindColors.emerald.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: GrindColors.emerald.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.emoji_events_rounded,
                            size: 13,
                            color: emeraldText,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'PR ${_formatWeight(prWeight)} $unit × ${pr.maxReps}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: emeraldText,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onOpenDetails,
                      icon: const Icon(Icons.info_outline_rounded, size: 16),
                      label: const Text('Details', overflow: TextOverflow.ellipsis),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onAddToPlan,
                      icon: const Icon(Icons.playlist_add_rounded, size: 17),
                      label: const Text('+ Plan', overflow: TextOverflow.ellipsis),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onWatchVideo,
                      icon: const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 17,
                        color: GrindColors.red,
                      ),
                      label: const Text('Video', overflow: TextOverflow.ellipsis),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onQuickLog,
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Log Set', overflow: TextOverflow.ellipsis),
                      style: FilledButton.styleFrom(
                        backgroundColor: GrindColors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _QuickLogSetDialog extends StatefulWidget {
  const _QuickLogSetDialog({
    required this.exercise,
    required this.existingPr,
    required this.initialWeight,
    required this.initialReps,
    required this.onSave,
  });

  final ExerciseItem exercise;
  final PersonalRecord? existingPr;
  final double initialWeight;
  final int initialReps;
  final Future<void> Function(double weight, int reps) onSave;

  @override
  State<_QuickLogSetDialog> createState() => _QuickLogSetDialogState();
}

class _QuickLogSetDialogState extends State<_QuickLogSetDialog> {
  late final TextEditingController _weightController;
  late final TextEditingController _repsController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _weightController =
        TextEditingController(text: _formatWeight(widget.initialWeight));
    _repsController =
        TextEditingController(text: widget.initialReps.toString());
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  void _nudgeWeight(double delta) {
    final current = double.tryParse(_weightController.text.trim()) ?? 0;
    final next = (current + delta).clamp(0.0, 999.0);
    _weightController.text = _formatWeight(next);
  }

  void _nudgeReps(int delta) {
    final current = int.tryParse(_repsController.text.trim()) ?? 0;
    final next = (current + delta).clamp(1, 200);
    _repsController.text = next.toString();
  }

  Future<void> _submit() async {
    final weight = double.tryParse(_weightController.text.trim());
    final reps = int.tryParse(_repsController.text.trim());
    if (weight == null || weight < 0) {
      setState(() => _error = 'Enter a valid weight (0 or more)');
      return;
    }
    if (reps == null || reps <= 0) {
      setState(() => _error = 'Reps must be at least 1');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    await widget.onSave(weight, reps);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingPr = widget.existingPr;
    return AlertDialog(
      title: Text(
        'Quick Log: ${widget.exercise.name}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (existingPr != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: GrindColors.emerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Current PR: ${_formatWeight(existingPr.maxWeight)} kg × ${existingPr.maxReps}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: GrindColors.emerald,
                  ),
                ),
              ),
            const Text(
              'Weight (kg)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton.outlined(
                  onPressed: _saving ? null : () => _nudgeWeight(-2.5),
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      suffixText: 'kg',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: _saving ? null : () => _nudgeWeight(2.5),
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Reps',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton.outlined(
                  onPressed: _saving ? null : () => _nudgeReps(-1),
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _repsController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      suffixText: 'reps',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  onPressed: _saving ? null : () => _nudgeReps(1),
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: GrindColors.red,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: GrindColors.red,
            foregroundColor: Colors.white,
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save Set'),
        ),
      ],
    );
  }
}

class _EmptyLibraryState extends StatelessWidget {
  const _EmptyLibraryState({
    required this.hasFilters,
    required this.onReset,
  });

  final bool hasFilters;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.fitness_center_rounded,
              size: 48,
              color: muted,
            ),
            const SizedBox(height: 12),
            Text(
              hasFilters
                  ? 'No exercises match your filters'
                  : 'Exercise library is loading',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              hasFilters
                  ? 'Try clearing your search query or adjusting muscle/equipment filters.'
                  : 'Bundled offline exercises will appear here momentarily.',
              style: TextStyle(fontSize: 13, color: muted),
              textAlign: TextAlign.center,
            ),
            if (hasFilters) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reset Filters'),
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.label,
    required this.color,
    this.neutral = false,
  });

  final String label;
  final Color color;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: neutral ? 0.12 : 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: neutral ? 0.25 : 0.4),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.color,
  });

  final IconData icon;
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _TipBox extends StatelessWidget {
  const _TipBox({
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(fontSize: 13.5, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _muscleAccent(String muscleGroup) {
  switch (muscleGroup.toLowerCase()) {
    case 'chest':
      return GrindColors.red;
    case 'back':
      return GrindColors.blue;
    case 'legs':
      return GrindColors.emerald;
    case 'shoulders':
      return GrindColors.amber;
    case 'arms':
      return GrindColors.violet;
    default:
      return GrindColors.cyan;
  }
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

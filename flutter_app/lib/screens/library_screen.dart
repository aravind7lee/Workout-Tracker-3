import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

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

  Future<void> _openVideo(BuildContext context, ExerciseItem ex) async {
    final raw = ex.videoUrl.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Search YouTube for "${ex.name} proper form"'),
        ),
      );
      return;
    }

    final uri = Uri.tryParse(raw);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Search YouTube for "${ex.name} proper form"'),
        ),
      );
      return;
    }

    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to open link — search YouTube for "${ex.name}"',
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to open link — search YouTube for "${ex.name}"',
            ),
          ),
        );
      }
    }
  }

  void _showFormTips(BuildContext context, ExerciseItem ex) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FormTipsBottomSheet(
        exercise: ex,
        personalRecord: context.read<AppState>().personalRecords[ex.name],
        onWatchVideo: () => _openVideo(context, ex),
        onQuickLog: () => _showQuickLogDialog(context, ex),
      ),
    );
  }

  Future<void> _showQuickLogDialog(BuildContext context, ExerciseItem ex) async {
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
      final brokePr = updatedPr != null &&
          (existingPr == null ||
              updatedPr.maxWeight > existingPr.maxWeight ||
              (updatedPr.maxWeight == existingPr.maxWeight &&
                  updatedPr.maxReps > existingPr.maxReps));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            brokePr
                ? 'New PR logged for ${ex.name}! (${_formatWeight(updatedPr.maxWeight)} kg × ${updatedPr.maxReps})'
                : 'Quick set logged for ${ex.name}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final filtered = _filteredExercises(state);
    final hasParentScaffold = Scaffold.maybeOf(context) != null;

    final bodyContent = Column(
      children: [
        if (hasParentScaffold)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                const Text(
                  'EXERCISE LIBRARY',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                if (_hasActiveFilters)
                  TextButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                    label: const Text('Reset'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    visualDensity: VisualDensity.compact,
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
                    color: _favoritesOnly ? GrindColors.amber : muted,
                  ),
                  label: Text('Favorites (${state.favorites.length})'),
                  selected: _favoritesOnly,
                  selectedColor: GrindColors.amber.withValues(alpha: 0.18),
                  onSelected: (val) => setState(() => _favoritesOnly = val),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              FilterChip(
                avatar: Icon(
                  Icons.emoji_events_rounded,
                  size: 16,
                  color: _hasPrOnly ? GrindColors.emerald : muted,
                ),
                label: Text('Has PR (${state.personalRecords.length})'),
                selected: _hasPrOnly,
                selectedColor: GrindColors.emerald.withValues(alpha: 0.18),
                onSelected: (val) => setState(() => _hasPrOnly = val),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Text(
                'Showing ${filtered.length} of ${state.exercises.length} exercises',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
              const Spacer(),
              if (_hasActiveFilters)
                GestureDetector(
                  onTap: _clearFilters,
                  child: const Text(
                    'Clear all',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: GrindColors.red,
                    ),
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
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final ex = filtered[index];
                    final isFav = state.favorites.contains(ex.name);
                    final pr = state.personalRecords[ex.name];
                    return _ExerciseCard(
                      exercise: ex,
                      isFavorite: isFav,
                      personalRecord: pr,
                      onToggleFavorite: () =>
                          context.read<AppState>().toggleFavorite(ex.name),
                      onOpenTips: () => _showFormTips(context, ex),
                      onWatchVideo: () => _openVideo(context, ex),
                      onQuickLog: () => _showQuickLogDialog(context, ex),
                    );
                  },
                ),
        ),
      ],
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

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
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
            visualDensity: VisualDensity.compact,
            onSelected: (_) => onSelected(item),
          );
        },
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.isFavorite,
    required this.personalRecord,
    required this.onToggleFavorite,
    required this.onOpenTips,
    required this.onWatchVideo,
    required this.onQuickLog,
  });

  final ExerciseItem exercise;
  final bool isFavorite;
  final PersonalRecord? personalRecord;
  final VoidCallback onToggleFavorite;
  final VoidCallback onOpenTips;
  final VoidCallback onWatchVideo;
  final VoidCallback onQuickLog;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final borderColor =
        isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muscleColor = _muscleAccent(exercise.muscleGroup);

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
                if (personalRecord != null)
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
                        const Icon(
                          Icons.emoji_events_rounded,
                          size: 13,
                          color: GrindColors.emerald,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'PR ${_formatWeight(personalRecord!.maxWeight)} kg × ${personalRecord!.maxReps}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: GrindColors.emerald,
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
                    onPressed: onOpenTips,
                    icon: const Icon(Icons.menu_book_rounded, size: 16),
                    label: const Text(
                      'Form Tips',
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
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
                    onPressed: onWatchVideo,
                    icon: const Icon(
                      Icons.play_circle_outline_rounded,
                      size: 17,
                      color: GrindColors.red,
                    ),
                    label: const Text(
                      'Video',
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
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
                    label: const Text(
                      'Log Set',
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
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
    );
  }
}

class _FormTipsBottomSheet extends StatelessWidget {
  const _FormTipsBottomSheet({
    required this.exercise,
    required this.personalRecord,
    required this.onWatchVideo,
    required this.onQuickLog,
  });

  final ExerciseItem exercise;
  final PersonalRecord? personalRecord;
  final VoidCallback onWatchVideo;
  final VoidCallback onQuickLog;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final cardBg = isDark ? GrindColors.darkCard : GrindColors.lightBg;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (_, scrollController) {
        return Container(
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
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _BadgePill(
                          label: exercise.muscleGroup,
                          color: _muscleAccent(exercise.muscleGroup),
                        ),
                        _BadgePill(
                          label: exercise.equipment,
                          color: GrindColors.blue,
                        ),
                        _BadgePill(
                          label: _capitalize(exercise.difficulty),
                          color: GrindColors.amber,
                        ),
                        _BadgePill(
                          label: 'Sets ${exercise.sets}',
                          color: muted,
                          neutral: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      exercise.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (personalRecord != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Personal Best: ${_formatWeight(personalRecord!.maxWeight)} kg × ${personalRecord!.maxReps} reps',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: GrindColors.emerald,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (exercise.formTips.isNotEmpty) ...[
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
                            for (var i = 0; i < exercise.formTips.length; i++)
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: i == exercise.formTips.length - 1
                                      ? 0
                                      : 10,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 22,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: GrindColors.emerald
                                            .withValues(alpha: 0.16),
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
                                        exercise.formTips[i],
                                        style: const TextStyle(
                                          fontSize: 14,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (exercise.commonMistakes.isNotEmpty) ...[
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
                          border: Border.all(
                            color: GrindColors.red.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          children: exercise.commonMistakes
                              .map(
                                (mistake) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: GrindColors.red,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          mistake,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (exercise.breathingTip.trim().isNotEmpty) ...[
                      _TipBox(
                        icon: Icons.air_rounded,
                        title: 'BREATHING TECHNIQUE',
                        body: exercise.breathingTip,
                        color: GrindColors.blue,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (exercise.restPeriodTip.trim().isNotEmpty) ...[
                      _TipBox(
                        icon: Icons.timer_outlined,
                        title: 'REST & FOCUS TIP',
                        body: exercise.restPeriodTip,
                        color: GrindColors.amber,
                      ),
                      const SizedBox(height: 18),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              onWatchVideo();
                            },
                            icon: const Icon(
                              Icons.play_circle_fill_rounded,
                              color: GrindColors.red,
                            ),
                            label: const Text('YouTube Tutorial'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              onQuickLog();
                            },
                            icon: const Icon(Icons.bolt_rounded),
                            label: const Text('Quick Log Set'),
                            style: FilledButton.styleFrom(
                              backgroundColor: GrindColors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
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
      },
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
            if (widget.existingPr != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: GrindColors.emerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Current PR: ${_formatWeight(widget.existingPr!.maxWeight)} kg × ${widget.existingPr!.maxReps}',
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
      child: Padding(
        padding: const EdgeInsets.all(28),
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
      return const Color(0xFF8B5CF6);
    default:
      return const Color(0xFF06B6D4);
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

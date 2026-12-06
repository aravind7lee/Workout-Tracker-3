import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  static const List<String> _mealTypes = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
    'pre-workout',
    'post-workout',
  ];

  static const Map<String, String> _foodCategoryLabels = {
    'all': 'All',
    'animal_protein': 'Animal Protein',
    'plant_protein': 'Plant Protein',
    'carbohydrates': 'Carbs',
    'dairy': 'Dairy',
    'vegetables': 'Veggies',
    'fruits': 'Fruits',
    'nuts_seeds': 'Nuts & Seeds',
    'snacks': 'Snacks',
    'beverages': 'Beverages',
  };

  static const Map<String, String> _goalTypeLabels = {
    'deficit': 'Cut / Deficit',
    'maintenance': 'Maintenance',
    'bulk': 'Lean Bulk',
    'strength': 'Strength',
    'recomposition': 'Recomposition',
  };

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'all';
  late String _quickMealType;

  @override
  void initState() {
    super.initState();
    _quickMealType = _defaultMealTypeForNow();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _defaultMealTypeForNow() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'breakfast';
    if (hour < 15) return 'lunch';
    if (hour < 18) return 'snack';
    return 'dinner';
  }

  Future<void> _quickLogFood(
    AppState state,
    FoodCatalogItem food,
    String mealType,
  ) async {
    final now = DateTime.now();
    final meal = MealLogRecord(
      localId: 'meal-${now.millisecondsSinceEpoch}-${food.name.hashCode.abs()}',
      name: '${food.name} (${food.serving})',
      calories: food.calories,
      protein: food.protein,
      carbs: food.carbs,
      fat: food.fat,
      mealType: mealType,
      consumedAt: now,
    );
    await state.logMeal(meal);
    if (!mounted) return;
    _showSnack('Logged ${food.name} to ${_formatMealType(mealType)}');
  }

  Future<void> _deleteMeal(AppState state, MealLogRecord meal) async {
    await state.deleteMeal(meal);
    if (!mounted) return;
    _showSnack('Removed ${meal.name}');
  }

  Future<void> _openEditTargetsDialog(AppState state) async {
    final current = state.nutritionTargets;
    final calCtrl = TextEditingController(text: current.calories.round().toString());
    final proCtrl = TextEditingController(text: current.protein.round().toString());
    final carbCtrl = TextEditingController(text: current.carbs.round().toString());
    final fatCtrl = TextEditingController(text: current.fat.round().toString());
    String selectedGoal = _normalizeGoalType(current.goalType);
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Edit Daily Targets',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Goal Type',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _goalTypeLabels.entries.map((e) {
                          final selected = selectedGoal == e.key;
                          return ChoiceChip(
                            label: Text(e.value),
                            selected: selected,
                            onSelected: (_) =>
                                setDialogState(() => selectedGoal = e.key),
                            selectedColor: GrindColors.red,
                            backgroundColor: _cardColor(ctx),
                            side: BorderSide(
                              color: selected ? GrindColors.red : _borderColor(ctx),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : Theme.of(ctx).colorScheme.onSurface,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: calCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Daily Calories (kcal)',
                        ),
                        validator: (v) => _validatePositive(v, min: 800),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: proCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Protein (g)'),
                        validator: (v) => _validatePositive(v, min: 20),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: carbCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Carbs (g)'),
                        validator: (v) => _validateNonNegative(v),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: fatCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Fat (g)'),
                        validator: (v) => _validateNonNegative(v),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
                  onPressed: () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    final updated = NutritionTargets(
                      calories: double.parse(calCtrl.text.trim()),
                      protein: double.parse(proCtrl.text.trim()),
                      carbs: double.parse(carbCtrl.text.trim()),
                      fat: double.parse(fatCtrl.text.trim()),
                      goalType: selectedGoal,
                    );
                    await state.updateNutritionTargets(updated);
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    _showSnack('Nutrition targets updated');
                  },
                  child: const Text('Save Targets'),
                ),
              ],
            );
          },
        );
      },
    );

    calCtrl.dispose();
    proCtrl.dispose();
    carbCtrl.dispose();
    fatCtrl.dispose();
  }

  Future<void> _openCustomMealModal(AppState state) async {
    final nameCtrl = TextEditingController();
    final calCtrl = TextEditingController();
    final proCtrl = TextEditingController();
    final carbCtrl = TextEditingController();
    final fatCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String selectedType = _quickMealType;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final inset = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + inset),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Log Custom Meal',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Meal Name',
                          hintText: 'e.g. Steak Bowl with Rice',
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Enter a meal name' : null,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Meal Type',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _mealTypes.map((type) {
                          final selected = type == selectedType;
                          return ChoiceChip(
                            label: Text(_formatMealType(type)),
                            selected: selected,
                            onSelected: (_) => setSheetState(() => selectedType = type),
                            selectedColor: GrindColors.red,
                            backgroundColor: _cardColor(ctx),
                            side: BorderSide(
                              color: selected ? GrindColors.red : _borderColor(ctx),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : Theme.of(ctx).colorScheme.onSurface,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: calCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Calories'),
                              validator: (v) => _validateNonNegative(v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: proCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Protein (g)'),
                              validator: (v) => _validateNonNegative(v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: carbCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Carbs (g)'),
                              validator: (v) => _validateNonNegative(v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: fatCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Fat (g)'),
                              validator: (v) => _validateNonNegative(v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: GrindColors.red,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(formKey.currentState?.validate() ?? false)) return;
                                  setSheetState(() => saving = true);
                                  final now = DateTime.now();
                                  final meal = MealLogRecord(
                                    localId: 'meal-${now.millisecondsSinceEpoch}',
                                    name: nameCtrl.text.trim(),
                                    calories: double.parse(calCtrl.text.trim()),
                                    protein: double.parse(proCtrl.text.trim()),
                                    carbs: double.parse(carbCtrl.text.trim()),
                                    fat: double.parse(fatCtrl.text.trim()),
                                    mealType: selectedType,
                                    consumedAt: now,
                                  );
                                  await state.logMeal(meal);
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  _showSnack('Logged ${meal.name}');
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Save Meal',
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

    nameCtrl.dispose();
    calCtrl.dispose();
    proCtrl.dispose();
    carbCtrl.dispose();
    fatCtrl.dispose();
  }

  Future<void> _openFullCatalogModal(AppState state) async {
    final modalSearchCtrl = TextEditingController(text: _searchQuery);
    String modalQuery = _searchQuery;
    String modalCategory = _selectedCategory;
    String modalMealType = _quickMealType;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = _filterCatalog(
              state.foodCatalog,
              modalQuery,
              modalCategory,
            );
            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Offline Food Catalog (${state.foodCatalog.length})',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '${filtered.length} shown',
                            style: TextStyle(fontSize: 12, color: _mutedColor(ctx)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: modalSearchCtrl,
                        onChanged: (v) => setSheetState(() => modalQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Search 81 offline foods (e.g. chicken, oats, whey)...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: modalQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    modalSearchCtrl.clear();
                                    setSheetState(() => modalQuery = '');
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _mealTypes.map((type) {
                            final selected = modalMealType == type;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(_formatMealType(type)),
                                selected: selected,
                                onSelected: (_) => setSheetState(() {
                                  modalMealType = type;
                                  _quickMealType = type;
                                }),
                                selectedColor: GrindColors.blue,
                                backgroundColor: _cardColor(ctx),
                                side: BorderSide(
                                  color: selected ? GrindColors.blue : _borderColor(ctx),
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : Theme.of(ctx).colorScheme.onSurface,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _foodCategoryLabels.entries.map((entry) {
                            final selected = modalCategory == entry.key;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(entry.value),
                                selected: selected,
                                onSelected: (_) =>
                                    setSheetState(() => modalCategory = entry.key),
                                selectedColor: GrindColors.red,
                                checkmarkColor: Colors.white,
                                backgroundColor: _cardColor(ctx),
                                side: BorderSide(
                                  color: selected ? GrindColors.red : _borderColor(ctx),
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : Theme.of(ctx).colorScheme.onSurface,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  'No foods match "$modalQuery"',
                                  style: TextStyle(color: _mutedColor(ctx)),
                                ),
                              )
                            : ListView.separated(
                                controller: scrollCtrl,
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final item = filtered[i];
                                  return _buildFoodRow(
                                    ctx,
                                    item,
                                    onTapLog: () async {
                                      await _quickLogFood(state, item, modalMealType);
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    modalSearchCtrl.dispose();
  }

  List<FoodCatalogItem> _filterCatalog(
    List<FoodCatalogItem> catalog,
    String query,
    String category,
  ) {
    final q = query.trim().toLowerCase();
    return catalog.where((item) {
      final catOk = category == 'all' || item.category.toLowerCase() == category;
      if (!catOk) return false;
      if (q.isEmpty) return true;
      return item.name.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q) ||
          item.serving.toLowerCase().contains(q);
    }).toList();
  }

  String _normalizeGoalType(String raw) {
    final lower = raw.toLowerCase();
    if (lower == 'cut') return 'deficit';
    if (lower == 'maintain') return 'maintenance';
    if (_goalTypeLabels.containsKey(lower)) return lower;
    return 'maintenance';
  }

  String? _validatePositive(String? value, {double min = 1}) {
    if (value == null || value.trim().isEmpty) return 'Required';
    final n = double.tryParse(value.trim());
    if (n == null || n < min) return 'Enter >= ${min.round()}';
    return null;
  }

  String? _validateNonNegative(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    final n = double.tryParse(value.trim());
    if (n == null || n < 0) return 'Enter >= 0';
    return null;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Color _cardColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkCard
          : GrindColors.lightCard;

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

    final totals = state.todayNutritionTotals;
    final targets = state.nutritionTargets;
    final catalog = state.foodCatalog;
    final filteredFoods = _filterCatalog(catalog, _searchQuery, _selectedCategory);
    final inlineFoods = (_searchQuery.trim().isEmpty && _selectedCategory == 'all')
        ? filteredFoods.take(5).toList()
        : filteredFoods.take(12).toList();

    final now = DateTime.now();
    final todayMeals = state.meals
        .where((m) =>
            m.consumedAt.year == now.year &&
            m.consumedAt.month == now.month &&
            m.consumedAt.day == now.day)
        .toList();
    final recentMeals = state.meals
        .where((m) => !(m.consumedAt.year == now.year &&
            m.consumedAt.month == now.month &&
            m.consumedAt.day == now.day))
        .take(15)
        .toList();

    final listContent = ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      children: [
        _buildSummaryCard(context, state, totals, targets),
        const SizedBox(height: 16),
        _buildQuickAddSection(
          context,
          state,
          catalog.length,
          filteredFoods.length,
          inlineFoods,
        ),
        const SizedBox(height: 18),
        _buildMealsHeader(
          context,
          title: "TODAY'S LOGGED MEALS",
          count: todayMeals.length,
        ),
        const SizedBox(height: 8),
        if (todayMeals.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'No meals logged today yet. Tap any food above or add a Custom Meal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                ),
              ),
            ),
          )
        else
          ...todayMeals.map((meal) => _buildMealCard(context, state, meal)),
        if (recentMeals.isNotEmpty) ...[
          const SizedBox(height: 18),
          _buildMealsHeader(
            context,
            title: 'RECENT MEAL HISTORY',
            count: recentMeals.length,
          ),
          const SizedBox(height: 8),
          ...recentMeals
              .map((meal) => _buildMealCard(context, state, meal, showDate: true)),
        ],
      ],
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 2),
            child: Row(
              children: [
                const Text(
                  'NUTRITION TRACKER',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _openCustomMealModal(state),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text(
                    'Custom Meal',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: listContent),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('NUTRITION TRACKER'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => _openCustomMealModal(state),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text(
                'Custom Meal',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: listContent,
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    AppState state,
    Map<String, double> totals,
    NutritionTargets targets,
  ) {
    final cal = totals['calories'] ?? 0;
    final pro = totals['protein'] ?? 0;
    final carb = totals['carbs'] ?? 0;
    final fat = totals['fat'] ?? 0;
    final calRatio = targets.calories <= 0 ? 0.0 : (cal / targets.calories).clamp(0.0, 1.0);
    final remaining = (targets.calories - cal).round();
    final goalLabel = _goalTypeLabels[_normalizeGoalType(targets.goalType)] ?? 'Maintenance';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "TODAY'S NUTRITION",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: GrindColors.red.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        goalLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: GrindColors.red,
                        ),
                      ),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: () => _openEditTargetsDialog(state),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: _borderColor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text(
                    'Edit Targets',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RichText(
                  text: TextSpan(
                    style: DefaultTextStyle.of(context).style,
                    children: [
                      TextSpan(
                        text: '${cal.round()}',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      TextSpan(
                        text: ' / ${targets.calories.round()} kcal',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _mutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  remaining >= 0 ? '$remaining kcal left' : '${remaining.abs()} kcal over',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: remaining >= 0 ? GrindColors.emerald : GrindColors.amber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: calRatio,
                minHeight: 10,
                backgroundColor: _borderColor(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                  cal > targets.calories ? GrindColors.amber : GrindColors.red,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildMacroProgress(
                    context,
                    label: 'Protein',
                    actual: pro,
                    target: targets.protein,
                    color: GrindColors.blue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMacroProgress(
                    context,
                    label: 'Carbs',
                    actual: carb,
                    target: targets.carbs,
                    color: GrindColors.amber,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMacroProgress(
                    context,
                    label: 'Fat',
                    actual: fat,
                    target: targets.fat,
                    color: GrindColors.emerald,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroProgress(
    BuildContext context, {
    required String label,
    required double actual,
    required double target,
    required Color color,
  }) {
    final ratio = target <= 0 ? 0.0 : (actual / target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _mutedColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${actual.round()} / ${target.round()}g',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: _borderColor(context),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAddSection(
    BuildContext context,
    AppState state,
    int totalCatalogCount,
    int matchedCount,
    List<FoodCatalogItem> items,
  ) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'QUICK-ADD FOOD ($totalCatalogCount OFFLINE)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        '1-tap log to ${_formatMealType(_quickMealType)}',
                        style: TextStyle(fontSize: 11, color: _mutedColor(context)),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _openFullCatalogModal(state),
                  child: Text(
                    'Browse All ($totalCatalogCount)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: GrindColors.red,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _mealTypes.map((type) {
                  final selected = _quickMealType == type;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(_formatMealType(type)),
                      selected: selected,
                      onSelected: (_) => setState(() => _quickMealType = type),
                      selectedColor: GrindColors.red,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      side: BorderSide(
                        color: selected ? GrindColors.red : _borderColor(context),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'Search offline foods (chicken, eggs, rice, paneer...)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _foodCategoryLabels.entries.map((entry) {
                  final selected = _selectedCategory == entry.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(entry.value),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedCategory = entry.key),
                      selectedColor: GrindColors.red,
                      checkmarkColor: Colors.white,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      side: BorderSide(
                        color: selected ? GrindColors.red : _borderColor(context),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            if (totalCatalogCount == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Offline food catalog is loading...',
                  style: TextStyle(color: _mutedColor(context), fontSize: 13),
                ),
              )
            else if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'No matching foods found. Try "Custom Meal" for any dish!',
                  style: TextStyle(color: _mutedColor(context), fontSize: 13),
                ),
              )
            else ...[
              ...items.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildFoodRow(
                      context,
                      item,
                      onTapLog: () => _quickLogFood(state, item, _quickMealType),
                    ),
                  )),
              if (matchedCount > items.length)
                Center(
                  child: TextButton.icon(
                    onPressed: () => _openFullCatalogModal(state),
                    icon: const Icon(Icons.list_alt_rounded, size: 16),
                    label: Text(
                      'See all $matchedCount matching foods',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: GrindColors.red.withValues(alpha: 0.6)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _openCustomMealModal(state),
                icon: const Icon(
                  Icons.restaurant_menu_rounded,
                  size: 18,
                  color: GrindColors.red,
                ),
                label: const Text(
                  'Add Custom Meal',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: GrindColors.red,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodRow(
    BuildContext context,
    FoodCatalogItem item, {
    required VoidCallback onTapLog,
  }) {
    return InkWell(
      onTap: onTapLog,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor(context)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${item.serving} • ${item.calories.round()} kcal • P ${item.protein.round()}g • C ${item.carbs.round()}g • F ${item.fat.round()}g',
                    style: TextStyle(fontSize: 11.5, color: _mutedColor(context)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: GrindColors.red.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 16, color: GrindColors.red),
                  SizedBox(width: 2),
                  Text(
                    'Log',
                    style: TextStyle(
                      color: GrindColors.red,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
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

  Widget _buildMealsHeader(
    BuildContext context, {
    required String title,
    required int count,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        Text(
          '$count items',
          style: TextStyle(fontSize: 12, color: _mutedColor(context)),
        ),
      ],
    );
  }

  Widget _buildMealCard(
    BuildContext context,
    AppState state,
    MealLogRecord meal, {
    bool showDate = false,
  }) {
    final local = meal.consumedAt.toLocal();
    final timeText =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    final datePrefix = showDate ? '${local.day}/${local.month} • ' : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          meal.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildSyncBadge(meal.synced),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_formatMealType(meal.mealType)} • $datePrefix$timeText',
                    style: TextStyle(fontSize: 11.5, color: _mutedColor(context)),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${meal.calories.round()} kcal • P ${meal.protein.round()}g • C ${meal.carbs.round()}g • F ${meal.fat.round()}g',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete meal',
              onPressed: () => _deleteMeal(state, meal),
              icon: Icon(
                Icons.delete_outline_rounded,
                color: _mutedColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncBadge(bool synced) {
    if (synced) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: GrindColors.emerald.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_done_rounded, size: 11, color: GrindColors.emerald),
            SizedBox(width: 3),
            Text(
              'Synced',
              style: TextStyle(
                color: GrindColors.emerald,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: GrindColors.amber.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: GrindColors.amber.withValues(alpha: 0.4)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 11, color: GrindColors.amber),
          SizedBox(width: 3),
          Text(
            'Offline',
            style: TextStyle(
              color: GrindColors.amber,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String _formatMealType(String raw) {
    return raw
        .split('-')
        .map((part) => part.isEmpty
            ? ''
            : '${part[0].toUpperCase()}${part.substring(1)}')
        .join('-');
  }
}

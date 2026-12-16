import 'nutrition_workbench.dart';
import '../widgets/grind_warm_list.dart';
import '../widgets/grind_photo.dart';
import '../data/nutrition_features.dart';
import '../widgets/food_barcode_scanner.dart';
import 'dart:async';
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'activity_history_screen.dart';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen(
      {super.key, this.openTargets = false, this.openCustomMeal = false});

  final bool openTargets, openCustomMeal;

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

  static const Map<String, String> _activityLabels = {
    'sedentary': 'Sedentary (Desk job, little exercise)',
    'light': 'Light (1-3 workouts/week)',
    'moderate': 'Moderate (3-5 workouts/week)',
    'very': 'Very Active (6-7 workouts/week)',
    'extra': 'Athlete (2x daily / physical job)',
  };

  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _weekdayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'all';
  late String _quickMealType;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _quickMealType = _defaultMealTypeForNow();
    _selectedDate = _dateOnly(DateTime.now());
    if (widget.openTargets || widget.openCustomMeal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final state = context.read<AppState>();
        if (widget.openTargets) {
          _openEditTargetsDialog(state);
        } else {
          _openCustomMealModal(state);
        }
      });
    }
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

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _timestampForSelectedDate() {
    final now = DateTime.now();
    if (_isSameDay(_selectedDate, now)) {
      return now;
    }
    return DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  String _formatDatePill(DateTime date) {
    final today = _dateOnly(DateTime.now());
    if (_isSameDay(date, today)) return 'Today';
    if (_isSameDay(date, today.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    final dd = date.day.toString().padLeft(2, '0');
    final mmm = _monthNames[date.month - 1];
    return date.year == today.year ? '$dd $mmm' : '$dd $mmm ${date.year}';
  }

  Future<void> _pickDate() async {
    final today = _dateOnly(DateTime.now());
    final initial = _selectedDate.isAfter(today) ? today : _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      builder: GrindHaptics.confirmedDatePicker,
      firstDate: DateTime(2020),
      lastDate: today,
    );
    if (picked != null && mounted) {
      _selectDate(picked);
    }
  }

  void _selectDate(DateTime date) => GrindHaptics.select(_selectedDate,
      _dateOnly(date), (next) => setState(() => _selectedDate = next));

  static const List<({String id, String label, String subtitle, IconData icon})>
      _mealPeriods = [
    (
      id: 'breakfast',
      label: 'Breakfast',
      subtitle: 'Morning',
      icon: Icons.wb_twilight_rounded
    ),
    (
      id: 'lunch',
      label: 'Lunch',
      subtitle: 'Midday',
      icon: Icons.wb_sunny_outlined
    ),
    (
      id: 'dinner',
      label: 'Dinner',
      subtitle: 'Evening',
      icon: Icons.nights_stay_outlined
    ),
    (
      id: 'pre-workout',
      label: 'Pre-Workout',
      subtitle: 'Energy',
      icon: Icons.bolt_rounded
    ),
    (
      id: 'post-workout',
      label: 'Post-Workout',
      subtitle: 'Recovery',
      icon: Icons.fitness_center_rounded
    ),
    (
      id: 'snack',
      label: 'Snack',
      subtitle: 'Anytime',
      icon: Icons.fastfood_outlined
    ),
  ];

  String _fmtMacro(double v) {
    final rounded = (v * 10).round() / 10.0;
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toStringAsFixed(1);
  }

  Future<void> _lookupSmartNutrition(AppState state, String rawQuery) async {
    final q = rawQuery.trim();
    if (q.isEmpty) {
      _showSnack('Enter a food name first (e.g. "chicken breast" or "oats")');
      return;
    }

    FoodCatalogItem? resolved;
    if (state.isOnline && state.isCloudUser) {
      try {
        final raw = await ApiService.instance.lookupFoodNutrition(q);
        if (raw.isNotEmpty) {
          resolved = FoodCatalogItem.fromJson(raw);
        }
      } catch (_) {}
    }

    if (resolved == null) {
      final lower = q.toLowerCase();
      for (final f in state.foodCatalog) {
        if (f.name.toLowerCase().contains(lower) ||
            lower.contains(f.name.toLowerCase())) {
          resolved = f;
          break;
        }
      }
      if (resolved == null) {
        final words =
            lower.split(RegExp(r'\s+')).where((w) => w.length >= 3).toList();
        for (final w in words) {
          for (final f in state.foodCatalog) {
            if (f.name.toLowerCase().contains(w)) {
              resolved = f;
              break;
            }
          }
          if (resolved != null) break;
        }
      }
    }

    if (!mounted) return;
    if (resolved == null) {
      _showSnack(
          'No exact match for "$q" — try Custom Meal or pick from catalog');
      return;
    }
    await _openNutritionConfirmModal(state, resolved,
        initialMealType: _quickMealType);
  }

  Future<void> _scanFood(AppState state) async {
    if (!state.isOnline) {
      await _barcodeManualEntry(
          state, 'You’re offline. Enter nutrition from the label.');
      return;
    }
    final food = await Navigator.of(context).push<Object>(
      MaterialPageRoute(builder: (_) => const FoodBarcodeScanner()),
    );
    if (!mounted) return;
    if (food is FoodCatalogItem) {
      await _openNutritionConfirmModal(state, food);
    } else if (food == true) {
      await _openCustomMealModal(state);
    }
  }

  Future<void> _barcodeManualEntry(AppState state, String description) async {
    final manual = await showDialog<bool>(
      context: context,
      builder: (context) => GlassAlert(
        title: const Text('Barcode lookup unavailable'),
        content: Text(description),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enter manually')),
        ],
      ),
    );
    if (mounted && manual == true) await _openCustomMealModal(state);
  }

  Future<void> _openNutritionConfirmModal(
    AppState state,
    FoodCatalogItem food, {
    String? initialMealType,
  }) async {
    final double baseGrams = food.servingGrams > 0 ? food.servingGrams : 100.0;
    double targetGrams = baseGrams;
    String selectedMealType = initialMealType ?? _quickMealType;
    final gramsCtrl = TextEditingController(text: _fmtMacro(baseGrams));
    bool saving = false;

    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final double inset = MediaQuery.of(ctx).viewInsets.bottom;
            final double scale =
                (targetGrams > 0 ? targetGrams : baseGrams) / baseGrams;
            final double cal = (food.calories * scale).roundToDouble();
            final double pro = ((food.protein * scale) * 10).round() / 10.0;
            final double carb = ((food.carbs * scale) * 10).round() / 10.0;
            final double fat = ((food.fat * scale) * 10).round() / 10.0;
            final double fiber = ((food.fiber * scale) * 10).round() / 10.0;
            final double sugar = ((food.sugar * scale) * 10).round() / 10.0;
            final double sodium = ((food.sodium * scale) * 10).round() / 10.0;

            final double proCals = pro * 4.0;
            final double carbCals = carb * 4.0;
            final double fatCals = fat * 9.0;
            final double macroCalSum = proCals + carbCals + fatCals;
            final int proPct =
                macroCalSum > 0 ? ((proCals / macroCalSum) * 100).round() : 0;
            final int carbPct =
                macroCalSum > 0 ? ((carbCals / macroCalSum) * 100).round() : 0;
            final int fatPct =
                macroCalSum > 0 ? math.max(0, 100 - proPct - carbPct) : 0;
            final String servingDisplay = '${_fmtMacro(targetGrams)}g';
            final bool isModified = (targetGrams - baseGrams).abs() > 0.1;

            void setGrams(double next) {
              final clamped = next.clamp(10.0, 2500.0);
              setSheetState(() {
                targetGrams = clamped;
                gramsCtrl.text = _fmtMacro(clamped);
                gramsCtrl.selection =
                    TextSelection.collapsed(offset: gramsCtrl.text.length);
              });
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + inset),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.9,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                GrindColors.neutralMark,
                                GrindColors.red
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.restaurant_rounded,
                              color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'NUTRITION CONFIRMATION',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.9,
                                ),
                              ),
                              Text(
                                'Confirm Nutrition & Log',
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed:
                              saving ? null : () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: _borderColor(ctx)),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Hero Macro Breakdown Card (matching NutritionPreviewModal.jsx)
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _cardColor(ctx),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _borderColor(ctx)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              food.name,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            RichText(
                                              text: TextSpan(
                                                style: TextStyle(
                                                    fontSize: 12.5,
                                                    color: _mutedColor(ctx)),
                                                children: [
                                                  const TextSpan(
                                                      text: 'Serving: '),
                                                  TextSpan(
                                                    text: servingDisplay,
                                                    style: const TextStyle(
                                                      color: GrindColors.red,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: GrindColors.red
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons
                                                  .local_fire_department_rounded,
                                              size: 16,
                                              color: GrindColors.red,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${cal.round()} kcal',
                                              style: const TextStyle(
                                                color: GrindColors.red,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  // 4 Color-Coded Macro Tiles
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _ConfirmMacroTile(
                                          label: 'Calories',
                                          value: '${cal.round()}',
                                          color: GrindColors.neutralMark,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _ConfirmMacroTile(
                                          label: 'Protein',
                                          value: '${_fmtMacro(pro)}g',
                                          color: GrindColors.red,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _ConfirmMacroTile(
                                          label: 'Carbs',
                                          value: '${_fmtMacro(carb)}g',
                                          color: GrindColors.neutralMark,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: _ConfirmMacroTile(
                                          label: 'Fat',
                                          value: '${_fmtMacro(fat)}g',
                                          color: GrindColors.neutralMark,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (macroCalSum > 0) ...[
                                    const SizedBox(height: 14),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Calorie Distribution',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: _mutedColor(ctx),
                                          ),
                                        ),
                                        Text(
                                          'P: $proPct% • C: $carbPct% • F: $fatPct%',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: _mutedColor(ctx),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(99),
                                      child: SizedBox(
                                        height: 8,
                                        child: Row(
                                          children: [
                                            if (proPct > 0)
                                              Expanded(
                                                flex: proPct,
                                                child: Container(
                                                    color: GrindColors
                                                        .neutralMark),
                                              ),
                                            if (carbPct > 0)
                                              Expanded(
                                                flex: carbPct,
                                                child: Container(
                                                    color: GrindColors
                                                        .neutralMark),
                                              ),
                                            if (fatPct > 0)
                                              Expanded(
                                                flex: fatPct,
                                                child: Container(
                                                    color: GrindColors
                                                        .neutralMark),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Portion Size Controls
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.scale_rounded,
                                        size: 16, color: GrindColors.red),
                                    SizedBox(width: 6),
                                    Text(
                                      'Adjust Portion Size (Grams)',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ],
                                ),
                                if (isModified)
                                  GestureDetector(
                                    onTap: () => setGrams(baseGrams),
                                    child: Text(
                                      'Reset (${_fmtMacro(baseGrams)}g)',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: GrindColors.red,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                _PortionStepButton(
                                  icon: Icons.remove_rounded,
                                  tooltip: 'Remove 25 grams',
                                  onPressed: targetGrams <= 10
                                      ? null
                                      : () => setGrams(targetGrams - 25),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: gramsCtrl,
                                    textAlign: TextAlign.center,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900),
                                    decoration: const InputDecoration(
                                      suffixText: 'grams',
                                      contentPadding: EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 10),
                                    ),
                                    onChanged: (v) {
                                      final parsed = double.tryParse(v.trim());
                                      if (parsed != null &&
                                          parsed > 0 &&
                                          parsed <= 3000) {
                                        setSheetState(
                                            () => targetGrams = parsed);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _PortionStepButton(
                                  icon: Icons.add_rounded,
                                  tooltip: 'Add 25 grams',
                                  onPressed: targetGrams >= 2500
                                      ? null
                                      : () => setGrams(targetGrams + 25),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [0.5, 1.0, 1.5, 2.0].map((mult) {
                                final chipG =
                                    (baseGrams * mult).roundToDouble();
                                final selected =
                                    (targetGrams - chipG).abs() < 0.6;
                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                        right: mult == 2.0 ? 0 : 6),
                                    child: InkWell(
                                      onTap: () => setGrams(chipG),
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 8, horizontal: 4),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? GrindColors.red
                                              : _cardColor(ctx),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: selected
                                                ? GrindColors.red
                                                : _borderColor(ctx),
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              '${mult}x',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                                color: selected
                                                    ? Colors.white
                                                    : null,
                                              ),
                                            ),
                                            Text(
                                              '(${chipG.round()}g)',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: selected
                                                    ? Colors.white
                                                        .withValues(alpha: 0.9)
                                                    : _mutedColor(ctx),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),

                            // Select Meal Period 2-column grid (matching screenshot)
                            const Text(
                              'Select Meal Period:',
                              style: TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 2.75,
                              children: _mealPeriods.map((period) {
                                final isSelected =
                                    selectedMealType == period.id;
                                return InkWell(
                                  onTap: () => setSheetState(
                                      () => selectedMealType = period.id),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? GrindColors.red
                                              .withValues(alpha: 0.14)
                                          : _cardColor(ctx),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSelected
                                            ? GrindColors.red
                                            : _borderColor(ctx),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 30,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? GrindColors.red
                                                : Theme.of(ctx)
                                                    .colorScheme
                                                    .surface,
                                            borderRadius:
                                                BorderRadius.circular(9),
                                          ),
                                          child: Icon(
                                            period.icon,
                                            size: 16,
                                            color: isSelected
                                                ? Colors.white
                                                : _mutedColor(ctx),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                period.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              Text(
                                                period.subtitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: _mutedColor(ctx),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                            // Optional Micronutrients / Tags Strip
                            if (fiber > 0 ||
                                sugar > 0 ||
                                sodium > 0 ||
                                food.tags.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: _cardColor(ctx),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _borderColor(ctx)),
                                ),
                                child: Wrap(
                                  spacing: 12,
                                  runSpacing: 6,
                                  children: [
                                    if (fiber > 0)
                                      Text(
                                        'Fiber: ${_fmtMacro(fiber)}g',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: _mutedColor(ctx),
                                            fontWeight: FontWeight.w700),
                                      ),
                                    if (sugar > 0)
                                      Text(
                                        'Sugar: ${_fmtMacro(sugar)}g',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: _mutedColor(ctx),
                                            fontWeight: FontWeight.w700),
                                      ),
                                    if (sodium > 0)
                                      Text(
                                        'Sodium: ${_fmtMacro(sodium)}mg',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: _mutedColor(ctx),
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ...food.tags.take(4).map(
                                          (t) => Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: GrindColors.neutralMark
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              '#$t',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 1, color: _borderColor(ctx)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed:
                                saving ? null : () => Navigator.of(ctx).pop(),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text('Cancel',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: saving
                                ? null
                                : () async {
                                    setSheetState(() => saving = true);
                                    await _quickLogFood(
                                      state,
                                      FoodCatalogItem(
                                        name: food.name,
                                        serving: servingDisplay,
                                        servingGrams: targetGrams,
                                        calories: cal,
                                        protein: pro,
                                        carbs: carb,
                                        fat: fat,
                                        fiber: fiber,
                                        sugar: sugar,
                                        sodium: sodium,
                                        category: food.category,
                                        tags: food.tags,
                                      ),
                                      selectedMealType,
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: saving
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.check_rounded, size: 19),
                            label: const Text(
                              'Confirm & Log Meal',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    gramsCtrl.dispose();
  }

  Future<void> _quickLogFood(
    AppState state,
    FoodCatalogItem food,
    String mealType,
  ) async {
    final consumedAt = _timestampForSelectedDate();
    final meal = MealLogRecord(
      localId:
          'meal-${DateTime.now().millisecondsSinceEpoch}-${food.name.hashCode.abs()}',
      name: '${food.name} (${food.serving})',
      calories: food.calories,
      protein: food.protein,
      carbs: food.carbs,
      fat: food.fat,
      mealType: mealType,
      consumedAt: consumedAt,
    );
    await state.logMeal(meal);
    if (!mounted) return;
    _showSnack('Logged ${food.name} to ${_formatMealType(mealType)}');
  }

  Future<void> _logFromTemplate(AppState state, MealTemplateRecord tpl) async {
    final now = DateTime.now();
    final meal = MealLogRecord(
      localId:
          'meal-${now.millisecondsSinceEpoch}-${tpl.localId.hashCode.abs()}',
      name: tpl.name,
      calories: tpl.calories,
      protein: tpl.protein,
      carbs: tpl.carbs,
      fat: tpl.fat,
      mealType: tpl.mealType,
      consumedAt: _timestampForSelectedDate(),
    );
    await state.logMeal(meal);
    if (!mounted) return;
    _showSnack('Re-logged ${tpl.name}');
  }

  Future<void> _saveMealAsTemplate(AppState state, MealLogRecord meal) async {
    final tpl = MealTemplateRecord(
      localId:
          'tpl-${meal.name.toLowerCase().hashCode.abs()}-${meal.calories.round()}',
      name: meal.name,
      mealType: meal.mealType,
      calories: meal.calories,
      protein: meal.protein,
      carbs: meal.carbs,
      fat: meal.fat,
    );
    await state.saveMealTemplate(tpl);
    if (!mounted) return;
    _showSnack('Saved "${meal.name}" as quick template');
  }

  Future<void> _deleteTemplate(AppState state, MealTemplateRecord tpl) async {
    await state.deleteMealTemplate(tpl);
    if (!mounted) return;
    _showSnack('Deleted template "${tpl.name}"');
  }

  Future<void> _deleteMeal(AppState state, MealLogRecord meal) async {
    await state.deleteMeal(meal);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(GrindMessage(
        content: Text('Removed ${meal.name}'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            final restored = await state.undoDeleteMeal(meal.localId);
            if (mounted && !restored) _showSnack('The undo window has ended.');
          },
        ),
      ));
  }

  int _mealCopySequence = 0;

  Future<void> _duplicateMeal(AppState state, MealLogRecord meal) async {
    await state.logMeal(MealLogRecord(
      localId:
          'meal-copy-${DateTime.now().microsecondsSinceEpoch}-${_mealCopySequence++}',
      name: meal.name,
      calories: meal.calories,
      protein: meal.protein,
      carbs: meal.carbs,
      fat: meal.fat,
      mealType: meal.mealType,
      consumedAt: meal.consumedAt,
    ));
    if (mounted) _showSnack('Duplicated ${meal.name}');
  }

  Future<void> _openHydrationGoalDialog(AppState state) async {
    final targetCtrl = TextEditingController(
      text: state.todayHydration.targetMl.toString(),
    );
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => GlassAlert(
        title: const Text(
          'Daily Hydration Goal',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: targetCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Daily Target (ml)',
              hintText: '1000 - 8000 ml (e.g. 3000)',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter target in ml';
              final n = int.tryParse(v.trim());
              if (n == null || n < 1000 || n > 8000) {
                return 'Enter between 1000 and 8000 ml';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: GrindColors.neutralMark),
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final ml = int.parse(targetCtrl.text.trim());
              await state.setHydrationTargetMl(ml);
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              _showSnack('Hydration goal set to $ml ml');
            },
            child: const Text('Save Goal'),
          ),
        ],
      ),
    );

    targetCtrl.dispose();
  }

  Future<void> _openEditTargetsDialog(AppState state) async {
    final current = state.nutritionTargets;
    final calCtrl =
        TextEditingController(text: current.calories.round().toString());
    final proCtrl =
        TextEditingController(text: current.protein.round().toString());
    final carbCtrl =
        TextEditingController(text: current.carbs.round().toString());
    final fatCtrl = TextEditingController(text: current.fat.round().toString());
    String selectedGoal = _normalizeGoalType(current.goalType);
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return GlassAlert(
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
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800),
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
                            onSelected: (_) => GrindHaptics.select(
                                selectedGoal,
                                e.key,
                                (next) =>
                                    setDialogState(() => selectedGoal = next)),
                            selectedColor: GrindColors.red,
                            backgroundColor: _cardColor(ctx),
                            side: BorderSide(
                              color: selected
                                  ? GrindColors.red
                                  : _borderColor(ctx),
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
                        decoration:
                            const InputDecoration(labelText: 'Protein (g)'),
                        validator: (v) => _validatePositive(v, min: 20),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: carbCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Carbs (g)'),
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
                  style: FilledButton.styleFrom(),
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
                    unawaited(GrindHaptics.light());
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

  Future<void> _openTdeeCalculatorModal(AppState state) async {
    final user = state.currentUser;
    final defaultWeight = user?.currentWeightKg ??
        (state.bodyMetrics.isNotEmpty ? state.bodyMetrics.first.weight : 72.0);
    final ageCtrl = TextEditingController(text: '${user?.age ?? 25}');
    final weightCtrl = TextEditingController(
      text: defaultWeight == defaultWeight.roundToDouble()
          ? defaultWeight.round().toString()
          : defaultWeight.toStringAsFixed(1),
    );
    final heightCtrl = TextEditingController(
      text: '${(user?.heightCm ?? 175).round()}',
    );
    final formKey = GlobalKey<FormState>();

    final String userGender = user?.gender ?? 'male';
    String gender =
        (userGender == 'female' || userGender == 'other') ? userGender : 'male';
    final String userActivity = user?.activityLevel ?? 'moderate';
    String activityLevel =
        _activityLabels.containsKey(userActivity) ? userActivity : 'moderate';
    String goal = _normalizeGoalType(state.nutritionTargets.goalType);
    final int freq = user?.trainingFrequency ?? 4;

    var result = AppState.calculateFitnessPlan(
      weightKg: defaultWeight,
      heightCm: user?.heightCm ?? 175.0,
      age: user?.age ?? 25,
      gender: gender,
      activityLevel: activityLevel,
      goal: goal,
      trainingFrequency: freq,
    );
    bool calculatingOnline = false;
    bool syncedFromCloud = false;

    await showGlassSheet<void>(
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

            Future<void> runCalculation({bool tryCloud = true}) async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final ageVal = int.parse(ageCtrl.text.trim());
              final wVal = double.parse(weightCtrl.text.trim());
              final hVal = double.parse(heightCtrl.text.trim());

              final localCalc = AppState.calculateFitnessPlan(
                weightKg: wVal,
                heightCm: hVal,
                age: ageVal,
                gender: gender,
                activityLevel: activityLevel,
                goal: goal,
                trainingFrequency: freq,
              );

              setSheetState(() {
                result = localCalc;
                syncedFromCloud = false;
                if (tryCloud && state.isCloudUser && state.isOnline) {
                  calculatingOnline = true;
                }
              });

              if (tryCloud && state.isCloudUser && state.isOnline) {
                try {
                  final res = await ApiService.instance.recalculateTdee({
                    'age': ageVal,
                    'gender': gender,
                    'weight': wVal,
                    'currentWeight': wVal,
                    'height': hVal,
                    'heightCm': hVal,
                    'activityLevel': activityLevel,
                    'goal': goal,
                    'trainingFrequency': freq,
                  });
                  final payload = res['data'] is Map
                      ? Map<String, dynamic>.from(res['data'] as Map)
                      : res;
                  final cloudBmr = (payload['bmr'] as num?)?.round();
                  final cloudTdee = (payload['tdee'] as num?)?.round();
                  final targetsRaw = payload['targets'] is Map
                      ? Map<String, dynamic>.from(payload['targets'] as Map)
                      : (payload['nutritionTargets'] is Map
                          ? Map<String, dynamic>.from(
                              payload['nutritionTargets'] as Map,
                            )
                          : payload);
                  final cloudTargets = NutritionTargets.fromJson(targetsRaw);
                  if (!ctx.mounted) return;
                  setSheetState(() {
                    result = (
                      bmr: cloudBmr ?? localCalc.bmr,
                      tdee: cloudTdee ?? localCalc.tdee,
                      targets: cloudTargets.calories >= 800
                          ? cloudTargets
                          : localCalc.targets,
                      recommendedSplit: (payload['recommendedSplit'] ??
                              localCalc.recommendedSplit)
                          .toString(),
                    );
                    syncedFromCloud = true;
                    calculatingOnline = false;
                  });
                } catch (_) {
                  if (!ctx.mounted) return;
                  setSheetState(() => calculatingOnline = false);
                }
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 20 + inset),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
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
                                Theme.of(context).brightness == Brightness.dark
                                    ? GrindColors.darkBorderBright
                                    : GrindColors.lightBorder,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'TDEE & Macro Calculator',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (syncedFromCloud)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: GrindColors.neutralMark
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Text(
                                'Saved',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Gender',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final g in ['male', 'female', 'other'])
                            ChoiceChip(
                              label: Text(
                                '${g[0].toUpperCase()}${g.substring(1)}',
                              ),
                              selected: gender == g,
                              onSelected: (_) {
                                if (gender == g) return;
                                unawaited(GrindHaptics.selection());
                                setSheetState(() => gender = g);
                                runCalculation(tryCloud: false);
                              },
                              selectedColor: GrindColors.red,
                              backgroundColor: _cardColor(ctx),
                              side: BorderSide(
                                color: gender == g
                                    ? GrindColors.red
                                    : _borderColor(ctx),
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: gender == g
                                    ? Colors.white
                                    : Theme.of(ctx).colorScheme.onSurface,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: ageCtrl,
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(labelText: 'Age'),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 13 || n > 99) {
                                  return '13-99';
                                }
                                return null;
                              },
                              onChanged: (_) => runCalculation(tryCloud: false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: weightCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                  labelText: 'Weight (kg)'),
                              validator: (v) {
                                final n = double.tryParse((v ?? '').trim());
                                if (n == null || n < 25 || n > 300) {
                                  return '25-300';
                                }
                                return null;
                              },
                              onChanged: (_) => runCalculation(tryCloud: false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: heightCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                  labelText: 'Height (cm)'),
                              validator: (v) {
                                final n = double.tryParse((v ?? '').trim());
                                if (n == null || n < 100 || n > 250) {
                                  return '100-250';
                                }
                                return null;
                              },
                              onChanged: (_) => runCalculation(tryCloud: false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: activityLevel,
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'Activity Level'),
                        items: _activityLabels.entries
                            .map(
                              (e) => DropdownMenuItem<String>(
                                value: e.key,
                                child: Text(
                                  e.value,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setSheetState(() => activityLevel = v);
                          runCalculation(tryCloud: false);
                        },
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Goal',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _goalTypeLabels.entries.map((e) {
                          final selected = goal == e.key;
                          return ChoiceChip(
                            label: Text(e.value),
                            selected: selected,
                            onSelected: (_) {
                              if (goal == e.key) return;
                              unawaited(GrindHaptics.selection());
                              setSheetState(() => goal = e.key);
                              runCalculation(tryCloud: false);
                            },
                            selectedColor: GrindColors.red,
                            backgroundColor: _cardColor(ctx),
                            side: BorderSide(
                              color: selected
                                  ? GrindColors.red
                                  : _borderColor(ctx),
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
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _cardColor(ctx),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderColor(ctx)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'CALCULATED PLAN',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                TextButton(
                                  onPressed: calculatingOnline
                                      ? null
                                      : () => runCalculation(tryCloud: true),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                  ),
                                  child: calculatingOnline
                                      ? const SizedBox.square(
                                          dimension: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            semanticsLabel: 'Recalculating',
                                          ),
                                        )
                                      : const Text('Recalculate'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildCalcBadge(
                                    ctx,
                                    label: 'BMR',
                                    value: '${result.bmr} kcal',
                                    color: GrindColors.neutralMark,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildCalcBadge(
                                    ctx,
                                    label: 'TDEE',
                                    value: '${result.tdee} kcal',
                                    color: GrindColors.neutralMark,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildCalcBadge(
                                    ctx,
                                    label: 'TARGET',
                                    value:
                                        '${result.targets.calories.round()} kcal',
                                    color: GrindColors.red,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildCalcBadge(
                                    ctx,
                                    label: 'Protein',
                                    value: '${result.targets.protein.round()}g',
                                    color: GrindColors.neutralMark,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildCalcBadge(
                                    ctx,
                                    label: 'Carbs',
                                    value: '${result.targets.carbs.round()}g',
                                    color: GrindColors.neutralMark,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildCalcBadge(
                                    ctx,
                                    label: 'Fat',
                                    value: '${result.targets.fat.round()}g',
                                    color: GrindColors.neutralMark,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Suggested Split: ${result.recommendedSplit}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _mutedColor(ctx),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }
                            await runCalculation(tryCloud: false);
                            await state.updateNutritionTargets(result.targets);
                            unawaited(GrindHaptics.light());
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            _showSnack(
                              'Applied targets: ${result.targets.calories.round()} kcal • P ${result.targets.protein.round()}g',
                            );
                          },
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: const Text(
                            'Apply Targets',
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

    ageCtrl.dispose();
    weightCtrl.dispose();
    heightCtrl.dispose();
  }

  Widget _buildCalcBadge(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _mutedColor(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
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

    await showGlassSheet<void>(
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
                          width: 42,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? GrindColors.darkBorderBright
                                    : GrindColors.lightBorder,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Log Custom Meal',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Meal Name',
                          hintText: 'e.g. Steak Bowl with Rice',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a meal name'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Meal Type',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800),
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
                            onSelected: (_) => GrindHaptics.select(
                                selectedType,
                                type,
                                (next) =>
                                    setSheetState(() => selectedType = next)),
                            selectedColor: GrindColors.red,
                            backgroundColor: _cardColor(ctx),
                            side: BorderSide(
                              color: selected
                                  ? GrindColors.red
                                  : _borderColor(ctx),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration:
                                  const InputDecoration(labelText: 'Calories'),
                              validator: (v) => _validateNonNegative(v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: proCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                  labelText: 'Protein (g)'),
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
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration:
                                  const InputDecoration(labelText: 'Carbs (g)'),
                              validator: (v) => _validateNonNegative(v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: fatCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration:
                                  const InputDecoration(labelText: 'Fat (g)'),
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
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(formKey.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  setSheetState(() => saving = true);
                                  final now = DateTime.now();
                                  final meal = MealLogRecord(
                                    localId:
                                        'meal-${now.millisecondsSinceEpoch}',
                                    name: nameCtrl.text.trim(),
                                    calories: double.parse(calCtrl.text.trim()),
                                    protein: double.parse(proCtrl.text.trim()),
                                    carbs: double.parse(carbCtrl.text.trim()),
                                    fat: double.parse(fatCtrl.text.trim()),
                                    mealType: selectedType,
                                    consumedAt: _timestampForSelectedDate(),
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
    bool searchingOnline = false;
    List<FoodCatalogItem> onlineResults = [];
    String? onlineError;
    String lastCloudQuery = '';

    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final offlineFiltered = _filterCatalog(
              state.foodCatalog,
              modalQuery,
              modalCategory,
            );
            final offlineKeys = offlineFiltered
                .map(
                    (e) => '${e.name.toLowerCase()}|${e.serving.toLowerCase()}')
                .toSet();
            final cloudFiltered = onlineResults.where((item) {
              final key =
                  '${item.name.toLowerCase()}|${item.serving.toLowerCase()}';
              if (offlineKeys.contains(key)) return false;
              if (modalCategory != 'all' &&
                  item.category.toLowerCase() != modalCategory &&
                  item.category.toLowerCase() != 'general') {
                return false;
              }
              return true;
            }).toList();

            final combinedEntries = <({FoodCatalogItem item, bool isCloud})>[
              ...cloudFiltered.map((e) => (item: e, isCloud: true)),
              ...offlineFiltered.map((e) => (item: e, isCloud: false)),
            ];

            Future<void> runCloudSearch() async {
              final q = modalQuery.trim();
              if (q.length < 2) return;
              setSheetState(() {
                searchingOnline = true;
                onlineError = null;
                lastCloudQuery = q;
              });
              try {
                final rawList = await ApiService.instance.searchFoodsOnline(q);
                final parsed = <FoodCatalogItem>[];
                for (final raw in rawList) {
                  if (raw is Map) {
                    final item = FoodCatalogItem.fromJson(
                        Map<String, dynamic>.from(raw));
                    if (item.name.trim().isNotEmpty) {
                      parsed.add(item);
                    }
                  }
                }
                if (!ctx.mounted) return;
                setSheetState(() {
                  onlineResults = parsed;
                  searchingOnline = false;
                  if (parsed.isEmpty) {
                    onlineError = 'No more foods found for "$q"';
                  }
                });
              } catch (_) {
                if (!ctx.mounted) return;
                setSheetState(() {
                  searchingOnline = false;
                  onlineError = 'Food search is unavailable right now';
                });
              }
            }

            final showCloudButton =
                state.isOnline && modalQuery.trim().length >= 2;
            final currentOnlineError = onlineError;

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
                          width: 42,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: Theme.of(ctx).brightness == Brightness.dark
                                ? GrindColors.darkBorderBright
                                : GrindColors.lightBorder,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Food Catalog (${state.foodCatalog.length} Offline)',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '${combinedEntries.length} shown',
                            style: TextStyle(
                                fontSize: 12, color: _mutedColor(ctx)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: modalSearchCtrl,
                        onChanged: (v) {
                          setSheetState(() {
                            modalQuery = v;
                            if (v.trim().length < 2 ||
                                v.trim() != lastCloudQuery) {
                              onlineResults = [];
                              onlineError = null;
                            }
                          });
                        },
                        decoration: InputDecoration(
                          hintText:
                              'Search 81 offline foods (e.g. chicken, oats, whey)...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: modalQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    modalSearchCtrl.clear();
                                    setSheetState(() {
                                      modalQuery = '';
                                      onlineResults = [];
                                      onlineError = null;
                                    });
                                  },
                                )
                              : null,
                        ),
                      ),
                      if (showCloudButton) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    searchingOnline ? null : runCloudSearch,
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: GrindColors.neutralMark
                                        .withValues(alpha: 0.6),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: searchingOnline
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.cloud_download_rounded,
                                        size: 18,
                                        color: GrindColors.neutralMark,
                                      ),
                                label: Text(
                                  searchingOnline
                                      ? 'Searching more foods...'
                                      : onlineResults.isNotEmpty
                                          ? 'More foods (${onlineResults.length} found) • Refresh'
                                          : 'Search more foods',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (currentOnlineError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              currentOnlineError,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: _mutedColor(ctx),
                              ),
                            ),
                          ),
                      ],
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
                                onSelected: (_) => GrindHaptics.select(
                                  modalMealType,
                                  type,
                                  (next) => setSheetState(() {
                                    modalMealType = next;
                                    _quickMealType = next;
                                  }),
                                ),
                                selectedColor: GrindColors.neutralMark,
                                backgroundColor: _cardColor(ctx),
                                side: BorderSide(
                                  color: selected
                                      ? GrindColors.neutralMark
                                      : _borderColor(ctx),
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
                                onSelected: GrindHaptics.choice(() =>
                                    setSheetState(
                                        () => modalCategory = entry.key)),
                                selectedColor: GrindColors.red,
                                checkmarkColor: Colors.white,
                                backgroundColor: _cardColor(ctx),
                                side: BorderSide(
                                  color: selected
                                      ? GrindColors.red
                                      : _borderColor(ctx),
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
                        child: combinedEntries.isEmpty
                            ? Center(
                                child: Text(
                                  'No foods match "$modalQuery"',
                                  style: TextStyle(color: _mutedColor(ctx)),
                                ),
                              )
                            : ListView.separated(
                                controller: scrollCtrl,
                                itemCount: combinedEntries.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final entry = combinedEntries[i];
                                  return _buildFoodRow(
                                    ctx,
                                    entry.item,
                                    isCloud: entry.isCloud,
                                    onTapLog: () async {
                                      await _openNutritionConfirmModal(
                                        state,
                                        entry.item,
                                        initialMealType: modalMealType,
                                      );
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
      final catOk =
          category == 'all' || item.category.toLowerCase() == category;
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
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        GrindMessage(
            content: Text(message), duration: const Duration(seconds: 2)),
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

    final totals = state.nutritionTotalsForDate(_selectedDate);
    final targets = state.nutritionTargets;
    final catalog = state.foodCatalog;
    final filteredFoods =
        _filterCatalog(catalog, _searchQuery, _selectedCategory);
    final inlineFoods =
        (_searchQuery.trim().isEmpty && _selectedCategory == 'all')
            ? filteredFoods.take(5).toList()
            : filteredFoods.take(12).toList();

    final selectedMeals = state.mealsForDate(_selectedDate);
    final recentMeals = state.meals
        .where((m) => !_isSameDay(m.consumedAt.toLocal(), _selectedDate))
        .take(15)
        .toList();
    final isToday = _isSameDay(_selectedDate, _dateOnly(DateTime.now()));
    final dateLabel = _formatDatePill(_selectedDate);

    final listContent = GrindPageContainer(
      child: GrindWarmList(
        padding: EdgeInsets.fromLTRB(
          GrindLayout.gutter(context),
          10 + MediaQuery.paddingOf(context).top,
          GrindLayout.gutter(context),
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          GrindPhotoBanner(
            photo: GrindPhoto.bowl,
            title: 'Nutrition',
            subtitle:
                '${(totals['calories'] ?? 0).round()} of ${targets.calories.round()} kcal',
          ),
          const SizedBox(height: 12),
          _LogFoodActions(
            onScan: () => _scanFood(state),
            onSearch: () => _openFullCatalogModal(state),
            onCustom: () => _openCustomMealModal(state),
          ),
          const SizedBox(height: 12),
          _buildDateSwitcherBar(context),
          if (selectedMeals.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: SendToUsersButton(
                  summary: 'Nutrition · $dateLabel\n'
                      '${selectedMeals.fold<num>(0, (sum, meal) => sum + meal.calories).round()} kcal · '
                      '${selectedMeals.fold<num>(0, (sum, meal) => sum + meal.protein).round()} g protein\n'
                      '${selectedMeals.map((meal) => meal.name).join(' · ')}'),
            ),
          const SizedBox(height: 12),
          GrindDarkPanel(
            builder: (context) =>
                _buildSummaryCard(context, state, totals, targets),
          ),
          const SizedBox(height: 16),
          _buildMealsHeader(
            context,
            title: isToday
                ? "TODAY'S LOGGED MEALS"
                : 'LOGGED MEALS • ${dateLabel.toUpperCase()}',
            count: selectedMeals.length,
          ),
          const SizedBox(height: 8),
          if (selectedMeals.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    isToday
                        ? 'Nothing logged yet today. Scan a barcode, search foods or add a custom meal.'
                        : 'Nothing logged on $dateLabel. Scan, search or add a custom meal to log to this day.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: _mutedColor(context)),
                  ),
                ),
              ),
            )
          else
            ...selectedMeals
                .map((meal) => _buildMealCard(context, state, meal)),
          const SizedBox(height: 14),
          MealSuggestionsPanel(
            state: state,
            date: _timestampForSelectedDate(),
            totals: MealMacros(totals['calories'] ?? 0, totals['protein'] ?? 0,
                totals['carbs'] ?? 0, totals['fat'] ?? 0),
            targets: targets,
            mealType: _quickMealType,
          ),
          const SizedBox(height: 14),
          _buildWeeklyConsistencyCard(context, state, targets),
          const SizedBox(height: 14),
          _buildHydrationCard(context, state),
          const SizedBox(height: 14),
          GrindDarkPanel(
            builder: (context) =>
                _buildChartsCard(context, state, totals, targets),
          ),
          const SizedBox(height: 14),
          _buildMealTemplatesSection(context, state),
          const SizedBox(height: 14),
          _buildQuickAddSection(
            context,
            state,
            catalog.length,
            filteredFoods.length,
            inlineFoods,
          ),
          if (recentMeals.isNotEmpty) ...[
            const SizedBox(height: 18),
            _buildMealsHeader(
              context,
              title: 'Recent meals',
              count: recentMeals.length,
            ),
            const SizedBox(height: 8),
            ...recentMeals.map(
              (meal) => _buildMealCard(context, state, meal, showDate: true),
            ),
          ],
        ],
      ),
    );

    if (hasParentScaffold) return listContent;

    return Scaffold(
      appBar: AppBar(
        title: const GrindBrandLogo(height: 24, maxWidth: 106),
        actions: [
          const HistoryCalendarButton(area: HistoryArea.meals),
        ],
      ),
      body: listContent,
    );
  }

  Widget _buildDateSwitcherBar(BuildContext context) {
    final today = _dateOnly(DateTime.now());
    final isToday = _isSameDay(_selectedDate, today);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: () => _selectDate(DateTime(_selectedDate.year,
                  _selectedDate.month, _selectedDate.day - 1)),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Center(
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: GrindColors.red,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            _formatDatePill(_selectedDate),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
                          color: GrindColors.red,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!isToday)
              TextButton(
                onPressed: () => _selectDate(today),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text(
                  'Today',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.red,
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Next day',
              onPressed: isToday
                  ? null
                  : () => _selectDate(DateTime(_selectedDate.year,
                      _selectedDate.month, _selectedDate.day + 1)),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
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
    final calRatio =
        targets.calories <= 0 ? 0.0 : (cal / targets.calories).clamp(0.0, 1.0);
    final remaining = (targets.calories - cal).round();
    final goalLabel =
        _goalTypeLabels[_normalizeGoalType(targets.goalType)] ?? 'Maintenance';
    final today = _dateOnly(DateTime.now());
    final headerTitle = _isSameDay(_selectedDate, today)
        ? "Today’s nutrition"
        : '${_formatDatePill(_selectedDate)} nutrition';

    return GrindSurfaceCard(
      radius: GrindRadii.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(headerTitle, style: GrindText.sectionTitle(context)),
              GrindStatusBadge(
                label: goalLabel,
                icon: Icons.flag_outlined,
                color: GrindColors.redTextOf(context),
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          FuelCore(macros: MealMacros(cal, pro, carb, fat), targets: targets),
          const SizedBox(height: 16),
          Row(
            children: [
              GrindRadialGauge(
                progress: calRatio,
                size: 86,
                strokeWidth: 8,
                accent: GrindColors.red,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(calRatio * 100).round()}%',
                      style: GrindText.metric(context, size: 17),
                    ),
                    Text(
                      'goal',
                      style:
                          TextStyle(fontSize: 10, color: _mutedColor(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${cal.round()}',
                            style: GrindText.metric(context, size: 26),
                          ),
                          TextSpan(
                            text: ' / ${targets.calories.round()} kcal',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: _mutedColor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      remaining >= 0
                          ? '$remaining kcal remaining today'
                          : '${remaining.abs()} kcal above daily target',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: remaining >= 0
                            ? _mutedColor(context)
                            : GrindColors.redTextOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: calRatio,
                        minHeight: 8,
                        backgroundColor: _borderColor(context),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          GrindColors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GrindAdaptiveTiles(
            minTileWidth: 75,
            children: [
              _buildMacroProgress(context,
                  label: 'Protein',
                  actual: pro,
                  target: targets.protein,
                  color: GrindColors.red),
              _buildMacroProgress(context,
                  label: 'Carbs',
                  actual: carb,
                  target: targets.carbs,
                  color: GrindColors.textOf(context)),
              _buildMacroProgress(context,
                  label: 'Fat',
                  actual: fat,
                  target: targets.fat,
                  color: _mutedColor(context)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openTdeeCalculatorModal(state),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.calculate_rounded, size: 16),
                label: const Text(
                  'TDEE Calc',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _openEditTargetsDialog(state),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  side: BorderSide(color: _borderColor(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text(
                  'Edit Targets',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// MacroFactor-inspired 7-day calorie & protein consistency summary computed
  /// strictly from real logged meals in [state.meals] against [targets].
  Widget _buildWeeklyConsistencyCard(
    BuildContext context,
    AppState state,
    NutritionTargets targets,
  ) {
    final today = _dateOnly(DateTime.now());
    final days = List<DateTime>.generate(
      7,
      (i) => today.subtract(Duration(days: 6 - i)),
    );

    final dailyCal = List<double>.filled(7, 0.0);
    final dailyPro = List<double>.filled(7, 0.0);
    final hasMeals = List<bool>.filled(7, false);

    for (final meal in state.meals) {
      final local = meal.consumedAt.toLocal();
      final mealDay = _dateOnly(local);
      final diff = mealDay.difference(days.first).inDays;
      if (diff >= 0 && diff < 7) {
        dailyCal[diff] += meal.calories;
        dailyPro[diff] += meal.protein;
        hasMeals[diff] = true;
      }
    }

    int daysTracked = 0;
    double sumCal = 0;
    double sumPro = 0;
    double adherenceSum = 0;

    for (var i = 0; i < 7; i++) {
      if (!hasMeals[i]) continue;
      daysTracked++;
      sumCal += dailyCal[i];
      sumPro += dailyPro[i];
      if (targets.calories > 0) {
        final dayScore =
            (1.0 - (dailyCal[i] - targets.calories).abs() / targets.calories)
                .clamp(0.0, 1.0);
        adherenceSum += dayScore;
      }
    }

    final avgCalories = daysTracked > 0 ? sumCal / daysTracked : 0.0;
    final avgProtein = daysTracked > 0 ? sumPro / daysTracked : 0.0;
    final double? adherencePct = (daysTracked > 0 && targets.calories > 0)
        ? (adherenceSum / daysTracked) * 100.0
        : null;

    double? weightKg;
    if (state.bodyMetrics.isNotEmpty) {
      final sorted = List<BodyMetricRecord>.from(state.bodyMetrics)
        ..sort((a, b) => b.date.compareTo(a.date));
      if (sorted.first.weight > 0) {
        weightKg = sorted.first.weight;
      }
    }
    if ((weightKg == null || weightKg <= 0) &&
        (state.currentUser?.currentWeightKg ?? 0) > 0) {
      weightKg = state.currentUser!.currentWeightKg;
    }
    final double? proteinPerKg =
        (weightKg != null && weightKg > 0 && daysTracked > 0)
            ? avgProtein / weightKg
            : null;

    final badgeColor =
        daysTracked >= 5 ? GrindColors.red : _mutedColor(context);

    final tiles = <({String label, String value, String sub, Color accent})>[
      (
        label: 'Days Tracked',
        value: '$daysTracked / 7',
        sub: daysTracked == 0 ? 'Log meals to track' : 'Last 7 days',
        accent: badgeColor,
      ),
      (
        label: 'Avg Daily Kcal',
        value: daysTracked > 0 ? '${avgCalories.round()}' : '—',
        sub: 'Target ${targets.calories.round()} kcal',
        accent: GrindColors.red,
      ),
      (
        label: 'Avg Protein',
        value: daysTracked > 0 ? '${avgProtein.round()}g' : '—',
        sub: 'Target ${targets.protein.round()}g',
        accent: GrindColors.neutralMark,
      ),
      (
        label: 'Target Adherence',
        value: adherencePct != null ? '${adherencePct.round()}%' : '—',
        sub: adherencePct == null
            ? 'Needs logged days'
            : adherencePct >= 85
                ? 'On-target consistency'
                : 'Room to tighten',
        accent: adherencePct == null
            ? _mutedColor(context)
            : adherencePct >= 85
                ? GrindColors.neutralMark
                : adherencePct >= 65
                    ? GrindColors.neutralMark
                    : GrindColors.red,
      ),
      if (weightKg != null && weightKg > 0)
        (
          label: 'Protein / kg',
          value: proteinPerKg != null
              ? '${proteinPerKg.toStringAsFixed(1)} g/kg'
              : '—',
          sub: 'At ${weightKg.toStringAsFixed(1)} kg',
          accent: GrindColors.neutralMark,
        ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Last 7 days',
                      style: GrindText.sectionTitle(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rolling 7-day average vs ${targets.calories.round()} kcal • ${targets.protein.round()}g target',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _mutedColor(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '$daysTracked/7 days',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // 7-day mini adherence bar strip
            Row(
              children: List.generate(7, (i) {
                final day = days[i];
                final logged = hasMeals[i];
                final cal = dailyCal[i];
                final ratio = (targets.calories > 0 && logged)
                    ? (cal / targets.calories).clamp(0.08, 1.2)
                    : 0.0;
                final diffRatio = (targets.calories > 0 && logged)
                    ? (cal - targets.calories).abs() / targets.calories
                    : 1.0;
                final barColor = !logged
                    ? _borderColor(context)
                    : diffRatio <= 0.15
                        ? GrindColors.red
                        : GrindColors.textOf(context);
                final weekdayLabel =
                    _weekdayNames[day.weekday - 1].substring(0, 1);
                final isTodayBar = i == 6;

                return Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 36,
                        width: 14,
                        alignment: Alignment.bottomCenter,
                        decoration: BoxDecoration(
                          color: _borderColor(context).withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: logged
                            ? FractionallySizedBox(
                                heightFactor: (ratio / 1.2).clamp(0.12, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: barColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        weekdayLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              isTodayBar ? FontWeight.w900 : FontWeight.w700,
                          color: isTodayBar
                              ? GrindColors.red
                              : _mutedColor(context),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
            const SizedBox(height: 14),
            GrindAdaptiveTiles(
              minTileWidth: 116,
              children: [
                for (final tile in tiles)
                  _buildConsistencyStatTile(
                    context,
                    label: tile.label,
                    value: tile.value,
                    subtitle: tile.sub,
                    accent: tile.accent,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsistencyStatTile(
    BuildContext context, {
    required String label,
    required String value,
    required String subtitle,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: _mutedColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: GrindText.metric(context, size: 17),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: _mutedColor(context),
            ),
          ),
        ],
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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style:
                GrindText.mono(context, size: 10, color: _mutedColor(context)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${actual.round()} / ${target.round()}g',
              style: GrindText.metric(context, size: 15),
            ),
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

  Widget _buildHydrationCard(BuildContext context, AppState state) {
    final hydration = state.todayHydration;
    final ratio = hydration.targetMl <= 0
        ? 0.0
        : (hydration.amountMl / hydration.targetMl).clamp(0.0, 1.0);
    final pct = hydration.targetMl <= 0
        ? 0
        : ((hydration.amountMl / hydration.targetMl) * 100).round();
    final totalCups = (hydration.targetMl / 250).ceil().clamp(4, 16);
    final filledCups = (hydration.amountMl / 250).floor();
    final goalReached = hydration.amountMl >= hydration.targetMl;
    final accent = GrindColors.redTextOf(context);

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
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child:
                      Icon(Icons.water_drop_rounded, color: accent, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Hydration',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        '${hydration.amountMl} / ${hydration.targetMl} ml ($pct%)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _mutedColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: state.hydrationRemindersEnabled
                      ? 'Water reminders every 2 hours on'
                      : 'Water reminders every 2 hours off',
                  isSelected: state.hydrationRemindersEnabled,
                  onPressed: () async {
                    final next = !state.hydrationRemindersEnabled;
                    await state.setHydrationReminders(next);
                    if (state.hydrationRemindersEnabled == next) {
                      unawaited(GrindHaptics.selection());
                    }
                    _showSnack(next
                        ? 'Water reminders every 2 hours from 11 AM until you hit your goal.'
                        : 'Water reminders turned off.');
                  },
                  icon: Icon(Icons.notifications_off_outlined,
                      color: _mutedColor(context)),
                  selectedIcon:
                      Icon(Icons.notifications_active_rounded, color: accent),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openHydrationGoalDialog(state),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    side: BorderSide(color: _borderColor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 14),
                  label: const Text(
                    'Goal',
                    style:
                        TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 9,
                backgroundColor: _borderColor(context),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  '$filledCups / $totalCups cups (250 ml)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _mutedColor(context),
                  ),
                ),
                if (goalReached)
                  const Text(
                    'Daily Goal Hit!',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(totalCups, (i) {
                final filled = i < filledCups;
                // Tap a cup to fill up to it; tap the last filled cup to
                // empty it again.
                final cups = filled && i == filledCups - 1 ? i : i + 1;
                return Semantics(
                  button: true,
                  selected: filled,
                  label:
                      'Cup ${i + 1} of $totalCups, ${filled ? 'full' : 'empty'}',
                  child: InkWell(
                    onTap: () {
                      state.setWaterCups(cups);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: filled
                            ? accent
                            : Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: filled ? accent : _borderColor(context),
                        ),
                      ),
                      child: Icon(
                        filled
                            ? Icons.local_drink_rounded
                            : Icons.local_drink_outlined,
                        size: 17,
                        color: filled ? Colors.white : _mutedColor(context),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => state.addWaterMl(250),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      side: BorderSide(color: accent.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      '+250 ml',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => state.addWaterMl(500),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      '+500 ml',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: hydration.amountMl == 0
                      ? null
                      : () async {
                          await state.resetTodayHydration();
                          _showSnack('Today hydration reset');
                        },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    side: BorderSide(color: _borderColor(context)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Reset',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartsCard(
    BuildContext context,
    AppState state,
    Map<String, double> totals,
    NutritionTargets targets,
  ) {
    final pro = totals['protein'] ?? 0;
    final carb = totals['carbs'] ?? 0;
    final fat = totals['fat'] ?? 0;
    final proCal = pro * 4.0;
    final carbCal = carb * 4.0;
    final fatCal = fat * 9.0;
    final totalMacroCal = proCal + carbCal + fatCal;

    final proPct = totalMacroCal <= 0 ? 0.0 : (proCal / totalMacroCal) * 100;
    final carbPct = totalMacroCal <= 0 ? 0.0 : (carbCal / totalMacroCal) * 100;
    final fatPct = totalMacroCal <= 0 ? 0.0 : (fatCal / totalMacroCal) * 100;

    final today = _dateOnly(DateTime.now());
    final anchorEnd =
        _selectedDate.isBefore(today.subtract(const Duration(days: 6)))
            ? _selectedDate
            : today;
    final days = List<DateTime>.generate(
      7,
      (i) => anchorEnd.subtract(Duration(days: 6 - i)),
    );
    final dayCals = days
        .map((d) => state.nutritionTotalsForDate(d)['calories'] ?? 0.0)
        .toList();
    final maxDayCal = dayCals.fold<double>(0, (prev, c) => math.max(prev, c));
    final rawMaxY = math.max(
      1200.0,
      math.max(targets.calories * 1.15, maxDayCal * 1.15),
    );
    final yInterval = ((rawMaxY / 4) / 250).ceil() * 250.0;
    final maxY = yInterval * 4;
    final avg7d = (dayCals.fold<double>(0, (s, c) => s + c) / 7).round();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Text('Macro breakdown', style: GrindText.sectionTitle(context)),
                Text(
                  'Avg $avg7d kcal/d',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _mutedColor(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final (label, grams, percent) in [
              ('Protein', pro, proPct),
              ('Carbs', carb, carbPct),
              ('Fat', fat, fatPct),
            ]) ...[
              _buildLegendRow(context,
                  label: label, grams: grams, pct: percent),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: (percent / 100).clamp(0.0, 1.0),
                color: GrindColors.textOf(context),
                backgroundColor: GrindColors.cardElevatedOf(context),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 16),
            Divider(color: _borderColor(context), height: 1),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Text(
                  '7-Day Calorie Intake',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _mutedColor(context),
                  ),
                ),
                Text(
                  'Target: ${targets.calories.round()} kcal',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: GrindColors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  minY: 0,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: _borderColor(context),
                      strokeWidth: 1,
                    ),
                  ),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (targets.calories > 0 && targets.calories <= maxY)
                        HorizontalLine(
                          y: targets.calories,
                          color: GrindColors.red.withValues(alpha: 0.65),
                          strokeWidth: 1.5,
                          dashArray: [5, 4],
                        ),
                    ],
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => GrindColors.darkSurface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final idx = group.x.toInt().clamp(0, days.length - 1);
                        final d = days[idx];
                        final lbl = '${d.day} ${_monthNames[d.month - 1]}';
                        return BarTooltipItem(
                          '$lbl: ${rod.toY.round()} kcal',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        interval: yInterval,
                        getTitlesWidget: (value, meta) {
                          if (value < 0) return const SizedBox.shrink();
                          final label = value >= 1000
                              ? '${(value / 1000).toStringAsFixed(value % 1000 == 0 ? 0 : 1)}k'
                              : value.round().toString();
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: _mutedColor(context),
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        getTitlesWidget: (value, meta) {
                          final idx = value.round();
                          if (idx < 0 || idx >= days.length) {
                            return const SizedBox.shrink();
                          }
                          final d = days[idx];
                          final isSelected = _isSameDay(d, _selectedDate);
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _weekdayNames[d.weekday - 1],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                                color: isSelected
                                    ? GrindColors.red
                                    : _mutedColor(context),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(7, (i) {
                    final c = dayCals[i];
                    final isSelected = _isSameDay(days[i], _selectedDate);
                    final Color barColor;
                    if (c <= 0) {
                      barColor = _borderColor(context);
                    } else if (c > targets.calories * 1.1) {
                      barColor = GrindColors.neutralMark;
                    } else if (c >= targets.calories * 0.85) {
                      barColor = GrindColors.neutralMark;
                    } else {
                      barColor = isSelected
                          ? GrindColors.red
                          : GrindColors.neutralMark;
                    }
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: c,
                          width: 18,
                          color: barColor,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: maxY,
                            color: _borderColor(context).withValues(alpha: 0.3),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendRow(
    BuildContext context, {
    required String label,
    required double grams,
    required double pct,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
        Flexible(
          child: Text(
            '${grams.round()}g (${pct.round()}%)',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _mutedColor(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMealTemplatesSection(BuildContext context, AppState state) {
    final templates = state.mealTemplates;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Text(
                  'Meal templates (${templates.length})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  '1-tap re-log',
                  style: TextStyle(fontSize: 11, color: _mutedColor(context)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (templates.isEmpty)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.bookmark_add_outlined,
                      size: 18,
                      color: _mutedColor(context),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tap the bookmark icon on any logged meal to save a reusable 1-tap meal template.',
                        style: TextStyle(
                          fontSize: 12,
                          color: _mutedColor(context),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                height: 118 +
                    (MediaQuery.textScalerOf(context).scale(32) - 32)
                        .clamp(0.0, double.infinity),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: templates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final tpl = templates[i];
                    return InkWell(
                      onTap: () => _logFromTemplate(state, tpl),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 205,
                        padding: const EdgeInsets.fromLTRB(12, 8, 6, 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        GrindColors.red.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    _formatMealType(tpl.mealType),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: GrindColors.red,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                InkWell(
                                  onTap: () => _deleteTemplate(state, tpl),
                                  borderRadius: BorderRadius.circular(99),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: _mutedColor(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tpl.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Spacer(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${tpl.calories.round()} kcal • P ${tpl.protein.round()}g',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _mutedColor(context),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.add_circle_rounded,
                                  size: 18,
                                  color: GrindColors.red,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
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
      key: const ValueKey('nutrition-quick-add'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quick-add food',
                        style: GrindText.sectionTitle(context)),
                    Text(
                      'Log to ${_formatMealType(_quickMealType)} · ${_formatDatePill(_selectedDate)}',
                      style: GrindText.caption(context),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => _openFullCatalogModal(state),
                  style: TextButton.styleFrom(
                    foregroundColor: GrindColors.redTextOf(context),
                  ),
                  child: Text('Browse foods ($totalCatalogCount)'),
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
                      onSelected: (_) => GrindHaptics.select(
                          _quickMealType,
                          type,
                          (next) => setState(() => _quickMealType = next)),
                      selectedColor: GrindColors.red,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      side: BorderSide(
                        color:
                            selected ? GrindColors.red : _borderColor(context),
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
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => _lookupSmartNutrition(state, v),
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText:
                    'Search or lookup foods (chicken, eggs, rice, oats...)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Smart Nutrition Lookup',
                            icon: const Icon(Icons.auto_awesome_rounded,
                                color: GrindColors.red, size: 19),
                            onPressed: () =>
                                _lookupSmartNutrition(state, _searchQuery),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                        ],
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
                      onSelected: (_) => GrindHaptics.select(
                          _selectedCategory,
                          entry.key,
                          (next) => setState(() => _selectedCategory = next)),
                      selectedColor: GrindColors.red,
                      checkmarkColor: Colors.white,
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      side: BorderSide(
                        color:
                            selected ? GrindColors.red : _borderColor(context),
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
                  'No matching foods found. Try "Browse All" or "Custom Meal".',
                  style: TextStyle(color: _mutedColor(context), fontSize: 13),
                ),
              )
            else ...[
              ...items.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _buildFoodRow(
                      context,
                      item,
                      onTapLog: () => _openNutritionConfirmModal(
                        state,
                        item,
                        initialMealType: _quickMealType,
                      ),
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
                  side:
                      BorderSide(color: GrindColors.red.withValues(alpha: 0.6)),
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
    bool isCloud = false,
  }) {
    return InkWell(
      onTap: onTapLog,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCloud
                ? GrindColors.neutralMark.withValues(alpha: 0.45)
                : _borderColor(context),
          ),
        ),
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
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isCloud) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color:
                                GrindColors.neutralMark.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'ONLINE',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${item.serving} • ${item.calories.round()} kcal • P ${item.protein.round()}g • C ${item.carbs.round()}g • F ${item.fat.round()}g',
                    style:
                        TextStyle(fontSize: 11.5, color: _mutedColor(context)),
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
                  Icon(Icons.restaurant_menu_rounded,
                      size: 14, color: GrindColors.red),
                  SizedBox(width: 4),
                  Text(
                    'View & Log',
                    style: TextStyle(
                      color: GrindColors.red,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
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
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
            overflow: TextOverflow.ellipsis,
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
    final isSavedTemplate = state.mealTemplates.any(
      (t) =>
          t.name.toLowerCase() == meal.name.toLowerCase() &&
          t.calories.round() == meal.calories.round(),
    );

    return Dismissible(
      key: ValueKey(meal.localId),
      background: _mealSwipeCue(context, duplicate: true),
      secondaryBackground: _mealSwipeCue(context, duplicate: false),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await _duplicateMeal(state, meal);
        } else {
          await _deleteMeal(state, meal);
        }
        return false;
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openNutritionConfirmModal(
            state,
            FoodCatalogItem(
              name: meal.name,
              serving: '100g',
              servingGrams: 100,
              calories: meal.calories,
              protein: meal.protein,
              carbs: meal.carbs,
              fat: meal.fat,
              category: 'logged',
            ),
            initialMealType: meal.mealType,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            child: Row(
              children: [
                GrindPhotoThumb(GrindPhoto.forMeal(meal.mealType), size: 52),
                const SizedBox(width: 12),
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
                        style: TextStyle(
                            fontSize: 11.5, color: _mutedColor(context)),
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
                  tooltip: 'Save as Template',
                  onPressed: () => _saveMealAsTemplate(state, meal),
                  icon: Icon(
                    isSavedTemplate
                        ? Icons.bookmark_added_rounded
                        : Icons.bookmark_add_outlined,
                    color: isSavedTemplate
                        ? GrindColors.neutralMark
                        : _mutedColor(context),
                    size: 20,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Meal actions',
                  onSelected: (action) {
                    if (action == 'duplicate') {
                      _duplicateMeal(state, meal);
                    } else {
                      _deleteMeal(state, meal);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'duplicate', child: Text('Duplicate meal')),
                    PopupMenuItem(value: 'delete', child: Text('Delete meal')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _mealSwipeCue(BuildContext context, {required bool duplicate}) =>
      Container(
        alignment: duplicate
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: GrindColors.cardElevatedOf(context),
        child: Icon(duplicate ? Icons.content_copy : Icons.delete_outline),
      );

  Widget _buildSyncBadge(bool synced) {
    if (synced) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: GrindColors.neutralMark.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_done_rounded,
                size: 11, color: GrindColors.neutralMark),
            SizedBox(width: 3),
            Text(
              'Saved',
              style: TextStyle(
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
        color: GrindColors.neutralMark.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(99),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded,
              size: 11, color: GrindColors.neutralMark),
          SizedBox(width: 3),
          Text(
            'Offline',
            style: TextStyle(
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
        .map((part) =>
            part.isEmpty ? '' : '${part[0].toUpperCase()}${part.substring(1)}')
        .join('-');
  }
}

class _ConfirmMacroTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ConfirmMacroTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: label == 'Calories'
                  ? (isDark ? Colors.white : GrindColors.lightText)
                  : color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Round +/- control for the portion field, legible in both themes.
class _PortionStepButton extends StatelessWidget {
  const _PortionStepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: GrindColors.red.withValues(alpha: enabled ? .12 : .05),
        shape: CircleBorder(
          side: BorderSide(
              color: GrindColors.red.withValues(alpha: enabled ? .45 : .15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  GrindHaptics.selection();
                  onPressed!();
                },
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              size: 24,
              color: enabled
                  ? GrindColors.redTextOf(context)
                  : GrindColors.mutedOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// The three ways to log food, labelled so each is obvious at a glance.
class _LogFoodActions extends StatelessWidget {
  const _LogFoodActions(
      {required this.onScan, required this.onSearch, required this.onCustom});

  final VoidCallback onScan;
  final VoidCallback onSearch;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _LogFoodTile(
              icon: Icons.qr_code_scanner_rounded,
              label: 'Scan barcode',
              hint: 'Packaged food',
              primary: true,
              onTap: onScan,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LogFoodTile(
              icon: Icons.manage_search_rounded,
              label: 'Search foods',
              hint: 'Food catalog',
              onTap: onSearch,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _LogFoodTile(
              icon: Icons.edit_note_rounded,
              label: 'Custom meal',
              hint: 'Your own values',
              onTap: onCustom,
            ),
          ),
        ],
      );
}

class _LogFoodTile extends StatelessWidget {
  const _LogFoodTile(
      {required this.icon,
      required this.label,
      required this.hint,
      required this.onTap,
      this.primary = false});

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : GrindColors.textOf(context);
    return Material(
      color: primary ? GrindColors.red : GrindColors.cardOf(context),
      borderRadius: BorderRadius.circular(GrindRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          GrindHaptics.selection();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: primary
              ? const BoxDecoration(gradient: GrindColors.ember)
              : BoxDecoration(
                  border: Border.all(color: GrindColors.borderOf(context)),
                  borderRadius: BorderRadius.circular(GrindRadii.card),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: fg, size: 26),
              const SizedBox(height: 10),
              Text(label,
                  style: GrindText.body(context, size: 14, color: fg)
                      .copyWith(fontWeight: FontWeight.w800, height: 1.2)),
              Text(hint,
                  style: GrindText.caption(context,
                      color: primary
                          ? Colors.white.withValues(alpha: .82)
                          : GrindColors.mutedOf(context))),
            ],
          ),
        ),
      ),
    );
  }
}

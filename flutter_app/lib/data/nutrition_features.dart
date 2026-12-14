import '../models/app_models.dart';

class MealMacros {
  const MealMacros(this.calories, this.protein, this.carbs, this.fat);

  const MealMacros.zero() : this(0, 0, 0, 0);

  final double calories, protein, carbs, fat;

  factory MealMacros.food(FoodCatalogItem item) =>
      MealMacros(item.calories, item.protein, item.carbs, item.fat);

  factory MealMacros.meal(MealLogRecord meal) =>
      MealMacros(meal.calories, meal.protein, meal.carbs, meal.fat);

  factory MealMacros.template(MealTemplateRecord meal) =>
      MealMacros(meal.calories, meal.protein, meal.carbs, meal.fat);

  MealMacros operator +(MealMacros other) => MealMacros(
      calories + other.calories,
      protein + other.protein,
      carbs + other.carbs,
      fat + other.fat);

  MealMacros operator *(double scale) =>
      MealMacros(calories * scale, protein * scale, carbs * scale, fat * scale);

  List<double> get values => [calories, protein, carbs, fat];

  static bool validNumber(double? value,
          {double min = 0, double max = 100000}) =>
      value != null && value.isFinite && value >= min && value <= max;
}

class PlatePortion {
  const PlatePortion(this.name, this.amount, this.basis, {this.unit = 'g'});
  final String name;
  final double amount;
  final MealMacros basis;
  final String unit;

  factory PlatePortion.food(FoodCatalogItem food) => PlatePortion(food.name,
      food.servingGrams, MealMacros.food(food) * (1 / food.servingGrams));

  MealMacros get macros => basis * amount;

  PlatePortion withAmount(double value) =>
      PlatePortion(name, value, basis, unit: unit);

  Map<String, Object> toJson() =>
      {'name': name, 'amount': amount, 'basis': basis.values, 'unit': unit};

  static PlatePortion? decode(Object? raw) {
    if (raw is! Map ||
        raw['name'] is! String ||
        raw['amount'] is! num ||
        raw['basis'] is! List ||
        raw['unit'] is! String) {
      return null;
    }
    final values = (raw['basis'] as List)
        .whereType<num>()
        .map((n) => n.toDouble())
        .toList();
    final amount = (raw['amount'] as num).toDouble();
    if (values.length != 4 ||
        !values.every((n) => MealMacros.validNumber(n)) ||
        !MealMacros.validNumber(amount, min: .001)) {
      return null;
    }
    return PlatePortion(raw['name'] as String, amount,
        MealMacros(values[0], values[1], values[2], values[3]),
        unit: raw['unit'] as String);
  }
}

MealMacros plateMacros(Iterable<PlatePortion> plate) =>
    plate.fold(const MealMacros.zero(), (sum, item) => sum + item.macros);

class LocalRecipe {
  const LocalRecipe(this.id, this.name, this.servings, this.ingredients);
  final String id, name;
  final int servings;
  final List<PlatePortion> ingredients;

  MealMacros get perServing => plateMacros(ingredients) * (1 / servings);

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'servings': servings,
        'ingredients': ingredients.map((item) => item.toJson()).toList()
      };

  static List<LocalRecipe> decode(Object? data) => [
        if (data is List)
          for (final raw in data)
            if (raw is Map &&
                raw['id'] is String &&
                raw['name'] is String &&
                raw['servings'] is int &&
                (raw['servings'] as int) > 0 &&
                raw['ingredients'] is List)
              LocalRecipe(
                  raw['id'] as String,
                  raw['name'] as String,
                  raw['servings'] as int,
                  (raw['ingredients'] as List)
                      .map(PlatePortion.decode)
                      .whereType<PlatePortion>()
                      .toList()),
      ];
}

typedef MealOption = ({String name, MealMacros macros, String reason});
String mealNameKey(String name) => name.trim().toLowerCase();

List<MealOption> mealSuggestions({
  required Iterable<MealLogRecord> logs,
  required Iterable<MealTemplateRecord> templates,
  required Iterable<LocalRecipe> recipes,
  required Iterable<FoodCatalogItem> catalog,
  required double caloriesLeft,
  required double proteinLeft,
}) {
  if (caloriesLeft <= 0 || proteinLeft <= 0) return const [];
  final hasHistory = logs.isNotEmpty;
  final candidates = <({String name, MealMacros macros, String source})>[
    if (hasHistory) ...[
      for (final log in logs)
        (
          name: log.name,
          macros: MealMacros.meal(log),
          source: 'Previously logged'
        ),
      for (final template in templates)
        (
          name: template.name,
          macros: MealMacros.template(template),
          source: 'Saved template'
        ),
      for (final recipe in recipes)
        (
          name: recipe.name,
          macros: recipe.perServing,
          source: 'One recipe serving'
        ),
    ] else
      for (final food in catalog)
        (
          name: food.name,
          macros: MealMacros.food(food),
          source: 'Food catalog · ${food.serving}'
        ),
  ];
  final matches = candidates
      .where((item) =>
          item.macros.protein > 0 &&
          item.macros.calories > 0 &&
          item.macros.calories <= caloriesLeft)
      .toList()
    ..sort((a, b) {
      final fit = (a.macros.protein - proteinLeft)
          .abs()
          .compareTo((b.macros.protein - proteinLeft).abs());
      if (fit != 0) return fit;
      final calories = a.macros.calories.compareTo(b.macros.calories);
      return calories == 0 ? a.name.compareTo(b.name) : calories;
    });
  final seen = <String>{};
  return [
    for (final item
        in matches.where((item) => seen.add(mealNameKey(item.name))).take(5))
      (
        name: item.name,
        macros: item.macros,
        reason:
            '${item.source} · ${item.macros.protein.round()} g protein within ${caloriesLeft.round()} kcal remaining'
      ),
  ];
}

int mealTimeWindow(DateTime date) {
  final hour = date.toLocal().hour;
  return hour < 5
      ? 0
      : hour < 11
          ? 1
          : hour < 15
              ? 2
              : hour < 19
                  ? 3
                  : 4;
}

List<MealOption> usualMeals(Iterable<MealLogRecord> logs, DateTime now) {
  final start = now.subtract(const Duration(days: 30));
  final groups = <String, List<MealLogRecord>>{};
  for (final log in logs) {
    if (log.consumedAt.isBefore(start) ||
        log.consumedAt.isAfter(now) ||
        mealTimeWindow(log.consumedAt) != mealTimeWindow(now)) {
      continue;
    }
    groups.putIfAbsent(mealNameKey(log.name), () => []).add(log);
  }
  final matched = groups.values.where((group) => group.length >= 3).toList()
    ..sort((a, b) {
      final count = b.length.compareTo(a.length);
      return count == 0 ? a.first.name.compareTo(b.first.name) : count;
    });
  return [
    for (final group in matched)
      (() {
        group.sort((a, b) => b.consumedAt.compareTo(a.consumedAt));
        return (
          name: group.first.name,
          macros: MealMacros.meal(group.first),
          reason:
              'Logged ${group.length} times around this hour in the last 30 days'
        );
      })(),
  ];
}

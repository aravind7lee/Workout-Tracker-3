import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/nutrition_features.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/food_barcode_scanner.dart';
import '../widgets/glass.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/visual_viewport.dart';

const localRecipeKey = 'recipes';
const _mealTypes = ['breakfast', 'lunch', 'dinner', 'snack'];
String _macros(MealMacros m) =>
    '${m.calories.round()} kcal · ${m.protein.toStringAsFixed(1)} g P · '
    '${m.carbs.toStringAsFixed(1)} g C · ${m.fat.toStringAsFixed(1)} g F';

typedef _FuelLayer = ({String name, double amount, double target, Color color});

// Keep a decimal for logged grams and preserve additional entered precision.
String _fuelGrams(double amount) =>
    amount.toStringAsFixed(3).replaceFirst(RegExp(r'0{1,2}$'), '');

class FuelCore extends StatefulWidget {
  const FuelCore({super.key, required this.macros, required this.targets});
  final MealMacros macros;
  final NutritionTargets targets;

  @override
  State<FuelCore> createState() => _FuelCoreState();
}

class _FuelCoreState extends State<FuelCore>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        VisualViewport {
  late final _wave = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2300));
  bool _animate = false;
  bool _inForeground = true;

  bool get _motionEnabled => _animate && _inForeground && insideVisualViewport;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inForeground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
            WidgetsBinding.instance.lifecycleState == null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate = !GrindLayout.reduceMotion(context) &&
        TickerMode.of(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _syncWave();
  }

  @override
  void didUpdateWidget(FuelCore oldWidget) {
    super.didUpdateWidget(oldWidget);
    checkVisualViewport();
    _syncWave();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_inForeground == foreground) return;
    setState(() => _inForeground = foreground);
    _syncWave();
  }

  @override
  void visualViewportChanged() {
    setState(_syncWave);
  }

  void _syncWave() {
    final macros = widget.macros;
    final targets = widget.targets;
    final partial = (macros.protein > 0 && macros.protein < targets.protein) ||
        (macros.carbs > 0 && macros.carbs < targets.carbs) ||
        (macros.fat > 0 && macros.fat < targets.fat);
    if (_motionEnabled && partial) {
      if (!_wave.isAnimating) _wave.repeat();
    } else {
      _wave.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final macros = widget.macros;
    final targets = widget.targets;
    final layers = <_FuelLayer>[
      (
        name: 'Fat',
        amount: macros.fat,
        target: targets.fat,
        color: GrindColors.fuelFatOf(context)
      ),
      (
        name: 'Carbs',
        amount: macros.carbs,
        target: targets.carbs,
        color: GrindColors.deltaOf(context)
      ),
      (
        name: 'Protein',
        amount: macros.protein,
        target: targets.protein,
        color: GrindColors.redTextOf(context)
      ),
    ];
    final surface = GrindColors.cardElevatedOf(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Fuel core', style: GrindText.sectionTitle(context)),
      const SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 61,
            child: RepaintBoundary(
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: GrindColors.cardShadow(context,
                        glow: GrindColors.redTextOf(context)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: TickerMode(
                      enabled: _motionEnabled,
                      child: Stack(fit: StackFit.passthrough, children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final layer in layers)
                              Expanded(
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(
                                      end: layer.target > 0
                                          ? (layer.amount / layer.target)
                                              .clamp(0, 1)
                                              .toDouble()
                                          : 0),
                                  duration: _motionEnabled
                                      ? const Duration(milliseconds: 320)
                                      : Duration.zero,
                                  curve: Curves.easeOutCubic,
                                  builder: (context, fill, _) => CustomPaint(
                                    key: ValueKey('fuel-${layer.name}-liquid'),
                                    painter: _FuelLayerPainter(
                                        fill, layer.color, surface, _wave),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(
                                  color: GrindColors.borderOf(context)),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: .04),
                                  Colors.white.withValues(alpha: .36),
                                  Colors.white.withValues(alpha: 0),
                                  Colors.black.withValues(alpha: .13),
                                ],
                                stops: const [0, .18, .52, 1],
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final layer in layers)
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 72),
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                  color: layer.color, shape: BoxShape.circle)),
                          const SizedBox(width: 6),
                          Expanded(
                              child: Text(layer.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))),
                        ]),
                        Text(
                            '${_fuelGrams(layer.amount)} / ${layer.target.toString().replaceFirst(RegExp(r"\.0$"), "")} g',
                            style: GrindText.caption(context,
                                color: GrindColors.textOf(context))),
                        if (layer.target > 0 && layer.amount > layer.target)
                          Text(
                              '↑ ${_fuelGrams(layer.amount - layer.target)} g over target',
                              style: TextStyle(
                                  color: GrindColors.mutedOf(context),
                                  fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
            ],
          )),
        ]),
      ),
      if (layers.every((layer) => layer.amount <= 0))
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text('Log a meal to start filling your fuel core.'),
        ),
    ]);
  }
}

class _FuelLayerPainter extends CustomPainter {
  _FuelLayerPainter(this.fill, this.color, this.track, this.phase)
      : super(repaint: phase);
  final double fill;
  final Color color, track;
  final Animation<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = track);
    if (fill > 0) {
      final surface = size.height * (1 - fill);
      final amplitude = math.min(4.0, math.min(surface, size.height - surface));
      final edge = Path();
      for (var i = 0; i <= 16; i++) {
        final x = size.width * i / 16;
        final y = surface +
            amplitude * math.sin(2 * math.pi * (i / 16 - phase.value));
        if (i == 0) {
          edge.moveTo(x, y);
        } else {
          edge.lineTo(x, y);
        }
      }
      final liquid = Path.from(edge)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
          liquid,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(color, Colors.white, .28)!,
                color,
                Color.lerp(color, Colors.black, .28)!
              ],
            ).createShader(bounds));
      canvas.drawPath(
          edge,
          Paint()
            ..color = Colors.white.withValues(alpha: .56)
            ..strokeWidth = 1.4
            ..style = PaintingStyle.stroke);
    }
    canvas.drawLine(
        Offset(0, size.height - .5),
        Offset(size.width, size.height - .5),
        Paint()..color = Colors.black.withValues(alpha: .27));
  }

  @override
  bool shouldRepaint(_FuelLayerPainter old) =>
      fill != old.fill ||
      color != old.color ||
      track != old.track ||
      phase != old.phase;
}

class NutritionWorkbench extends StatefulWidget {
  const NutritionWorkbench(
      {super.key,
      required this.state,
      required this.consumedAt,
      this.recipeLab = false});
  final AppState state;
  final DateTime consumedAt;
  final bool recipeLab;

  @override
  State<NutritionWorkbench> createState() => _NutritionWorkbenchState();
}

class _NutritionWorkbenchState extends State<NutritionWorkbench> {
  late var _recipes = _loadRecipes();
  final _plate = <PlatePortion>[];
  final _name = TextEditingController();
  final _servings = TextEditingController(text: '1');
  LocalRecipe? _editing;
  int _plateArrival = 0;
  bool _editor = false;
  bool _busy = false;
  String _mealType = 'lunch';
  String? _error;

  AppState get _state => widget.state;

  Future<List<LocalRecipe>> _loadRecipes() async =>
      LocalRecipe.decode((await _state.loadFeatureData())[localRecipeKey]);

  @override
  void dispose() {
    _name.dispose();
    _servings.dispose();
    super.dispose();
  }

  Future<void> _writeRecipes(
      List<LocalRecipe> Function(List<LocalRecipe>) change) async {
    final saved = await _state.updateFeatureData(
        localRecipeKey,
        (raw) => change(LocalRecipe.decode(raw))
            .map((item) => item.toJson())
            .toList());
    if (mounted) {
      setState(() {
        _recipes = Future.value(LocalRecipe.decode(saved));
      });
    }
  }

  void _edit(LocalRecipe? recipe) {
    setState(() {
      _editor = true;
      _editing = recipe;
      _error = null;
      _name.text = recipe?.name ?? '';
      _servings.text = '${recipe?.servings ?? 1}';
      _plate
        ..clear()
        ..addAll(recipe?.ingredients ?? []);
    });
  }

  void _add(PlatePortion item) => setState(() {
        _plate.add(item);
        _plateArrival++;
        _error = null;
      });

  Future<void> _pick(String source, List<PlatePortion> options) async {
    final added = await showGlassSheet<PlatePortion>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => _PortionPicker(
          title: source, options: options, canDrag: !widget.recipeLab),
    );
    if (mounted && added != null) _add(added);
  }

  Future<void> _barcode() async {
    if (!_state.isOnline) {
      setState(() => _error =
          'Barcode lookup is offline. Use the catalog or enter the label manually.');
      return;
    }
    final result = await Navigator.push<Object>(
        context, MaterialPageRoute(builder: (_) => const FoodBarcodeScanner()));
    if (!mounted) return;
    if (result is FoodCatalogItem) {
      if (widget.recipeLab) {
        _add(PlatePortion.food(result));
      } else {
        await _pick('Scanned food', [PlatePortion.food(result)]);
      }
    }
    if (result == true) await _manual();
  }

  Future<void> _manual() async {
    final item = await showDialog<PlatePortion>(
      context: context,
      builder: (_) => const _ManualIngredient(),
    );
    if (mounted && item != null) _add(item);
  }

  Future<void> _changePortion(int index) async {
    final item = _plate[index];
    final value = await _numberDialog(context,
        title: 'Portion for ${item.name}',
        unit: item.unit,
        initial: item.amount);
    if (!mounted || value == null) return;
    final current = _plate.indexOf(item);
    if (current >= 0) setState(() => _plate[current] = item.withAmount(value));
  }

  void _stepPortion(int index, int direction) {
    final item = _plate[index];
    final step = item.unit == 'g' ? 5.0 : .25;
    final amount = (item.amount + step * direction).clamp(.001, 10000.0);
    setState(() => _plate[index] = item.withAmount(amount));
  }

  Widget _plateRow(int index, PlatePortion item) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${index + 1}. ${item.name}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(
              '${item.amount.toStringAsFixed(3).replaceFirst(RegExp(r"\.?0+$"), "")} ${item.unit} · ${item.macros.calories.round()} kcal'),
          Wrap(children: [
            IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 48, height: 48),
                tooltip: 'Decrease ${item.name} portion',
                onPressed: _busy || item.amount <= .001
                    ? null
                    : () => _stepPortion(index, -1),
                icon: const Icon(Icons.remove)),
            IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 48, height: 48),
                tooltip: 'Increase ${item.name} portion',
                onPressed: _busy || item.amount >= 10000
                    ? null
                    : () => _stepPortion(index, 1),
                icon: const Icon(Icons.add)),
            IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 48, height: 48),
                tooltip: 'Edit ${item.name} portion',
                onPressed: _busy ? null : () => _changePortion(index),
                icon: const Icon(Icons.edit_outlined)),
            IconButton(
                constraints:
                    const BoxConstraints.tightFor(width: 48, height: 48),
                key: ValueKey('plate-remove-$index'),
                tooltip: 'Remove ${item.name}',
                onPressed:
                    _busy ? null : () => setState(() => _plate.removeAt(index)),
                icon: const Icon(Icons.close)),
          ]),
        ]),
      );

  Future<void> _saveRecipe() async {
    final servings = int.tryParse(_servings.text);
    if (_name.text.trim().isEmpty ||
        _plate.isEmpty ||
        servings == null ||
        servings < 1 ||
        servings > 999) {
      setState(() =>
          _error = 'Enter a name, add ingredients and choose 1–999 servings.');
      return;
    }
    final recipe = LocalRecipe(
        _editing?.id ?? 'recipe-${DateTime.now().microsecondsSinceEpoch}',
        _name.text.trim(),
        servings,
        List.unmodifiable(_plate));
    await _perform(() async {
      await _writeRecipes((recipes) =>
          [recipe, ...recipes.where((item) => item.id != recipe.id)]);
      if (mounted) setState(() => _editor = false);
    });
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePlate({required bool template}) async {
    if (_plate.isEmpty) return;
    final macros = plateMacros(_plate);
    final name = _name.text.trim().isEmpty
        ? _plate.map((item) => item.name).join(' + ')
        : _name.text.trim();
    await _perform(() async {
      if (template) {
        await _state.saveMealTemplate(MealTemplateRecord(
          localId: 'plate-template-${DateTime.now().microsecondsSinceEpoch}',
          name: name,
          mealType: _mealType,
          calories: macros.calories,
          protein: macros.protein,
          carbs: macros.carbs,
          fat: macros.fat,
        ));
      } else {
        await _log(_state, name, macros, _mealType, widget.consumedAt);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
            content:
                Text(template ? 'Saved meal template.' : 'Logged plate.')));
      }
    });
  }

  Future<void> _logRecipe(LocalRecipe recipe) async {
    final count = await _numberDialog(context,
        title: 'Log ${recipe.name}', unit: 'servings', initial: 1);
    if (!mounted || count == null) return;
    final type = await showGlassSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => ListView(shrinkWrap: true, children: [
        for (final type in _mealTypes)
          ListTile(
              title: Text(type), onTap: () => Navigator.pop(context, type)),
      ]),
    );
    if (!mounted || type == null) return;
    await _perform(() async {
      await _log(_state, recipe.name, recipe.perServing * count, type,
          widget.consumedAt);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            GrindMessage(content: Text('Logged ${recipe.name}.')));
      }
    });
  }

  Future<void> _deleteRecipe(LocalRecipe recipe) async {
    final remove = await showDialog<bool>(
        context: context,
        builder: (context) => GlassAlert(
              title: Text('Delete ${recipe.name}?'),
              content: const Text(
                  'This removes the recipe. Logged meals stay in your history.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete')),
              ],
            ));
    if (!mounted || remove != true) return;
    await _perform(() => _writeRecipes(
        (recipes) => recipes.where((item) => item.id != recipe.id).toList()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.recipeLab ? 'Recipe lab' : 'Plate builder')),
        body: SafeArea(
            child: GrindPageContainer(
                child: FutureBuilder(
          future: _recipes,
          builder: (context, snapshot) {
            final recipes = snapshot.data ?? [];
            final editing = !widget.recipeLab || _editor;
            return ListView(padding: const EdgeInsets.all(16), children: [
              if (!editing && _error != null)
                Semantics(liveRegion: true, child: Text(_error!)),
              if (snapshot.hasError)
                TextButton(
                    onPressed: () => setState(() {
                          _recipes = _loadRecipes();
                        }),
                    child: const Text('Could not load recipes. Retry')),
              if (snapshot.connectionState == ConnectionState.waiting)
                const GrindSkeletonState(
                    label: 'Loading recipes',
                    layout: GrindSkeletonLayout.routine),
              if (editing)
                ..._buildEditor(context, recipes)
              else ...[
                if (recipes.isEmpty && snapshot.hasData)
                  GrindEmptyState(
                    compact: true,
                    icon: Icons.menu_book_rounded,
                    title: 'No recipes yet',
                    subtitle:
                        'Add ingredients once and get nutrition per serving every time.',
                    actionLabel: 'Create your first recipe',
                    onAction: _busy ? null : () => _edit(null),
                  )
                else
                  FilledButton(
                      onPressed: _busy ? null : () => _edit(null),
                      child: const Text('Create recipe')),
                for (final recipe in recipes) ...[
                  const SizedBox(height: 12),
                  GrindSurfaceCard(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(recipe.name, style: GrindText.sectionTitle(context)),
                      Text('Per serving · ${_macros(recipe.perServing)}'),
                      Wrap(spacing: 8, children: [
                        TextButton(
                            onPressed: _busy ? null : () => _logRecipe(recipe),
                            child: const Text('Log servings')),
                        TextButton(
                            onPressed: _busy ? null : () => _edit(recipe),
                            child: const Text('Edit')),
                        TextButton(
                            onPressed:
                                _busy ? null : () => _deleteRecipe(recipe),
                            child: const Text('Delete')),
                      ]),
                    ],
                  )),
                ],
              ],
            ]);
          },
        ))),
      );

  List<Widget> _buildEditor(BuildContext context, List<LocalRecipe> recipes) {
    final recipe = widget.recipeLab;
    final foods = _state.foodCatalog.map(PlatePortion.food).toList();
    final recentNames = <String>{};
    final recent = [
      for (final item in _state.meals)
        if (recentNames.add(mealNameKey(item.name)))
          PlatePortion(item.name, 1, MealMacros.meal(item), unit: 'serving'),
    ];
    final count = int.tryParse(_servings.text);
    final macros = plateMacros(_plate);
    final nameField = TextField(
      controller: _name,
      maxLength: 100,
      decoration: InputDecoration(
        labelText: recipe ? 'Recipe name' : 'Meal name (optional)',
      ),
    );
    return [
      if (recipe) ...[
        nameField,
        TextField(
          controller: _servings,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Servings'),
        ),
        const SizedBox(height: 12),
      ],
      GrindSurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(recipe ? 'Ingredients' : 'Your plate',
              style: GrindText.sectionTitle(context)),
          Text(
              recipe
                  ? _macros(macros)
                  : _macros(macros).replaceAllMapped(RegExp(r' g ([PCF])'),
                      (match) => '\u00a0g\u00a0${match[1]}'),
              key: recipe ? null : const ValueKey('plate-macros')),
          if (recipe && count != null && count > 0)
            Text('Per serving · ${_macros(macros * (1 / count))}'),
          if (!recipe) ...[
            const SizedBox(height: 8),
            _PlateDropTarget(
              portions: List.unmodifiable(_plate),
              onDrop: _busy ? null : _add,
              arrival: _plateArrival,
            ),
            if (_plate.isEmpty)
              const Text('Drag a food onto the plate or tap to add.')
            else if (macros.calories == 0)
              const Text(
                  'All items have 0 kcal. Equal pieces show what’s on your plate.')
            else if (_plate.any((item) => item.macros.calories == 0))
              const Text('Zero-calorie items are marked on the rim.'),
          ],
          if (recipe && _plate.isEmpty) const Text('Add an ingredient.'),
          if (recipe)
            for (final (index, item) in _plate.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.name),
                subtitle:
                    Text('${item.amount.toStringAsFixed(1)} ${item.unit}'),
                onTap: _busy ? null : () => _changePortion(index),
                trailing: IconButton(
                  tooltip: 'Remove ${item.name}',
                  icon: const Icon(Icons.close),
                  onPressed: _busy
                      ? null
                      : () => setState(() => _plate.removeAt(index)),
                ),
              ),
        ]),
      ),
      Wrap(spacing: 8, children: [
        TextButton(
            onPressed: _busy ? null : () => _pick('Food catalog', foods),
            child: const Text('Catalog')),
        if (!recipe) ...[
          TextButton(
              onPressed: _busy ? null : () => _pick('Recent meals', recent),
              child: const Text('Recent')),
          TextButton(
              onPressed: _busy
                  ? null
                  : () => _pick('Recipes', [
                        for (final item in recipes)
                          PlatePortion(item.name, 1, item.perServing,
                              unit: 'serving'),
                      ]),
              child: const Text('Recipes')),
        ],
        TextButton(
            onPressed: _busy ? null : _barcode, child: const Text('Barcode')),
        TextButton(
            onPressed: _busy ? null : _manual, child: const Text('Manual')),
      ]),
      if (!recipe && _plate.isNotEmpty)
        GrindSurfaceCard(
          child: Column(
            children: [
              for (final (index, item) in _plate.indexed)
                Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _plateRow(index, item)),
            ],
          ),
        ),
      if (!recipe)
        for (final item in [
          ...foods.take(3),
          ...recent.take(2),
          for (final value in recipes.take(2))
            PlatePortion(value.name, 1, value.perServing, unit: 'serving'),
        ])
          _DraggablePortion(
            item: item,
            child: ListTile(
                leading: const Icon(Icons.drag_indicator),
                title: Text(item.name),
                onTap: _busy ? null : () => _add(item)),
          ),
      if (!recipe) ...[
        nameField,
        DropdownButtonFormField<String>(
          initialValue: _mealType,
          decoration: const InputDecoration(labelText: 'Meal type'),
          items: [
            for (final type in _mealTypes)
              DropdownMenuItem(value: type, child: Text(type)),
          ],
          onChanged: _busy
              ? null
              : (type) => setState(() => _mealType = type ?? _mealType),
        ),
        const SizedBox(height: 12),
      ],
      if (_error case final message?)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(liveRegion: true, child: Text(message)),
        ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (recipe) ...[
          FilledButton(
              onPressed: _busy ? null : _saveRecipe,
              child: const Text('Save recipe')),
          TextButton(
              onPressed: _busy ? null : () => setState(() => _editor = false),
              child: const Text('Cancel')),
        ] else ...[
          FilledButton(
              onPressed: _busy || _plate.isEmpty
                  ? null
                  : () => _savePlate(template: false),
              child: const Text('Log plate')),
          OutlinedButton(
              onPressed: _busy || _plate.isEmpty
                  ? null
                  : () => _savePlate(template: true),
              child: const Text('Save as template')),
        ],
      ]),
    ];
  }
}

Future<MealLogRecord> _log(AppState state, String name, MealMacros macros,
    String mealType, DateTime time) async {
  final meal = MealLogRecord(
      localId: 'planned-meal-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      calories: macros.calories,
      protein: macros.protein,
      carbs: macros.carbs,
      fat: macros.fat,
      mealType: mealType,
      consumedAt: time);
  await state.logMeal(meal);
  return meal;
}

class _PortionPicker extends StatefulWidget {
  const _PortionPicker(
      {required this.title, required this.options, required this.canDrag});
  final String title;
  final List<PlatePortion> options;
  final bool canDrag;

  @override
  State<_PortionPicker> createState() => _PortionPickerState();
}

class _PortionPickerState extends State<_PortionPicker> {
  String _filter = '';
  @override
  Widget build(BuildContext context) {
    final filtered = widget.options
        .where((item) => mealNameKey(item.name).contains(_filter))
        .toList();
    return FractionallySizedBox(
      heightFactor: .76,
      child: LayoutBuilder(builder: (context, constraints) {
        final compact = widget.canDrag && constraints.maxHeight < 380;
        final drop = widget.canDrag
            ? Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 16),
                child: _PlateDropTarget(
                  portions: const [],
                  diameter: compact ? 76 : 100,
                  onDrop: (item) => Navigator.pop(context, item),
                ),
              )
            : null;
        final picker = Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              key: const ValueKey('portion-search'),
              decoration: InputDecoration(
                labelText: 'Search ${widget.title.toLowerCase()}',
              ),
              onChanged: (value) =>
                  setState(() => _filter = mealNameKey(value)),
            ),
          ),
          if (!compact && drop != null) drop,
          Expanded(
            child: ListView.builder(
              itemCount: filtered.isEmpty ? 1 : filtered.length,
              itemBuilder: (context, index) {
                if (filtered.isEmpty) {
                  return const ListTile(title: Text('No matching items'));
                }
                final item = filtered[index];
                final tile = ListTile(
                  leading:
                      widget.canDrag ? const Icon(Icons.drag_indicator) : null,
                  title: Text(item.name),
                  subtitle: Text(_macros(item.macros)),
                  onTap: () => Navigator.pop(context, item),
                );
                return widget.canDrag
                    ? _DraggablePortion(item: item, child: tile)
                    : tile;
              },
            ),
          ),
        ]);
        return compact
            ? Row(children: [
                SizedBox(width: 96, child: drop),
                Expanded(child: picker),
              ])
            : picker;
      }),
    );
  }
}

class _PlateDropTarget extends StatelessWidget {
  const _PlateDropTarget({
    required this.portions,
    required this.onDrop,
    this.arrival = 0,
    this.diameter = 208,
  });

  final List<PlatePortion> portions;
  final ValueChanged<PlatePortion>? onDrop;
  final int arrival;
  final double diameter;

  @override
  Widget build(BuildContext context) => DragTarget<PlatePortion>(
        onWillAcceptWithDetails: (_) => onDrop != null,
        onAcceptWithDetails: (details) => onDrop?.call(details.data),
        builder: (context, candidates, _) {
          final active = candidates.isNotEmpty;
          final accent = GrindColors.redTextOf(context);
          return Semantics(
            label: active ? 'Release to add to plate' : 'Plate drop target',
            child: Center(
                child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: diameter),
              child: AspectRatio(
                aspectRatio: 1,
                child: RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(arrival),
                    tween: Tween(begin: arrival == 0 ? 1 : 0, end: 1),
                    duration: GrindLayout.reduceMotion(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 270),
                    curve: Curves.easeOutCubic,
                    builder: (context, settle, _) => CustomPaint(
                      key: const ValueKey('drawn-plate'),
                      painter: _PlatePainter(
                        portions: portions,
                        settle: settle,
                        active: active,
                        rim: GrindColors.surfaceOf(context),
                        well: GrindColors.cardElevatedOf(context),
                        ink: GrindColors.textOf(context),
                        accent: accent,
                        colors: [
                          accent,
                          GrindColors.deltaOf(context),
                          GrindColors.fuelFatOf(context),
                          GrindColors.neutralMark,
                        ],
                      ),
                      child: portions.isEmpty
                          ? Icon(
                              active
                                  ? Icons.add_circle_outline
                                  : Icons.restaurant,
                              size: diameter < 150 ? 24 : 38,
                              color: active
                                  ? accent
                                  : GrindColors.mutedOf(context))
                          : null,
                    ),
                  ),
                ),
              ),
            )),
          );
        },
      );
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter({
    required this.portions,
    required this.settle,
    required this.active,
    required this.rim,
    required this.well,
    required this.ink,
    required this.accent,
    required this.colors,
  });

  final List<PlatePortion> portions;
  final double settle;
  final bool active;
  final Color rim, well, ink, accent;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;
    final surface = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
        center.translate(0, 4),
        radius,
        Paint()
          ..color = Colors.black.withValues(alpha: .23)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(rim, Colors.white, .2)!, rim, well],
          ).createShader(surface));
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = active ? accent : ink.withValues(alpha: .32)
          ..strokeWidth = active ? 4 : 1
          ..style = PaintingStyle.stroke);

    final portionRadius = radius * .79;
    canvas.drawCircle(center, portionRadius + 2, Paint()..color = well);
    canvas.drawCircle(
        center,
        portionRadius + 1,
        Paint()
          ..color = ink.withValues(alpha: .2)
          ..style = PaintingStyle.stroke);
    final amounts =
        portions.map((item) => math.max(0.0, item.macros.calories)).toList();
    var total = amounts.fold(0.0, (sum, item) => sum + item);
    if (total <= 0) {
      // When every food has zero calories, label equal presence on the plate.
      amounts.fillRange(0, amounts.length, 1);
      total = amounts.length.toDouble();
    }
    final plate = Rect.fromCircle(center: center, radius: portionRadius);
    var angle = -math.pi / 2;
    final markers = <(int, Offset, double)>[];
    for (final (index, amount) in amounts.indexed) {
      final sweep = 2 * math.pi * amount / total;
      final isNew = index == portions.length - 1;
      final shown = sweep * (isNew ? settle : 1);
      if (shown > 0) {
        final fill = colors[index % colors.length];
        final slice = Path()
          ..moveTo(center.dx, center.dy)
          ..arcTo(plate, angle, shown, false)
          ..close();
        canvas.drawPath(
            slice,
            Paint()
              ..shader = RadialGradient(
                colors: [
                  Color.lerp(fill, Colors.white, .17)!,
                  fill,
                  Color.lerp(fill, Colors.black, .24)!
                ],
                stops: const [0, .68, 1],
              ).createShader(plate));
        canvas.drawPath(
            slice,
            Paint()
              ..color = rim
              ..strokeWidth = 1.6
              ..style = PaintingStyle.stroke);
        if (shown >= .34 || portions.length == 1) {
          final middle = angle + shown / 2;
          markers.add((
            index + 1,
            center +
                Offset(math.cos(middle), math.sin(middle)) *
                    portionRadius *
                    .65,
            isNew ? settle : 1
          ));
        }
      }
      if (shown < .34 && (amount == 0 || !isNew || settle > .4)) {
        final markerAngle = amount == 0
            ? -math.pi / 2 + 2 * math.pi * index / amounts.length
            : angle + sweep / 2;
        final point = center +
            Offset(math.cos(markerAngle), math.sin(markerAngle)) * radius * .88;
        // Tiny and zero-calorie portions have a rim label without extra area.
        if (markers.every((marker) => (marker.$2 - point).distance >= 20)) {
          markers.add((index + 1, point, isNew ? settle : 1));
        }
      }
      angle += sweep;
    }
    for (final (index, point, alpha) in markers) {
      canvas.drawCircle(
          point, 9, Paint()..color = rim.withValues(alpha: alpha));
      final label = TextPainter(
        text: TextSpan(
            text: '$index',
            style: TextStyle(
                fontFamily: 'Inter',
                color: ink.withValues(alpha: alpha),
                fontSize: 10,
                fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, point - label.size.center(Offset.zero));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      portions != old.portions ||
      settle != old.settle ||
      active != old.active ||
      rim != old.rim ||
      well != old.well ||
      ink != old.ink ||
      accent != old.accent;
}

class _DraggablePortion extends StatelessWidget {
  const _DraggablePortion({required this.item, required this.child});
  final PlatePortion item;
  final Widget child;

  @override
  Widget build(BuildContext context) => LongPressDraggable<PlatePortion>(
        data: item,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        childWhenDragging: Opacity(opacity: .42, child: child),
        feedback: FractionalTranslation(
          translation: const Offset(-.5, -.9),
          child: Material(
            elevation: 9,
            color: GrindColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 185),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(item.name,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        ),
        child: child,
      );
}

Future<double?> _numberDialog(BuildContext context,
    {required String title, required String unit, required double initial}) {
  final form = GlobalKey<FormState>();
  var amount = initial;
  return showDialog<double>(
      context: context,
      builder: (context) => GlassAlert(
            title: Text(title),
            content: Form(
                key: form,
                child: TextFormField(
                  initialValue: initial.toString(),
                  decoration: InputDecoration(labelText: 'Amount ($unit)'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (value) =>
                      amount = double.tryParse(value) ?? double.nan,
                  validator: (_) =>
                      MealMacros.validNumber(amount, min: .001, max: 10000)
                          ? null
                          : 'Enter a positive amount up to 10,000.',
                )),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      Navigator.pop(context, amount);
                    }
                  },
                  child: const Text('Confirm')),
            ],
          ));
}

class _ManualIngredient extends StatefulWidget {
  const _ManualIngredient();
  @override
  State<_ManualIngredient> createState() => _ManualIngredientState();
}

class _ManualIngredientState extends State<_ManualIngredient> {
  final _form = GlobalKey<FormState>();
  String _name = '';
  final _values = <double?>[null, null, null, null, null];

  @override
  Widget build(BuildContext context) => GlassAlert(
        title: const Text('Manual ingredient'),
        content: SingleChildScrollView(
            child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                        maxLength: 100,
                        decoration: const InputDecoration(labelText: 'Name'),
                        onChanged: (value) => _name = value.trim(),
                        validator: (_) =>
                            _name.isEmpty ? 'Enter a name.' : null),
                    for (final (i, label) in [
                      'Portion (g)',
                      'Calories per 100 g',
                      'Protein per 100 g',
                      'Carbs per 100 g',
                      'Fat per 100 g'
                    ].indexed)
                      TextFormField(
                          decoration: InputDecoration(labelText: label),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (value) =>
                              _values[i] = double.tryParse(value),
                          validator: (_) => MealMacros.validNumber(_values[i],
                                  min: i == 0 ? .001 : 0,
                                  max: i == 0
                                      ? 10000
                                      : i == 1
                                          ? 950
                                          : 100)
                              ? null
                              : 'Enter a valid amount.'),
                  ],
                ))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                Navigator.pop(
                    context,
                    PlatePortion(
                        _name,
                        _values[0]!,
                        MealMacros(_values[1]!, _values[2]!, _values[3]!,
                                _values[4]!) *
                            .01));
              },
              child: const Text('Add ingredient')),
        ],
      );
}

class MealSuggestionsPanel extends StatefulWidget {
  const MealSuggestionsPanel(
      {super.key,
      required this.state,
      required this.date,
      required this.totals,
      required this.targets,
      required this.mealType});
  final AppState state;
  final DateTime date;
  final MealMacros totals;
  final NutritionTargets targets;
  final String mealType;

  @override
  State<MealSuggestionsPanel> createState() => _MealSuggestionsPanelState();
}

class _MealSuggestionsPanelState extends State<MealSuggestionsPanel> {
  late var _recipes = _load();
  final _logging = <(String, DateTime)>{};
  Object? _owner;

  Future<List<LocalRecipe>> _load() async => LocalRecipe.decode(
      (await widget.state.loadFeatureData())[localRecipeKey]);

  @override
  void initState() {
    super.initState();
    _owner = widget.state.currentUser?.id;
  }

  @override
  void didUpdateWidget(MealSuggestionsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_owner != widget.state.currentUser?.id) {
      _owner = widget.state.currentUser?.id;
      _recipes = _load();
      _logging.clear();
    }
  }

  Future<void> _logOption(MealOption option) async {
    final key = (mealNameKey(option.name), DateUtils.dateOnly(widget.date));
    if (!_logging.add(key)) return;
    setState(() {});
    final currentOwner = _owner;
    try {
      final meal = await _log(widget.state, option.name, option.macros,
          widget.mealType, widget.date);
      if (!mounted || _owner != currentOwner) return;
      ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
        content: Text('Logged ${option.name}.'),
        action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              if (_owner != currentOwner ||
                  widget.state.currentUser?.id != currentOwner) {
                return;
              }
              try {
                await widget.state.deleteMeal(meal);
                if (mounted) setState(() => _logging.remove(key));
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
                      content: const Text('Could not undo this meal.')));
                }
              }
            }),
      ));
    } catch (_) {
      if (mounted) {
        setState(() => _logging.remove(key));
        ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
            content: const Text('Could not log this meal. Try again.')));
      }
    }
  }

  Future<void> _open({required bool recipes}) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NutritionWorkbench(
            state: widget.state, consumedAt: widget.date, recipeLab: recipes)));
    if (mounted) {
      setState(() {
        _recipes = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final calories = widget.targets.calories - widget.totals.calories;
    final protein = widget.targets.protein - widget.totals.protein;
    final usuals = usualMeals(widget.state.meals, DateTime.now());
    return GrindSurfaceCard(
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(
              onPressed: () => _open(recipes: false),
              child: const Text('Plate builder')),
          OutlinedButton(
              onPressed: () => _open(recipes: true),
              child: const Text('Recipe lab')),
        ]),
        const SizedBox(height: 12),
        Text('What should I eat?', style: GrindText.sectionTitle(context)),
        if (calories <= 0 || protein <= 0)
          Text(protein <= 0
              ? 'Protein target reached.'
              : 'Calorie target reached.')
        else
          FutureBuilder(
            future: _recipes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(() {
                    _recipes = _load();
                  }),
                  child: const Text('Could not load local meals. Retry'),
                );
              }
              if (!snapshot.hasData) {
                return const GrindSkeletonState(
                    label: 'Loading meal suggestions',
                    layout: GrindSkeletonLayout.routine);
              }
              final suggestions = mealSuggestions(
                logs: widget.state.meals,
                templates: widget.state.mealTemplates,
                recipes: snapshot.data!,
                catalog: widget.state.foodCatalog,
                caloriesLeft: calories,
                proteinLeft: protein,
              );
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.state.meals.isEmpty)
                      const Text('Suggestions from the food catalog.'),
                    if (suggestions.isEmpty)
                      const Text(
                          'No listed portions fit the remaining calories.'),
                    for (final option in suggestions) _option(option),
                  ]);
            },
          ),
        const SizedBox(height: 12),
        Text('Your usuals', style: GrindText.sectionTitle(context)),
        if (usuals.isEmpty)
          const Text(
              'Meals logged at least three times around this hour appear here.')
        else
          for (final option in usuals.take(5)) _option(option),
      ],
    ));
  }

  Widget _option(MealOption option) {
    final already = _logging.contains(
            (mealNameKey(option.name), DateUtils.dateOnly(widget.date))) ||
        widget.state.mealsForDate(widget.date).any((meal) =>
            meal.localId.startsWith('planned-meal-') &&
            mealNameKey(meal.name) == mealNameKey(option.name));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(option.name),
      subtitle: Text(option.reason),
      trailing: Icon(already ? Icons.check : Icons.add_circle_outline),
      enabled: !already,
      onTap: already ? null : () => _logOption(option),
    );
  }
}

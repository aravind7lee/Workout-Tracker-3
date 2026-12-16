import 'package:grindx_app/data/qr_plan.dart';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/data/cardio_feature_metrics.dart';
import 'package:grindx_app/data/energy_battery.dart';
import 'package:grindx_app/data/nutrition_features.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/cardio_steps_screen.dart';
import 'package:grindx_app/screens/edit_home.dart';
import 'package:grindx_app/screens/main_shell.dart';
import 'package:grindx_app/services/gps_tracker_service.dart';
import 'package:grindx_app/screens/home_quick_fan.dart';
import 'package:grindx_app/screens/nutrition_workbench.dart';
import 'package:grindx_app/screens/qr_plan_sheets.dart';
import 'package:grindx_app/services/step_tracker_service.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/cardio_route_extras.dart';
import 'package:grindx_app/widgets/cardio_route_map.dart';
import 'package:grindx_app/widgets/energy_battery_card.dart';
import 'package:grindx_app/widgets/pull_to_load.dart';
import 'package:grindx_app/widgets/step_feature_cards.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

final _now = DateTime(2026, 12, 14, 10);
final _steps = DailyStepRecord(
    dateKey: '2026-12-14',
    measuredSteps: 5600,
    hourlyMeasuredSteps: const {8: 720, 9: 1480, 10: 2600},
    distanceKm: 4.3,
    updatedAt: _now);
final _points = [
  for (var i = 0; i < 9; i++)
    CardioRoutePoint(
      lat: .001 * (i % 3),
      lng: .001 * i,
      altitudeMeters: 52 + i * 4,
      movingSeconds: i * 15,
    ),
];
final _session = CardioSessionRecord(
    localId: 'morning',
    activityType: 'Running',
    title: 'Morning river run',
    durationMinutes: 17,
    routePoints: _points,
    distanceKm: 2.5,
    completedAt: _now);
final _plan = WorkoutPlanRecord(
    localId: 'test-plan',
    name: 'Push and pull',
    updatedAt: _now,
    exercises: const [
      PlanExerciseItem(
          name: 'Bench press', sets: 3, reps: '8-12', muscle: 'Chest'),
      PlanExerciseItem(
          name: 'Lat pulldown', sets: 4, reps: '10', muscle: 'Back'),
    ]);
const _foods = [
  FoodCatalogItem(
      name: 'Greek yogurt',
      serving: '100 g',
      calories: 60,
      protein: 10,
      carbs: 4,
      fat: 1,
      category: 'Dairy'),
  FoodCatalogItem(
      name: 'Tofu',
      serving: '100 g',
      calories: 130,
      protein: 15,
      carbs: 5,
      fat: 4,
      category: 'Protein'),
  FoodCatalogItem(
      name: 'Oats',
      serving: '100 g',
      calories: 370,
      protein: 13,
      carbs: 65,
      fat: 6,
      category: 'Grains'),
];

class _State extends AppState {
  _State(
      {this.hasRoutes = true,
      this.hasFoods = true,
      this.additionalFoods = const []});
  final List<FoodCatalogItem> additionalFoods;
  final bool hasRoutes, hasFoods;
  final values = <String, Object?>{};
  final _meals = <MealLogRecord>[];
  final savedTemplates = <MealTemplateRecord>[];
  int waterAdded = 0;
  DailyStepRecord steps = _steps;
  final importedPlans = <WorkoutPlanRecord>[];
  @override
  List<WorkoutPlanRecord> get plans => importedPlans;
  @override
  Future<void> savePlan(WorkoutPlanRecord plan) async =>
      importedPlans.add(plan);
  @override
  List<FoodCatalogItem> get foodCatalog =>
      hasFoods ? [..._foods, ...additionalFoods] : [];
  @override
  List<MealLogRecord> get meals => _meals;
  @override
  List<MealTemplateRecord> get mealTemplates => savedTemplates;
  @override
  DailyStepRecord get todayStepRecord => steps;
  @override
  Future<Map<String, Object?>> loadFeatureData() async => Map.of(values);
  @override
  Future<Object?> updateFeatureData(
          String name, Object? Function(Object?) update) async =>
      values[name] = update(values[name]);
  @override
  Future<({List<CardioSessionRecord> sessions, List<DailyStepRecord> steps})>
      loadCardioBackup() async => (
            sessions: hasRoutes ? [_session] : <CardioSessionRecord>[],
            steps: [steps]
          );
  @override
  List<MealLogRecord> mealsForDate(DateTime date) => _meals
      .where((meal) => DateUtils.isSameDay(date, meal.consumedAt))
      .toList();
  @override
  Future<void> logMeal(MealLogRecord meal) async => _meals.add(meal);
  @override
  Future<void> deleteMeal(MealLogRecord meal) async => _meals.remove(meal);
  @override
  Future<void> saveMealTemplate(MealTemplateRecord template) async =>
      savedTemplates.add(template);
  @override
  Future<void> addWaterMl(int amount) async => waterAdded += amount;
}

class _SignedInState extends _State {
  @override
  bool get isLoggedIn => true;
  @override
  UserProfile get currentUser =>
      UserProfile.offlineGuest().copyWith(onboardingCompleted: true);
}

class _RecordingState extends _State {
  bool recording = false;
  bool active = false;
  CardioRoutePoint position = _points[2];
  CardioSessionRecord? saved;

  @override
  List<CardioSessionRecord> get cardioSessions => [_session];
  @override
  bool get gpsSupportedPlatform => true;
  @override
  bool get cardioTrackGps => true;
  @override
  GpsTrackerStatus get gpsStatus => GpsTrackerStatus.active;
  @override
  CardioRoutePoint? get gpsLivePosition => active ? position : null;
  @override
  Future<CardioRoutePoint?> lastKnownCardioLocation() async => null;
  @override
  Future<CardioRoutePoint?> previewCardioLocation() async => null;
  @override
  String? get cardioRecordingId => active ? 'race-session' : null;
  @override
  List<CardioRoutePoint> get gpsRoutePoints =>
      active ? _points.take(3).toList() : [];
  @override
  double get gpsDistanceKm => active ? .22 : 0;
  @override
  int get gpsMovingSeconds => active ? 20 : 0;
  @override
  int get cardioElapsedSeconds => active ? 20 : 0;
  @override
  bool get cardioHasActiveSession => active;
  @override
  bool get cardioRunning => recording;

  @override
  Future<bool> toggleCardioTimer() async {
    recording = !recording;
    active = true;
    notifyListeners();
    return true;
  }

  @override
  Future<void> logCardioSession(CardioSessionRecord session) async =>
      saved = session;

  @override
  Future<void> resetCardioTimer() async {
    active = false;
    recording = false;
    notifyListeners();
  }

  void fixAt(CardioRoutePoint point) {
    position = point;
    notifyListeners();
  }
}

final _captures = Platform.environment['GRINDX_NEXT_CAPTURES'];
var _loadedFonts = false;

Future<GlobalKey> _mount(WidgetTester tester, Widget screen,
    {required _State state,
    int width = 320,
    bool dark = false,
    bool reduced = true,
    double scale = 2,
    double height = 900}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width.toDouble(), height);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.binding.setSurfaceSize(Size(width.toDouble(), height));
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  if (!_loadedFonts) {
    await tester.runAsync(() async {
      final font = FontLoader('Inter')
        ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await Future.wait([font.load(), icons.load()]);
    });
    _loadedFonts = true;
  }
  final key = GlobalKey();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: screen,
      ),
    ),
  ));
  await tester.pump();
  return key;
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String file) async {
  if (_captures == null) return;
  await tester.pump();
  await tester.runAsync(() async {
    await Directory(_captures!).create(recursive: true);
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    await File('$_captures/$file.png').writeAsBytes(png!.buffer.asUint8List());
  });
}

Widget _page(Widget child) => Scaffold(
    body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [child])));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _chooseFood(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(const ValueKey('portion-search')), name);
  await tester.pumpAndSettle();
  final options = find.descendant(
    of: find.byType(ListView).last,
    matching: find.text(name),
  );
  await _tap(tester, options);
}

Future<void> _disposePage(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

final _fixCaptures = Platform.environment['GRINDX_FIX_CAPTURES'];

Future<void> _fixShot(WidgetTester tester, GlobalKey key, String file) async {
  if (_fixCaptures case final directory?) {
    await tester.runAsync(() async {
      await Directory(directory).create(recursive: true);
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ImageByteFormat.png);
      image.dispose();
      await File('$directory/$file.png')
          .writeAsBytes(png!.buffer.asUint8List());
    });
  }
}

Future<List<int>> _paintBytes(WidgetTester tester, Finder finder) async =>
    (await tester.runAsync(() async {
      final boundary = tester
          .element(finder)
          .findAncestorRenderObjectOfType<RenderRepaintBoundary>()!;
      final image = await boundary.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;

Rect _inkBounds(List<int> bytes, Size size) {
  var left = size.width, top = size.height, right = 0.0, bottom = 0.0;
  final width = size.width.ceil();
  for (var y = 0; y < size.height; y++) {
    for (var x = 0; x < size.width; x++) {
      final index = (y * width + x) * 4;
      if (bytes[index + 3] <= 32) continue;
      if (x < left) left = x.toDouble();
      if (y < top) top = y.toDouble();
      if (x > right) right = x.toDouble();
      if (y > bottom) bottom = y.toDouble();
    }
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

void _expectFanFits(WidgetTester tester) {
  final screen = Offset.zero & tester.view.physicalSize;
  final bounds = <Rect>[];
  for (final action in ['set', 'meal', 'water', 'weight', 'run']) {
    final finder = find.byKey(ValueKey('quick-fan-$action'));
    final rect = tester.getRect(finder);
    expect(rect.shortestSide, closeTo(48, .001));
    expect(screen.inflate(.1).contains(rect.topLeft), isTrue);
    expect(screen.inflate(.1).contains(rect.bottomRight), isTrue);
    expect(bounds.any((other) => rect.overlaps(other)), isFalse);
    bounds.add(rect);
  }
}

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => Directory.systemTemp.path);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
  });
  for (final width in [320, 390, 600, 840]) {
    for (final dark in [false, true]) {
      for (final (scale, landscape) in [
        (1.0, false),
        (2.0, false),
        (1.0, true),
        (2.0, true),
      ]) {
        final suffix =
            '$width-${dark ? 'dark' : 'light'}-${(scale * 100).round()}';
        testWidgets(
            'Four fixes render with safe controls $suffix, landscape=$landscape',
            (tester) async {
          final state = _State();
          addTearDown(state.dispose);
          final capture = width <= 390 && !landscape;
          final key = await _mount(
            tester,
            _page(Column(children: [
              const FuelCore(
                macros: MealMacros(2300, 122, 208, 82),
                targets: NutritionTargets(),
              ),
              ElevationRibbon(points: _points, imperial: false),
              Builder(
                  builder: (context) => TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => NutritionWorkbench(
                                  state: state, consumedAt: _now),
                            )),
                        child: const Text('Open plate'),
                      )),
              Builder(
                  builder: (context) => TextButton(
                        onPressed: () => showHomeQuickFan(context, state),
                        child: const Text('Open fan'),
                      )),
            ])),
            state: state,
            width: width,
            dark: dark,
            scale: scale,
            height: landscape ? (width <= 390 ? 280 : 390) : 850,
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('12.0 g over target'), findsOneWidget);
          final liquid = find.byKey(const ValueKey('fuel-Protein-liquid'));
          expect(tester.getSize(liquid).height * 3, greaterThanOrEqualTo(180));
          if (capture) await _fixShot(tester, key, 'fuel-$suffix');

          final ribbon = find.byKey(const ValueKey('elevation-drawing'));
          await tester.ensureVisible(find.text('Elevation ribbon'));
          await tester.pumpAndSettle();
          expect(tester.getSize(ribbon).height, greaterThanOrEqualTo(220));
          if (capture) await _fixShot(tester, key, 'ribbon-$suffix');
          await _tap(tester, find.byTooltip('Rotate right'));

          await _tap(tester, find.text('Open plate'));
          final catalog = find.text('Catalog');
          if (catalog.evaluate().isEmpty) {
            await tester.scrollUntilVisible(catalog, 120,
                scrollable: find.byType(Scrollable).first);
          }
          await _tap(tester, catalog);
          await _chooseFood(tester, 'Tofu');
          await _tap(tester, find.text('Catalog'));
          await _chooseFood(tester, 'Oats');
          final plate = find.byKey(const ValueKey('drawn-plate'));
          if (plate.evaluate().isEmpty) {
            await tester.scrollUntilVisible(plate, -100,
                scrollable: find.byType(Scrollable).first);
          }
          await tester.ensureVisible(plate);
          await tester.pumpAndSettle();
          if (capture) {
            await tester.ensureVisible(find.text('Your plate'));
            await tester.pumpAndSettle();
            await _fixShot(tester, key, 'plate-$suffix');
          }
          final increase = find.byTooltip('Increase Tofu portion');
          if (increase.evaluate().isEmpty) {
            await tester.scrollUntilVisible(increase, 120,
                scrollable: find.byType(Scrollable).first);
          }
          expect(
              tester.getSize(increase).shortestSide, greaterThanOrEqualTo(48));
          await _tap(tester, increase);
          expect(find.textContaining('105 g · '), findsOneWidget);
          final total = find.byKey(const ValueKey('plate-macros'));
          if (total.evaluate().isEmpty) {
            await tester.scrollUntilVisible(total, -100,
                scrollable: find.byType(Scrollable).first);
          }
          expect(tester.widget<Text>(total).data, contains('507 kcal'));
          if (find.byTooltip('Decrease Tofu portion').evaluate().isEmpty) {
            await tester.scrollUntilVisible(
                find.byTooltip('Decrease Tofu portion'), 120,
                scrollable: find.byType(Scrollable).first);
          }
          await _tap(tester, find.byTooltip('Decrease Tofu portion'));
          expect(find.textContaining('100 g · 130'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          if (capture) {
            final shellState = _SignedInState();
            addTearDown(shellState.dispose);
            final shell = await _mount(tester, const MainShell(),
                state: shellState,
                width: width,
                dark: dark,
                scale: scale,
                height: 850);
            await tester.pumpAndSettle();
            await tester.longPress(find.byType(HomeRailAction).last);
            await tester.pumpAndSettle();
            _expectFanFits(tester);
            await _fixShot(tester, shell, 'fan-$suffix');
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('quick-fan-water')), findsNothing);
            expect(tester.takeException(), isNull);
            await _disposePage(tester);
            return;
          }
          final fan = find.text('Open fan');
          if (fan.evaluate().isEmpty) {
            await tester.scrollUntilVisible(fan, 120,
                scrollable: find.byType(Scrollable).first);
          }
          await _tap(tester, fan);
          _expectFanFits(tester);
          await _tap(tester, find.byKey(const ValueKey('quick-fan-water')));
          expect(state.waterAdded, 250);
          expect(tester.takeException(), isNull);
          await _disposePage(tester);
        });
      }
    }
  }

  for (final (width, height, rail) in [
    (320, 620.0, false),
    (600, 320.0, false),
    (840, 390.0, false),
    (960, 380.0, true),
    (1024, 820.0, true),
  ]) {
    testWidgets(
        'Home fans out, tracks the finger and folds at ${width}x$height',
        (tester) async {
      final state = _SignedInState();
      addTearDown(state.dispose);
      await _mount(tester, const MainShell(),
          state: state, width: width, height: height, scale: 2, reduced: false);
      await tester.pumpAndSettle();
      final home = rail
          ? find.byType(HomeRailAction).first
          : find.byType(HomeRailAction).last;
      final anchor = tester.getCenter(home);
      final gesture = await tester.startGesture(anchor);
      await tester.pump(const Duration(milliseconds: 510));
      await tester.pump(const Duration(milliseconds: 55));
      final set = find.byKey(const ValueKey('quick-fan-set'));
      final run = find.byKey(const ValueKey('quick-fan-run'));
      expect((tester.getCenter(set) - anchor).distance,
          greaterThan((tester.getCenter(run) - anchor).distance));
      await tester.pumpAndSettle();
      _expectFanFits(tester);
      final water = find.byKey(const ValueKey('quick-fan-water'));
      final target = tester.getCenter(water);
      expect(rail ? target.dx > anchor.dx : target.dy < anchor.dy, isTrue);
      await gesture.moveTo(target);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(state.waterAdded, 250);
      expect(water, findsNothing);

      await tester.longPress(home);
      await tester.pumpAndSettle();
      final expanded = tester.getCenter(set);
      await tester.tap(find.byKey(const ValueKey('quick-fan-home')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 145));
      expect((tester.getCenter(set) - anchor).distance,
          lessThan((expanded - anchor).distance));
      await tester.pumpAndSettle();
      expect(set, findsNothing);
      await tester.longPress(home);
      await tester.pumpAndSettle();
      await tester.tapAt(Offset(width - 12, 12));
      await tester.pumpAndSettle();
      expect(set, findsNothing);
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });
  }

  testWidgets('Fuel rises, falls and stops moving offscreen or in background',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    final consumed = ValueNotifier(const MealMacros(0, 0, 0, 0));
    addTearDown(consumed.dispose);
    await _mount(
        tester,
        _page(Column(children: [
          ValueListenableBuilder<MealMacros>(
              valueListenable: consumed,
              builder: (_, macros, child) =>
                  FuelCore(macros: macros, targets: const NutritionTargets())),
          const SizedBox(height: 1400),
          const Text('Bottom'),
        ])),
        state: state,
        reduced: false);
    await tester.pumpAndSettle();
    expect(find.textContaining('Log a meal'), findsOneWidget);
    final liquid = find.byKey(const ValueKey('fuel-Protein-liquid'));
    final empty = await _paintBytes(tester, liquid);
    consumed.value = const MealMacros(700, 70, 140, 25);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final filling = await _paintBytes(tester, liquid);
    await tester.pump(const Duration(milliseconds: 210));
    final full = await _paintBytes(tester, liquid);
    expect(filling, isNot(orderedEquals(empty)));
    expect(full, isNot(orderedEquals(filling)));
    await tester.pump(const Duration(milliseconds: 420));
    expect(await _paintBytes(tester, liquid), isNot(orderedEquals(full)));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.ensureVisible(find.text('Bottom'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    await tester.ensureVisible(find.text('Fuel core'));
    await tester.pump();
    consumed.value = const MealMacros(0, 0, 0, 0);
    await tester.pumpAndSettle();
    expect(await _paintBytes(tester, liquid), orderedEquals(empty));
    await _disposePage(tester);
  });

  testWidgets('Reduced motion applies exact thirds and overflow instantly',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    final macros = ValueNotifier(const MealMacros(0, 0, 0, 0));
    addTearDown(macros.dispose);
    await _mount(
        tester,
        _page(ValueListenableBuilder<MealMacros>(
          valueListenable: macros,
          builder: (_, amounts, child) => FuelCore(
              macros: amounts,
              targets:
                  const NutritionTargets(protein: 160, carbs: 260, fat: 70)),
        )),
        state: state,
        dark: true);
    final fat = find.byKey(const ValueKey('fuel-Fat-liquid'));
    final carbs = find.byKey(const ValueKey('fuel-Carbs-liquid'));
    final protein = find.byKey(const ValueKey('fuel-Protein-liquid'));
    final section = tester.getSize(fat);
    expect(tester.getSize(carbs), section);
    expect(tester.getSize(protein), section);
    final empty = await _paintBytes(tester, fat);
    macros.value = const MealMacros(1300, 40, 130, 77.125);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('7.125 g over target'), findsOneWidget);
    final filled = await _paintBytes(tester, fat);
    final size = tester
        .element(fat)
        .findAncestorRenderObjectOfType<RenderRepaintBoundary>()!
        .size;
    bool isColored(List<int> bytes, double position) {
      final width = size.width.ceil();
      final row = ((bytes.length ~/ (4 * width)) * position).floor();
      final index = (row * width + (width * .62).floor()) * 4;
      final red = bytes[index],
          green = bytes[index + 1],
          blue = bytes[index + 2];
      return (red - green).abs() + (green - blue).abs() > 20;
    }

    final points = [.16, .40, .60, .75, .95];
    expect([for (final point in points) isColored(empty, point)],
        [false, false, false, false, false]);
    expect([for (final point in points) isColored(filled, point)],
        [true, false, true, false, true]);
    await tester.pump(const Duration(milliseconds: 540));
    expect(await _paintBytes(tester, fat), orderedEquals(filled));
    await _disposePage(tester);
  });

  testWidgets(
      'Drag to plate highlights and settles, exact portions retain long names and every item',
      (tester) async {
    const longName =
        'Extra-long slow roasted chickpeas with toasted sesame and lemon dressing';
    final state = _State(additionalFoods: const [
      FoodCatalogItem(
          name: longName,
          serving: '100 g',
          calories: 175,
          protein: 8,
          carbs: 20,
          fat: 7,
          category: 'Vegetables'),
    ]);
    addTearDown(state.dispose);
    await _mount(tester, NutritionWorkbench(state: state, consumedAt: _now),
        state: state, width: 320, scale: 2, reduced: false);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Catalog'));
    final target = find.byKey(const ValueKey('drawn-plate')).hitTestable();
    final original = await _paintBytes(tester, target);
    final source = find.text('Tofu').last;
    final drag = await tester.startGesture(tester.getCenter(source));
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveTo(tester.getCenter(target));
    await tester.pump();
    expect(await _paintBytes(tester, target), isNot(orderedEquals(original)));
    await drag.up();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.textContaining('1. Tofu'), findsOneWidget);
    await _tap(tester, find.byTooltip('Edit Tofu portion'));
    await tester.enterText(find.byType(TextFormField).last, '125.375');
    await _tap(tester, find.text('Confirm'));
    expect(find.textContaining('125.375 g'), findsOneWidget);
    for (var i = 0; i < 9; i++) {
      await _tap(tester, find.text('Oats').last);
    }
    expect(find.text('10. Oats'), findsOneWidget);
    final catalog = find.text('Catalog');
    if (catalog.evaluate().isEmpty) {
      await tester.scrollUntilVisible(catalog, -160,
          scrollable: find.byType(Scrollable).first);
    }
    await _tap(tester, catalog);
    await _chooseFood(tester, longName);
    final longPortion = find.text('11. $longName');
    if (longPortion.evaluate().isEmpty) {
      await tester.scrollUntilVisible(longPortion, 160,
          scrollable: find.byType(Scrollable).first);
    }
    expect(longPortion, findsOneWidget);
    final removal = find.byKey(const ValueKey('plate-remove-1'));
    await _tap(tester, removal);
    expect(find.text('9. Oats'), findsOneWidget);
    expect(find.text('10. $longName'), findsOneWidget);
    expect(find.text('10. Oats'), findsNothing);
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });

  testWidgets('Ribbon fits several angles, including flat and paused routes',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    final route = ValueNotifier(_points);
    addTearDown(route.dispose);
    await _mount(
        tester,
        _page(ValueListenableBuilder<List<CardioRoutePoint>>(
          valueListenable: route,
          builder: (_, points, child) =>
              ElevationRibbon(points: points, imperial: true),
        )),
        state: state,
        dark: true);
    final drawing = find.byKey(const ValueKey('elevation-drawing'));
    for (var shape = 0; shape < 3; shape++) {
      for (var turn = 0; turn < 6; turn++) {
        final boundary = tester
            .element(drawing)
            .findAncestorRenderObjectOfType<RenderRepaintBoundary>();
        // The drawing's own boundary is the parent of its sized canvas.
        final bytes = await _paintBytes(tester, drawing);
        final size = boundary!.size;
        final span = _inkBounds(bytes, size);
        expect(span.left, greaterThan(0));
        expect(span.top, greaterThan(0));
        expect(span.right, lessThan(size.width));
        expect(span.bottom, lessThan(size.height));
        expect(span.width >= size.width * .8 || span.height >= size.height * .8,
            isTrue,
            reason: 'shape $shape at rotation $turn: $span in $size');
        await _tap(tester, find.byTooltip('Rotate right'));
      }
      route.value = [
        for (var i = 0; i < 8; i++)
          CardioRoutePoint(
              lat: 0,
              lng: (i <= 4 ? i : 8 - i) * .001,
              altitudeMeters: shape == 0 ? 50 : (40 + i * 12),
              startsSegment: shape == 1 && i == 4),
      ];
      await tester.pumpAndSettle();
    }
    route.value = const [
      CardioRoutePoint(lat: 0, lng: 0),
      CardioRoutePoint(lat: 1, lng: 0)
    ];
    await tester.pumpAndSettle();
    expect(find.text('Altitude data is unavailable for this route.'),
        findsOneWidget);
    expect(drawing, findsNothing);
    await _disposePage(tester);
  });

  for (final (width, dark) in [
    (320, false),
    (320, true),
    (390, false),
    (390, true)
  ]) {
    final suffix = '$width-${dark ? 'dark' : 'light'}';
    testWidgets('Route detail, privacy poster and ghost telemetry $suffix',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      final frame = GhostRace(_points).at(12, _points[1], 150);
      final key = await _mount(
          tester,
          _page(Builder(
            builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GhostRaceStatus(
                      frame: frame, waiting: false, imperial: false),
                  CardioRouteMap(
                    points: _points.take(3).toList(),
                    referencePoints: _points,
                    height: 170,
                    ghost: frame?.ghost,
                    ghostSegment: frame?.segment ?? 0,
                  ),
                  const SizedBox(height: 12),
                  ElevationRibbon(points: _points, imperial: false),
                  TextButton(
                      onPressed: () =>
                          showRoutePoster(context, _session, false),
                      child: const Text('Route poster')),
                ]),
          )),
          state: state,
          width: width,
          dark: dark);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ghost Race'), findsOneWidget);
      expect(find.textContaining('Climb'), findsOneWidget);
      await _tap(tester, find.byTooltip('Rotate right'));
      await _shot(tester, key, '01-ghost-race-$suffix');
      await _shot(tester, key, '03-elevation-$suffix');
      await _tap(tester, find.text('Route poster'));
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isTrue);
      expect(find.text('Share image'), findsOneWidget);
      expect(find.text('Save image'), findsOneWidget);
      await _shot(tester, key, '04-poster-$suffix');
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });

    testWidgets('Explored map reads saved history $suffix', (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      final key = await _mount(
          tester, ExploredMapScreen(state: state, imperial: true),
          state: state, width: width, dark: dark);
      for (var i = 0;
          i < 30 && find.text('Unique distance explored').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(find.text('Unique distance explored'), findsOneWidget);
      expect(find.textContaining('mi new'), findsOneWidget);
      await _shot(tester, key, '02-explored-map-$suffix');
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });

    testWidgets(
        'Steps ring hour controls, journey and walking shortcut $suffix',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      var walking = false;
      final key = await _mount(
          tester,
          _page(Builder(
            builder: (context) => Column(children: [
              HourlyStepRing(
                  day: _steps,
                  status: StepSensorStatus.active,
                  currentHour: 10),
              GoalRescueCard(
                  rescue: (steps: 2400, minutes: 22),
                  onStart: () => walking = true),
              TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => VirtualJourneyScreen(state: state))),
                  child: const Text('Virtual journey')),
            ]),
          )),
          state: state,
          width: width,
          dark: dark);
      await _tap(tester, find.byTooltip('Previous hour'));
      expect(find.textContaining('1,480 steps'), findsOneWidget);
      await _shot(tester, key, '05-step-ring-$suffix');
      await _tap(tester, find.text('Start walking'));
      expect(walking, isTrue);
      await _shot(tester, key, '07-goal-rescue-$suffix');
      await _tap(tester, find.text('Virtual journey'));
      await _tap(tester, find.text('Everest Base Camp trek'));
      expect(find.textContaining('of about'), findsOneWidget);
      await _shot(tester, key, '06-virtual-journey-$suffix');
      await _tap(tester, find.text('Camino de Santiago (Francés)'));
      expect(find.text('Switch trails?'), findsOneWidget);
      await _tap(tester, find.text('Keep trail'));
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });

    testWidgets(
        'Nutrition core, suggestions, usuals, plate and recipes $suffix',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      final today = DateTime.now();
      for (var i = 1; i <= 3; i++) {
        state._meals.add(MealLogRecord(
            localId: 'usual-$i',
            name: 'Greek yogurt',
            calories: 60,
            protein: 10,
            carbs: 4,
            fat: 1,
            consumedAt: today.subtract(Duration(days: i))));
      }
      final key = await _mount(
          tester,
          _page(Column(children: [
            const FuelCore(
                macros: MealMacros(800, 60, 130, 75),
                targets: NutritionTargets()),
            MealSuggestionsPanel(
                state: state,
                date: today,
                totals: const MealMacros(800, 60, 130, 75),
                targets: const NutritionTargets(),
                mealType: 'lunch'),
          ])),
          state: state,
          width: width,
          dark: dark);
      await tester.pumpAndSettle();
      expect(find.textContaining('5.0 g over target'), findsOneWidget);
      await _shot(tester, key, '08-fuel-core-$suffix');
      final title = find.text('What should I eat?');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await _shot(tester, key, '11-suggestions-$suffix');
      final usual = find.textContaining('Logged 3 times');
      await tester.ensureVisible(usual);
      await tester.pumpAndSettle();
      await _shot(tester, key, '12-usuals-$suffix');
      await _tap(tester, usual);
      expect(state._meals, hasLength(4));
      await _tap(tester, find.text('Undo'));
      expect(state._meals, hasLength(3));

      await _tap(tester, find.text('Plate builder'));
      await _tap(tester, find.text('Catalog'));
      await _tap(tester, find.text('Tofu').last);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('plate-macros'))).data,
        contains('130 kcal'),
      );
      await _shot(tester, key, '09-plate-builder-$suffix');
      await _tap(tester, find.text('Save as template'));
      expect(state.savedTemplates.single.protein, 15);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await _tap(tester, find.text('Recipe lab'));
      await _tap(tester, find.text('Create your first recipe'));
      await tester.enterText(
          find.widgetWithText(TextField, 'Recipe name'), 'Tofu bowls');
      await tester.enterText(find.widgetWithText(TextField, 'Servings'), '2');
      await _tap(tester, find.text('Catalog'));
      await _tap(tester, find.text('Tofu').last);
      await _tap(tester, find.text('Save recipe'));
      expect(find.textContaining('Per serving · 65 kcal'), findsOneWidget);
      await _shot(tester, key, '10-recipe-lab-$suffix');
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });

    testWidgets('Energy, Quick Fan, QR and Home editing $suffix',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      final key = await _mount(
          tester,
          _page(Builder(
              builder: (context) => Column(children: [
                    EnergyBatteryCard(
                        energy: const EnergyBattery(
                            eaten: 1500,
                            lifting: 300,
                            cardio: 240,
                            stepCalories: 120,
                            target: 2100,
                            weightKg: 72),
                        onSetWeight: () {},
                        onSetTarget: () {}),
                    TextButton(
                        onPressed: () => showHomeQuickFan(context, state),
                        child: const Text('Open shortcuts')),
                    TextButton(
                        onPressed: () => sharePlanQr(context, _plan),
                        child: const Text('Show QR')),
                    TextButton(
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => Scaffold(
                                  body: HomeCardLayout(
                                state: state,
                                tablet: false,
                                padding: const EdgeInsets.all(12),
                                cards: const {
                                  HomeCard.today: Text('Today workout'),
                                  HomeCard.energy: Text('Battery card')
                                },
                              )),
                            )),
                        child: const Text('Custom Home')),
                  ]))),
          state: state,
          width: width,
          dark: dark);
      await tester.pumpAndSettle();
      expect(find.text('40%'), findsOneWidget);
      await _tap(tester, find.text('View breakdown'));
      expect(find.textContaining('Steps outside sessions'), findsOneWidget);
      await _shot(tester, key, '13-energy-battery-$suffix');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Open shortcuts'));
      expect(find.text('Log set'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
      await _shot(tester, key, '15-quick-fan-$suffix');
      await _tap(tester, find.text('Add water'));
      expect(state.waterAdded, 250);
      await _tap(tester, find.text('Show QR'));
      expect(find.byType(QrImageView), findsOneWidget);
      await _shot(tester, key, '16-plan-qr-$suffix');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Custom Home'));
      await _tap(tester, find.text('Edit Home'));
      expect(find.byTooltip('Hide Today'), findsNothing);
      await _shot(tester, key, '17-edit-home-$suffix');
      final hide = find.byTooltip('Hide Energy battery');
      await tester.scrollUntilVisible(hide, 150,
          scrollable: find.descendant(
              of: find.byType(ReorderableListView),
              matching: find.byType(Scrollable)));
      await _tap(tester, hide);
      await _tap(tester, find.text('Save layout'));
      expect(find.text('Today workout'), findsOneWidget);
      expect(find.text('Battery card'), findsNothing);
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });

    testWidgets('Pull barbell refresh success and failure states $suffix',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      var calls = 0;
      final key = await _mount(
          tester,
          Scaffold(
              body: PullToLoad(
            onRefresh: () async {
              calls++;
              await Future<void>.delayed(const Duration(milliseconds: 200));
              if (calls > 1) throw StateError('offline');
            },
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [ListTile(title: Text('Your history'))]),
          )),
          state: state,
          width: width,
          dark: dark);
      await tester.drag(find.byType(ListView), const Offset(0, 440));
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.text('Refreshing…'), findsOneWidget);
      await _shot(tester, key, '14-pull-to-load-$suffix');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Up to date'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.drag(find.byType(ListView), const Offset(0, 440));
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Could not refresh'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });
  }

  testWidgets(
      'Ghost Race follows the chosen GPS guide and finishes with a result',
      (tester) async {
    final state = _RecordingState();
    addTearDown(state.dispose);
    await _mount(tester, const CardioStepsScreen(),
        state: state, width: 390, scale: 1);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Follow a recorded route'));
    await _tap(tester, find.text(_session.title).last);
    await _tap(tester, find.text('Start recording'));
    expect(find.textContaining('Ghost Race ·'), findsOneWidget);
    final before =
        tester.widget<CardioRouteMap>(find.byType(CardioRouteMap)).ghost;
    expect(before, isNotNull);
    await _tap(tester, find.text('Pause'));
    final paused = tester.widget<CardioRouteMap>(find.byType(CardioRouteMap));
    expect(paused.animateGhost, isFalse);
    expect(paused.ghost!.lat, before!.lat);
    state.fixAt(const CardioRoutePoint(lat: 1, lng: 1));
    await tester.pump();
    expect(find.text('Ghost Race · Off route'), findsOneWidget);
    await _tap(tester, find.text('Finish'));
    await _tap(tester, find.text('Save activity').last);
    expect(state.saved?.localId, 'race-session');
    expect(find.text('Ghost Race result'), findsOneWidget);
    expect(find.text('Off route'), findsOneWidget);
    await _tap(tester, find.text('Done'));
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });

  for (final width in [390, 1024]) {
    testWidgets('Home long press and quick-action tap at $width',
        (tester) async {
      final state = _SignedInState();
      addTearDown(state.dispose);
      await _mount(tester, const MainShell(),
          state: state, width: width, scale: 1);
      await tester.pumpAndSettle();
      final home = width >= 920
          ? find.byType(HomeRailAction).first
          : find.text('Home').last;
      await tester.longPress(home);
      await tester.pumpAndSettle();
      expect(find.text('Quick actions'), findsOneWidget);
      expect(find.textContaining('Hold Home'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Quick actions'));
      expect(find.text('Quick actions'), findsOneWidget);
      expect(find.textContaining('Hold Home'), findsNothing);
      expect(tester.takeException(), isNull);
      await _disposePage(tester);
    });
  }

  testWidgets(
      'QR preview rejects bad codes and imports a separate copy only after confirmation',
      (tester) async {
    final state = _State()..importedPlans.add(_plan);
    addTearDown(state.dispose);
    await _mount(
        tester,
        _page(Builder(
            builder: (context) => Column(children: [
                  TextButton(
                      onPressed: () =>
                          previewPlanQr(context, state, 'untrusted'),
                      child: const Text('Bad code')),
                  TextButton(
                      onPressed: () =>
                          previewPlanQr(context, state, QrPlan.encode(_plan)),
                      child: const Text('Valid code')),
                ]))),
        state: state);
    await _tap(tester, find.text('Bad code'));
    expect(find.textContaining('Invalid or unsupported'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Valid code'));
    expect(find.text('Preview plan'), findsOneWidget);
    expect(find.text('Bench press'), findsOneWidget);
    expect(state.importedPlans, hasLength(1));
    await _tap(tester, find.text('Import as new plan'));
    expect(state.importedPlans, hasLength(2));
    expect(state.importedPlans.last.localId, isNot(_plan.localId));
    expect(state.importedPlans.last.remoteId, isNull);
    await _disposePage(tester);
  });

  testWidgets('Recipe editor validates servings and can log half a serving',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    await _mount(tester,
        NutritionWorkbench(state: state, consumedAt: _now, recipeLab: true),
        state: state, width: 840, height: 390, reduced: false);
    await tester.pumpAndSettle();
    expect(find.textContaining('No recipes yet'), findsOneWidget);
    await _tap(tester, find.text('Create your first recipe'));
    await tester.scrollUntilVisible(find.text('Save recipe'), 130,
        scrollable: find.byType(Scrollable).first);
    await _tap(tester, find.text('Save recipe'));
    expect(find.textContaining('choose 1–999 servings'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.widgetWithText(TextField, 'Recipe name'), -130,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(
        find.widgetWithText(TextField, 'Recipe name'), 'Yogurt bowl');
    await tester.scrollUntilVisible(find.text('Catalog'), 130,
        scrollable: find.byType(Scrollable).first);
    await _tap(tester, find.text('Catalog'));
    await _tap(tester, find.text('Greek yogurt'));
    await tester.scrollUntilVisible(find.text('Save recipe'), 130,
        scrollable: find.byType(Scrollable).first);
    await _tap(tester, find.text('Save recipe'));
    await _tap(tester, find.text('Log servings'));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount (servings)'), '.5');
    await _tap(tester, find.text('Confirm'));
    await _tap(tester, find.text('breakfast'));
    expect(state.meals.single.protein, 5);
    await _tap(tester, find.text('Delete'));
    await _tap(tester, find.text('Delete').last);
    expect(state.values[localRecipeKey], isEmpty);
    expect(state.meals.single.protein, 5);
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });

  testWidgets(
      'Journey milestone is saved once and completed trails remain visible',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    state.values['stepJourneys'] = [
      {
        'trail': 'everest',
        'start': '2026-12-14',
        'baseline': 0,
        'celebrated': 0,
        'finished': false
      },
    ];
    state.steps = _steps.copyWith(distanceKm: 132);
    await _mount(tester, VirtualJourneyScreen(state: state),
        state: state, width: 600, height: 390);
    await tester.pumpAndSettle();
    expect(find.textContaining('Milestones reached'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Completed trails'), 140);
    expect(find.text('Completed trails'), findsOneWidget);
    expect((state.values['stepJourneys'] as List).single['finished'], isTrue);
    await _disposePage(tester);
    await _mount(tester, VirtualJourneyScreen(state: state),
        state: state, width: 600, height: 390);
    await tester.pumpAndSettle();
    expect(find.textContaining('Milestones reached'), findsNothing);
    await tester.scrollUntilVisible(find.text('Completed trails'), 140);
    expect(find.text('Completed trails'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });

  for (final dark in [false, true]) {
    testWidgets(
        'New cards reflow at 320, 390, 600 and 840 in portrait and landscape, dark=$dark',
        (tester) async {
      final state = _State();
      addTearDown(state.dispose);
      for (final width in [320, 390, 600, 840]) {
        for (final height in [width + 80.0, width * .65]) {
          for (final scale in [1.0, 2.0]) {
            await _mount(
                tester,
                Scaffold(
                    body: SafeArea(
                        child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    const FuelCore(
                        macros: MealMacros(800, 60, 130, 75),
                        targets: NutritionTargets()),
                    HourlyStepRing(
                        day: _steps,
                        status: StepSensorStatus.active,
                        currentHour: 10),
                    const GoalRescueCard(
                        rescue: (steps: 2400, minutes: 22), onStart: null),
                    ElevationRibbon(points: _points, imperial: true),
                    EnergyBatteryCard(
                        energy: const EnergyBattery(
                            eaten: 1500,
                            lifting: 300,
                            cardio: 240,
                            stepCalories: 120,
                            target: 2100,
                            weightKg: 72),
                        onSetWeight: () {},
                        onSetTarget: () {}),
                  ]),
                ))),
                state: state,
                width: width,
                height: height,
                scale: scale,
                dark: dark);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull,
                reason: '$width × $height at ${scale}x text scale');
          }
        }
      }
      await _disposePage(tester);
    });
  }

  testWidgets('Empty sensor, route, recipes and energy states are actionable',
      (tester) async {
    final state = _State(hasRoutes: false, hasFoods: false);
    addTearDown(state.dispose);
    var settings = false;
    var weight = false;
    await _mount(
        tester,
        _page(Column(children: [
          HourlyStepRing(
              day: _steps.copyWith(hourlyMeasuredSteps: {}),
              status: StepSensorStatus.permissionPermanentlyDenied,
              currentHour: 10,
              openSettings: () => settings = true),
          const ElevationRibbon(points: [], imperial: false),
          EnergyBatteryCard(
              energy: const EnergyBattery(
                  eaten: 0,
                  lifting: 0,
                  cardio: 0,
                  stepCalories: 0,
                  target: null,
                  weightKg: null),
              onSetWeight: () => weight = true,
              onSetTarget: () {}),
        ])),
        state: state);
    await _tap(tester, find.text('Open settings'));
    expect(settings, isTrue);
    expect(find.text('Altitude data is unavailable for this route.'),
        findsOneWidget);
    await _tap(tester, find.text('Add body weight'));
    expect(weight, isTrue);
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });
}

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/data/muscle_focus.dart';
import 'package:grindx_app/data/painted_workout.dart';
import 'package:grindx_app/data/route_replay.dart';
import 'package:grindx_app/data/trained_muscles.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/cardio_steps_screen.dart';
import 'package:grindx_app/screens/home_dashboard_screen.dart';
import 'package:grindx_app/screens/paint_workout_screen.dart';
import 'package:grindx_app/screens/today_workout_card.dart';
import 'package:grindx_app/screens/workout_preview_sheet.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/state/workout_start.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/muscle_focus_diagram.dart';
import 'package:grindx_app/widgets/recorded_route_replay.dart';
import 'package:grindx_app/widgets/trained_areas_card.dart';
import 'package:grindx_app/widgets/turnable_muscle_body.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _captureDirectory = Platform.environment['GRINDX_VISUAL_CAPTURES'];
var _loadedFonts = false;

class _CaptureBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

ExerciseItem _item(String name, String group,
        {String type = 'compound', String? id}) =>
    ExerciseItem.fromJson({
      'name': name,
      if (id != null) 'id': id,
      'muscleKey': group.toLowerCase(),
      'muscleGroup': group,
      'sets': '4x6-8',
      'type': type,
      'equipment': 'Dumbbell',
    });

final _incline = _item('Incline Dumbbell Press', 'Chest');
final _fly = _item('Incline Cable Fly', 'Chest', type: 'isolation');
final _otherPress = _item('Incline Machine Press', 'Chest');
final _raise = _item('Dumbbell Lateral Raise', 'Shoulders', type: 'isolation');
final _lat = _item('Lat Pulldown', 'Back');
final _items = [_incline, _fly, _otherPress, _raise, _lat];

WorkoutSessionRecord _workout(
  DateTime date, {
  ExerciseItem? item,
  String id = 'workout',
}) {
  final exercise = item ?? _incline;
  return WorkoutSessionRecord(
    localId: id,
    title: 'Upper body session',
    durationMinutes: 30,
    calories: 60,
    totalVolume: 240,
    completedAt: date,
    exercises: [
      WorkoutExerciseLog(
        exerciseName: exercise.name,
        muscle: exercise.muscleGroup,
        sets: const [
          ExerciseSetLog(reps: 6, weight: 20),
          ExerciseSetLog(reps: 6, weight: 20),
          ExerciseSetLog(reps: 6, weight: 20, completed: false),
          ExerciseSetLog(reps: 6, weight: 10, setType: 'warmup'),
        ],
      ),
    ],
  );
}

DateTime get _monday {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - now.weekday + 1);
}

final _plan = WorkoutPlanRecord(
  localId: 'plan',
  name: 'Upper strength',
  exercises: [
    PlanExerciseItem(name: _incline.name, muscle: 'Chest'),
    const PlanExerciseItem(name: 'Unclassified movement'),
    PlanExerciseItem(name: _raise.name, muscle: 'Shoulders'),
  ],
  updatedAt: DateTime(2026),
);

class _State extends AppState {
  List<ExerciseItem> catalog = _items;
  List<WorkoutSessionRecord> history = [];
  List<CardioSessionRecord> routes = [];
  WorkoutPlanRecord? scheduled;
  Map<String, dynamic>? draft;

  @override
  List<ExerciseItem> get exercises => catalog;
  @override
  List<WorkoutSessionRecord> get workouts => history;
  @override
  List<CardioSessionRecord> get cardioSessions => routes;
  @override
  bool get initialized => true;
  @override
  Future<WorkoutPlanRecord?> workoutPlanForDay(int weekday) async => scheduled;
  @override
  Future<Map<String, dynamic>?> loadStrengthDraft() async => draft;
  @override
  Future<void> saveStrengthDraft(
      String? owner, Map<String, dynamic>? data) async {
    draft = data;
    liveWorkout.draft = data;
    liveWorkout.hasDraftCache = true;
  }
}

List<CardioRoutePoint> _track() => const [
      CardioRoutePoint(
          lat: 51.5, lng: -.12, cumulativeMeters: 0, movingSeconds: 0),
      CardioRoutePoint(
          lat: 51.501, lng: -.12, cumulativeMeters: 100, movingSeconds: 10),
      CardioRoutePoint(
          lat: 51.501, lng: -.119, cumulativeMeters: 200, movingSeconds: 30),
      CardioRoutePoint(
          lat: 51.503,
          lng: -.117,
          cumulativeMeters: 200,
          movingSeconds: 30,
          startsSegment: true),
      CardioRoutePoint(
          lat: 51.503, lng: -.116, cumulativeMeters: 300, movingSeconds: 60),
    ];

CardioSessionRecord _cardio(List<CardioRoutePoint> points) =>
    CardioSessionRecord(
      localId: 'run',
      title: 'Riverside run',
      activityType: 'Running',
      durationMinutes: 1,
      recordedSeconds: 60,
      distanceKm: .3,
      distanceSource: 'gps_measured',
      routePoints: points,
      completedAt: DateTime.now(),
    );

Offset _pointFor(MuscleSide side, Size size, MuscleRegion target) {
  for (var y = 0.0; y < size.height; y += 1) {
    for (var x = 0.0; x < size.width; x += 1) {
      final point = Offset(x, y);
      if (const [Offset.zero, Offset(1, 1), Offset(-1, -1)].every(
        (offset) =>
            MuscleDiagramGeometry.hitTest(side, size, point + offset,
                tolerance: 0) ==
            target,
      )) {
        return point;
      }
    }
  }
  throw StateError('${target.label} has no painted pixels on ${side.name}');
}

Future<GlobalKey> _show(
  WidgetTester tester,
  Widget screen, {
  AppState? state,
  Size size = const Size(390, 844),
  bool dark = false,
  bool reduced = false,
  double textScale = 2,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  if (!_loadedFonts || _captureDirectory != null) {
    await tester.runAsync(() async {
      if (!_loadedFonts) {
        final inter = FontLoader('Inter')
          ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await Future.wait([inter.load(), icons.load()]);
        _loadedFonts = true;
      }
      if (_captureDirectory case final directory?) {
        await Directory(directory).create(recursive: true);
      }
    });
  }
  final key = GlobalKey();
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: state ?? _State(),
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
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

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  if (_captureDirectory == null) return;
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = (await image.toByteData(format: ImageByteFormat.png))!;
    image.dispose();
    await File('$_captureDirectory/$name.png')
        .writeAsBytes(data.buffer.asUint8List());
  });
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _paintFigure(MuscleSide side) => find.byWidgetPredicate(
    (widget) => widget is MuscleBodyFigure && widget.side == side);

Finder _flying(ExerciseItem item) =>
    find.byKey(ValueKey('painted-flight-${item.id}'));

Finder get _allFlights => find.byWidgetPredicate((widget) =>
    widget.key is ValueKey<String> &&
    (widget.key! as ValueKey<String>).value.startsWith('painted-flight-'));

Offset _originFor(
  WidgetTester tester,
  MuscleSide side,
  MuscleRegion muscle, {
  bool rightHalf = false,
}) {
  final figure = tester.getRect(_paintFigure(side));
  return figure.topLeft +
      MuscleDiagramGeometry.positionFor(
        side,
        figure.size,
        muscle,
        rightHalf: rightHalf,
      )!;
}

Future<void> _startClock(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _scrollPaintTo(WidgetTester tester, Finder control) async {
  final scrollable = find.descendant(
    of: find.byType(PaintWorkoutScreen),
    matching: find.byType(Scrollable),
  );
  final position = tester.state<ScrollableState>(scrollable).position;
  for (var attempt = 0; control.evaluate().isEmpty && attempt < 20; attempt++) {
    position.jumpTo((position.pixels + 130).clamp(0, position.maxScrollExtent));
    await tester.pump();
  }
  await tester.ensureVisible(control);
  await tester.pump();
}

void main() {
  if (_captureDirectory != null) _CaptureBinding();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/accelerometer'),
      (_) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
      (_) async => null,
    );
  });

  test('fly-out anchors sit inside both mirrored halves of each visible muscle',
      () {
    const size = Size(135, 242);
    for (final side in MuscleSide.values) {
      for (final region in MuscleRegion.values) {
        final left = MuscleDiagramGeometry.positionFor(side, size, region);
        final right = MuscleDiagramGeometry.positionFor(
          side,
          size,
          region,
          rightHalf: true,
        );
        if (!MuscleDiagramGeometry.regions(side).contains(region)) {
          expect((left, right), (null, null));
          continue;
        }
        expect(left, isNotNull, reason: '$side $region');
        expect(right!.dx, closeTo(size.width - left!.dx, .001));
        expect(right.dy, left.dy);
        for (final anchor in [left, right]) {
          expect(
              MuscleDiagramGeometry.hitTest(side, size, anchor, tolerance: 0),
              region);
        }
      }
    }
  });

  for (final width in [320.0, 390.0]) {
    for (final dark in [false, true]) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets(
            'fly-out stagger and paint at $width, ${dark ? 'dark' : 'light'}, ${textScale}x',
            (tester) async {
          final key = await _show(
            tester,
            const PaintWorkoutScreen(),
            size: Size(width, 844),
            dark: dark,
            textScale: textScale,
          );
          final name =
              '${width.toInt()}-${dark ? 'dark' : 'light'}-${textScale.toInt()}x';
          final anchor =
              _originFor(tester, MuscleSide.front, MuscleRegion.upperChest);
          final gesture =
              await tester.startGesture(anchor + const Offset(-3, 0));
          await gesture.moveTo(anchor + const Offset(3, 0));
          await tester.pump();
          expect(_allFlights, findsNothing);
          await gesture.up();
          await _startClock(tester);
          final first = _flying(_incline);
          final second = _flying(_otherPress);
          expect(first, findsOneWidget);
          expect(tester.getCenter(first), anchor);
          expect(second, findsNothing);
          await tester.pump(const Duration(milliseconds: 18));
          expect(tester.widget<Opacity>(first).opacity, greaterThan(0));
          expect(tester.getCenter(first).dy, greaterThan(anchor.dy));
          expect(second, findsNothing);
          expect(find.bySemanticsLabel(_incline.name), findsOneWidget);
          final restingRow = find.ancestor(
            of: find.byKey(ValueKey('painted-swap-${_incline.id}')),
            matching: find.byWidgetPredicate(
                (widget) => widget is Opacity && widget.alwaysIncludeSemantics),
          );
          expect(tester.widget<Opacity>(restingRow).opacity, 0);
          await _capture(tester, key, '$name-start');

          await tester.pump(const Duration(milliseconds: 142));
          expect(first, findsOneWidget);
          expect(second, findsOneWidget);
          expect(tester.getCenter(first).dy,
              greaterThan(tester.getCenter(second).dy));
          await _capture(tester, key, '$name-middle');

          await tester.pump(const Duration(milliseconds: 190));
          expect(first, findsNothing);
          expect(second, findsOneWidget);
          await tester.pump(const Duration(milliseconds: 80));
          expect(_allFlights, findsNothing);
          expect(find.text(_incline.name), findsOneWidget);
          expect(find.text(_otherPress.name), findsOneWidget);
          final scroll =
              tester.state<ScrollableState>(find.byType(Scrollable)).position;
          expect(scroll.pixels, 0);
          await _capture(tester, key, '$name-end');
          if (textScale == 2 && _captureDirectory != null) {
            await tester.ensureVisible(find.text(_incline.name));
            await tester.pumpAndSettle();
            await _capture(tester, key, '$name-settled-list');
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
      'fly-out from the back and moves retained cards without replaying them',
      (tester) async {
    await _show(tester, const PaintWorkoutScreen(), textScale: 1);
    final back = _originFor(
      tester,
      MuscleSide.back,
      MuscleRegion.lats,
      rightHalf: true,
    );
    await tester.tapAt(back);
    await _startClock(tester);
    expect(tester.getCenter(_flying(_lat)), back);
    await tester.pumpAndSettle();

    final latCard = find.text(_lat.name);
    final before = tester.getTopLeft(latCard);
    await tester
        .tapAt(_originFor(tester, MuscleSide.front, MuscleRegion.upperChest));
    await _startClock(tester);
    expect(tester.getTopLeft(latCard), before);
    expect(_flying(_lat), findsNothing);
    expect(_flying(_incline), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(latCard).dy, greaterThan(before.dy));
    expect(_flying(_lat), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text(_lat.name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'fly-out from a chip fades at the fold and never scrolls the list',
      (tester) async {
    final key = await _show(
      tester,
      const PaintWorkoutScreen(),
      size: const Size(320, 650),
    );
    await _tap(tester, find.text('Choose from all muscles'));
    final chip = find.widgetWithText(FilterChip, 'Upper chest');
    final scrollable = find.byType(SingleChildScrollView);
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    final bottom = tester.getBottomLeft(scrollable).dy;
    position.jumpTo((position.pixels + tester.getCenter(chip).dy - bottom + 48)
        .clamp(0.0, position.maxScrollExtent));
    await tester.pumpAndSettle();
    final before = position.pixels;
    await tester.tap(chip);
    await _startClock(tester);
    expect(tester.getCenter(_flying(_incline)).dx,
        _originFor(tester, MuscleSide.front, MuscleRegion.upperChest).dx);

    final flight = _flying(_incline);
    final launch = tester.getCenter(flight).dy;
    final row = find.byKey(ValueKey('painted-swap-${_incline.id}'));
    expect(tester.getTopLeft(row).dy, greaterThan(bottom));
    await tester.pump(const Duration(milliseconds: 280));
    final expected =
        launch + (bottom - launch) * Curves.easeOutCubic.transform(280 / 350);
    expect(tester.getCenter(flight).dy, closeTo(expected, .01));
    await _capture(tester, key, '320-2x-chip-edge');
    final beforeFade = tester.widget<Opacity>(flight).opacity;
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.widget<Opacity>(flight).opacity, lessThan(beforeFade));
    expect(position.pixels, before);
    await tester.pumpAndSettle();
    expect(_allFlights, findsNothing);
  });

  testWidgets('fly-out lands all eight cards in list order in under one second',
      (tester) async {
    final state = _State()
      ..catalog = [
        _incline,
        _otherPress,
        _raise,
        _item('Cable Lateral Raise', 'Shoulders'),
        _item('Lat Pulldown', 'Back', id: 'back-2'),
        _item('Wide-grip Pull-up', 'Back', id: 'back-4'),
        _item('Leg Extension', 'Legs', id: 'legs-5'),
        _item('Single-leg Extension', 'Legs', id: 'legs-9'),
      ];
    await _show(tester, const PaintWorkoutScreen(), state: state, textScale: 1);
    final points = {
      MuscleRegion.upperChest:
          _originFor(tester, MuscleSide.front, MuscleRegion.upperChest),
      MuscleRegion.sideDelts:
          _originFor(tester, MuscleSide.front, MuscleRegion.sideDelts),
      MuscleRegion.lats: _originFor(tester, MuscleSide.back, MuscleRegion.lats),
      MuscleRegion.quadriceps:
          _originFor(tester, MuscleSide.front, MuscleRegion.quadriceps),
    };
    final gesture = await tester.startGesture(points.values.first);
    for (final point in points.values.skip(1)) {
      await gesture.moveTo(point);
    }
    await gesture.up();
    await _startClock(tester);
    expect(find.text('Exercises · 8/8'), findsOneWidget);
    final order = PaintedWorkoutCatalog(state.catalog, []).suggest(
      points.keys.toSet(),
    );
    expect(order, hasLength(8));
    for (final (index, item) in order.indexed) {
      expect(_flying(item), findsOneWidget);
      if (index < 7) {
        expect(_flying(order[index + 1]), findsNothing);
        await tester.pump(const Duration(milliseconds: 80));
      }
    }
    await tester.pump(const Duration(milliseconds: 350));
    expect(_allFlights, findsNothing);
    for (final item in order) {
      expect(find.text(item.name), findsOneWidget);
    }
  });

  testWidgets(
      'fly-out interruption by painting, undo, clear and scrolling leaves correct rows',
      (tester) async {
    await _show(tester, const PaintWorkoutScreen(), textScale: 1);
    final chest = _originFor(tester, MuscleSide.front, MuscleRegion.upperChest);
    final lats = _originFor(tester, MuscleSide.back, MuscleRegion.lats);
    await tester.tapAt(chest);
    await _startClock(tester);
    await tester.pump(const Duration(milliseconds: 120));
    expect(_allFlights, findsNWidgets(2));

    await tester.tapAt(lats);
    await _startClock(tester);
    expect(_flying(_incline), findsNothing);
    expect(_flying(_lat), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(_allFlights, findsNothing);
    expect(find.text(_lat.name), findsNothing);
    expect(find.text(_incline.name), findsOneWidget);

    await tester.tapAt(lats);
    await _startClock(tester);
    expect(_allFlights, findsOneWidget);
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(_allFlights, findsNothing);
    expect(find.text(_incline.name), findsNothing);

    await tester.tapAt(chest);
    await _startClock(tester);
    await tester.dragFrom(
      tester.getCenter(find.text('Exercises · 2/8')),
      const Offset(0, -170),
    );
    await tester.pump();
    expect(_allFlights, findsNothing);
    expect(find.text(_incline.name), findsOneWidget);
    expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'fly-out never blocks Start, and real rows survive the route change',
      (tester) async {
    final state = _State();
    await _show(tester, const PaintWorkoutScreen(), state: state, textScale: 1);
    await tester
        .tapAt(_originFor(tester, MuscleSide.front, MuscleRegion.upperChest));
    await _startClock(tester);
    expect(_allFlights, findsOneWidget);
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    final session = tester.widget<WorkoutSessionScreen>(
      find.byType(WorkoutSessionScreen),
    );
    expect(session.todayStart!.plan!.exercises.map((item) => item.name),
        [_incline.name, _otherPress.name]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_allFlights, findsNothing);
    expect(find.text(_incline.name), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('fly-out reduced motion displays all final rows immediately',
      (tester) async {
    await _show(tester, const PaintWorkoutScreen(), reduced: true);
    await tester
        .tapAt(_originFor(tester, MuscleSide.front, MuscleRegion.upperChest));
    await tester.pump();
    final card = find.text(_incline.name);
    expect(card, findsOneWidget);
    final end = tester.getTopLeft(card);
    expect(_allFlights, findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getTopLeft(card), end);
    expect(_allFlights, findsNothing);
  });

  testWidgets('fly-out cancels on backgrounding and does not replay on resume',
      (tester) async {
    await _show(tester, const PaintWorkoutScreen());
    await tester
        .tapAt(_originFor(tester, MuscleSide.front, MuscleRegion.upperChest));
    await _startClock(tester);
    expect(_allFlights, findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(_allFlights, findsNothing);
    expect(find.text(_incline.name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fly-out closes mid-flight without leaving an overlay or ticker',
      (tester) async {
    await _show(
        tester,
        Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PaintWorkoutScreen(),
                        )),
                    child: const Text('Open painter'),
                  ),
                )));
    await _tap(tester, find.text('Open painter'));
    await tester
        .tapAt(_originFor(tester, MuscleSide.front, MuscleRegion.upperChest));
    await _startClock(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_allFlights, findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open painter'), findsOneWidget);
    expect(_allFlights, findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('every anatomical region is hittable, mirrored and tolerance is bounded',
      () {
    const size = Size(170, 320);
    final found = <MuscleRegion>{};
    for (final side in MuscleSide.values) {
      for (final target in MuscleDiagramGeometry.regions(side)) {
        final point = _pointFor(side, size, target);
        expect(
            MuscleDiagramGeometry.hitTest(
                side, size, Offset(size.width - point.dx, point.dy)),
            target);
        found.add(target);
      }
    }
    expect(found, unorderedEquals(MuscleRegion.values));
    expect(
        MuscleDiagramGeometry.hitTest(
            MuscleSide.front, size, const Offset(0, 0)),
        isNull);
    expect(
        MuscleDiagramGeometry.hitTest(
            MuscleSide.front, size, const Offset(70, 70),
            tolerance: 0),
        isNotNull);
  });

  test(
      'muscle detail counts completed working sets in range and last date in all history',
      () {
    final old = DateTime(_monday.year, _monday.month, _monday.day - 2);
    final data = TrainedMuscles(
      workouts: [_workout(_monday), _workout(old, item: _raise)],
      catalog: _items,
      start: _monday,
      end: _monday,
    );
    expect(data.sessions, 1);
    expect(data.sets, 2);
    expect(data.counts, {MuscleRegion.upperChest: 2});
    expect(
        data.details[MuscleRegion.upperChest]!.exercises, {_incline.name: 2});
    expect(data.details[MuscleRegion.sideDelts]!.lastTrained, old);
    expect(data.details[MuscleRegion.sideDelts]!.sets, 0);
    expect(data.details[MuscleRegion.calves], isNull);
  });

  test(
      'paint ranking prefers logged, then compounds, stays unique and covers targets',
      () async {
    final data = PaintedWorkoutCatalog(_items, [_workout(_monday, item: _fly)]);
    final picked = {
      MuscleRegion.upperChest,
      MuscleRegion.sideDelts,
      MuscleRegion.lats
    };
    final first = data.suggest(picked);
    expect(first.first, _fly);
    expect(first, contains(_incline));
    expect(first.map((item) => item.name).toSet().length, first.length);
    expect(data.omitted(picked, first), isEmpty);
    expect(data.suggest(picked.toList().reversed.toSet()), first);
    expect(data.suggest({MuscleRegion.calves}), isEmpty);
    final catalog =
        (jsonDecode(await rootBundle.loadString('assets/data/exercises.json'))
                as List)
            .map((item) =>
                ExerciseItem.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
    final all = PaintedWorkoutCatalog(catalog, []);
    final result = all.suggest(MuscleRegion.values.toSet());
    expect(result, hasLength(8));
    expect(result.every((item) => all.targets(item).isNotEmpty), isTrue);
    expect(
        all.omitted(MuscleRegion.values.toSet(), result).length, lessThan(10));
    expect(parseExercisePrescription('4x6-8'), (setsCount: 4, reps: 6));
  });

  test('preview is ordered from the scheduled and repeated start sources', () {
    final scheduled = WorkoutStart(plan: _plan).previewExercises;
    expect(scheduled.map((item) => item.name),
        [_incline.name, 'Unclassified movement', _raise.name]);
    expect(
        MuscleFocus.forExercise(
            _items, scheduled.first.name, scheduled.first.muscle),
        {MuscleRegion.upperChest});
    expect(
        WorkoutStart(previous: _workout(_monday)).previewExercises.single.name,
        _incline.name);
    expect(const WorkoutStart(draftTitle: 'Resume').previewExercises, isEmpty);
    expect(const WorkoutStart().previewExercises, isEmpty);
  });

  test(
      'route bands use smoothed pace and a pause jumps with no distance or time',
      () {
    final route = RouteReplay(_track());
    expect(route.meters, 300);
    expect(route.movingSeconds, 60);
    expect(route.paceBands, [
      null,
      RoutePaceBand.faster,
      RoutePaceBand.average,
      null,
      RoutePaceBand.slower
    ]);
    expect(route.frame(.5).index, 3);
    expect(route.frame(.5).fraction, 0);
    expect(route.frame(.5).meters, 200);
    expect(route.frame(.5).movingSeconds, 30);
    final halfwayAfter = route.frame(.75);
    expect(halfwayAfter.meters, 250);
    expect(halfwayAfter.fraction, .5);
    expect(halfwayAfter.band, RoutePaceBand.slower);
  });

  test(
      'route supports old timestamps, absent times, one point and long recordings',
      () {
    final old = [
      CardioRoutePoint(lat: 51.5, lng: -.12, timestamp: DateTime(2026)),
      CardioRoutePoint(
          lat: 51.501, lng: -.12, timestamp: DateTime(2026, 1, 1, 0, 0, 20)),
      CardioRoutePoint(
          lat: 51.502,
          lng: -.12,
          startsSegment: true,
          timestamp: DateTime(2026, 1, 1, 0, 10)),
      CardioRoutePoint(
          lat: 51.503, lng: -.12, timestamp: DateTime(2026, 1, 1, 0, 10, 20)),
    ];
    final reconstructed = RouteReplay(old);
    expect(reconstructed.meters, closeTo(222.4, 1));
    expect(reconstructed.movingSeconds, 40);
    final untimed = RouteReplay(const [
      CardioRoutePoint(lat: 51.5, lng: -.12),
      CardioRoutePoint(lat: 51.5000001, lng: -.12),
    ]);
    expect(untimed.meters, greaterThan(0));
    expect(untimed.frame(.5).movingSeconds, isNull);
    expect(untimed.paceBands, everyElement(isNull));
    expect(RouteReplay(old.take(1).toList()).frame(1).index, 0);
    expect(RouteReplay(const []).frame(.5).index, 0);
    final long = RouteReplay([
      for (var i = 0; i < 10000; i++)
        CardioRoutePoint(
            lat: 51.5 + i * .000001,
            lng: -.12,
            cumulativeMeters: i.toDouble(),
            movingSeconds: i / 4),
    ]);
    expect(long.frame(.9).meters, closeTo(8999, 1));
    expect(long.frame(1).index, 9999);
  });

  testWidgets(
      'trained figure turns with either gesture or buttons, scrolls vertically and opens period detail',
      (tester) async {
    await _show(
        tester,
        Scaffold(
            body: ListView(children: [
          TrainedAreasCard(workouts: [_workout(_monday)], catalog: _items),
          const SizedBox(height: 300),
        ])),
        size: const Size(320, 780));
    final body = find.byType(TurnableMuscleBody);
    Finder drawing(MuscleSide side) => find.byWidgetPredicate(
        (widget) => widget is LiquidMuscleDiagram && widget.side == side);
    expect(drawing(MuscleSide.front), findsOneWidget);
    await tester.drag(drawing(MuscleSide.front), const Offset(-145, 0));
    await tester.pumpAndSettle();
    expect(drawing(MuscleSide.back), findsOneWidget);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Front'));
    expect(drawing(MuscleSide.front), findsOneWidget);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Back'));
    expect(drawing(MuscleSide.back), findsOneWidget);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Front'));
    final drawingFinder = drawing(MuscleSide.front);
    await tester.ensureVisible(drawingFinder);
    await tester.pump();
    final rect = tester.getRect(drawingFinder);
    await tester.tapAt(rect.topLeft +
        _pointFor(MuscleSide.front, rect.size, MuscleRegion.upperChest));
    await tester.pumpAndSettle();
    expect(find.text('2 completed working sets'), findsOneWidget);
    expect(find.text('${_incline.name} · 2 sets'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final initial = tester.getTopLeft(body);
    await tester.drag(drawing(MuscleSide.front), const Offset(0, -165));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(body).dy, lessThan(initial.dy - 40));
    await _tap(tester, find.text('Last week'));
    await _tap(tester, find.text('Browse muscles'));
    await _tap(tester, find.widgetWithText(ActionChip, 'Upper chest · 0'));
    expect(find.text('Not trained in this period'), findsOneWidget);
    expect(find.textContaining('Last trained · Never'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'paint through Home, tap and drag, add, swap, remove, undo, clear and start exact list',
      (tester) async {
    final state = _State();
    await _show(
        tester,
        HomeDashboardScreen(
          onNavigateTab: (_) {},
          onOpenPlans: () {},
          onOpenAnalytics: () {},
        ),
        state: state,
        size: const Size(320, 820));
    await _tap(tester, find.text('Other options'));
    await _tap(tester, find.text('Paint a workout'));
    final empty = find.text('Choose a muscle to see exercises.');
    await _scrollPaintTo(tester, empty);
    expect(empty, findsOneWidget);
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pump();
    final paint = _paintFigure(MuscleSide.front);
    final rect = tester.getRect(paint);
    final chest =
        _pointFor(MuscleSide.front, rect.size, MuscleRegion.upperChest);
    await tester.tapAt(rect.topLeft + chest);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Upper chest'), findsOneWidget);
    final shoulder =
        _pointFor(MuscleSide.front, rect.size, MuscleRegion.sideDelts);
    final scroll =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final before = scroll.pixels;
    final gesture = await tester.startGesture(rect.topLeft + chest);
    await gesture.moveTo(rect.topLeft + shoulder);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Side delts'), findsOneWidget);
    expect(scroll.pixels, before);
    await _tap(tester, find.text('Undo'));
    expect(find.widgetWithText(InputChip, 'Side delts'), findsNothing);
    scroll.jumpTo(0);
    await tester.pump();
    final front = tester.getRect(_paintFigure(MuscleSide.front));
    final back = tester.getRect(_paintFigure(MuscleSide.back));
    final crossing = await tester.startGesture(front.topLeft + chest);
    await crossing.moveTo(back.topLeft +
        _pointFor(MuscleSide.back, back.size, MuscleRegion.lats));
    await crossing.up();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Lats'), findsOneWidget);
    await _tap(tester, find.text('Clear'));
    await _scrollPaintTo(tester, empty);
    expect(empty, findsOneWidget);
    await _tap(tester, find.text('Choose from all muscles'));
    expect(find.byType(FilterChip), findsNWidgets(20));
    await _tap(tester, find.widgetWithText(FilterChip, 'Upper chest'));
    await _tap(tester, find.text('Choose from all muscles'));
    final swap = find.byKey(ValueKey('painted-swap-${_incline.id}'));
    await _scrollPaintTo(tester, swap);
    await _tap(tester, swap);
    await _tap(tester, find.text(_fly.name));
    await _tap(tester, find.text('Remove').first);
    await _tap(tester, find.text('Add exercise'));
    await _tap(tester, find.text(_incline.name));
    await _tap(tester, find.text('Start workout'));
    final session =
        tester.widget<WorkoutSessionScreen>(find.byType(WorkoutSessionScreen));
    final plan = session.todayStart!.plan!;
    expect(plan.exercises.map((item) => item.name),
        [_otherPress.name, _incline.name]);
    expect(plan.exercises.map((item) => (item.sets, item.reps)),
        [(4, '6'), (4, '6')]);
    expect(state.plans, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'paint guards an unfinished draft and Cancel preserves both lists',
      (tester) async {
    final draft =
        (_workout(_monday, id: 'draft').toApiPayload()..['localId'] = 'draft');
    final state = _State()..draft = draft;
    await _show(tester, const PaintWorkoutScreen(),
        state: state, reduced: true);
    await _tap(tester, find.text('Choose from all muscles'));
    await _tap(tester, find.widgetWithText(FilterChip, 'Side delts'));
    await _tap(tester, find.text('Start workout'));
    expect(find.text('Unfinished workout'), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(state.draft, same(draft));
    expect(find.text(_raise.name), findsOneWidget);
    await _tap(tester, find.text('Start workout'));
    await _tap(tester, find.text('Resume'));
    expect(
        tester
            .widget<WorkoutSessionScreen>(find.byType(WorkoutSessionScreen))
            .todayStart!
            .kind,
        WorkoutStartKind.resume);
    expect(state.draft!['localId'], 'draft');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Today preview plays workout order, can pause, isolate, replay and starts through the card',
      (tester) async {
    final state = _State()..scheduled = _plan;
    await _show(tester, const Scaffold(body: TodayWorkoutCard()), state: state);
    await _tap(tester, find.text('Preview muscles'));
    expect(find.text('Exercise 1 of 3'), findsOneWidget);
    expect(find.text('No muscle data'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Exercise 2 of 3'), findsOneWidget);
    await _tap(tester, find.text('Pause'));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Exercise 2 of 3'), findsOneWidget);
    await _tap(tester, find.text(_raise.name));
    expect(find.text('Exercise 3 of 3'), findsOneWidget);
    await _tap(tester, find.text('Replay'));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('All workout muscles'), findsOneWidget);
    await _tap(
        tester,
        find.descendant(
            of: find.byType(WorkoutPreviewSheet),
            matching: find.text('Start workout')));
    final session =
        tester.widget<WorkoutSessionScreen>(find.byType(WorkoutSessionScreen));
    expect(session.todayStart!.plan, _plan);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Today hides preview for empty and resume, and offers a repeat preview',
      (tester) async {
    await _show(tester, const Scaffold(body: TodayWorkoutCard()));
    expect(find.text('Preview muscles'), findsNothing);
    await _show(tester, const Scaffold(body: TodayWorkoutCard()),
        state: _State()
          ..draft =
              (_workout(_monday).toApiPayload()..['localId'] = 'workout'));
    expect(find.text('Preview muscles'), findsNothing);
    await _show(tester, const Scaffold(body: TodayWorkoutCard()),
        state: _State()..history = [_workout(_monday)], reduced: true);
    await _tap(tester, find.text('Preview muscles'));
    expect(find.text('All workout muscles'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'cardio history opens replay, pauses, scrubs and closes while replaying',
      (tester) async {
    final state = _State()..routes = [_cardio(_track())];
    await _show(tester, const CardioStepsScreen(),
        state: state, size: const Size(320, 800), textScale: 1);
    final history = find.text('Riverside run');
    await tester.scrollUntilVisible(history, 220,
        scrollable: find.byType(Scrollable).first);
    await _tap(tester, history);
    final replay = find.text('Replay');
    await tester.ensureVisible(replay);
    await tester.tap(replay);
    await tester.pump();
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    final slider = find.byType(Slider).last;
    final progress = tester.widget<Slider>(slider).value;
    expect(progress, inExclusiveRange(0, 1));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<Slider>(slider).value, progress);
    await tester.ensureVisible(slider);
    await tester.tapAt(tester.getCenter(slider));
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, closeTo(.5, .05));
    await tester.ensureVisible(find.text('Restart'));
    await tester.tap(find.text('Restart'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RecordedRouteReplay), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cardio shows insufficient route with no replay button',
      (tester) async {
    final state = _State()..routes = [_cardio(_track().take(1).toList())];
    await _show(tester, const CardioStepsScreen(), state: state, textScale: 1);
    final history = find.text('Riverside run');
    await tester.scrollUntilVisible(history, 220,
        scrollable: find.byType(Scrollable).first);
    await _tap(tester, history);
    expect(find.text('Insufficient route coordinates'), findsOneWidget);
    expect(find.text('Replay'), findsNothing);
  });

  testWidgets('empty anatomy opens a labelled detail and accepts custom period',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: TrainedAreasCard(workouts: [], catalog: []),
        ),
      ),
      size: const Size(320, 844),
      reduced: true,
    );
    expect(
        find.text('No completed working sets in this period.'), findsOneWidget);
    await _tap(tester, find.byTooltip('Choose date range'));
    final dialog = tester.element(find.byType(DateRangePickerDialog));
    Navigator.pop(dialog, DateTimeRange(start: _monday, end: _monday));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Custom dates'))
            .selected,
        isTrue);
    await _tap(tester, find.text('Browse muscles'));
    final calves = find.widgetWithText(ActionChip, 'Calves · 0');
    expect(tester.getSemantics(calves).label, 'Calves · 0');
    semantics.dispose();
    await _tap(tester, calves);
    expect(find.text('0 completed working sets'), findsOneWidget);
    expect(find.text('Last trained · Never'), findsOneWidget);
    expect(find.text('Not trained in this period'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'untimed route scrubs one pace style and reports unavailable data',
      (tester) async {
    await _show(
        tester,
        Scaffold(
          body: ListView(children: [
            RecordedRouteReplay(
              session: _cardio(const [
                CardioRoutePoint(lat: 51.5, lng: -.12),
                CardioRoutePoint(lat: 51.500001, lng: -.12),
              ]),
              isImperial: false,
            ),
          ]),
        ),
        size: const Size(320, 400),
        reduced: true);
    await _tap(tester, find.text('Replay'));
    expect(find.text('Pace unavailable for this recording.'), findsOneWidget);
    final slider = find.byType(Slider);
    expect(tester.widget<Slider>(slider).value, 1);
    await tester.ensureVisible(slider);
    await tester.tapAt(tester.getCenter(slider));
    await tester.pump();
    expect(tester.widget<Slider>(slider).value, closeTo(.5, .02));
    expect(find.text('Faster'), findsNothing);
    expect(find.text('0.00 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    for (final size in const [
      Size(320, 844),
      Size(390, 844),
      Size(320, 260),
      Size(390, 300),
      Size(600, 410),
      Size(600, 900),
      Size(840, 450),
      Size(840, 1100),
    ]) {
      testWidgets(
          'visual flows ${size.width}×${size.height} ${dark ? 'dark' : 'light'} at 200 percent with reduced motion',
          (tester) async {
        final name = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
        final capture = size.width <= 390 && size.height == 844;
        var key = await _show(
            tester,
            Scaffold(
                appBar: AppBar(title: const Text('Progress')),
                body: ListView(children: [
                  TrainedAreasCard(
                    workouts: [
                      _workout(_monday),
                      _workout(_monday, item: _lat, id: 'pull')
                    ],
                    catalog: _items,
                  ),
                ])),
            size: size,
            dark: dark,
            reduced: true);
        await _tap(tester, find.widgetWithText(ChoiceChip, 'Back'));
        expect(
            find.byWidgetPredicate((widget) =>
                widget is LiquidMuscleDiagram &&
                widget.side == MuscleSide.back),
            findsOneWidget);
        if (capture) {
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .jumpTo(0);
          await _capture(tester, key, '$name-body');
        }
        expect(tester.takeException(), isNull);

        key = await _show(tester, const PaintWorkoutScreen(),
            size: size, dark: dark, reduced: true);
        final paint = _paintFigure(MuscleSide.front);
        await _scrollPaintTo(tester, paint);
        final rect = tester.getRect(paint);
        await tester.tapAt(rect.topLeft +
            _pointFor(MuscleSide.front, rect.size, MuscleRegion.upperChest));
        await tester.pumpAndSettle();
        final start = tester.widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Start workout'));
        expect(start.onPressed, isNotNull);
        if (capture) {
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .jumpTo(0);
          await _capture(tester, key, '$name-paint');
          await _scrollPaintTo(tester, find.text('Exercises · 2/8'));
          await _capture(tester, key, '$name-paint-exercises');
        }
        expect(tester.takeException(), isNull);

        key = await _show(tester,
            Scaffold(body: ListView(children: const [TodayWorkoutCard()])),
            state: _State()..scheduled = _plan,
            size: size,
            dark: dark,
            reduced: true);
        await _tap(tester, find.text('Preview muscles'));
        expect(find.text('All workout muscles'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        expect(find.text('All workout muscles'), findsOneWidget);
        if (capture) await _capture(tester, key, '$name-preview');
        expect(tester.takeException(), isNull);

        key = await _show(
            tester,
            Scaffold(
              appBar: AppBar(title: const Text('Riverside run')),
              body: ListView(padding: const EdgeInsets.all(16), children: [
                RecordedRouteReplay(
                    session: _cardio(_track()), isImperial: true),
              ]),
            ),
            size: size,
            dark: dark,
            reduced: true);
        await _tap(tester, find.text('Replay'));
        final scrubber = find.byType(Slider);
        expect(tester.widget<Slider>(scrubber).value, 1);
        await tester.ensureVisible(scrubber);
        await tester.pump();
        await tester.tapAt(tester.getCenter(scrubber));
        await tester.pump();
        expect(tester.widget<Slider>(scrubber).value, closeTo(.5, .01));
        await tester.pump(const Duration(seconds: 15));
        expect(tester.widget<Slider>(scrubber).value, closeTo(.5, .01));
        expect(find.textContaining('mi'), findsWidgets);
        if (capture) await _capture(tester, key, '$name-route');
        expect(tester.takeException(), isNull);
      });
    }
  }
}

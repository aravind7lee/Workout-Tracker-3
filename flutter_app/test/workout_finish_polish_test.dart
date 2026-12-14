import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/models/pr_capsule.dart';
import 'package:grindx_app/screens/iron_forge_screen.dart';
import 'package:grindx_app/screens/pr_capsules_screen.dart';
import 'package:grindx_app/screens/pr_celebration_screen.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/ghost_lifter.dart';
import 'package:grindx_app/widgets/glass.dart';
import 'package:provider/provider.dart';

final _plan = WorkoutPlanRecord(
  localId: 'finish-plan',
  name: 'Upper body',
  updatedAt: DateTime(2026),
  exercises: const [
    PlanExerciseItem(name: 'Bench press', sets: 1, weight: 80),
    PlanExerciseItem(name: 'Overhead press', sets: 1, weight: 55),
  ],
);

class _WorkoutState extends AppState {
  final history = <WorkoutSessionRecord>[];
  final records = <String, PersonalRecord>{};
  final revealed = <String>{};
  final reveals = <String>[];
  int saves = 0;

  static const capsules = [
    PrCapsule(
        id: 'first', exercise: 'Bench press', targetKg: 75, unlocked: true),
    PrCapsule(
        id: 'second', exercise: 'Overhead press', targetKg: 50, unlocked: true),
  ];

  @override
  List<WorkoutSessionRecord> get workouts => history;

  @override
  Map<String, PersonalRecord> get personalRecords => records;

  @override
  Future<List<PrCapsule>> prCapsules() async =>
      capsules.where((capsule) => revealed.contains(capsule.id)).toList();

  @override
  Future<List<PrCapsule>> logWorkout(WorkoutSessionRecord session) async {
    saves++;
    history.add(session);
    for (final exercise in session.exercises) {
      final set = exercise.sets.single;
      records[exercise.exerciseName] = PersonalRecord(
        exerciseName: exercise.exerciseName,
        maxWeight: set.weight,
        maxReps: set.reps,
        achievedAt: session.completedAt,
      );
    }
    return capsules;
  }

  @override
  Future<bool> revealPrCapsule(String id) async {
    reveals.add(id);
    return revealed.add(id);
  }
}

class _CaptureBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  final captureDir = Platform.environment['GRINDX_FINISH_CAPTURES'];
  if (captureDir != null) _CaptureBinding();

  Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
    if (captureDir == null) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await Directory(captureDir).create(recursive: true);
      await File('$captureDir/$name.png')
          .writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Future<void> setup(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (captureDir != null) {
      await tester.runAsync(() async {
        await Future.wait([
          (FontLoader('Inter')
                ..addFont(rootBundle.load('assets/fonts/Inter.ttf')))
              .load(),
          (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load(),
        ]);
      });
    }
  }

  Widget app(
    _WorkoutState state,
    Widget screen, {
    required bool dark,
    bool reduced = false,
    double scale = 1,
    GlobalKey? captureKey,
  }) =>
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => RepaintBoundary(
            key: captureKey,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  disableAnimations: reduced,
                  textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
          home: screen,
        ),
      );

  List<Object?> monitorHaptics(WidgetTester tester) {
    final haptics = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return haptics;
  }

  for (final (dark, width, scale, reduced) in [
    (false, 390.0, 1.0, false),
    (true, 390.0, 1.0, false),
    (true, 320.0, 1.65, true),
    (false, 1024.0, 1.65, true),
  ]) {
    testWidgets(
        'Finish saves first, forges once and queues vaults ($dark/$width)',
        (tester) async {
      await setup(tester, Size(width, 844));
      final haptics = monitorHaptics(tester);
      final state = _WorkoutState();
      addTearDown(state.dispose);
      final key = GlobalKey();
      final mode = dark ? 'dark' : 'light';
      await tester.pumpWidget(app(
          state, WorkoutSessionScreen(initialPlan: _plan),
          dark: dark, scale: scale, reduced: reduced, captureKey: key));
      await tester.tap(find.text('Start workout'));
      await tester.pump();
      await tester.tap(find.text('Finish & save workout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark All & Save'));
      await tester.pumpAndSettle();
      final save = find.text('Save workout');
      await tester.ensureVisible(save);
      await tester.pump();
      await tester.tap(save);
      await tester.pump();
      await tester.pump();
      expect(state.saves, 1);
      expect(find.byType(PrCelebrationScreen), findsOneWidget);
      expect(find.text('Time capsule unlocked'), findsNothing);
      expect(state.reveals, isEmpty);
      expect(
          tester
              .widget<ForgeSequence>(find.byType(ForgeSequence))
              .record
              .exerciseName,
          'Bench press');
      if (reduced) {
        expect(find.text('Plate forged'), findsOneWidget);
        expect(find.text('Skip animation'), findsNothing);
      } else {
        expect(find.text('Pouring'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 520));
        await capture(tester, key, '390-$mode-forge-pour');
        await tester.pump(const Duration(milliseconds: 540));
        expect(find.text('Cooling'), findsOneWidget);
        expect(haptics, isNot(contains('HapticFeedbackType.heavyImpact')));
        await tester.pump(const Duration(milliseconds: 135));
        expect(find.text('Stamping'), findsOneWidget);
        await capture(tester, key, '390-$mode-forge-stamp');
      }
      await tester.pumpAndSettle();
      if (width == 390) await capture(tester, key, '390-$mode-forged-plate');
      expect(haptics.where((kind) => kind == 'HapticFeedbackType.heavyImpact'),
          hasLength(1));
      if (dark && width == 390) {
        final replay = find.text('Forge this plate');
        await tester.ensureVisible(replay);
        await tester.pump();
        await tester.tap(replay);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump();
        expect(find.text('Pouring').hitTestable(), findsOneWidget);
        expect(find.byType(PrCelebrationScreen), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        await tester.tap(find.text('Skip animation'));
        await tester.pump();
        expect(find.text('Plate forged'), findsOneWidget);
      }
      final continueButton = find.text('Continue');
      await tester.ensureVisible(continueButton);
      await tester.pump();
      final rack = find.text('+1 more PR on the Iron Forge rack');
      expect(rack, findsOneWidget);
      await tester.tap(continueButton);
      await tester.pumpAndSettle(const Duration(milliseconds: 25));
      expect(
          find.byType(PrCelebrationScreen, skipOffstage: false), findsNothing);
      expect(state.reveals, ['first']);
      expect(find.text('Play note'), findsOneWidget);
      expect(find.text('75 kg target reached'), findsOneWidget);
      if (width == 390) await capture(tester, key, '390-$mode-vault-open');
      await tester.tap(find.text('Later'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(state.reveals, ['first', 'second']);
      expect(find.text('50 kg target reached'), findsOneWidget);
      expect(
          find.text('75 kg target reached', skipOffstage: false), findsNothing);
      if (!reduced) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 740));
        expect(find.text('Skip animation'), findsOneWidget);
        if (width == 390) await capture(tester, key, '390-$mode-vault-opening');
        await tester.tap(find.text('Skip animation'));
        await tester.pump();
        expect(find.text('Skip animation'), findsNothing);
      }
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Workout complete'), findsOneWidget);
      expect(find.text('Time capsule unlocked', skipOffstage: false),
          findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
      'Discard makes no save and opens no vault, revealed notes stay playable',
      (tester) async {
    final state = _WorkoutState();
    addTearDown(state.dispose);
    await setup(tester, const Size(390, 844));
    final nav = GlobalKey();
    await tester.pumpWidget(app(
        state,
        Builder(
            key: nav, builder: (_) => WorkoutSessionScreen(initialPlan: _plan)),
        dark: false));
    await tester.tap(find.text('Start workout'));
    await tester.pump();
    await tester.tap(find.byTooltip('Discard workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(state.saves, 0);
    expect(state.reveals, isEmpty);
    expect(find.text('Time capsule unlocked'), findsNothing);

    final context = nav.currentContext!;
    final unlock =
        showCapsuleUnlocks(context, state, [_WorkoutState.capsules.first]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    await unlock;
    await showCapsuleUnlocks(context, state, [_WorkoutState.capsules.first]);
    await tester.pumpAndSettle();
    expect(find.text('Time capsule unlocked'), findsNothing);
    await tester.pumpWidget(app(state, const PrCapsulesScreen(), dark: false));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play note'), findsOneWidget);
  });

  testWidgets(
      'Ghost playback uses a steady tempo, can replay and settles when reduced',
      (tester) async {
    final state = _WorkoutState();
    addTearDown(state.dispose);
    final key = GlobalKey();
    var reduced = false;
    var weight = 50.0;
    late StateSetter update;
    await tester
        .pumpWidget(app(state, StatefulBuilder(builder: (context, setState) {
      update = setState;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: Scaffold(
            body: GhostLifter(
          key: key,
          previous: const ExerciseSetLog(reps: 3, weight: 60),
          weight: weight,
          reps: 3,
          completed: false,
          imperial: true,
          active: true,
          shattered: false,
        )),
      );
    }), dark: false));
    await tester.pump();
    expect(find.text('Ghost · 132.3 lb × 3'), findsOneWidget);
    expect(find.text('Rep 0 of 3 · Estimated tempo'), findsOneWidget);
    await tester.pump(GhostLifter.repTime + const Duration(milliseconds: 5));
    expect(find.text('Rep 1 of 3 · Estimated tempo'), findsOneWidget);
    update(() => weight = 70);
    await tester.pump();
    expect(find.text('Ahead'), findsOneWidget);
    await tester.tap(find.text('Rep 1 of 3 · Estimated tempo'));
    await tester.pump();
    expect(find.text('Rep 0 of 3 · Estimated tempo'), findsOneWidget);
    update(() => reduced = true);
    await tester.pumpAndSettle();
    expect(find.text('Rep 3 of 3 · Estimated tempo'), findsOneWidget);
    expect(find.byIcon(Icons.replay_rounded), findsNothing);
  });

  testWidgets('Workout shatters once and gives one haptic per completion',
      (tester) async {
    await setup(tester, const Size(390, 844));
    final haptics = monitorHaptics(tester);
    final state = _WorkoutState();
    addTearDown(state.dispose);
    state.history.add(WorkoutSessionRecord(
      localId: 'prior',
      title: 'Last workout',
      durationMinutes: 30,
      calories: 20,
      totalVolume: 350,
      completedAt: DateTime(2025),
      exercises: const [
        WorkoutExerciseLog(
            exerciseName: 'Bench press',
            sets: [ExerciseSetLog(reps: 5, weight: 70)]),
        WorkoutExerciseLog(
            exerciseName: 'Overhead press',
            sets: [ExerciseSetLog(reps: 5, weight: 45)]),
      ],
    ));
    await tester.pumpWidget(
        app(state, WorkoutSessionScreen(initialPlan: _plan), dark: true));
    await tester.tap(find.text('Start workout'));
    await tester.pump();
    final ghostBarbell = find.byKey(const ValueKey('ghost-barbell'));
    final ghost = find.byType(GhostLifter);
    expect(ghost, findsOneWidget);
    final complete = find.bySemanticsLabel('Mark set 1 complete').first;
    await tester.ensureVisible(ghost);
    await tester.pump();
    await tester.ensureVisible(complete);
    await tester.pump();
    await tester.tap(complete);
    await tester.pump();
    expect(find.text('Ghost beaten'), findsOneWidget);
    expect(find.descendant(of: ghost.first, matching: ghostBarbell),
        findsOneWidget);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(
        find.descendant(of: ghost.first, matching: ghostBarbell), findsNothing);
    await Scrollable.ensureVisible(tester.element(complete), alignment: .4);
    await tester.pump();
    await tester.tap(complete);
    await tester.pumpAndSettle();
    expect(tester.widget<Semantics>(complete).properties.checked, isFalse);
    expect(haptics.where((kind) => kind == 'HapticFeedbackType.mediumImpact'),
        hasLength(1));
    await Scrollable.ensureVisible(tester.element(complete), alignment: .4);
    await tester.pump();
    await tester.tap(complete);
    await tester.pump();
    expect(
        find.descendant(of: ghost.first, matching: ghostBarbell), findsNothing);
    expect(tester.widget<Semantics>(complete).properties.checked, isTrue);
    expect(haptics.where((kind) => kind == 'HapticFeedbackType.mediumImpact'),
        hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Forge pauses out of view and rack plates can replay and skip',
      (tester) async {
    final state = _WorkoutState();
    addTearDown(state.dispose);
    final haptics = monitorHaptics(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final record = PersonalRecord(
        exerciseName: 'Bench press',
        maxWeight: 80,
        maxReps: 5,
        achievedAt: DateTime(2026));
    await tester.pumpWidget(app(
        state,
        Scaffold(
            body: SingleChildScrollView(
          controller: scroll,
          child: Column(children: [
            ForgeSequence(record: record, imperial: false),
            const SizedBox(height: 1800),
          ]),
        )),
        dark: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Pouring'), findsOneWidget);
    scroll.jumpTo(800);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Pouring'), findsOneWidget);
    expect(haptics, isEmpty);
    scroll.jumpTo(0);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Plate forged'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);

    state.records[record.exerciseName] = record;
    await tester.pumpWidget(app(state, const IronForgeScreen(), dark: true));
    await tester.pump();
    await tester.tap(find.byType(ForgedPlate));
    await tester.pump();
    expect(find.text('Pouring'), findsOneWidget);
    await tester.tap(find.text('Skip animation'));
    await tester.pumpAndSettle();
    expect(find.text('Plate forged'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ForgedPlate));
    await tester.pump();
    expect(find.text('Pouring'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(haptics, hasLength(2));
  });

  testWidgets(
      'Dark ambient glass keeps 4.5:1 text contrast over a white backdrop',
      (tester) async {
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
          body: Center(
        child: RepaintBoundary(
          key: boundaryKey,
          child: const ColoredBox(
              color: Colors.white,
              child: GlassSurface(
                  ambient: true, child: SizedBox(width: 360, height: 160))),
        ),
      )),
    ));
    final boundary = boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData())!;
      var brightest = 0.0;
      for (var y = 10; y < 150; y += 2) {
        for (var x = 12; x < 348; x += 2) {
          if (y < 22 || y > 138) {
            if (x < 27 || x > 333) continue;
          }
          final p = (y * image.width + x) * 4;
          final color = Color.fromARGB(255, bytes.getUint8(p),
              bytes.getUint8(p + 1), bytes.getUint8(p + 2));
          final luma = color.computeLuminance();
          if (luma > brightest) brightest = luma;
        }
      }
      for (final ink in [
        GrindColors.darkText,
        GrindColors.darkMuted,
        GrindColors.redBright
      ]) {
        expect((ink.computeLuminance() + .05) / (brightest + .05),
            greaterThanOrEqualTo(4.5));
      }
      image.dispose();
    });
    for (final (highContrast, reduceTransparency) in [
      (true, false),
      (false, true)
    ]) {
      await tester.pumpWidget(MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: AppTheme.darkTheme.copyWith(extensions: [
          GrindGlassTheme(reduceTransparency: reduceTransparency),
        ]),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(highContrast: highContrast),
          child: child!,
        ),
        home: const Scaffold(
          body: GlassSurface(ambient: true, child: Text('Dark glass fallback')),
        ),
      ));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Dark glass fallback'), findsOneWidget);
    }
  });
}

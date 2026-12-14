// Lays out every main screen at narrow widths and large text in both themes
// and fails on any overflow or layout error.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/activity_history_screen.dart';
import 'package:grindx_app/screens/auth_screen.dart';
import 'package:grindx_app/screens/body_fat_guide_screen.dart';
import 'package:grindx_app/screens/profile_settings_screen.dart';
import 'package:grindx_app/screens/analytics_profile_screen.dart';
import 'package:grindx_app/screens/cardio_steps_screen.dart';
import 'package:grindx_app/screens/chats_community_screen.dart';
import 'package:grindx_app/screens/explore_extras_screens.dart';
import 'package:grindx_app/screens/fitness_hub_screens.dart';
import 'package:grindx_app/screens/home_dashboard_screen.dart';
import 'package:grindx_app/screens/library_screen.dart';
import 'package:grindx_app/screens/main_shell.dart';
import 'package:grindx_app/screens/my_profile_screen.dart';
import 'package:grindx_app/screens/nutrition_screen.dart';
import 'package:grindx_app/screens/onboarding_screen.dart';
import 'package:grindx_app/screens/plans_splits_screen.dart';
import 'package:grindx_app/screens/reminder_setup_screen.dart';
import 'package:grindx_app/screens/training_insights_screen.dart';
import 'package:grindx_app/screens/workout_reminders_screen.dart';
import 'package:grindx_app/screens/workouts_history_details_screen.dart';
import 'package:grindx_app/screens/body_weight_screen.dart';
import 'package:grindx_app/screens/coach_readiness_screen.dart';
import 'package:grindx_app/screens/custom_exercise_screen.dart';
import 'package:grindx_app/screens/data_export_screen.dart';
import 'package:grindx_app/screens/plan_week_calendar_screen.dart';
import 'package:grindx_app/screens/privacy_legal_screen.dart';
import 'package:grindx_app/screens/progress_tools_screens.dart';
import 'package:grindx_app/screens/strength_trend_screen.dart';
import 'package:grindx_app/screens/training_settings_screens.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/state/live_workout.dart';
import 'package:grindx_app/screens/iron_forge_screen.dart';
import 'package:grindx_app/services/workout_platform.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/grind_photo.dart';
import 'package:grindx_app/widgets/grindx_widgets.dart';
import 'package:grindx_app/widgets/glass.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:grindx_app/models/pr_capsule.dart';
import 'package:grindx_app/screens/pr_capsules_screen.dart';

class _S extends AppState {
  final catalog = <ExerciseItem>[];
  final programs = <Map<String, dynamic>>[];

  @override
  List<ExerciseItem> get exercises => catalog;

  @override
  List<Map<String, dynamic>> get splitsCatalog => programs;

  @override
  Future<void> loadCommunityPosts() async {}
  @override
  Future<void> loadExerciseReviews(String exerciseId) async {}
  @override
  Future<
      ({
        List<CardioSessionRecord> sessions,
        List<DailyStepRecord> steps,
        List<HydrationRecord> water,
      })> loadActivityHistory() async => (
        sessions: <CardioSessionRecord>[],
        steps: <DailyStepRecord>[],
        water: <HydrationRecord>[],
      );

  @override
  Future<void> loadChatRoomMessages(String room) async {}
  @override
  Future<void> setConversationOpen(String? room) async {}
  @override
  List<ChatMessageRecord> messagesForRoom(String room) => [
        ChatMessageRecord(
          localId: 'a',
          room: room,
          senderId: 'u2',
          senderName: 'Virat Kohli',
          message:
              'hii buddy, are you training legs today or taking a rest day?',
          messageType: 'text',
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
        ChatMessageRecord(
          localId: 'b',
          room: room,
          senderId: 'u1',
          senderName: 'Aravind',
          message: 'heyy virat',
          messageType: 'text',
          createdAt: DateTime.now(),
        ),
        ChatMessageRecord(
          localId: 'c',
          room: room,
          senderId: 'u1',
          senderName: 'Aravind',
          message: 'New PR on Barbell Bench Press: 100 kg x 5 reps!',
          messageType: 'pr',
          createdAt: DateTime.now(),
        ),
      ];
  @override
  bool get isLoggedIn => true;
  @override
  UserProfile get currentUser => const UserProfile(
        id: 'u1',
        name: 'Aravind Kumar Selvaraj',
        email: 'a@b.c',
        onboardingCompleted: true,
      );
}

class _LaunchState extends _RecordState {
  @override
  bool get initialized => true;

  Map<String, dynamic>? draft;

  @override
  Future<Map<String, dynamic>?> loadStrengthDraft() async => draft;

  @override
  Future<void> saveStrengthDraft(
      String? ownerId, Map<String, dynamic>? next) async {
    draft = next;
  }

  @override
  Future<WorkoutPlanRecord?> workoutPlanForDay(int weekday) async =>
      WorkoutPlanRecord(
          localId: 'routine',
          name: 'Evening strength',
          updatedAt: DateTime(2026),
          exercises: const [
            PlanExerciseItem(name: 'Barbell Bench Press', sets: 3, weight: 60),
          ]);
}

class _RecordState extends _S {
  @override
  Future<List<PrCapsule>> prCapsules() async => const [
        PrCapsule(id: '1', exercise: 'Barbell Bench Press', targetKg: 80),
        PrCapsule(
            id: '2', exercise: 'Back Squat', targetKg: 100, unlocked: true),
      ];

  @override
  List<WorkoutSessionRecord> get workouts {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day, 9);
    return [
      WorkoutSessionRecord(
        localId: 'strength-week',
        title: 'Push',
        durationMinutes: 45,
        calories: 210,
        totalVolume: 800,
        completedAt: date,
        exercises: const [
          WorkoutExerciseLog(
              exerciseName: 'Barbell Bench Press',
              muscle: 'Chest',
              sets: [
                ExerciseSetLog(reps: 8, weight: 25, setType: 'warmup'),
                ExerciseSetLog(reps: 8, weight: 60),
                ExerciseSetLog(reps: 8, weight: 60),
                ExerciseSetLog(reps: 8, weight: 60, completed: false),
              ]),
        ],
      ),
    ];
  }

  @override
  Map<String, PersonalRecord> get personalRecords => {
        'Barbell Bench Press': PersonalRecord(
            exerciseName: 'Barbell Bench Press',
            maxWeight: 75,
            maxReps: 8,
            achievedAt: DateTime(2026, 12, 13)),
        'Back Squat': PersonalRecord(
            exerciseName: 'Back Squat',
            maxWeight: 110,
            maxReps: 5,
            achievedAt: DateTime(2026, 12, 12)),
      };
}

class _CaptureBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  final captureDirectory = Platform.environment['GRINDX_UI_CAPTURES'];
  if (captureDirectory != null) _CaptureBinding();
  testWidgets('Phone dock keeps a red Progress button and one selected tab',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = _S();
    addTearDown(state.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: AppTheme.lightTheme, home: const MainShell()),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    final selected = find.byWidgetPredicate((widget) =>
        widget is Semantics &&
        widget.properties.selected == true &&
        const ['Home', 'Workouts', 'Progress', 'Nutrition', 'Profile']
            .contains(widget.properties.label));
    final progress = find.byWidgetPredicate((widget) =>
        widget is Semantics && widget.properties.label == 'Progress');
    final disc = find.descendant(
      of: progress,
      matching: find.byWidgetPredicate((widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
          (widget.decoration as BoxDecoration).color == GrindColors.red),
    );
    final homeInk = find.descendant(
      of: selected,
      matching: find.byType(InkWell),
    );
    expect(tester.widget<Semantics>(selected).properties.label, 'Home');
    expect(tester.getSize(disc), const Size.square(64));
    expect(
      tester.widget<InkWell>(homeInk).overlayColor?.resolve({
        WidgetState.hovered,
        WidgetState.pressed,
      }),
      Colors.transparent,
    );
    await tester.tap(find.bySemanticsLabel('Progress').first);
    await tester.pump();
    expect(tester.widget<Semantics>(selected).properties.label, 'Progress');
    expect(tester.getSize(disc), const Size.square(64));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.bySemanticsLabel('Home').first);
    await tester.pump();
    expect(tester.widget<Semantics>(selected).properties.label, 'Home');
  });

  for (final dark in [false, true]) {
    testWidgets(
        'A native workout shortcut starts today’s routine and the bar returns to it dark=$dark',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      var action = 'start';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        WorkoutPlatform.channel,
        (call) async {
          if (call.method != 'takeWorkoutLaunch') return null;
          final launch = action;
          action = '';
          return launch.isEmpty ? null : launch;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(WorkoutPlatform.channel, null));
      final screenshot = GlobalKey();
      if (captureDirectory != null) {
        await tester.runAsync(() async {
          final fonts = FontLoader('Inter')
            ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await Future.wait([fonts.load(), icons.load()]);
          await Directory(captureDirectory).create(recursive: true);
        });
      }
      Future<void> capture(String name) async {
        if (captureDirectory == null) return;
        await tester.runAsync(() async {
          final boundary = screenshot.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ImageByteFormat.png);
          image.dispose();
          await File(
                  '$captureDirectory/390-${dark ? 'dark' : 'light'}-$name.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
        });
      }

      final state = _LaunchState();
      addTearDown(state.dispose);
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: RepaintBoundary(key: screenshot, child: const MainShell()),
        ),
      ));
      await tester.pumpAndSettle();
      expect(state.liveWorkout.value?.exercise, 'Barbell Bench Press');
      final LiveWorkoutSnapshot running = state.liveWorkout.value!;
      final firstId = running.id;
      await tester.tap(find.bySemanticsLabel('Home').first);
      await tester.pumpAndSettle();
      final bar = find.widgetWithText(ListTile, 'Barbell Bench Press');
      expect(bar, findsOneWidget);
      await capture('active-workout-bar');
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(find.text('Finish & save workout'), findsOneWidget);
      expect(state.liveWorkout.value?.id, firstId);
      final ghost = find.textContaining('Ghost ·', skipOffstage: false);
      expect(ghost, findsOneWidget);
      await tester.ensureVisible(ghost);
      await tester.pumpAndSettle();
      if (captureDirectory != null) {
        final replay = find.textContaining('Estimated tempo');
        await tester.tap(replay);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1490));
        await capture('ghost-lifter');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final dark in [false, true]) {
    testWidgets('chat conversation renders dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final state = _S();
      final errors = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError =
          (d) => errors.add(d.toString().split('\n').take(8).join(' | '));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => openChatRoom(
                      context,
                      const ChatRoomInfo(
                          id: 'dm:u1:u2',
                          name: 'Virat Kohli',
                          description: 'Private chat')),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Virat Kohli'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'hello there');
      await tester.pump();
      FlutterError.onError = old;
      expect(errors, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  final screens = <String, Widget Function(_S)>{
    'loading': (_) => const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: Column(children: [
              GrindSkeletonState(
                  label: 'Loading workouts',
                  layout: GrindSkeletonLayout.history),
              GrindSkeletonState(
                  label: 'Loading messages',
                  layout: GrindSkeletonLayout.messages),
            ]),
          ),
        ),
    'auth': (_) => const AuthScreen(),
    'guide': (_) => const BodyFatGuideScreen(),
    'settings': (_) => const AppSettingsScreen(),
    'programs': (_) => const PlansSplitsScreen(initialTab: 1),
    'customSplits': (_) => const PlansSplitsScreen(initialTab: 2),
    'exerciseDetail': (state) =>
        ExerciseDetailScreen(exercise: state.catalog.first),
    'shell': (_) => const MainShell(),
    'shell-progress': (_) => const MainShell(),
    'exercise-picker': (_) => const WorkoutSessionScreen(),
    'glass-sheet': (_) => const Scaffold(
          body: Stack(children: [
            Positioned.fill(child: MainShell()),
            Align(
              alignment: Alignment.bottomCenter,
              child: GlassSheet(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: ListTile(
                      title: Text('Session controls'),
                      subtitle: Text('Manage your workout')),
                ),
              ),
            ),
          ]),
        ),
    'home': (_) => HomeDashboardScreen(
        onNavigateTab: (_) {},
        onOpenPlans: () {},
        onOpenAnalytics: () {},
        onOpenCardioSteps: () {}),
    'nutrition': (_) => const NutritionScreen(),
    'chats': (_) => const ChatsCommunityScreen(),
    'profile': (_) => const MyProfileScreen(),
    'analytics': (_) => const AnalyticsProfileScreen(),
    'history': (_) => const ActivityHistoryScreen(),
    'reminders': (_) => const WorkoutRemindersScreen(fromOnboarding: true),
    'reminderSetup': (_) => const ReminderSetupScreen(),
    'onboarding': (_) => const OnboardingScreen(forceWizard: true),
    'library': (_) => const LibraryScreen(),
    'plans': (_) => const PlansSplitsScreen(),
    'workouts': (_) => const WorkoutsHistoryScreen(),
    'cardio': (_) => const CardioStepsScreen(),
    'achievements': (_) => const AchievementsScreen(),
    'streak': (_) => const StreakHistoryScreen(),
    'report': (_) => const ProgressReportScreen(),
    'legends': (_) => const LegendsScreen(),
    'insights': (_) => const TrainingVolumeScreen(),
    'bodyweight': (_) => const BodyWeightScreen(),
    'custom': (_) => const CustomExerciseScreen(),
    'export': (_) => const DataExportScreen(),
    'support': (_) => const ContactSupportScreen(),
    'calendar': (_) => const PlanWeekCalendarScreen(),
    'privacy': (_) => const PrivacyLegalScreen(),
    'orm': (_) => const OneRepMaxScreen(),
    'records': (_) => const RecordsScreen(),
    'ironForge': (_) => const IronForgeScreen(),
    'prCapsules': (_) => const PrCapsulesScreen(),
    'strength': (_) => const StrengthTrendScreen(),
    'prefs': (_) => const TrainingPreferencesScreen(),
    'notifs': (_) => const TrainingNotificationsScreen(),
    'coach': (_) => const CoachReadinessScreen(),
    'session': (_) => const WorkoutSessionScreen(),
  };
  for (final (size, scale) in [
    (const Size(320, 640), 1.0),
    (const Size(320, 640), 1.7),
    (const Size(390, 844), 1.0),
    (const Size(1024, 768), 1.0),
    (const Size(360, 640), 1.0),
    (const Size(360, 740), 1.6),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('overflow sweep $size $scale dark=$dark', (tester) async {
        await tester.binding.setSurfaceSize(null);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        final state = _RecordState();
        addTearDown(state.dispose);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final capture =
            captureDirectory != null && scale == 1.0 && size.width != 360;
        await tester.runAsync(() async {
          if (capture) {
            final fonts = FontLoader('Inter')
              ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
            await fonts.load();
            final icons = FontLoader('MaterialIcons')
              ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
            await icons.load();
            await Directory(captureDirectory).create(recursive: true);
          }
          final exercises = jsonDecode(
                  await rootBundle.loadString('assets/data/exercises.json'))
              as List;
          final programs =
              jsonDecode(await rootBundle.loadString('assets/data/splits.json'))
                  as List;
          state.catalog.addAll(exercises.map((item) =>
              ExerciseItem.fromJson(Map<String, dynamic>.from(item as Map))));
          state.programs.addAll(
              programs.map((item) => Map<String, dynamic>.from(item as Map)));
        });
        var preloadedImages = false;

        final errors = <String>[];
        final failures = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          final s = d.toString().split('\n');
          errors.add(s
              .where((l) =>
                  l.contains('overflowed') ||
                  l.contains('.dart:') ||
                  l.contains('Exception') ||
                  l.contains('rror'))
              .take(4)
              .join(' | '));
        };
        try {
          for (final entry in screens.entries) {
            final screenshotKey = GlobalKey();
            errors.clear();
            await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
              value: state,
              child: MaterialApp(
                key: ValueKey(entry.key),
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                builder: (context, child) => RepaintBoundary(
                  key: screenshotKey,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(scale),
                        disableAnimations: !capture || entry.key != 'loading'),
                    child: child!,
                  ),
                ),
                home: entry.key == 'home'
                    ? Scaffold(body: entry.value(state))
                    : entry.value(state),
              ),
            ));
            await tester.pump(const Duration(milliseconds: 50));
            if (entry.key == 'exercise-picker') {
              final add = find.text('Add Exercise');
              final workoutList = find.byWidgetPredicate((widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down);
              for (var i = 0; i < 5 && add.evaluate().isEmpty; i++) {
                await tester.drag(workoutList.first, const Offset(0, -180));
                await tester.pump(const Duration(milliseconds: 100));
              }
              await tester.ensureVisible(add.first);
              await tester.pump();
              await tester.tap(add.first);
              await tester.pump(const Duration(milliseconds: 300));
            }
            if (entry.key == 'shell-progress') {
              final progress = find.bySemanticsLabel('Progress');
              if (progress.evaluate().isNotEmpty) {
                await tester.tap(progress.first);
              } else {
                await tester.tap(find.text('Progress').first);
              }
              await tester.pump(const Duration(milliseconds: 300));
            }
            if (capture) {
              await tester.runAsync(() async {
                if (!preloadedImages) {
                  final context = screenshotKey.currentContext!;
                  await Future.wait([
                    for (final photo in GrindPhoto.values) ...[
                      precacheImage(photo.image(context), context),
                      precacheImage(photo.thumb, context),
                    ],
                    precacheImage(grindLogoImage, context),
                  ]);
                  preloadedImages = true;
                }
                await Future<void>.delayed(const Duration(milliseconds: 40));
              });
              await tester.pump(
                  Duration(milliseconds: entry.key == 'loading' ? 675 : 100));
              final boundary = screenshotKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
              final target =
                  '$captureDirectory/${size.width.toInt()}-${dark ? 'dark' : 'light'}-${entry.key}.png';
              await tester.runAsync(() async {
                final screenshot = await boundary.toImage();
                if (screenshot.width != size.width ||
                    screenshot.height != size.height) {
                  screenshot.dispose();
                  throw StateError(
                      'Capture dimensions did not match $size for ${entry.key}');
                }
                final bytes =
                    await screenshot.toByteData(format: ImageByteFormat.png);
                screenshot.dispose();
                await File(target).writeAsBytes(bytes!.buffer.asUint8List());
              });
            }
            // Scroll through the main list to lay out lazily built rows.
            final scrollables = find.byWidgetPredicate((widget) =>
                widget is Scrollable &&
                (widget.axisDirection == AxisDirection.down ||
                    widget.axisDirection == AxisDirection.up));
            for (var i = 0; i < 6 && scrollables.evaluate().isNotEmpty; i++) {
              try {
                await tester.drag(scrollables.first, const Offset(0, -400),
                    warnIfMissed: false);
                await tester.pump(const Duration(milliseconds: 50));
              } catch (_) {}
            }
            failures.addAll(errors.toSet().map((e) => '${entry.key}: $e'));
          }
        } finally {
          FlutterError.onError = old;
        }
        expect(failures, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}

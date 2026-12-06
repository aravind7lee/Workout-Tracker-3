import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/analytics_profile_screen.dart';
import 'package:grindx_app/screens/auth_screen.dart';
import 'package:grindx_app/screens/cardio_steps_screen.dart';
import 'package:grindx_app/screens/home_dashboard_screen.dart';
import 'package:grindx_app/screens/library_screen.dart';
import 'package:grindx_app/screens/my_profile_screen.dart';
import 'package:grindx_app/screens/nutrition_screen.dart';
import 'package:grindx_app/screens/onboarding_screen.dart';
import 'package:grindx_app/screens/plans_splits_screen.dart';
import 'package:grindx_app/screens/profile_settings_screen.dart';
import 'package:grindx_app/screens/workout_session_screen.dart';
import 'package:grindx_app/services/fcm_service.dart';
import 'package:grindx_app/services/step_tracker_service.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/grindx_widgets.dart';
import 'package:provider/provider.dart';

void main() {
  group('ChatMessageRecord parsing & state', () {
    test('unwraps nested Socket.IO {room, data, message} payload cleanly', () {
      final rawSocketPayload = <String, dynamic>{
        'room': 'prs',
        'data': {
          '_id': '67a1234567890abcdef12345',
          'room': 'prs',
          'clientMessageId': 'msg-1234',
          'sender': {'_id': 'u1', 'name': 'Aravind'},
          'message': 'New Bench PR 100kg x 5!',
          'messageType': 'pr',
          'createdAt': '2026-12-06T10:15:00.000Z',
        },
        'message': {
          '_id': '67a1234567890abcdef12345',
          'room': 'prs',
          'message': 'New Bench PR 100kg x 5!',
        },
      };

      final msg = ChatMessageRecord.fromJson(rawSocketPayload);
      expect(msg.localId, 'msg-1234');
      expect(msg.remoteId, '67a1234567890abcdef12345');
      expect(msg.room, 'prs');
      expect(msg.senderId, 'u1');
      expect(msg.senderName, 'Aravind');
      expect(msg.message, 'New Bench PR 100kg x 5!');
      expect(msg.messageType, 'pr');
      expect(msg.sendStatus, ChatSendStatus.sent);
      expect(msg.pending, isFalse);
    });

    test(
        'preserves failed sendStatus & errorMessage across copyWith and JSON roundtrip',
        () {
      final failed = ChatMessageRecord(
        localId: 'msg-err-1',
        room: 'general',
        senderId: 'u1',
        senderName: 'Athlete',
        message: 'Check form',
        createdAt: DateTime.utc(2026, 12, 6, 9, 0),
        pending: true,
        sendStatus: ChatSendStatus.failed,
        errorMessage: 'Offline — queued for sync',
      );

      final json = failed.toJson();
      final decoded = ChatMessageRecord.fromJson(json);
      expect(decoded.sendStatus, ChatSendStatus.failed);
      expect(decoded.errorMessage, 'Offline — queued for sync');

      final retried = decoded.copyWith(
        pending: false,
        sendStatus: ChatSendStatus.sent,
        clearError: true,
      );
      expect(retried.sendStatus, ChatSendStatus.sent);
      expect(retried.errorMessage, isNull);
    });
  });

  group('Cardio & Step Tracking models', () {
    test('separates measured hardware steps from manual steps truthfully', () {
      final rec = DailyStepRecord(
        dateKey: '2026-12-06',
        measuredSteps: 5400,
        manualSteps: 1600,
        goalSteps: 8000,
        source: 'hybrid',
        updatedAt: DateTime.utc(2026, 12, 6, 12, 0),
      );

      expect(rec.totalSteps, 7000);
      expect(rec.progress, closeTo(0.875, 0.0001));
      final roundtrip = DailyStepRecord.fromJson(rec.toJson());
      expect(roundtrip.measuredSteps, 5400);
      expect(roundtrip.manualSteps, 1600);
      expect(roundtrip.totalSteps, 7000);
      expect(roundtrip.source, 'hybrid');
    });

    test('distinguishes GPS-measured routes from manual cardio sessions', () {
      final gpsRun = CardioSessionRecord(
        localId: 'c1',
        activityType: 'Running',
        title: 'Evening 5K',
        durationMinutes: 25,
        distanceKm: 5.0,
        distanceSource: 'gps_measured',
        routePoints: const [
          CardioRoutePoint(lat: 13.0827, lng: 80.2707),
          CardioRoutePoint(lat: 13.0850, lng: 80.2750),
        ],
        source: 'measured_timer',
        completedAt: DateTime.utc(2026, 12, 6, 18, 0),
      );

      expect(gpsRun.hasGpsRoute, isTrue);
      expect(gpsRun.paceMinPerKm, closeTo(5.0, 0.001));

      final roundtrip = CardioSessionRecord.fromJson(gpsRun.toJson());
      expect(roundtrip.distanceSource, 'gps_measured');
      expect(roundtrip.routePoints.length, 2);
      expect(roundtrip.hasGpsRoute, isTrue);

      final manualBike = CardioSessionRecord.fromJson({
        'localId': 'c2',
        'activityType': 'Cycling',
        'title': 'Stationary Spin',
        'durationMinutes': 40,
        'distanceKm': 14.5,
        'source': 'manual',
      });
      expect(manualBike.distanceSource, 'manual');
      expect(manualBike.hasGpsRoute, isFalse);
      expect(manualBike.routePoints, isEmpty);
    });

    test('StepTrackerService.dateKeyFor formats YYYY-MM-DD deterministically',
        () {
      final dt = DateTime(2026, 3, 5, 23, 59);
      expect(StepTrackerService.dateKeyFor(dt), '2026-03-05');
    });
  });

  group('Strength set logs & TDEE fitness planner', () {
    test('ExerciseSetLog preserves setType and RPE fields', () {
      const setLog = ExerciseSetLog(
        reps: 8,
        weight: 100.0,
        restSeconds: 120,
        completed: true,
        setType: 'failure',
        rpe: 9.5,
      );

      final decoded = ExerciseSetLog.fromJson(setLog.toJson());
      expect(decoded.reps, 8);
      expect(decoded.weight, 100.0);
      expect(decoded.setType, 'failure');
      expect(decoded.rpe, 9.5);
    });

    test('AppState.calculateFitnessPlan returns valid BMR/TDEE/macros', () {
      final calc = AppState.calculateFitnessPlan(
        weightKg: 75,
        heightCm: 178,
        age: 26,
        gender: 'male',
        activityLevel: 'moderate',
        goal: 'bulk',
        trainingFrequency: 5,
      );

      expect(calc.bmr, greaterThan(1500));
      expect(calc.tdee, greaterThan(calc.bmr));
      expect(calc.targets.calories, greaterThan(calc.tdee));
      expect(calc.targets.protein, greaterThan(120));
    });
  });

  group(
      'Design System widgets & screen rendering (phone & tablet, dark & light)',
      () {
    testWidgets('renders core GrindX components cleanly across viewport sizes',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ListView(
              children: const [
                GrindSectionHeader(
                  title: 'Today Movement',
                  subtitle: 'Device sensor',
                ),
                GrindRadialGauge(
                  progress: 0.65,
                  center: Text('5,200'),
                ),
                GrindMetricTile(
                  icon: Icons.directions_walk_rounded,
                  accent: GrindColors.cyan,
                  label: 'Steps',
                  value: '5,200',
                  sublabel: 'Goal 8,000',
                ),
                GrindStatusBadge(
                  label: 'Hardware Live',
                  icon: Icons.sensors_rounded,
                  color: GrindColors.emerald,
                ),
                GrindEmptyState(
                  icon: Icons.fitness_center_rounded,
                  title: 'No workouts',
                  subtitle: 'Tap Start to begin',
                ),
                GrindErrorState(message: 'Network unavailable'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Today Movement'), findsOneWidget);
      expect(find.text('5,200'), findsNWidgets(2));
      expect(find.text('Hardware Live'), findsOneWidget);
      expect(find.text('No workouts'), findsOneWidget);
      expect(find.text('Network unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'HomeDashboardScreen, CardioStepsScreen, and AnalyticsProfileScreen render without overflow',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      for (final size in const [Size(390, 844), Size(1024, 768)]) {
        await tester.binding.setSurfaceSize(size);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: HomeDashboardScreen(
                  onNavigateTab: (_) {},
                  onOpenPlans: () {},
                  onOpenAnalytics: () {},
                  onOpenCardioSteps: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CardioStepsScreen(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('CARDIO & STEPS'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const AnalyticsProfileScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('16-WEEK ACTIVITY HEATMAP'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('16-WEEK ACTIVITY HEATMAP'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'WorkoutSessionScreen supports set types, RPE, plate calc, and clean disposal',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const WorkoutSessionScreen(
              initialExercise: ExerciseItem(
                id: 'ex-bench',
                name: 'Barbell Bench Press',
                muscleGroup: 'Chest',
                muscleKey: 'chest',
                sets: '3x8',
                type: 'Strength',
                difficulty: 'Intermediate',
                equipment: 'Barbell',
                videoUrl: '',
                formTips: [],
                commonMistakes: [],
                breathingTip: '',
                restPeriodTip: '',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Barbell Bench Press'), findsOneWidget);
      expect(find.text('AUTO'), findsOneWidget);
      expect(find.text('SET 1'), findsOneWidget);
      expect(find.text('RPE'), findsNWidgets(3));

      await tester.tap(find.text('SET 1'));
      await tester.pump();
      expect(find.text('W1'), findsOneWidget);

      await tester.tap(find.text('RPE').first);
      await tester.pump();
      expect(find.text('RPE 6.5'), findsOneWidget);

      await tester.tap(find.byTooltip('Plate calculator'));
      await tester.pumpAndSettle();
      expect(find.text('Barbell Plate Calculator'), findsOneWidget);
      expect(find.textContaining('Loaded Total: 60 kg'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets(
        'Library, Plans, Nutrition, Onboarding, Profile, Settings & Auth render cleanly on phone & tablet',
        (WidgetTester tester) async {
      final state = AppState();
      addTearDown(state.dispose);

      for (final size in const [Size(390, 844), Size(1024, 768)]) {
        await tester.binding.setSurfaceSize(size);
        for (final screen in const [
          LibraryScreen(),
          PlansSplitsScreen(),
          NutritionScreen(),
          OnboardingScreen(forceWizard: true),
          MyProfileScreen(),
          AppSettingsScreen(),
          AuthScreen(),
        ]) {
          await tester.pumpWidget(
            ChangeNotifierProvider<AppState>.value(
              value: state,
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                home: screen,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: 'Unexpected error on $screen at $size');
        }
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('FCM notification payload validation & deduplication', () {
    test('NotificationPayloadParser validates routes and rejects unsafe IDs',
        () {
      final workoutTarget = NotificationPayloadParser.parseDataMap({
        'type': 'workout_completed',
        'route': 'workout_details',
        'workoutId': '67a1234567890abcdef12345',
        'clientLocalId': 'w-local-1',
      });
      expect(workoutTarget, isNotNull);
      expect(
          workoutTarget!.destination, NotificationDestination.workoutDetails);
      expect(workoutTarget.workoutId, '67a1234567890abcdef12345');
      expect(workoutTarget.clientLocalId, 'w-local-1');

      final roundtrip = NotificationPayloadParser.parseJsonString(
          workoutTarget.toPayloadJson());
      expect(roundtrip?.destination, NotificationDestination.workoutDetails);

      // Unsafe path-like IDs are stripped while route stays valid
      final unsafeTarget = NotificationPayloadParser.parseDataMap({
        'route': 'achievements',
        'workoutId': '../secret/path',
      });
      expect(unsafeTarget?.destination, NotificationDestination.achievements);
      expect(unsafeTarget?.workoutId, isNull);

      // Completely unknown external routes are ignored cleanly
      expect(
        NotificationPayloadParser.parseDataMap({'route': 'https://evil.com'}),
        isNull,
      );
      expect(NotificationPayloadParser.parseJsonString('{bad-json'), isNull);
    });

    test('NotificationDeduplicator suppresses duplicate keys with bounded LRU',
        () {
      final dedup = NotificationDeduplicator(maxEntries: 2);
      expect(dedup.markIfUnseen('msg-1'), isTrue);
      expect(dedup.markIfUnseen('msg-1'), isFalse);
      expect(dedup.markIfUnseen('msg-2'), isTrue);
      expect(dedup.markIfUnseen('msg-3'), isTrue); // evicts msg-1
      expect(dedup.markIfUnseen('msg-1'), isTrue);
    });
  });
}

// Lays out every main screen at narrow widths and large text in both themes
// and fails on any overflow or layout error.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/activity_history_screen.dart';
import 'package:grindx_app/screens/analytics_profile_screen.dart';
import 'package:grindx_app/screens/cardio_steps_screen.dart';
import 'package:grindx_app/screens/chats_community_screen.dart';
import 'package:grindx_app/screens/explore_extras_screens.dart';
import 'package:grindx_app/screens/fitness_hub_screens.dart';
import 'package:grindx_app/screens/home_dashboard_screen.dart';
import 'package:grindx_app/screens/library_screen.dart';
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
import 'package:grindx_app/theme/app_theme.dart';
import 'package:provider/provider.dart';

class _S extends AppState {
  @override
  Future<void> loadCommunityPosts() async {}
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
          message: 'hii buddy, are you training legs today or taking a rest day?',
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

void main() {
  for (final dark in [false, true]) {
    testWidgets('chat conversation renders dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      final state = _S();
      final errors = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.toString().split('\n').take(8).join(' | '));
      await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.4)),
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
  final screens = <String, Widget Function()>{
    'home': () => HomeDashboardScreen(
        onNavigateTab: (_) {},
        onOpenPlans: () {},
        onOpenAnalytics: () {},
        onOpenCardioSteps: () {}),
    'nutrition': () => const NutritionScreen(),
    'chats': () => const ChatsCommunityScreen(),
    'profile': () => const MyProfileScreen(),
    'analytics': () => const AnalyticsProfileScreen(),
    'history': () => const ActivityHistoryScreen(),
    'reminders': () => const WorkoutRemindersScreen(fromOnboarding: true),
    'reminderSetup': () => const ReminderSetupScreen(),
    'onboarding': () => const OnboardingScreen(forceWizard: true),
    'library': () => const LibraryScreen(),
    'plans': () => const PlansSplitsScreen(),
    'workouts': () => const WorkoutsHistoryScreen(),
    'cardio': () => const CardioStepsScreen(),
    'achievements': () => const AchievementsScreen(),
    'streak': () => const StreakHistoryScreen(),
    'report': () => const ProgressReportScreen(),
    'legends': () => const LegendsScreen(),
    'insights': () => const TrainingVolumeScreen(),
    'bodyweight': () => const BodyWeightScreen(),
    'custom': () => const CustomExerciseScreen(),
    'export': () => const DataExportScreen(),
    'support': () => const ContactSupportScreen(),
    'calendar': () => const PlanWeekCalendarScreen(),
    'privacy': () => const PrivacyLegalScreen(),
    'orm': () => const OneRepMaxScreen(),
    'records': () => const RecordsScreen(),
    'strength': () => const StrengthTrendScreen(),
    'prefs': () => const TrainingPreferencesScreen(),
    'notifs': () => const TrainingNotificationsScreen(),
    'coach': () => const CoachReadinessScreen(),
    'session': () => const WorkoutSessionScreen(),
  };
  for (final (size, scale) in [
    (const Size(320, 568), 1.3),
    (const Size(360, 640), 1.0),
    (const Size(360, 740), 1.6),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('overflow sweep $size $scale dark=$dark', (tester) async {
        await tester.binding.setSurfaceSize(size);
        final state = _S();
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
        for (final entry in screens.entries) {
          errors.clear();
          await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: true),
                child: child!,
              ),
              home: Scaffold(body: entry.value()),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 50));
          // Scroll through the main list to lay out lazily built rows.
          final scrollables = find.byType(Scrollable);
          for (var i = 0; i < 6 && scrollables.evaluate().isNotEmpty; i++) {
            try {
              await tester.drag(scrollables.first, const Offset(0, -400),
                  warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 50));
            } catch (_) {}
          }
          failures.addAll(errors.toSet().map((e) => '${entry.key}: $e'));
        }
        FlutterError.onError = old;
        expect(failures, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}

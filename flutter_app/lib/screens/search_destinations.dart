import 'package:flutter/material.dart';

import 'activity_history_screen.dart';
import 'analytics_profile_screen.dart';
import 'body_weight_screen.dart';
import 'cardio_steps_screen.dart';
import 'chats_community_screen.dart';
import 'coach_readiness_screen.dart';
import 'custom_exercise_screen.dart';
import 'data_export_screen.dart';
import 'explore_extras_screens.dart';
import 'fitness_hub_screens.dart';
import 'library_screen.dart';
import 'main_shell.dart';
import 'my_profile_screen.dart';
import 'nutrition_screen.dart';
import 'onboarding_screen.dart';
import 'plan_week_calendar_screen.dart';
import 'plans_splits_screen.dart';
import 'privacy_legal_screen.dart';
import 'profile_settings_screen.dart';
import 'progress_tools_screens.dart';
import 'strength_trend_screen.dart';
import 'training_insights_screen.dart';
import 'training_settings_screens.dart';
import 'workout_reminders_screen.dart';
import 'workout_session_screen.dart';
import 'workouts_history_details_screen.dart';

typedef SearchDestination = ({
  String title,
  String keywords,
  Widget page,
  int? tab
});

const searchDestinations = <SearchDestination>[
  (
    title: 'Home',
    keywords: 'dashboard overview today quick start',
    page: MainShell(),
    tab: 0
  ),
  (
    title: 'Activity history',
    keywords: 'calendar date day week daily weekly reports logs tracking',
    page: ActivityHistoryScreen(),
    tab: null
  ),
  (
    title: 'Exercise library',
    keywords: 'moves equipment muscle technique catalog',
    page: LibraryScreen(),
    tab: 1
  ),
  (
    title: 'Create exercise',
    keywords: 'custom exercise add movement',
    page: CustomExerciseScreen(),
    tab: null
  ),
  (
    title: 'Workout session',
    keywords: 'start strength training workout timer sets reps lift',
    page: WorkoutSessionScreen(recoverDraft: true),
    tab: 2
  ),
  (
    title: 'Workouts and routines',
    keywords: 'plans splits routine workout program saved builder',
    page: PlansSplitsScreen(),
    tab: 7
  ),
  (
    title: 'Weekly training schedule',
    keywords: 'plan calendar day upcoming routine split',
    page: PlanWeekCalendarScreen(),
    tab: null
  ),
  (
    title: 'Workout history',
    keywords: 'completed strength workout sessions logs training',
    page: WorkoutsHistoryScreen(),
    tab: null
  ),
  (
    title: 'Nutrition',
    keywords:
        'food meals calories macros protein carbohydrates fat water hydration templates',
    page: NutritionScreen(),
    tab: 3
  ),
  (
    title: 'Cardio & steps',
    keywords: 'walk running ride hike GPS distance speed map step count record',
    page: CardioStepsScreen(),
    tab: null
  ),
  (
    title: 'Progress',
    keywords: 'analytics stats performance charts trends body metrics',
    page: AnalyticsProfileScreen(),
    tab: 5
  ),
  (
    title: 'Progress report',
    keywords: 'weekly monthly daily performance summary training report',
    page: ProgressReportScreen(),
    tab: null
  ),
  (
    title: 'Strength trends',
    keywords: 'strength lifts chart historical progress weight',
    page: StrengthTrendScreen(),
    tab: null
  ),
  (
    title: 'Muscle focus and load map',
    keywords: 'body diagram muscle volume per muscle trained areas',
    page: TrainingVolumeScreen(),
    tab: null
  ),
  (
    title: 'Training volume',
    keywords: 'sets muscle groups workload',
    page: TrainingVolumeScreen(showMap: false),
    tab: null
  ),
  (
    title: 'Body weight',
    keywords: 'body composition scale weigh in body fat measurements',
    page: BodyWeightScreen(),
    tab: null
  ),
  (
    title: 'Personal records',
    keywords: 'PRs best records lifts achievements',
    page: RecordsScreen(),
    tab: null
  ),
  (
    title: '1RM calculator',
    keywords: 'one rep max estimate weight',
    page: OneRepMaxScreen(),
    tab: null
  ),
  (
    title: 'Coach readiness',
    keywords: 'recovery recommended workout today suggestions weight',
    page: CoachReadinessScreen(),
    tab: null
  ),
  (
    title: 'Achievements',
    keywords: 'milestones awards badges unlocked PR',
    page: AchievementsScreen(),
    tab: null
  ),
  (
    title: 'Training streak',
    keywords: 'streak history check in consistency',
    page: StreakHistoryScreen(),
    tab: null
  ),
  (
    title: 'Legends & pros',
    keywords: 'champions athletes classic bodybuilding inspiration',
    page: LegendsScreen(),
    tab: null
  ),
  (
    title: 'Chats & community',
    keywords: 'forum posts feed channels friends messages publish chat',
    page: ChatsCommunityScreen(),
    tab: 4
  ),
  (
    title: 'Users',
    keywords: 'athlete directory friend private direct message send share',
    page: Scaffold(body: SafeArea(child: ChatUsersList())),
    tab: null
  ),
  (
    title: 'Profile',
    keywords: 'account photo personal details edit avatar',
    page: MyProfileScreen(),
    tab: 6
  ),
  (
    title: 'Settings',
    keywords: 'preferences theme light dark units account',
    page: AppSettingsScreen(),
    tab: null
  ),
  (
    title: 'Training preferences',
    keywords: 'settings units weight training experience goals',
    page: TrainingPreferencesScreen(),
    tab: null
  ),
  (
    title: 'Training notifications',
    keywords: 'alerts messages preferences push',
    page: TrainingNotificationsScreen(),
    tab: null
  ),
  (
    title: 'Workout reminders',
    keywords: 'schedule alarm rest timer notifications reminder',
    page: WorkoutRemindersScreen(),
    tab: null
  ),
  (
    title: 'Fitness setup',
    keywords: 'onboarding fitness goals personal training experience',
    page: OnboardingScreen(),
    tab: null
  ),
  (
    title: 'Data export',
    keywords: 'backup export download CSV records',
    page: DataExportScreen(),
    tab: null
  ),
  (
    title: 'Privacy & legal',
    keywords: 'privacy account deletion community guidelines terms consent',
    page: PrivacyLegalScreen(),
    tab: null
  ),
  (
    title: 'Contact support',
    keywords: 'help FAQ feedback troubleshooting',
    page: ContactSupportScreen(),
    tab: null
  ),
];

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/fcm_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'analytics_profile_screen.dart';
import 'auth_screen.dart';
import 'cardio_steps_screen.dart';
import 'chats_community_screen.dart';
import 'explore_extras_screens.dart';
import 'fitness_hub_screens.dart';
import 'home_dashboard_screen.dart';
import 'library_screen.dart';
import 'my_profile_screen.dart';
import 'nutrition_screen.dart';
import 'onboarding_screen.dart';
import 'plans_splits_screen.dart';
import 'profile_settings_screen.dart';
import 'workouts_history_details_screen.dart';
import 'workout_session_screen.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;

  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _currentIndex;
  String? _checkedOnboardingForUserId;
  bool _routingNotification = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 7);
  }

  void _maybeAutoLaunchOnboarding(AppState state) {
    final user = state.currentUser;
    if (user == null) {
      _checkedOnboardingForUserId = null;
      return;
    }
    if (user.onboardingCompleted) {
      _checkedOnboardingForUserId = user.id;
      return;
    }
    if (_checkedOnboardingForUserId == user.id) return;
    _checkedOnboardingForUserId = user.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const OnboardingScreen(offerReminders: true),
        ),
      );
    });
  }

  void _maybeHandlePendingNotificationRoute(AppState state) {
    final pending = state.pendingNotificationRoute;
    if (pending == null || _routingNotification || !state.isLoggedIn) return;
    _routingNotification = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _routingNotification = false;
      if (!mounted || !state.isLoggedIn) return;
      final target = state.consumePendingNotificationRoute();
      if (target == null) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
      switch (target.destination) {
        case NotificationDestination.workoutDetails:
          WorkoutSessionRecord? match;
          for (final w in state.workouts) {
            if ((target.workoutId != null && w.remoteId == target.workoutId) ||
                (target.clientLocalId != null &&
                    w.localId == target.clientLocalId) ||
                (target.workoutId != null && w.localId == target.workoutId)) {
              match = w;
              break;
            }
          }
          if (match != null) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    WorkoutDetailsScreen(workoutLocalId: match!.localId),
              ),
            );
          } else {
            _openWorkoutsHistory();
          }
          break;
        case NotificationDestination.achievements:
          _openAchievements();
          break;
        case NotificationDestination.streakLogs:
          _openStreakLogs();
          break;
        case NotificationDestination.cardio:
          _openCardioSteps();
          break;
        case NotificationDestination.nutrition:
          _navigateToTab(3);
          break;
        case NotificationDestination.chats:
          _navigateToTab(4);
          break;
        case NotificationDestination.home:
          _navigateToTab(0);
          break;
      }
    });
  }

  void _navigateToTab(int tabIndex) {
    final clamped = tabIndex.clamp(0, 7);
    if (_currentIndex == clamped) return;
    setState(() => _currentIndex = clamped);
  }

  void _openPlans({int initialTab = 0, bool openCreateOnStart = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlansSplitsScreen(
          initialTab: initialTab,
          openCreateOnStart: openCreateOnStart,
        ),
      ),
    );
  }

  void _openAnalytics() => _navigateToTab(5);

  void _openCardioSteps() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CardioStepsScreen()),
    );
  }

  void _openMyProfile() => _navigateToTab(6);

  void _openStreakLogs() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StreakHistoryScreen()),
    );
  }

  void _openChamps() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const LegendsScreen()),
    );
  }

  void _openOnboarding() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
    );
  }

  void _openWorkoutsHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WorkoutsHistoryScreen()),
    );
  }

  void _openAchievements() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AchievementsScreen()),
    );
  }

  void _openProgressReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProgressReportScreen()),
    );
  }

  void _openSupport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ContactSupportScreen()),
    );
  }

  void _openGlobalSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (navCtx) => GlobalSearchScreen(
          onSelectExercise: (ex) {
            Navigator.of(navCtx).push(
              MaterialPageRoute<void>(
                  builder: (_) => ExerciseDetailScreen(exercise: ex)),
            );
          },
          onSelectWorkout: (w) {
            Navigator.of(navCtx).push(
              MaterialPageRoute<void>(
                builder: (_) => WorkoutDetailsScreen(workoutLocalId: w.localId),
              ),
            );
          },
          onOpenPlans: () {
            Navigator.of(navCtx).push(
              MaterialPageRoute<void>(
                  builder: (_) => const PlansSplitsScreen()),
            );
          },
          onOpenNutrition: () {
            Navigator.of(navCtx).pop();
            _navigateToTab(3);
          },
          onOpenLegends: () {
            Navigator.of(navCtx).push(
              MaterialPageRoute<void>(builder: (_) => const LegendsScreen()),
            );
          },
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (navCtx) => AppSettingsScreen(
          onOpenOnboarding: () {
            Navigator.of(navCtx).push(
              MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (!state.isLoggedIn) {
      _checkedOnboardingForUserId = null;
      return AuthScreen(
        onAuthenticated: () {
          if (mounted) {
            setState(() => _currentIndex = 0);
          }
        },
      );
    }

    _maybeAutoLaunchOnboarding(state);
    _maybeHandlePendingNotificationRoute(state);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = GrindColors.borderOf(context);
    final isTabletRail = GrindLayout.isWideTablet(context);
    void openMenu() => _scaffoldKey.currentState?.openEndDrawer();

    final bodyStack = IndexedStack(
      index: _currentIndex,
      children: [
        HomeDashboardScreen(
          onNavigateTab: _navigateToTab,
          onOpenPlans: () => _openPlans(initialTab: 0),
          onOpenAnalytics: _openAnalytics,
          onOpenCardioSteps: _openCardioSteps,
        ),
        const LibraryScreen(),
        const WorkoutSessionScreen(recoverDraft: true),
        const NutritionScreen(),
        const ChatsCommunityScreen(),
        const AnalyticsProfileScreen(),
        MyProfileScreen(onOpenMenu: openMenu),
        PlansSplitsScreen(
          onOpenWorkout: () => _navigateToTab(2),
          onOpenExercises: () => _navigateToTab(1),
          onOpenMenu: openMenu,
        ),
      ],
    );

    const tabs = [0, 7, 5, 3, 6];
    const labels = ['Home', 'Workouts', 'Progress', 'Nutrition', 'Profile'];
    const icons = [
      Icons.home_outlined,
      Icons.fitness_center_rounded,
      Icons.bar_chart_rounded,
      Icons.restaurant_rounded,
      Icons.person_outline_rounded,
    ];
    const selectedIcons = [
      Icons.home_rounded,
      Icons.fitness_center_rounded,
      Icons.bar_chart_rounded,
      Icons.restaurant_rounded,
      Icons.person_rounded,
    ];
    final tab = switch (_currentIndex) {
      1 || 2 || 7 => 1,
      5 => 2,
      3 => 3,
      6 => 4,
      _ => 0,
    };
    final hasOwnHeader = _currentIndex == 6 || _currentIndex == 7;

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        endDrawer: GrindSideMenuDrawer(
          currentTabIndex: _currentIndex,
          onNavigateTab: _navigateToTab,
          onOpenCardioSteps: _openCardioSteps,
          onOpenMyPlans: () => _openPlans(initialTab: 0),
          onOpenPlanBuilder: () =>
              _openPlans(initialTab: 0, openCreateOnStart: true),
          onOpenSplits: () => _openPlans(initialTab: 1),
          onOpenAnalytics: _openAnalytics,
          onOpenStreakLogs: _openStreakLogs,
          onOpenChamps: _openChamps,
          onOpenOnboarding: _openOnboarding,
          onOpenWorkoutsHistory: _openWorkoutsHistory,
          onOpenAchievements: _openAchievements,
          onOpenProgressReport: _openProgressReport,
          onOpenSupport: _openSupport,
          onOpenProfile: _openMyProfile,
          onOpenSettings: _openSettings,
          onLogout: () => state.logout(),
        ),
        appBar: hasOwnHeader
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                title: _currentIndex == 0
                    ? const GrindBrandLogo(height: 24, maxWidth: 106)
                    : null,
                toolbarHeight: _currentIndex == 0 ? 56 : 48,
                actions: [
                  IconButton(
                    onPressed: _openGlobalSearch,
                    tooltip: 'Search',
                    icon: const Icon(Icons.search_rounded),
                  ),
                  IconButton(
                    onPressed: state.toggleTheme,
                    tooltip:
                        isDark ? 'Switch to light mode' : 'Switch to dark mode',
                    icon: Icon(isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined),
                  ),
                  IconButton(
                    onPressed: openMenu,
                    tooltip: 'More',
                    icon: Badge(
                      isLabelVisible: state.totalUnreadChatCount > 0 ||
                          state.pendingSyncCount > 0,
                      smallSize: 7,
                      backgroundColor: GrindColors.red,
                      child: const Icon(Icons.more_horiz_rounded),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
        body: isTabletRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: tab,
                    onDestinationSelected: (index) =>
                        _navigateToTab(tabs[index]),
                    backgroundColor: GrindColors.surfaceOf(context),
                    indicatorColor: GrindColors.cardElevatedOf(context),
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (var index = 0; index < labels.length; index++)
                        NavigationRailDestination(
                          icon: Icon(icons[index]),
                          selectedIcon: Icon(selectedIcons[index]),
                          label: Text(labels[index]),
                        ),
                    ],
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: borderColor),
                  Expanded(child: bodyStack),
                ],
              )
            : bodyStack,
        bottomNavigationBar: isTabletRail
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(GrindRadii.pill),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? .32 : .11),
                        blurRadius: 24,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(GrindRadii.pill),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(GrindRadii.pill),
                          border: Border.all(color: borderColor),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? const [Color(0xEF292622), Color(0xF6191716)]
                                : const [Color(0xFCFFFFFF), Color(0xF2EFEBE7)],
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Row(
                            children: [
                              for (var index = 0;
                                  index < labels.length;
                                  index++)
                                Expanded(
                                  child: _PillNavItem(
                                    label: labels[index],
                                    icon: tab == index
                                        ? selectedIcons[index]
                                        : icons[index],
                                    selected: tab == index,
                                    onTap: () => _navigateToTab(tabs[index]),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _PillNavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _PillNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = GrindColors.textOf(context);
    final muted = GrindColors.mutedOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(GrindRadii.pill),
            child: AnimatedContainer(
              duration: GrindLayout.motionDuration(
                  context, const Duration(milliseconds: 220)),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: selected
                    ? (isDark
                        ? GrindColors.darkCardElevated
                        : GrindColors.lightCard)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(GrindRadii.pill),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: 21,
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : muted),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? text : muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

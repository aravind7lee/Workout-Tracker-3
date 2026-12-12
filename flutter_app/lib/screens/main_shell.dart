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
    _currentIndex = widget.initialIndex.clamp(0, 4);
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
        MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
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
    final clamped = tabIndex.clamp(0, 4);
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

  void _openAnalytics() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AnalyticsProfileScreen()),
    );
  }

  void _openCardioSteps() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CardioStepsScreen()),
    );
  }

  void _openMyProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MyProfileScreen()),
    );
  }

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

  ({Color color, String tooltip}) _connectionIndicator(AppState state) {
    if (!state.isCloudUser || !state.isOnline) {
      return (
        color: GrindColors.amber,
        tooltip: state.isCloudUser
            ? 'Offline Mode — Changes queued locally (${state.pendingSyncCount} pending)'
            : 'Offline Gym Guest Mode',
      );
    }
    if (state.socketConnected) {
      return (
        color: GrindColors.emerald,
        tooltip: 'Live Sync & Real-Time Socket Connected',
      );
    }
    return (
      color: GrindColors.blue,
      tooltip: state.isSyncing
          ? 'Syncing with Cloud...'
          : 'Cloud Online (Socket Reconnecting)',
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

    final isDark = state.isDark;
    final borderColor = GrindColors.borderOf(context);
    final indicator = _connectionIndicator(state);
    final userName = state.currentUser?.name ?? 'Athlete';
    final isTabletRail = GrindLayout.isWideTablet(context);
    final unreadChats = state.totalUnreadChatCount;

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
        const WorkoutSessionScreen(),
        const NutritionScreen(),
        const ChatsCommunityScreen(),
      ],
    );

    Widget chatIcon({required bool selected}) {
      final base = Icon(selected ? Icons.forum_rounded : Icons.forum_outlined);
      if (unreadChats <= 0) return base;
      return Badge(
        backgroundColor: GrindColors.red,
        label: Text(
          unreadChats > 9 ? '9+' : '$unreadChats',
          style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
        ),
        child: base,
      );
    }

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
        appBar: AppBar(
          titleSpacing: 14,
          backgroundColor: isDark ? GrindColors.darkBg : GrindColors.lightSurface,
          automaticallyImplyLeading: false,
          title: Semantics(
            button: true,
            label: 'GRIND-X Home, ${indicator.tooltip}',
            child: InkWell(
              onTap: () => _navigateToTab(0),
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const GrindBrandLogo(height: 27, maxWidth: 112),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: indicator.tooltip,
                        child: ExcludeSemantics(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: indicator.color.withValues(alpha: isDark ? 0.14 : 0.10),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: indicator.color.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: indicator.color,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: indicator.color.withValues(alpha: 0.65),
                                        blurRadius: 6,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                                if (state.pendingSyncCount > 0) ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    '${state.pendingSyncCount}',
                                    style: TextStyle(
                                      color: GrindColors.amberTextOf(context),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: borderColor),
          ),
          actions: [
            IconButton(
              onPressed: _openGlobalSearch,
              tooltip: 'Global Search',
              icon: const Icon(Icons.search_rounded),
            ),
            IconButton(
              onPressed: state.toggleTheme,
              tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_outlined,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Account Menu',
              offset: const Offset(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: borderColor),
              ),
              onSelected: (value) {
                switch (value) {
                  case 'profile':
                    _openMyProfile();
                    break;
                  case 'settings':
                    _openSettings();
                    break;
                  case 'logout':
                    state.logout();
                    break;
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SIGNED IN AS',
                        style: TextStyle(
                          color: GrindColors.red,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'profile',
                  child: Row(
                    children: [
                      Icon(Icons.account_circle_outlined, size: 19),
                      SizedBox(width: 10),
                      Text('MY PROFILE',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    children: [
                      Icon(Icons.settings_outlined, size: 19),
                      SizedBox(width: 10),
                      Text('SETTINGS',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded,
                          size: 19, color: GrindColors.red),
                      SizedBox(width: 10),
                      Text(
                        'LOGOUT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: GrindColors.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              child: Semantics(
                button: true,
                label: 'Account menu for $userName',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      child: GrindUserAvatar(
                        user: state.currentUser,
                        radius: 17,
                        showOnlineDot: state.isCloudUser && state.isOnline,
                        isOnlineDot: state.isOnline,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
              tooltip: 'Open Menu Sidebar',
              icon: const Icon(Icons.menu_rounded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: isTabletRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _currentIndex,
                    onDestinationSelected: _navigateToTab,
                    backgroundColor: GrindColors.surfaceOf(context),
                    indicatorColor: GrindColors.red.withValues(alpha: 0.16),
                    labelType: NavigationRailLabelType.all,
                    selectedIconTheme:
                        const IconThemeData(color: GrindColors.redBright),
                    destinations: [
                      const NavigationRailDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home_rounded),
                        label: Text('Home'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.menu_book_outlined),
                        selectedIcon: Icon(Icons.menu_book_rounded),
                        label: Text('Library'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.fitness_center_outlined),
                        selectedIcon: Icon(Icons.fitness_center_rounded),
                        label: Text('Workout'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.restaurant_outlined),
                        selectedIcon: Icon(Icons.restaurant_rounded),
                        label: Text('Nutrition'),
                      ),
                      NavigationRailDestination(
                        icon: chatIcon(selected: false),
                        selectedIcon: chatIcon(selected: true),
                        label: const Text('Chats'),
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
            : Container(
                decoration: BoxDecoration(
                  color: isDark ? GrindColors.darkBg : GrindColors.lightSurface,
                  border: Border(top: BorderSide(color: borderColor, width: 1)),
                ),
                child: NavigationBar(
                  backgroundColor: isDark ? GrindColors.darkBg : GrindColors.lightSurface,
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _navigateToTab,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Home',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book_rounded),
                      label: 'Library',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.fitness_center_outlined),
                      selectedIcon: Icon(Icons.fitness_center_rounded),
                      label: 'Workout',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.restaurant_outlined),
                      selectedIcon: Icon(Icons.restaurant_rounded),
                      label: 'Nutrition',
                    ),
                    NavigationDestination(
                      icon: chatIcon(selected: false),
                      selectedIcon: chatIcon(selected: true),
                      label: 'Chats',
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

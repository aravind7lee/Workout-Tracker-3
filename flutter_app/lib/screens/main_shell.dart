import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/fcm_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'activity_history_screen.dart';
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
  // One setup flow at a time, across shell rebuilds and remounts.
  static bool _onboardingOpen = false;
  // The workout tab restores an interrupted session, so build it up front.
  final Set<int> _visitedTabs = {2};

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
    if (_checkedOnboardingForUserId == user.id || _onboardingOpen) return;
    _checkedOnboardingForUserId = user.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          _onboardingOpen ||
          context.read<AppState>().currentUser?.onboardingCompleted == true) {
        return;
      }
      _onboardingOpen = true;
      try {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const OnboardingScreen(offerReminders: true),
          ),
        );
      } finally {
        _onboardingOpen = false;
      }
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
          onNavigateTab: _navigateToTab,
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
    // Select only what the shell renders; tabs listen for themselves.
    final state = context.read<AppState>();
    final loggedIn = context.select<AppState, bool>((s) => s.isLoggedIn);
    context.select<AppState, (String?, bool)>((s) =>
        (s.currentUser?.id, s.currentUser?.onboardingCompleted ?? false));
    context.select<AppState, Object?>((s) => s.pendingNotificationRoute);
    final menuBadge = context.select<AppState, bool>(
        (s) => s.totalUnreadChatCount > 0 || s.pendingSyncCount > 0);

    if (!loggedIn) {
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

    _visitedTabs.add(_currentIndex);
    Widget tabAt(int index) => switch (index) {
          0 => HomeDashboardScreen(
              onNavigateTab: _navigateToTab,
              onOpenPlans: () => _openPlans(initialTab: 0),
              onOpenAnalytics: _openAnalytics,
              onOpenCardioSteps: _openCardioSteps,
            ),
          1 => const LibraryScreen(),
          2 => const WorkoutSessionScreen(recoverDraft: true),
          3 => const NutritionScreen(),
          4 => const ChatsCommunityScreen(),
          5 => const AnalyticsProfileScreen(),
          6 => MyProfileScreen(
              onOpenMenu: openMenu, onOpenSearch: _openGlobalSearch),
          _ => PlansSplitsScreen(
              onOpenWorkout: () => _navigateToTab(2),
              onOpenExercises: () => _navigateToTab(1),
              onOpenSearch: _openGlobalSearch,
              onOpenMenu: openMenu,
            ),
        };
    // Tabs are built the first time they are opened and kept afterwards.
    // Hidden tabs stop animating and skip state updates until shown again.
    final bodyStack = IndexedStack(
      index: _currentIndex,
      children: [
        for (var index = 0; index < 8; index++)
          _visitedTabs.contains(index)
              ? _TabGate(active: index == _currentIndex, child: tabAt(index))
              : const SizedBox.shrink(),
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
        // Scaffold exposes the measured overlay height as bottom MediaQuery
        // padding so scroll views can bring their last item above the bar.
        extendBody: true,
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
          onOpenActivityHistory: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
                builder: (_) => const ActivityHistoryScreen()),
          ),
          onLogout: () => state.logout(),
        ),
        appBar: hasOwnHeader
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                title: const GrindBrandLogo(height: 24, maxWidth: 106),
                toolbarHeight: _currentIndex == 0 ? 56 : 48,
                actions: [
                  IconButton(
                    onPressed: _openGlobalSearch,
                    tooltip: 'Search',
                    icon: const Icon(Icons.search_rounded),
                  ),
                  const HistoryCalendarButton(),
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
                      isLabelVisible: menuBadge,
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
        bottomNavigationBar:
            isTabletRail || MediaQuery.viewInsetsOf(context).bottom > 0
                ? null
                : _FloatingNavBar(
                    labels: labels,
                    icons: icons,
                    selectedIcons: selectedIcons,
                    selected: tab,
                    onSelect: (index) => _navigateToTab(tabs[index]),
                  ),
      ),
    );
  }
}

/// Re-provides [AppState] to one tab, forwarding change notifications only
/// while the tab is visible. A hidden tab catches up once when shown again.
class _TabGate extends StatefulWidget {
  const _TabGate({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_TabGate> createState() => _TabGateState();
}

class _Gate extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _TabGateState extends State<_TabGate> {
  final _gate = _Gate();
  AppState? _source;
  bool _dirty = false;
  bool _visible = false;

  void _onSource() {
    if (_visible) {
      _gate.ping();
    } else {
      _dirty = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = context.read<AppState>();
    if (identical(source, _source)) return;
    _source?.removeListener(_onSource);
    _source = source..addListener(_onSource);
  }

  @override
  void dispose() {
    _source?.removeListener(_onSource);
    _gate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Also pause while another screen is pushed on top of the shell.
    final visible = widget.active && (ModalRoute.isCurrentOf(context) ?? true);
    if (visible != _visible) {
      _visible = visible;
      if (visible && _dirty) {
        _dirty = false;
        _gate.ping();
      }
    }
    return InheritedProvider<AppState>.value(
      value: _source!,
      startListening: (element, _) {
        _gate.addListener(element.markNeedsNotifyDependents);
        return () => _gate.removeListener(element.markNeedsNotifyDependents);
      },
      child: TickerMode(
        enabled: visible,
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// Floating glass pill. The middle destination sits raised above the bar.
class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.labels,
    required this.icons,
    required this.selectedIcons,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final List<IconData> icons;
  final List<IconData> selectedIcons;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final center = labels.length ~/ 2;
    final barHeight = 62.0 +
        (MediaQuery.textScalerOf(context).scale(11) - 11).clamp(0.0, 24.0);
    const lift = 12.0;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              height: barHeight + lift,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    top: lift,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(GrindRadii.pill),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? .45 : .14),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      // A near-opaque glass tint instead of a live blur:
                      // blurring the list behind the bar on every scroll frame
                      // is the most expensive thing on low-end GPUs.
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(GrindRadii.pill),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: .10)
                                : GrindColors.lightBorder.withValues(alpha: .85),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? const [Color(0xF7232121), Color(0xFA141312)]
                                : const [Color(0xFAFFFFFF), Color(0xF7F3F0EC)],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Row(
                      children: [
                        for (var index = 0; index < labels.length; index++)
                          Expanded(
                            child: index == center
                                ? Align(
                                    alignment: Alignment.topCenter,
                                    child: _CenterNavButton(
                                      label: labels[index],
                                      icon: selectedIcons[index],
                                      selected: selected == index,
                                      onTap: () => onSelect(index),
                                    ),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.only(top: lift),
                                    child: _PillNavItem(
                                      label: labels[index],
                                      icon: selected == index
                                          ? selectedIcons[index]
                                          : icons[index],
                                      selected: selected == index,
                                      onTap: () => onSelect(index),
                                    ),
                                  ),
                          ),
                      ],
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

class _CenterNavButton extends StatelessWidget {
  const _CenterNavButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration =
        GrindLayout.motionDuration(context, const Duration(milliseconds: 200));
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: GrindColors.bgOf(context), width: 3),
            boxShadow: [
              BoxShadow(
                color: GrindColors.red.withValues(alpha: selected ? .38 : .24),
                blurRadius: selected ? 16 : 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: GrindColors.ember,
              ),
              child: InkWell(
                onTap: onTap,
                customBorder: const CircleBorder(),
                child:
                    Icon(icon, color: Colors.white, size: selected ? 26 : 24),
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
    final muted = GrindColors.mutedOf(context);
    final active = GrindColors.redTextOf(context);
    final duration =
        GrindLayout.motionDuration(context, const Duration(milliseconds: 200));
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: onTap,
            radius: 30,
            highlightShape: BoxShape.circle,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  scale: selected ? 1.12 : 1,
                  child: Icon(icon, size: 21, color: selected ? active : muted),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? GrindColors.textOf(context) : muted,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedContainer(
                  duration: duration,
                  width: selected ? 4 : 0,
                  height: 4,
                  decoration: BoxDecoration(
                    color: active,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

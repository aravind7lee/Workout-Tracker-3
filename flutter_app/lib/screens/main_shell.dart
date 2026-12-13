import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/fcm_service.dart';
import '../services/workout_platform.dart';
import '../state/app_state.dart';
import '../state/live_workout.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/glass.dart';
import 'activity_history_screen.dart';
import 'analytics_profile_screen.dart';
import 'auth_screen.dart';
import 'body_fat_guide_screen.dart';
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

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _currentIndex;
  String? _checkedOnboardingForUserId;
  bool _routingNotification = false;
  // One setup flow at a time, across shell rebuilds and remounts.
  static bool _onboardingOpen = false;
  // The workout tab restores an interrupted session, so build it up front.
  final Set<int> _visitedTabs = {2};

  int _workoutLaunch = 0;
  WorkoutPlanRecord? _launchPlan;
  bool _takingLaunch = false;

  Future<void> _takeWorkoutLaunch() async {
    if (!mounted || _takingLaunch || !WorkoutPlatform.supported) return;
    final state = context.read<AppState>();
    if (!state.isLoggedIn || !state.initialized) return;
    final owner = state.currentUser?.id;
    _takingLaunch = true;
    try {
      final action = await WorkoutPlatform.invoke<String>('takeWorkoutLaunch');
      if (!mounted || action == null || !state.isLoggedIn) return;
      final draft = await state.loadStrengthDraft();
      final plan =
          action == 'start' && draft == null && state.liveWorkout.value == null
              ? await state.workoutPlanForDay(DateTime.now().weekday)
              : null;
      if (!mounted || !state.isLoggedIn || state.currentUser?.id != owner) {
        return;
      }
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() {
        _launchPlan = plan;
        _workoutLaunch++;
        _currentIndex = 2;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(GrindMessage(
          content: const Text('Could not open the scheduled workout.'),
        ));
      }
    } finally {
      _takingLaunch = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 7);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeWorkoutLaunch());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_takeWorkoutLaunch());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
          2 => WorkoutSessionScreen(
              recoverDraft: true,
              active: _currentIndex == 2,
              launchRequest: _workoutLaunch,
              launchPlan: _launchPlan,
            ),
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
        extendBodyBehindAppBar: _currentIndex == 0 || _currentIndex == 3,
        endDrawer: GrindSideMenuDrawer(
          currentTabIndex: _currentIndex,
          onNavigateTab: _navigateToTab,
          onOpenCardioSteps: _openCardioSteps,
          onOpenBodyFatGuide: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const BodyFatGuideScreen()),
          ),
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
                backgroundColor: Colors.transparent,
                forceMaterialTransparency: true,
                flexibleSpace: const GlassHeader(),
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
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: GlassBar(
                        rail: true,
                        child: NavigationRail(
                          selectedIndex: tab,
                          onDestinationSelected: (index) =>
                              _navigateToTab(tabs[index]),
                          backgroundColor: Colors.transparent,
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
                        )),
                  ),
                  Expanded(child: bodyStack),
                ],
              )
            : bodyStack,
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_currentIndex != 2)
                    ValueListenableBuilder<LiveWorkoutSnapshot?>(
                      valueListenable: state.liveWorkout,
                      builder: (context, workout, _) => workout == null
                          ? const SizedBox.shrink()
                          : _LiveWorkoutBar(
                              workout: workout,
                              onTap: () => _navigateToTab(2),
                            ),
                    ),
                  if (!isTabletRail)
                    _FloatingNavBar(
                      labels: labels,
                      icons: icons,
                      selectedIcons: selectedIcons,
                      selected: tab,
                      onSelect: (index) => _navigateToTab(tabs[index]),
                    ),
                ],
              ),
      ),
    );
  }
}

class _LiveWorkoutBar extends StatefulWidget {
  const _LiveWorkoutBar({required this.workout, required this.onTap});

  final LiveWorkoutSnapshot workout;
  final VoidCallback onTap;

  @override
  State<_LiveWorkoutBar> createState() => _LiveWorkoutBarState();
}

class _LiveWorkoutBarState extends State<_LiveWorkoutBar> {
  Timer? _ticker;

  void _updateTicker() {
    _ticker?.cancel();
    if (widget.workout.remainingAt(DateTime.now()) == 0) return;
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      setState(() {});
      if (widget.workout.remainingAt(DateTime.now()) == 0) timer.cancel();
    });
  }

  @override
  void initState() {
    super.initState();
    _updateTicker();
  }

  @override
  void didUpdateWidget(covariant _LiveWorkoutBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workout.restDeadline != widget.workout.restDeadline) {
      _updateTicker();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workout = widget.workout;
    final remaining = workout.remainingAt(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: GlassSurface(
          radius: 20,
          floating: true,
          child: ListTile(
            onTap: widget.onTap,
            leading: const Icon(Icons.fitness_center_rounded),
            title: Text(workout.exercise ?? 'Workout in progress',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text([
              if (workout.setNumber != null) 'Set ${workout.setNumber}',
              if (remaining > 0)
                'Rest ${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}'
              else if (workout.paused)
                'Paused'
              else
                'Return to workout',
            ].join(' · ')),
            trailing: const Icon(Icons.chevron_right_rounded),
          ),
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
      child: TweenAnimationBuilder<double>(
        duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
            ? Duration.zero
            : const Duration(milliseconds: 190),
        tween: Tween(begin: .78, end: widget.active ? 1 : .78),
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: TickerMode(
          enabled: visible,
          child: RepaintBoundary(child: widget.child),
        ),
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
    const rise = 16.0;
    final barHeight = 62.0 +
        (MediaQuery.textScalerOf(context).scale(11) - 11).clamp(0.0, 20.0);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SizedBox(
            height: barHeight + rise,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: const GlassBar(child: SizedBox.expand()),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(children: [
                    for (var index = 0; index < labels.length; index++)
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: SizedBox(
                            width: double.infinity,
                            height: index == 2 ? barHeight + rise : barHeight,
                            child: _PillNavItem(
                              label: labels[index],
                              icon: selected == index
                                  ? selectedIcons[index]
                                  : icons[index],
                              selected: selected == index,
                              centerpiece: index == 2,
                              onTap: () => onSelect(index),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavItem extends StatefulWidget {
  const _PillNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.centerpiece = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool centerpiece;

  @override
  State<_PillNavItem> createState() => _PillNavItemState();
}

class _PillNavItemState extends State<_PillNavItem> {
  bool _showFocus = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected
        ? GrindColors.textOf(context)
        : GrindColors.mutedOf(context);
    final accent = GrindColors.redTextOf(context);
    final dot = SizedBox.square(
      dimension: 4,
      child: widget.selected
          ? DecoratedBox(
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            )
          : null,
    );
    return Semantics(
      selected: widget.selected,
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onFocusChange: (focused) => setState(() {
              _showFocus = focused &&
                  FocusManager.instance.highlightMode ==
                      FocusHighlightMode.traditional;
            }),
            customBorder: const StadiumBorder(),
            splashFactory: NoSplash.splashFactory,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            child: LayoutBuilder(builder: (context, constraints) {
              final diameter = constraints.maxWidth.clamp(44.0, 64.0);
              return Column(
                mainAxisAlignment: widget.centerpiece
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (widget.centerpiece) ...[
                    Tooltip(
                      message: widget.label,
                      excludeFromSemantics: true,
                      child: _ProgressMedallion(
                          diameter: diameter, focused: _showFocus),
                    ),
                    const SizedBox(height: 3),
                  ] else ...[
                    SizedBox(
                      height: 27,
                      child: Icon(widget.icon,
                          size: 21, color: widget.selected ? accent : color),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          style: TextStyle(
                            fontSize: 11,
                            color: color,
                            decoration:
                                _showFocus ? TextDecoration.underline : null,
                            fontWeight: widget.selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  dot,
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _ProgressMedallion extends StatelessWidget {
  const _ProgressMedallion({required this.diameter, required this.focused});

  final double diameter;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final solid = GlassSurface.opaqueOf(context);
    return SizedBox.square(
      dimension: diameter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GrindColors.red,
          gradient: solid
              ? null
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [GrindColors.red, GrindColors.redDark],
                ),
          border: Border.all(
            width: 3.5,
            color: focused
                ? GrindColors.textOf(context)
                : dark
                    ? GrindColors.darkBg
                    : Colors.white,
          ),
          boxShadow: solid
              ? null
              : [
                  BoxShadow(
                    color: GrindColors.red.withValues(alpha: dark ? .24 : .20),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child:
            const Icon(Icons.bar_chart_rounded, size: 29, color: Colors.white),
      ),
    );
  }
}

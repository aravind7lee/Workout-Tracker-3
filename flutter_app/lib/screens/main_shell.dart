import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'analytics_profile_screen.dart';
import 'auth_screen.dart';
import 'chats_community_screen.dart';
import 'explore_extras_screens.dart';
import 'home_dashboard_screen.dart';
import 'library_screen.dart';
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
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 4);
  }

  void _navigateToTab(int tabIndex) {
    final clamped = tabIndex.clamp(0, 4);
    if (_currentIndex == clamped) return;
    setState(() => _currentIndex = clamped);
  }

  void _openPlans() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PlansSplitsScreen()),
    );
  }

  void _openAnalytics() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AnalyticsProfileScreen()),
    );
  }

  void _openGlobalSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (navCtx) => GlobalSearchScreen(
          onSelectExercise: (ex) {
            Navigator.of(navCtx).push(
              MaterialPageRoute<void>(builder: (_) => ExerciseDetailScreen(exercise: ex)),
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
              MaterialPageRoute<void>(builder: (_) => const PlansSplitsScreen()),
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

  String _initialsFor(String? rawName) {
    final trimmed = (rawName ?? '').trim();
    if (trimmed.isEmpty) return 'GX';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'GX';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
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
      tooltip: state.isSyncing ? 'Syncing with Cloud...' : 'Cloud Online (Socket Reconnecting)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (!state.isLoggedIn) {
      return AuthScreen(
        onAuthenticated: () {
          if (mounted) {
            setState(() => _currentIndex = 0);
          }
        },
      );
    }

    final isDark = state.isDark;
    final borderColor = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final indicator = _connectionIndicator(state);
    final initials = _initialsFor(state.currentUser?.name);

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(
            children: [
              const Text('GRIND-X'),
              const SizedBox(width: 10),
              Tooltip(
                message: indicator.tooltip,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: indicator.color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: indicator.color.withValues(alpha: 0.55),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
              if (state.pendingSyncCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: GrindColors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: GrindColors.amber.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    '${state.pendingSyncCount}',
                    style: const TextStyle(
                      color: GrindColors.amber,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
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
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              ),
            ),
            IconButton(
              onPressed: _openPlans,
              tooltip: 'Plans & Splits',
              icon: const Icon(Icons.calendar_view_week_rounded),
            ),
            IconButton(
              onPressed: _openSettings,
              tooltip: 'Settings & Profile Setup',
              icon: const Icon(Icons.settings_outlined),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10, left: 2),
              child: Tooltip(
                message: 'Analytics & Profile',
                child: InkResponse(
                  onTap: _openAnalytics,
                  radius: 22,
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: GrindColors.red.withValues(alpha: 0.55),
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      initials,
                      style: const TextStyle(
                        color: GrindColors.red,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: IndexedStack(
          index: _currentIndex,
          children: [
            HomeDashboardScreen(
              onNavigateTab: _navigateToTab,
              onOpenPlans: _openPlans,
              onOpenAnalytics: _openAnalytics,
            ),
            LibraryScreen(),
            WorkoutSessionScreen(),
            NutritionScreen(),
            ChatsCommunityScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: borderColor, width: 1)),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: _navigateToTab,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book_rounded),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.fitness_center_outlined),
                selectedIcon: Icon(Icons.fitness_center_rounded),
                label: 'Workout',
              ),
              NavigationDestination(
                icon: Icon(Icons.restaurant_outlined),
                selectedIcon: Icon(Icons.restaurant_rounded),
                label: 'Nutrition',
              ),
              NavigationDestination(
                icon: Icon(Icons.forum_outlined),
                selectedIcon: Icon(Icons.forum_rounded),
                label: 'Chats',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

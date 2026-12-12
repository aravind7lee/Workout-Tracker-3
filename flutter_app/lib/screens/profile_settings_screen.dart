import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/app_models.dart';
import '../services/fcm_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'explore_extras_screens.dart';
import 'my_profile_screen.dart';
import 'privacy_legal_screen.dart';

class AppSettingsScreen extends StatefulWidget {
  final VoidCallback? onOpenOnboarding;

  const AppSettingsScreen({super.key, this.onOpenOnboarding});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  static const List<String> _genders = ['male', 'female', 'other'];
  static const Map<String, String> _genderLabels = {
    'male': 'Male',
    'female': 'Female',
    'other': 'Other',
  };

  static const List<String> _goals = [
    'deficit',
    'bulk',
    'maintenance',
    'strength',
    'recomposition',
  ];
  static const Map<String, String> _goalLabels = {
    'deficit': 'Fat Loss (Deficit)',
    'bulk': 'Muscle Gain (Bulk)',
    'maintenance': 'Maintenance',
    'strength': 'Strength Focus',
    'recomposition': 'Body Recomposition',
  };

  static const List<String> _activityLevels = [
    'sedentary',
    'light',
    'moderate',
    'very',
    'extra',
  ];
  static const Map<String, String> _activityLabels = {
    'sedentary': 'Sedentary (Desk / Minimal)',
    'light': 'Lightly Active (1-2d/wk)',
    'moderate': 'Moderately Active (3-4d/wk)',
    'very': 'Very Active (5-6d/wk)',
    'extra': 'Extra Active (Athlete / 2x/day)',
  };

  static const List<String> _experienceLevels = [
    'beginner',
    'intermediate',
    'advanced',
  ];
  static const Map<String, String> _experienceLabels = {
    'beginner': 'Beginner (<1 yr)',
    'intermediate': 'Intermediate (1-3 yrs)',
    'advanced': 'Advanced (3+ yrs)',
  };

  static const List<int> _restOptions = [45, 60, 90, 120];
  static const List<String> _visibilityOptions = [
    'public',
    'friends',
    'private'
  ];
  static const Map<String, String> _visibilityLabels = {
    'public': 'Public (All Athletes)',
    'friends': 'Friends Only',
    'private': 'Private (Only Me)',
  };

  final GlobalKey<FormState> _profileFormKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _locationCtrl = TextEditingController();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _heightCtrl = TextEditingController();
  final TextEditingController _currentWeightCtrl = TextEditingController();
  final TextEditingController _targetWeightCtrl = TextEditingController();

  String _gender = 'male';
  String _goal = 'maintenance';
  String _activityLevel = 'moderate';
  String _experienceLevel = 'intermediate';
  int _trainingFrequency = 4;
  late UserSettingsRecord _settingsDraft;

  bool _savingProfile = false;
  bool _savingSettings = false;
  bool _sendingTestPush = false;
  int _formVersion = 0;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _settingsDraft = state.settings;
    _hydrateProfileFields(state.currentUser);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _locationCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _currentWeightCtrl.dispose();
    _targetWeightCtrl.dispose();
    super.dispose();
  }

  String _pickValid(String? raw, List<String> allowed, String fallback) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return allowed.contains(normalized) ? normalized : fallback;
  }

  void _hydrateProfileFields(UserProfile? user) {
    _nameCtrl.text = user?.name ?? 'Gym Athlete';
    _phoneCtrl.text = user?.phone ?? '';
    _locationCtrl.text = user?.location ?? '';
    final age = user?.age;
    final heightCm = user?.heightCm;
    final currentWeightKg = user?.currentWeightKg;
    final targetWeightKg = user?.targetWeightKg;
    _ageCtrl.text = age != null ? age.toString() : '';
    _heightCtrl.text = heightCm != null ? _formatNum(heightCm) : '';
    _currentWeightCtrl.text =
        currentWeightKg != null ? _formatNum(currentWeightKg) : '';
    _targetWeightCtrl.text =
        targetWeightKg != null ? _formatNum(targetWeightKg) : '';
    _gender = _pickValid(user?.gender, _genders, 'male');
    _goal = _pickValid(user?.goal, _goals, 'maintenance');
    _activityLevel =
        _pickValid(user?.activityLevel, _activityLevels, 'moderate');
    _experienceLevel =
        _pickValid(user?.experienceLevel, _experienceLevels, 'intermediate');
    _trainingFrequency = (user?.trainingFrequency ?? 4).clamp(1, 7);
    _formVersion++;
  }

  Future<void> _saveProfile(AppState state) async {
    if (!(_profileFormKey.currentState?.validate() ?? false)) return;
    setState(() => _savingProfile = true);

    try {
      final base = state.currentUser ?? UserProfile.offlineGuest();
      final ageVal = int.tryParse(_ageCtrl.text.trim());
      final heightVal = double.tryParse(_heightCtrl.text.trim());
      final curWeightVal = double.tryParse(_currentWeightCtrl.text.trim());
      final tgtWeightVal = double.tryParse(_targetWeightCtrl.text.trim());

      final updated = UserProfile(
        id: base.id,
        name: _nameCtrl.text.trim(),
        email: base.email,
        isOfflineGuest: base.isOfflineGuest,
        profileImage: base.profileImage,
        currentStreak: base.currentStreak,
        longestStreak: base.longestStreak,
        totalCheckIns: base.totalCheckIns,
        phone: _phoneCtrl.text.trim(),
        location: _locationCtrl.text.trim(),
        onboardingCompleted: base.onboardingCompleted,
        goal: _goal,
        activityLevel: _activityLevel,
        experienceLevel: _experienceLevel,
        trainingFrequency: _trainingFrequency,
        age: ageVal,
        gender: _gender,
        heightCm: heightVal,
        currentWeightKg: curWeightVal,
        targetWeightKg: tgtWeightVal,
        bodyFatPercentage: base.bodyFatPercentage,
        favoriteSplitIds: base.favoriteSplitIds,
        lastStreakCheckIn: base.lastStreakCheckIn,
      );

      await state.updateUserProfile(updated);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      _showSnack(
        state.isCloudUser && state.isOnline
            ? 'Profile saved & synced to cloud!'
            : 'Profile saved locally (${state.isCloudUser ? 'queued for sync' : 'offline mode'}).',
      );
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  void _updateSettingsInstant(AppState state, UserSettingsRecord next) {
    setState(() => _settingsDraft = next);
    unawaited(state.updateUserSettings(next));
  }

  Future<void> _saveSettingsExplicit(AppState state) async {
    setState(() => _savingSettings = true);
    try {
      await state.updateUserSettings(_settingsDraft);
      if (!mounted) return;
      _showSnack(
        state.isCloudUser && state.isOnline
            ? 'Preferences saved & synced!'
            : 'Preferences saved locally.',
      );
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _exportAllLocalData(AppState state) async {
    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'app': 'GRIND-X',
      'user': state.currentUser?.toJson(),
      'settings': state.settings.toJson(),
      'workouts': state.workouts
          .map((w) => {
                'localId': w.localId,
                if (w.remoteId != null) 'remoteId': w.remoteId,
                'synced': w.synced,
                ...w.toApiPayload(),
              })
          .toList(),
      'plans': state.plans
          .map((p) => {
                'localId': p.localId,
                if (p.remoteId != null) 'remoteId': p.remoteId,
                'updatedAt': p.updatedAt.toIso8601String(),
                'synced': p.synced,
                ...p.toApiPayload(),
              })
          .toList(),
      'customSplits': state.customSplits.map((s) => s.toJson()).toList(),
      'meals': state.meals
          .map((m) => {
                'localId': m.localId,
                if (m.remoteId != null) 'remoteId': m.remoteId,
                'synced': m.synced,
                ...m.toApiPayload(),
              })
          .toList(),
      'bodyMetrics': state.bodyMetrics
          .map((b) => {
                'localId': b.localId,
                if (b.remoteId != null) 'remoteId': b.remoteId,
                'synced': b.synced,
                ...b.toApiPayload(),
              })
          .toList(),
      'nutritionTargets': state.nutritionTargets.toJson(),
    };

    final jsonText = const JsonEncoder.withIndent('  ').convert(payload);
    await Clipboard.setData(ClipboardData(text: jsonText));
    if (!mounted) return;
    _showSnack(
      'Exported JSON to clipboard (${state.workouts.length} workouts, ${state.plans.length} plans, ${state.meals.length} meals).',
    );
  }

  Future<void> _handleForceSync(AppState state) async {
    if (!state.isCloudUser) {
      _showSnack('Offline guest mode: switch to a Cloud account to sync.');
      return;
    }
    if (!state.isOnline) {
      _showSnack(
          'You are offline. ${state.pendingSyncCount} items stay safe in SQLite.');
      return;
    }
    await state.refreshAndSyncAll();
    if (!mounted) return;
    setState(() {
      _settingsDraft = state.settings;
      _hydrateProfileFields(state.currentUser);
    });
    _showSnack('Cloud sync complete (${state.pendingSyncCount} pending).');
  }

  Future<void> _confirmClearLocalCache(AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Clear Local SQLite Cache?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'This removes locally cached workouts, meals, body metrics, plans, chats, PRs, and pending sync items on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.clearLocalCache();
    if (!mounted) return;
    _showSnack('Local SQLite cache cleared.');
  }

  Future<void> _handleLogout(AppState state) async {
    await state.logout();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openFitnessWizardOrCallback(AppState state) {
    final callback = widget.onOpenOnboarding;
    if (callback != null) {
      callback();
      return;
    }
    _openInlineTdeeWizardModal(state);
  }

  Future<void> _openInlineTdeeWizardModal(AppState state) async {
    final user = state.currentUser;
    final ageCtrl = TextEditingController(
      text: (int.tryParse(_ageCtrl.text.trim()) ?? user?.age ?? 25).toString(),
    );
    final heightCtrl = TextEditingController(
      text: _formatNum(
        double.tryParse(_heightCtrl.text.trim()) ?? user?.heightCm ?? 175,
      ),
    );
    final weightCtrl = TextEditingController(
      text: _formatNum(
        double.tryParse(_currentWeightCtrl.text.trim()) ??
            user?.currentWeightKg ??
            75,
      ),
    );
    final initialTargetWeight =
        double.tryParse(_targetWeightCtrl.text.trim()) ?? user?.targetWeightKg;
    final targetWeightCtrl = TextEditingController(
      text: initialTargetWeight != null ? _formatNum(initialTargetWeight) : '',
    );

    String wGender = _gender;
    String wGoal = _goal;
    String wActivity = _activityLevel;
    String wExp = _experienceLevel;
    int wFreq = _trainingFrequency;
    bool submitting = false;
    final wizardFormKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final inset = MediaQuery.of(ctx).viewInsets.bottom;
            final ageVal = int.tryParse(ageCtrl.text.trim()) ?? 25;
            final hVal = double.tryParse(heightCtrl.text.trim()) ?? 175;
            final wVal = double.tryParse(weightCtrl.text.trim()) ?? 75;
            final preview = AppState.calculateFitnessPlan(
              weightKg: wVal.clamp(30, 300).toDouble(),
              heightCm: hVal.clamp(100, 240).toDouble(),
              age: ageVal.clamp(13, 99),
              gender: wGender,
              activityLevel: wActivity,
              goal: wGoal,
              trainingFrequency: wFreq,
            );

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + inset),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                ),
                child: SingleChildScrollView(
                  child: Form(
                    key: wizardFormKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 42,
                            height: 4.5,
                            decoration: BoxDecoration(
                              color: Theme.of(ctx).brightness == Brightness.dark
                                  ? GrindColors.darkBorderBright
                                  : GrindColors.lightBorder,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Fitness Profile & TDEE Calculator',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Computes BMR, TDEE, daily macro targets, and your split.',
                          style: TextStyle(
                              fontSize: 12.5, color: _mutedColor(ctx)),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: GrindColors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: GrindColors.red.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BMR ${preview.bmr} kcal • TDEE ${preview.tdee} kcal • Target ${preview.targets.calories.round()} kcal',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: GrindColors.red,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Macros: ${preview.targets.protein.round()}g P • ${preview.targets.carbs.round()}g C • ${preview.targets.fat.round()}g F',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Recommended Split: ${preview.recommendedSplit}',
                                style: TextStyle(
                                    fontSize: 12, color: _mutedColor(ctx)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: ageCtrl,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(labelText: 'Age'),
                                onChanged: (_) => setSheetState(() {}),
                                validator: (v) {
                                  final n = int.tryParse((v ?? '').trim());
                                  if (n == null || n < 13 || n > 100) {
                                    return '13-100';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: wGender,
                                isExpanded: true,
                                decoration:
                                    const InputDecoration(labelText: 'Gender'),
                                items: _genders
                                    .map((g) => DropdownMenuItem(
                                          value: g,
                                          child: Text(_genderLabels[g] ?? g),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setSheetState(() => wGender = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: heightCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                    labelText: 'Height (cm)'),
                                onChanged: (_) => setSheetState(() {}),
                                validator: (v) {
                                  final n = double.tryParse((v ?? '').trim());
                                  if (n == null || n < 90 || n > 260) {
                                    return '90-260';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: weightCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: const InputDecoration(
                                    labelText: 'Weight (kg)'),
                                onChanged: (_) => setSheetState(() {}),
                                validator: (v) {
                                  final n = double.tryParse((v ?? '').trim());
                                  if (n == null || n < 25 || n > 350) {
                                    return '25-350';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: targetWeightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Target Weight (kg, optional)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: wGoal,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Goal'),
                          items: _goals
                              .map((g) => DropdownMenuItem(
                                    value: g,
                                    child: Text(_goalLabels[g] ?? g),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => wGoal = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: wActivity,
                          isExpanded: true,
                          decoration: const InputDecoration(
                              labelText: 'Activity Level'),
                          items: _activityLevels
                              .map((a) => DropdownMenuItem(
                                    value: a,
                                    child: Text(_activityLabels[a] ?? a),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => wActivity = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: wExp,
                          isExpanded: true,
                          decoration: const InputDecoration(
                              labelText: 'Experience Level'),
                          items: _experienceLevels
                              .map((e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(_experienceLabels[e] ?? e),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => wExp = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Training Days / Week: $wFreq days',
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: List.generate(7, (i) {
                            final d = i + 1;
                            final sel = wFreq == d;
                            return ChoiceChip(
                              label: Text('$d'),
                              selected: sel,
                              selectedColor: GrindColors.red,
                              onSelected: (_) => setSheetState(() => wFreq = d),
                              labelStyle: TextStyle(
                                color: sel
                                    ? Colors.white
                                    : Theme.of(ctx).colorScheme.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: GrindColors.red,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: submitting
                                ? null
                                : () async {
                                    if (!(wizardFormKey.currentState
                                            ?.validate() ??
                                        false)) {
                                      return;
                                    }
                                    setSheetState(() => submitting = true);
                                    await state.completeOnboarding(
                                      goal: wGoal,
                                      activityLevel: wActivity,
                                      experienceLevel: wExp,
                                      trainingFrequency: wFreq,
                                      age: int.parse(ageCtrl.text.trim()),
                                      gender: wGender,
                                      heightCm:
                                          double.parse(heightCtrl.text.trim()),
                                      currentWeightKg:
                                          double.parse(weightCtrl.text.trim()),
                                      targetWeightKg: double.tryParse(
                                        targetWeightCtrl.text.trim(),
                                      ),
                                    );
                                    if (!ctx.mounted) return;
                                    Navigator.of(ctx).pop();
                                    if (mounted) {
                                      setState(() => _hydrateProfileFields(
                                          state.currentUser));
                                      _showSnack(
                                        'TDEE & macro targets updated (${preview.targets.calories.round()} kcal/day)!',
                                      );
                                    }
                                  },
                            icon: submitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.auto_fix_high_rounded,
                                    size: 18),
                            label: const Text(
                              'Apply TDEE & Macro Plan',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    ageCtrl.dispose();
    heightCtrl.dispose();
    weightCtrl.dispose();
    targetWeightCtrl.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  Color _borderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkBorder
          : GrindColors.lightBorder;

  Color _mutedColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? GrindColors.darkMuted
          : GrindColors.lightMuted;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasParentScaffold = Scaffold.maybeOf(context) != null;

    final bodyContent = GrindPageContainer(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          GrindLayout.gutter(context),
          12,
          GrindLayout.gutter(context),
          28,
        ),
        children: [
          _buildAccountHeaderBanner(context, state),
          const SizedBox(height: 14),
          _buildProfileEditorCard(context, state),
          const SizedBox(height: 14),
          _buildPreferencesNotificationsCard(context, state),
          const SizedBox(height: 14),
          _buildDataBackupAccountCard(context, state),
        ],
      ),
    );

    if (hasParentScaffold) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            color: Theme.of(context).colorScheme.surface,
            child: Row(
              children: [
                const Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const Spacer(),
                if (state.pendingSyncCount > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: GrindColors.amber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: GrindColors.amber.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      '${state.pendingSyncCount} Pending',
                      style: const TextStyle(
                        color: GrindColors.amber,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: bodyContent),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: bodyContent,
    );
  }

  Widget _buildAccountHeaderBanner(BuildContext context, AppState state) {
    final user = state.currentUser;
    final displayName = user?.name ?? 'Gym Athlete';
    final displayEmail = user?.email ?? 'offline@grindx.local';
    final isGuest = user?.isOfflineGuest ?? true;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF170B10), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? GrindColors.darkBorderBright : GrindColors.lightBorder,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MyProfileScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                GrindUserAvatar(
                  user: user,
                  radius: 28,
                  showOnlineDot: true,
                  isOnlineDot: state.isCloudUser && state.isOnline,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w900),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayEmail,
                      style:
                          TextStyle(fontSize: 12, color: _mutedColor(context)),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (isGuest
                                    ? GrindColors.amber
                                    : GrindColors.emerald)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: (isGuest
                                      ? GrindColors.amber
                                      : GrindColors.emerald)
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            isGuest
                                ? 'Offline Guest • Local SQLite'
                                : 'Cloud Account • Sync Enabled',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isGuest
                                  ? GrindColors.amber
                                  : GrindColors.emerald,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: GrindColors.red.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${state.currentStreakDays}d Streak',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: GrindColors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.camera_alt_outlined,
                      size: 18, color: GrindColors.red),
                  SizedBox(height: 2),
                  Text(
                    'Photo',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: GrindColors.red,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildProfileEditorCard(BuildContext context, AppState state) {
    final isImperial = _settingsDraft.units == 'imperial';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _profileFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ATHLETE PROFILE EDITOR',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Athlete Name',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Name cannot be empty';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone',
                        prefixIcon: Icon(Icons.phone_outlined, size: 19),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _locationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Location / Gym',
                        prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ageCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Age'),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final parsed = int.tryParse(v.trim());
                        if (parsed == null || parsed < 13 || parsed > 100) {
                          return '13-100';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('gender_$_formVersion'),
                      initialValue: _gender,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Gender'),
                      items: _genders
                          .map((g) => DropdownMenuItem(
                                value: g,
                                child: Text(_genderLabels[g] ?? g),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _gender = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _heightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Height (cm)',
                        helperText: isImperial ? 'Stored in cm' : null,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final parsed = double.tryParse(v.trim());
                        if (parsed == null || parsed < 80 || parsed > 260) {
                          return '80-260';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _currentWeightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Current (kg)',
                        helperText: isImperial ? 'Stored in kg' : null,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final parsed = double.tryParse(v.trim());
                        if (parsed == null || parsed < 20 || parsed > 350) {
                          return '20-350';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _targetWeightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Target (kg)',
                        helperText: isImperial ? 'Stored in kg' : null,
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final parsed = double.tryParse(v.trim());
                        if (parsed == null || parsed < 20 || parsed > 350) {
                          return '20-350';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey('goal_$_formVersion'),
                initialValue: _goal,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Fitness Goal'),
                items: _goals
                    .map((g) => DropdownMenuItem(
                          value: g,
                          child: Text(_goalLabels[g] ?? g),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _goal = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey('activity_$_formVersion'),
                initialValue: _activityLevel,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Activity Level'),
                items: _activityLevels
                    .map((a) => DropdownMenuItem(
                          value: a,
                          child: Text(_activityLabels[a] ?? a),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _activityLevel = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey('experience_$_formVersion'),
                initialValue: _experienceLevel,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Experience Level'),
                items: _experienceLevels
                    .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(_experienceLabels[e] ?? e),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _experienceLevel = v);
                },
              ),
              const SizedBox(height: 12),
              Text(
                'Training Days / Week ($_trainingFrequency days)',
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(7, (idx) {
                  final day = idx + 1;
                  final selected = _trainingFrequency == day;
                  return ChoiceChip(
                    label: Text('$day'),
                    selected: selected,
                    selectedColor: GrindColors.red,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: selected ? GrindColors.red : _borderColor(context),
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => setState(() => _trainingFrequency = day),
                  );
                }),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _savingProfile ? null : () => _saveProfile(state),
                  icon: _savingProfile
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_rounded, size: 18),
                  label: const Text(
                    'Save Profile & Sync',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesNotificationsCard(
      BuildContext context, AppState state) {
    final safeVis =
        _visibilityOptions.contains(_settingsDraft.profileVisibility)
            ? _settingsDraft.profileVisibility
            : 'public';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PREFERENCES & NOTIFICATIONS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              secondary: Icon(
                state.isDark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                color: GrindColors.red,
              ),
              title: const Text(
                'Dark Theme',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                state.isDark ? 'Dark palette active' : 'Light palette active',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: state.isDark,
              onChanged: (_) => state.toggleTheme(),
            ),
            Divider(height: 1, color: _borderColor(context)),
            const SizedBox(height: 12),
            const Text(
              'Measurement Units',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Metric (kg / cm)')),
                    selected: _settingsDraft.units == 'metric',
                    selectedColor: GrindColors.red,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: _settingsDraft.units == 'metric'
                          ? GrindColors.red
                          : _borderColor(context),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _settingsDraft.units == 'metric'
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => _updateSettingsInstant(
                      state,
                      _settingsDraft.copyWith(units: 'metric'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Imperial (lbs / in)')),
                    selected: _settingsDraft.units == 'imperial',
                    selectedColor: GrindColors.red,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: _settingsDraft.units == 'imperial'
                          ? GrindColors.red
                          : _borderColor(context),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _settingsDraft.units == 'imperial'
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => _updateSettingsInstant(
                      state,
                      _settingsDraft.copyWith(units: 'imperial'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Time Format',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('12-Hour (AM/PM)')),
                    selected: _settingsDraft.timeFormat == '12h',
                    selectedColor: GrindColors.red,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: _settingsDraft.timeFormat == '12h'
                          ? GrindColors.red
                          : _borderColor(context),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _settingsDraft.timeFormat == '12h'
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => _updateSettingsInstant(
                      state,
                      _settingsDraft.copyWith(timeFormat: '12h'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('24-Hour')),
                    selected: _settingsDraft.timeFormat == '24h',
                    selectedColor: GrindColors.red,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    side: BorderSide(
                      color: _settingsDraft.timeFormat == '24h'
                          ? GrindColors.red
                          : _borderColor(context),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _settingsDraft.timeFormat == '24h'
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    onSelected: (_) => _updateSettingsInstant(
                      state,
                      _settingsDraft.copyWith(timeFormat: '24h'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Default Rest Timer (${_settingsDraft.defaultRestSeconds}s)',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _restOptions.map((secs) {
                final selected = _settingsDraft.defaultRestSeconds == secs;
                return ChoiceChip(
                  label: Text('${secs}s'),
                  selected: selected,
                  selectedColor: GrindColors.red,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide(
                    color: selected ? GrindColors.red : _borderColor(context),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                  onSelected: (_) => _updateSettingsInstant(
                    state,
                    _settingsDraft.copyWith(defaultRestSeconds: secs),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('vis_$_formVersion'),
              initialValue: safeVis,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Profile Visibility',
                prefixIcon: Icon(Icons.visibility_outlined, size: 19),
              ),
              items: _visibilityOptions
                  .map((v) => DropdownMenuItem(
                        value: v,
                        child: Text(_visibilityLabels[v] ?? v),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  _updateSettingsInstant(
                    state,
                    _settingsDraft.copyWith(profileVisibility: v),
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              title: const Text(
                'Push Notifications',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'General activity and community alerts',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: _settingsDraft.pushNotifications,
              onChanged: (val) => _updateSettingsInstant(
                state,
                _settingsDraft.copyWith(pushNotifications: val),
              ),
            ),
            _buildFcmStatusBanner(context, state),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              title: const Text(
                'Workout Reminders',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'Daily training session nudges',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: _settingsDraft.workoutReminders,
              onChanged: (val) => _updateSettingsInstant(
                state,
                _settingsDraft.copyWith(workoutReminders: val),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              title: const Text(
                'Meal Reminders',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'Prompt to log macros and hydration',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: _settingsDraft.mealReminders,
              onChanged: (val) => _updateSettingsInstant(
                state,
                _settingsDraft.copyWith(mealReminders: val),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              title: const Text(
                'Achievement Alerts',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'Celebrate unlocked milestones and PR badges',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: _settingsDraft.achievementAlerts,
              onChanged: (val) => _updateSettingsInstant(
                state,
                _settingsDraft.copyWith(achievementAlerts: val),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: GrindColors.red,
              title: const Text(
                'Auto Sync',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'Sync SQLite queue automatically when online',
                style: TextStyle(fontSize: 12, color: _mutedColor(context)),
              ),
              value: _settingsDraft.autoSync,
              onChanged: (val) => _updateSettingsInstant(
                state,
                _settingsDraft.copyWith(autoSync: val),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed:
                    _savingSettings ? null : () => _saveSettingsExplicit(state),
                icon: _savingSettings
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.tune_rounded, size: 18),
                label: const Text(
                  'Save Preferences',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDataBackupAccountCard(BuildContext context, AppState state) {
    final pending = state.pendingSyncCount;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'DATA, BACKUP & ACCOUNT ACTIONS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                      color: GrindColors.emerald.withValues(alpha: 0.55)),
                  foregroundColor: GrindColors.emerald,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _openFitnessWizardOrCallback(state),
                icon: const Icon(Icons.calculate_outlined, size: 19),
                label: const Text(
                  'Fitness Profile / TDEE Setup Wizard',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: GrindColors.blue,
                  side: BorderSide(
                      color: GrindColors.blue.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const ContactSupportScreen()),
                ),
                icon: const Icon(Icons.help_outline_rounded, size: 19),
                label: const Text(
                  'Help, Support & Offline Guide',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                      color: GrindColors.blue.withValues(alpha: 0.55)),
                  foregroundColor: GrindColors.blue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _exportAllLocalData(state),
                icon: const Icon(Icons.copy_all_rounded, size: 19),
                label: const Text(
                  'Export All Local Data (JSON)',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed:
                    state.isSyncing ? null : () => _handleForceSync(state),
                icon: state.isSyncing
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.sync_rounded, size: 19),
                label: Text(
                  state.isSyncing
                      ? 'Syncing...'
                      : 'Force Cloud Sync Now ($pending pending)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: GrindColors.amber,
                  side: BorderSide(
                      color: GrindColors.amber.withValues(alpha: 0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _confirmClearLocalCache(state),
                icon: const Icon(Icons.delete_sweep_outlined, size: 19),
                label: const Text(
                  'Clear Local SQLite Cache',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: GrindColors.red,
                  side: BorderSide(
                      color: GrindColors.red.withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _handleLogout(state),
                icon: const Icon(Icons.logout_rounded, size: 19),
                label: const Text(
                  'Sign Out / Switch to Cloud Login',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: GrindColors.blue,
                  side: BorderSide(
                      color: GrindColors.blue.withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const PrivacyLegalScreen()),
                ),
                icon: const Icon(Icons.privacy_tip_outlined, size: 19),
                label: const Text(
                  'Privacy Policy, Safety & Health Notice',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: GrindColors.red.withValues(alpha: 0.14),
                  foregroundColor: GrindColors.red,
                  side: BorderSide(
                      color: GrindColors.red.withValues(alpha: 0.55)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final deleted = await showDeleteAccountDialog(context, state);
                  if (deleted && context.mounted) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
                icon: const Icon(Icons.delete_forever_rounded, size: 19),
                label: Text(
                  state.isCloudUser
                      ? 'Delete Account & All Cloud Data'
                      : 'Erase Guest Profile & Local Data',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendTestPush(AppState state) async {
    if (_sendingTestPush) return;
    setState(() => _sendingTestPush = true);
    try {
      final result = await state.sendTestPushNotification();
      if (!mounted) return;
      _showSnack(result.message);
    } finally {
      if (mounted) {
        setState(() => _sendingTestPush = false);
      }
    }
  }

  Widget _buildFcmStatusBanner(BuildContext context, AppState state) {
    final status = state.fcmStatus;
    final Color accent;
    final IconData icon;
    final String title;
    String subtitle;
    String? actionLabel;
    VoidCallback? onAction;

    if (!state.isCloudUser) {
      accent = GrindColors.amber;
      icon = Icons.cloud_off_rounded;
      title = 'Cloud Sign-In Required';
      subtitle =
          'Sign in with a Cloud account to link push notifications to this device.';
    } else if (!_settingsDraft.pushNotifications) {
      accent = _mutedColor(context);
      icon = Icons.notifications_off_outlined;
      title = 'Push Alerts Paused';
      subtitle = 'Toggle Push Notifications on above to register this device.';
    } else {
      switch (status) {
        case FcmStatus.active:
          accent = GrindColors.emerald;
          icon = Icons.notifications_active_rounded;
          title = 'Push Delivery Linked';
          final devText = state.registeredDevicesCount > 0
              ? '${state.registeredDevicesCount} active device(s)'
              : 'Device token registered';
          final backendWarn = state.backendFcmConfigured == false
              ? ' • Server Admin credentials pending'
              : '';
          subtitle = '$devText$backendWarn';
          actionLabel = _sendingTestPush ? 'Sending...' : 'Send Test Push';
          onAction = _sendingTestPush ? null : () => _sendTestPush(state);
          break;
        case FcmStatus.permissionRequired:
          accent = GrindColors.amber;
          icon = Icons.notification_important_outlined;
          title = 'Notification Permission Needed';
          subtitle = state.fcmStatusDetail ??
              'Allow notifications so you get workout & PR alerts.';
          actionLabel = 'Allow Notifications';
          onAction = () => unawaited(state.requestNotificationPermission());
          break;
        case FcmStatus.permissionDenied:
          accent = GrindColors.red;
          icon = Icons.notifications_paused_rounded;
          title = 'Notifications Blocked by OS';
          subtitle = state.fcmStatusDetail ??
              'Enable GRIND-X notifications in System Settings.';
          actionLabel = 'Open OS Settings';
          onAction = () => unawaited(state.openAppNotificationSettings());
          break;
        case FcmStatus.notConfigured:
          accent = GrindColors.amber;
          icon = Icons.settings_suggest_outlined;
          title = 'Firebase Client Not Configured';
          subtitle = state.fcmStatusDetail ??
              'Add google-services.json (Android) or GoogleService-Info.plist (iOS) to activate FCM.';
          break;
        case FcmStatus.unsupportedPlatform:
          accent = GrindColors.blue;
          icon = Icons.devices_other_rounded;
          title = 'Mobile Platform Only';
          subtitle = state.fcmStatusDetail ??
              'FCM push delivery activates on Android and iOS builds.';
          break;
        case FcmStatus.registering:
          accent = GrindColors.blue;
          icon = Icons.sync_rounded;
          title = 'Registering Device Token...';
          subtitle =
              state.fcmStatusDetail ?? 'Linking push token with your account.';
          break;
        case FcmStatus.disabledByPreferences:
          accent = _mutedColor(context);
          icon = Icons.notifications_off_outlined;
          title = 'Push Alerts Paused';
          subtitle =
              'Re-enable Push Notifications above to register this device.';
          break;
        case FcmStatus.error:
          accent = GrindColors.red;
          icon = Icons.error_outline_rounded;
          title = 'Push Setup Attention Needed';
          subtitle = state.fcmStatusDetail ??
              'Retry notification permission or check connection.';
          actionLabel = 'Retry';
          onAction = () => unawaited(state.requestNotificationPermission());
          break;
        case FcmStatus.uninitialized:
          accent = GrindColors.blue;
          icon = Icons.notifications_none_rounded;
          title = 'Initializing Push Service...';
          subtitle =
              'Checking Firebase configuration and notification permissions.';
          break;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.5,
              color: _mutedColor(context),
              height: 1.3,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 34,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  side: BorderSide(color: accent.withValues(alpha: 0.55)),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                onPressed: onAction,
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
}

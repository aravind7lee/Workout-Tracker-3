import '../widgets/grind_photo.dart';
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/athlete_3d.dart';
import '../widgets/grindx_widgets.dart';
import 'reminder_setup_screen.dart';

class _SplitOption {
  final String id;
  final String name;
  final int frequency;
  final String difficulty;
  final String category;
  final String description;
  final List<String> days;

  const _SplitOption({
    required this.id,
    required this.name,
    required this.frequency,
    required this.difficulty,
    required this.category,
    required this.description,
    required this.days,
  });
}

class OnboardingScreen extends StatefulWidget {
  final bool forceWizard;

  final bool offerReminders;

  const OnboardingScreen({
    super.key,
    this.forceWizard = false,
    this.offerReminders = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _totalSteps = 8;

  static const List<
      ({
        String id,
        String title,
        String subtitle,
        String delta,
        IconData icon,
        Color color
      })> _goalOptions = [
    (
      id: 'deficit',
      title: 'Lose Weight',
      subtitle: 'A sustainable calorie deficit',
      delta: '-450 kcal/day • High Protein',
      icon: Icons.local_fire_department_rounded,
      color: GrindColors.red,
    ),
    (
      id: 'bulk',
      title: 'Build Muscle',
      subtitle: 'Hypertrophy and lean mass',
      delta: '+300 kcal/day • Growth Surplus',
      icon: Icons.fitness_center_rounded,
      color: GrindColors.neutralMark,
    ),
    (
      id: 'maintenance',
      title: 'Maintain',
      subtitle: 'Keep strength and body weight',
      delta: 'Maintenance TDEE • Balanced',
      icon: Icons.verified_user_outlined,
      color: GrindColors.neutralMark,
    ),
    (
      id: 'strength',
      title: 'Get Stronger',
      subtitle: 'Heavy compounds and longer rest',
      delta: '+300 kcal/day • Power Focus',
      icon: Icons.track_changes_rounded,
      color: GrindColors.neutralMark,
    ),
    (
      id: 'recomposition',
      title: 'Body Recomposition',
      subtitle: 'Build muscle while leaning out',
      delta: '-150 kcal/day • Precision Cut',
      icon: Icons.autorenew_rounded,
      color: GrindColors.neutralMark,
    ),
  ];

  static const List<({String id, String title, String subtitle, String mult})>
      _activityOptions = [
    (
      id: 'sedentary',
      title: 'Sedentary',
      subtitle: 'Mostly seated outside training',
      mult: '1.2× BMR',
    ),
    (
      id: 'light',
      title: 'Lightly Active',
      subtitle: 'Light movement 1–3 days/week',
      mult: '1.375× BMR',
    ),
    (
      id: 'moderate',
      title: 'Moderately Active',
      subtitle: 'Active lifestyle 3–5 days/week',
      mult: '1.55× BMR',
    ),
    (
      id: 'very',
      title: 'Very Active',
      subtitle: 'Hard activity 6–7 days/week',
      mult: '1.725× BMR',
    ),
    (
      id: 'extra',
      title: 'Extra Active',
      subtitle: 'Physical job plus hard training',
      mult: '1.9× BMR',
    ),
  ];

  static const List<({String id, String title, String subtitle})>
      _experienceOptions = [
    (id: 'beginner', title: 'Beginner', subtitle: 'Under 1 year'),
    (id: 'intermediate', title: 'Intermediate', subtitle: '1–3 years'),
    (id: 'advanced', title: 'Advanced', subtitle: '3+ years'),
  ];

  static const List<({String id, String label, IconData icon})> _genderOptions =
      [
    (id: 'male', label: 'Male', icon: Icons.male_rounded),
    (id: 'female', label: 'Female', icon: Icons.female_rounded),
    (
      id: 'other',
      label: 'Prefer Not to Say',
      icon: Icons.person_outline_rounded
    ),
  ];

  static const List<_SplitOption> _availableSplits = [
    _SplitOption(
      id: 'ppl-6',
      name: 'Push / Pull / Legs (6-Day)',
      frequency: 6,
      difficulty: 'Intermediate - Advanced',
      category: 'Hypertrophy & Strength',
      description:
          'Gold-standard 6-day split alternating push, pull, and leg days for maximum growth.',
      days: [
        'Push (Chest, Delts, Triceps)',
        'Pull (Back, Traps, Biceps)',
        'Legs (Quads, Hams, Calves)',
        'Push (Chest, Delts, Triceps)',
        'Pull (Back, Traps, Biceps)',
        'Legs (Quads, Hams, Calves)',
      ],
    ),
    _SplitOption(
      id: 'upper-lower-4',
      name: 'Upper / Lower Split (4-Day)',
      frequency: 4,
      difficulty: 'All Levels',
      category: 'Balanced Hypertrophy',
      description:
          'Balance of frequency and recovery, hitting upper and lower body twice a week.',
      days: [
        'Upper Body A (Chest/Back/Arms)',
        'Lower Body A (Quads/Hamstrings)',
        'Upper Body B (Shoulders/Back/Arms)',
        'Lower Body B (Glutes/Calves/Core)',
      ],
    ),
    _SplitOption(
      id: 'upper-lower-full-5',
      name: 'Upper / Lower + Full Body (5-Day)',
      frequency: 5,
      difficulty: 'Intermediate',
      category: 'Athletic Conditioning',
      description:
          'High frequency split combining heavy upper/lower work with an explosive day 5.',
      days: [
        'Upper Body',
        'Lower Body',
        'Upper Body',
        'Lower Body',
        'Full Body & Core'
      ],
    ),
    _SplitOption(
      id: 'arnold-6',
      name: 'Arnold Schwarzenegger Split (6-Day)',
      frequency: 6,
      difficulty: 'Advanced',
      category: 'Classic Bodybuilding',
      description:
          'Antagonist pairing for chest & back, shoulders & arms, and legs.',
      days: [
        'Chest & Back',
        'Shoulders & Arms',
        'Legs & Calves',
        'Chest & Back',
        'Shoulders & Arms',
        'Legs & Calves',
      ],
    ),
    _SplitOption(
      id: 'bro-split-5',
      name: 'Body Part Split / Bro Split (5-Day)',
      frequency: 5,
      difficulty: 'Intermediate - Advanced',
      category: 'Maximum Isolation',
      description:
          'Dedicated high-volume focus on one major muscle group per training session.',
      days: [
        'Chest Day',
        'Back Day',
        'Shoulder Day',
        'Leg Day',
        'Arm Day (Biceps/Triceps)'
      ],
    ),
    _SplitOption(
      id: 'full-body-3',
      name: 'Full Body Routine (3-Day)',
      frequency: 3,
      difficulty: 'Beginner - Intermediate',
      category: 'Time Efficient & Functional',
      description:
          'Compound movements 3 days a week with full rest days between sessions.',
      days: [
        'Full Body Workout A',
        'Full Body Workout B',
        'Full Body Workout C'
      ],
    ),
    _SplitOption(
      id: 'ppl-recovery-7',
      name: 'PPL + Active Recovery (7-Day)',
      frequency: 7,
      difficulty: 'Elite Athletes',
      category: 'High Volume',
      description:
          'Relentless 6-day lifting with an active recovery & mobility session on day 7.',
      days: [
        'Push',
        'Pull',
        'Legs',
        'Push',
        'Pull',
        'Legs',
        'Active Recovery & Mobility'
      ],
    ),
    _SplitOption(
      id: 'full-body-2',
      name: 'Express Full Body (2-Day)',
      frequency: 2,
      difficulty: 'Beginner / Busy Schedule',
      category: 'Minimalist Strength',
      description:
          'Maintain strength and muscle efficiently on a compact weekly schedule.',
      days: ['Full Body Heavy Compound', 'Full Body Hypertrophy'],
    ),
  ];

  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _heightCtrl = TextEditingController();
  final TextEditingController _feetCtrl = TextEditingController();
  final TextEditingController _inchCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _targetWeightCtrl = TextEditingController();
  final TextEditingController _bodyFatCtrl = TextEditingController();

  late String _view; // 'wizard' or 'summary'
  int _step = 0; // 0 .. 7 (1 of 8 .. 8 of 8)
  String _units = 'metric'; // 'metric' or 'imperial'
  String _gender = 'male';
  String _goal = 'bulk';
  String _activityLevel = 'moderate';
  String _experienceLevel = 'intermediate';
  int _trainingFrequency = 4;
  _SplitOption? _selectedSplitOverride;

  // Last valid values, so the body holds still while a number is retyped.
  double _bodyHeight = 175;
  double _bodyWeight = 75;

  String _validationError = '';
  bool _saving = false;
  bool _resetting = false;

  // Step 7 (index 6) analysis animation state
  Timer? _analysisMsgTimer;
  Timer? _analysisDoneTimer;
  int _analysisMsgIdx = 0;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final user = state.currentUser;
    _units = state.settings.units == 'imperial' ? 'imperial' : 'metric';
    _view = (!widget.forceWizard && user?.onboardingCompleted == true)
        ? 'summary'
        : 'wizard';
    _hydrateFromUser(state);
  }

  void _hydrateFromUser(AppState state) {
    final user = state.currentUser;
    final validGoals = _goalOptions.map((g) => g.id).toSet();
    final validActivity = _activityOptions.map((a) => a.id).toSet();
    final validExp = _experienceOptions.map((e) => e.id).toSet();
    final validGenders = _genderOptions.map((g) => g.id).toSet();

    if (user != null) {
      if (validGoals.contains(user.goal)) _goal = user.goal;
      if (validActivity.contains(user.activityLevel)) {
        _activityLevel = user.activityLevel;
      }
      if (validExp.contains(user.experienceLevel)) {
        _experienceLevel = user.experienceLevel;
      }
      _trainingFrequency = user.trainingFrequency.clamp(1, 7);
      if (validGenders.contains(user.gender)) _gender = user.gender;
    }

    _ageCtrl.text = (user?.age ?? 25).toString();
    final hCm = user?.heightCm ?? 175.0;
    final wKg = user?.currentWeightKg ??
        (state.bodyMetrics.isNotEmpty ? state.bodyMetrics.first.weight : 75.0);
    _setMetricDisplayValues(
        heightCm: hCm, currentKg: wKg, targetKg: user?.targetWeightKg);

    if (user?.bodyFatPercentage != null) {
      _bodyFatCtrl.text = _fmtNum(user!.bodyFatPercentage!);
    }
  }

  void _setMetricDisplayValues({
    required double heightCm,
    required double currentKg,
    double? targetKg,
  }) {
    if (_units == 'metric') {
      _heightCtrl.text = _fmtNum(heightCm);
      _weightCtrl.text = _fmtNum(currentKg);
      _targetWeightCtrl.text = targetKg != null ? _fmtNum(targetKg) : '';
    } else {
      final totalInches = heightCm / 2.54;
      final feet = (totalInches / 12).floor();
      final inches = (totalInches % 12).round();
      _feetCtrl.text = feet.toString();
      _inchCtrl.text = inches.toString();
      _weightCtrl.text = (currentKg * 2.20462).toStringAsFixed(1);
      _targetWeightCtrl.text =
          targetKg != null ? (targetKg * 2.20462).toStringAsFixed(1) : '';
    }
  }

  @override
  void dispose() {
    _cancelAnalysisTimers();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _feetCtrl.dispose();
    _inchCtrl.dispose();
    _weightCtrl.dispose();
    _targetWeightCtrl.dispose();
    _bodyFatCtrl.dispose();
    super.dispose();
  }

  void _cancelAnalysisTimers() {
    _analysisMsgTimer?.cancel();
    _analysisDoneTimer?.cancel();
    _analysisMsgTimer = null;
    _analysisDoneTimer = null;
  }

  void _startAnalysisStage() {
    _cancelAnalysisTimers();
    setState(() {
      _step = 6;
      _analysisMsgIdx = 0;
    });
    _analysisMsgTimer = Timer.periodic(const Duration(milliseconds: 950), (_) {
      if (!mounted) return;
      setState(() => _analysisMsgIdx = (_analysisMsgIdx + 1).clamp(0, 2));
    });
    _analysisDoneTimer = Timer(const Duration(milliseconds: 2850), () {
      if (!mounted) return;
      _cancelAnalysisTimers();
      setState(() => _step = 7);
    });
  }

  double get _heightCmValue {
    if (_units == 'metric') {
      return double.tryParse(_heightCtrl.text.trim()) ?? 0;
    }
    final ft = double.tryParse(_feetCtrl.text.trim()) ?? 0;
    final inch = double.tryParse(_inchCtrl.text.trim()) ?? 0;
    return (ft * 12 + inch) * 2.54;
  }

  double _toKg(String raw) {
    final val = double.tryParse(raw.trim()) ?? 0;
    return _units == 'metric' ? val : val / 2.20462;
  }

  int get _parsedAge =>
      (int.tryParse(_ageCtrl.text.trim()) ?? 25).clamp(13, 100);
  double get _parsedHeightCm => _heightCmValue.clamp(100.0, 250.0);
  double get _parsedWeightKg => _toKg(_weightCtrl.text).clamp(25.0, 350.0);

  double? get _parsedTargetWeightKg {
    final raw = _targetWeightCtrl.text.trim();
    if (raw.isEmpty) return null;
    final kg = _toKg(raw);
    return kg > 0 ? kg : null;
  }

  double? get _parsedBodyFat {
    final raw = _bodyFatCtrl.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  _SplitOption get _recommendedSplit {
    if (_selectedSplitOverride != null) return _selectedSplitOverride!;
    if (_trainingFrequency >= 7) return _availableSplits[6];
    if (_trainingFrequency >= 6) return _availableSplits[0];
    if (_trainingFrequency == 5) return _availableSplits[2];
    if (_trainingFrequency == 4) return _availableSplits[1];
    if (_trainingFrequency == 3) return _availableSplits[5];
    return _availableSplits[7];
  }

  String _validateCurrentStep() {
    if (_step == 1) {
      final age = int.tryParse(_ageCtrl.text.trim());
      if (_gender.isEmpty || age == null || age < 13 || age > 100) {
        return 'Choose a gender option and enter an age from 13 to 100.';
      }
    } else if (_step == 2) {
      final h = _heightCmValue;
      final w = _toKg(_weightCtrl.text);
      if (h < 100 || h > 250) {
        return 'Enter a valid height (${_units == 'metric' ? '100-250 cm' : '3 ft 4 in - 8 ft 2 in'}).';
      }
      if (w < 25 || w > 350) {
        return 'Enter a valid current weight.';
      }
      final rawTarget = _targetWeightCtrl.text.trim();
      if (rawTarget.isNotEmpty) {
        final t = _toKg(rawTarget);
        if (t < 25 || t > 350) {
          return 'Enter a valid target weight or leave blank.';
        }
      }
      final rawBf = _bodyFatCtrl.text.trim();
      if (rawBf.isNotEmpty) {
        final bf = double.tryParse(rawBf);
        if (bf == null || bf < 3 || bf > 65) return 'Body fat % must be 3-65%.';
      }
    } else if (_step == 3 && _goal.isEmpty) {
      return 'Choose the result you want to prioritize.';
    } else if (_step == 5 && _activityLevel.isEmpty) {
      return 'Choose your daily activity level.';
    }
    return '';
  }

  void _nextStep() {
    FocusScope.of(context).unfocus();
    final err = _validateCurrentStep();
    if (err.isNotEmpty) {
      setState(() => _validationError = err);
      return;
    }
    setState(() => _validationError = '');
    if (_step == 5) {
      _startAnalysisStage();
    } else if (_step < 7) {
      setState(() => _step++);
    }
  }

  void _prevStep() {
    _cancelAnalysisTimers();
    setState(() => _validationError = '');
    if (_step == 7 || _step == 6) {
      // Jump cleanly back to Step 6 (index 5 Activity) so user doesn't re-trigger auto-timer loop
      setState(() => _step = 5);
    } else if (_step > 0) {
      setState(() => _step--);
    } else {
      if (context.read<AppState>().currentUser?.onboardingCompleted == true &&
          !widget.forceWizard) {
        setState(() => _view = 'summary');
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(false);
      }
    }
  }

  void _switchUnits(String nextUnit) {
    if (_units == nextUnit) return;
    GrindHaptics.selection();
    final currentH = _heightCmValue;
    final currentW = _toKg(_weightCtrl.text);
    final currentT = _parsedTargetWeightKg;
    setState(() {
      _units = nextUnit;
      _validationError = '';
      if (currentH >= 100 && currentH <= 250 && currentW >= 25) {
        _setMetricDisplayValues(
            heightCm: currentH, currentKg: currentW, targetKg: currentT);
      } else {
        _heightCtrl.clear();
        _feetCtrl.clear();
        _inchCtrl.clear();
        _weightCtrl.clear();
        _targetWeightCtrl.clear();
      }
    });
  }

  Future<void> _completeSetup() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _validationError = '';
    });
    final state = context.read<AppState>();
    try {
      if (_units != state.settings.units) {
        await state.updateUserSettings(state.settings.copyWith(units: _units));
      }
      await state.completeOnboarding(
        goal: _goal,
        activityLevel: _activityLevel,
        experienceLevel: _experienceLevel,
        trainingFrequency: _trainingFrequency,
        age: _parsedAge,
        gender: _gender,
        heightCm: double.parse(_parsedHeightCm.toStringAsFixed(1)),
        currentWeightKg: double.parse(_parsedWeightKg.toStringAsFixed(1)),
        targetWeightKg: _parsedTargetWeightKg != null
            ? double.parse(_parsedTargetWeightKg!.toStringAsFixed(1))
            : null,
        bodyFatPercentage: _parsedBodyFat,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          GrindMessage(
            content: Text(
              state.isCloudUser && state.isOnline
                  ? 'Fitness profile, targets & split saved!'
                  : 'Fitness profile & targets saved offline!',
            ),
          ),
        );
      if (widget.offerReminders) {
        await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => const ReminderSetupScreen(),
        ));
        if (!mounted) return;
      }
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _validationError = 'Unable to save setup: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmResetSetup(AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => GlassAlert(
        title: const Text('Reset fitness setup?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text(
          'This clears your onboarding setup answers and restarts the 8-step setup. Your workout history and plans stay safe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
                backgroundColor: GrindColors.red,
                foregroundColor: Colors.white),
            child: const Text('Reset & Start Again'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _resetting = true);
    await state.resetOnboardingSetup();
    if (!mounted) return;
    setState(() {
      _resetting = false;
      _selectedSplitOverride = null;
      _step = 0;
      _view = 'wizard';
    });
  }

  Future<void> _openSplitBrowserSheet() async {
    String filter = 'all';
    await showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = filter == 'all'
                ? _availableSplits
                : _availableSplits
                    .where((s) => '${s.frequency}' == filter)
                    .toList();
            return ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.85),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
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
                    Row(
                      children: [
                        const Icon(Icons.fitness_center_rounded,
                            color: GrindColors.red),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Browse Workout Splits',
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                'Choose any split without exiting setup',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            ['all', '2', '3', '4', '5', '6', '7'].map((f) {
                          final active = filter == f;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                  f == 'all' ? 'All Splits' : '$f Days/Wk'),
                              selected: active,
                              selectedColor: GrindColors.red,
                              onSelected: GrindHaptics.choice(
                                  () => setSheetState(() => filter = f)),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: active ? Colors.white : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final split = filtered[i];
                          final isSelected = _recommendedSplit.id == split.id;
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? GrindColors.red.withValues(alpha: 0.1)
                                  : Theme.of(ctx).cardTheme.color,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                    isSelected ? GrindColors.red : _border(ctx),
                                width: isSelected ? 1.6 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    _SmallPill(
                                      label: '${split.frequency} DAYS/WEEK',
                                      color: GrindColors.red,
                                    ),
                                    _SmallPill(
                                      label: split.difficulty,
                                      color: GrindColors.neutralMark,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  split.name,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  split.description,
                                  style: TextStyle(
                                      fontSize: 12, color: _muted(ctx)),
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton.icon(
                                    onPressed: () {
                                      if (_recommendedSplit.id != split.id) {
                                        GrindHaptics.selection();
                                      }
                                      setState(() {
                                        _selectedSplitOverride = split;
                                        _trainingFrequency = split.frequency;
                                      });
                                      Navigator.of(ctx).pop();
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isSelected
                                          ? GrindColors.neutralMark
                                          : GrindColors.red,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: const Icon(Icons.check_rounded,
                                        size: 16),
                                    label: Text(
                                      isSelected
                                          ? 'Selected'
                                          : 'Select This Split',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  ({double bmi, String label, Color color}) _bmiInfo(
      double weightKg, double heightCm) {
    final meters = heightCm / 100.0;
    final bmi = meters <= 0 ? 0.0 : weightKg / (meters * meters);
    if (bmi < 18.5) {
      return (bmi: bmi, label: 'Underweight', color: GrindColors.neutralMark);
    }
    if (bmi < 25.0) {
      return (bmi: bmi, label: 'Healthy', color: GrindColors.neutralMark);
    }
    if (bmi < 30.0) {
      return (bmi: bmi, label: 'Overweight', color: GrindColors.neutralMark);
    }
    return (bmi: bmi, label: 'Obese', color: GrindColors.red);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (_view == 'summary') {
      return _buildSummaryScreen(context, state);
    }
    return _buildWizardScreen(context, state);
  }

  Widget _buildSummaryScreen(BuildContext context, AppState state) {
    final muted = _muted(context);
    final rec = _recommendedSplit;
    final goalObj = _goalOptions.firstWhere(
      (g) => g.id == _goal,
      orElse: () => _goalOptions.first,
    );
    final actObj = _activityOptions.firstWhere(
      (a) => a.id == _activityLevel,
      orElse: () => _activityOptions[2],
    );
    final expObj = _experienceOptions.firstWhere(
      (e) => e.id == _experienceLevel,
      orElse: () => _experienceOptions[1],
    );

    final plan = AppState.calculateFitnessPlan(
      weightKg: _parsedWeightKg,
      heightCm: _parsedHeightCm,
      age: _parsedAge,
      gender: _gender,
      activityLevel: _activityLevel,
      goal: _goal,
      trainingFrequency: _trainingFrequency,
    );

    final metricsGrid = <(String, String)>[
      ('Age', '$_parsedAge years'),
      ('Gender', '${_gender[0].toUpperCase()}${_gender.substring(1)}'),
      (
        'Height',
        _units == 'metric'
            ? '${_fmtNum(_parsedHeightCm)} cm'
            : '${_feetCtrl.text}ft ${_inchCtrl.text}in',
      ),
      ('Current weight', '${_fmtNum(_parsedWeightKg)} kg'),
      (
        'Target weight',
        _parsedTargetWeightKg != null
            ? '${_fmtNum(_parsedTargetWeightKg!)} kg'
            : 'Not set',
      ),
      ('Primary goal', goalObj.title),
      ('Training schedule', '$_trainingFrequency days per week'),
      ('Experience', expObj.title),
      ('Daily activity', actObj.title),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('YOUR FITNESS PROFILE'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: GrindColors.neutralMark.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'ACTIVE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: GrindPageContainer(
        maxWidth: 680,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            GrindLayout.gutter(context),
            12,
            GrindLayout.gutter(context),
            30,
          ),
          children: [
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? GrindColors.darkCard
                    : GrindColors.lightCard,
                gradient: Theme.of(context).brightness == Brightness.dark
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1F080E), GrindColors.darkCard],
                      )
                    : null,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? GrindColors.red.withValues(alpha: 0.42)
                      : GrindColors.lightBorder,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            color: GrindColors.red, size: 18),
                        SizedBox(width: 6),
                        Text(
                          'CURRENT RECOMMENDATION',
                          style: TextStyle(
                            color: GrindColors.red,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      rec.name,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_trainingFrequency training days / week • ${plan.targets.calories.round()} kcal target',
                      style: TextStyle(
                          fontSize: 13,
                          color: muted,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: List.generate(rec.days.length, (i) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Day ${i + 1}: ${rec.days[i]}',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: metricsGrid.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.15,
              ),
              itemBuilder: (_, idx) {
                final item = metricsGrid[idx];
                return Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          item.$1.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _resetting ? null : () => _confirmResetSetup(state),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Reset setup',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => setState(() {
                      _step = 0;
                      _view = 'wizard';
                    }),
                    style: FilledButton.styleFrom(
                      backgroundColor: GrindColors.red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.edit_rounded, size: 17),
                    label: const Text('Edit setup (8 steps)',
                        style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWizardScreen(BuildContext context, AppState state) {
    final surface = Theme.of(context).colorScheme.surface;
    final border = _border(context);
    final muted = _muted(context);

    return Scaffold(
      body: SafeArea(
        child: GrindPageContainer(
          maxWidth: 680,
          child: Column(
            children: [
              // Top bar matching website Screenshot ("Setup Step [1 of 8]" + Back + Progress line)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: _saving ? null : _prevStep,
                          style: IconButton.styleFrom(
                            backgroundColor: surface,
                            side: BorderSide(color: border),
                          ),
                          icon: Icon(
                            _step == 0
                                ? Icons.arrow_back_rounded
                                : Icons.chevron_left_rounded,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Semantics(
                            label: 'Step ${_step + 1} of $_totalSteps',
                            child: Row(
                              children: [
                                for (var index = 0;
                                    index < _totalSteps;
                                    index++)
                                  Expanded(
                                    child: Container(
                                      height: 3,
                                      margin: const EdgeInsets.only(right: 4),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(2),
                                        color: index <= _step
                                            ? GrindColors.red
                                            : border,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                      ],
                    ),
                  ],
                ),
              ),

              Expanded(
                child: AnimatedSwitcher(
                  duration: GrindLayout.motionDuration(
                    context,
                    const Duration(milliseconds: 220),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_step) {
                      0 => _buildStep1Welcome(state),
                      1 => _withBody(
                          measured: false,
                          child: _buildStep2Basics(muted, border)),
                      2 => _withBody(
                          measured: true,
                          child: _buildStep3BodyMetrics(muted, border)),
                      3 => _buildStep4Goal(muted, border),
                      4 => _buildStep5FrequencyAndExperience(muted, border),
                      5 => _buildStep6Activity(muted, border),
                      6 => _buildStep7Analyzing(muted),
                      _ => _buildStep8RecommendationReveal(muted, border),
                    },
                  ),
                ),
              ),

              if (_validationError.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: GrindColors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _validationError,
                      style: const TextStyle(
                        color: GrindColors.red,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),

              // Footer controls matching Onboarding.jsx
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  children: [
                    if (_step == 0)
                      const SizedBox.shrink()
                    else if (_step < 6)
                      Row(
                        children: [
                          Flexible(
                            // Shares the row only when large text needs it.
                            flex:
                                MediaQuery.textScalerOf(context).scale(10) > 13
                                    ? 1
                                    : 0,
                            child: OutlinedButton.icon(
                              onPressed: _saving ? null : _prevStep,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(116, 48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.chevron_left_rounded,
                                  size: 18),
                              label: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Previous Step',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: _saving ? null : _nextStep,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'Continue',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w900),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(Icons.chevron_right_rounded, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    else if (_step == 6)
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton.icon(
                          onPressed: () {
                            _cancelAnalysisTimers();
                            setState(() => _step = 7);
                          },
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: const Icon(Icons.chevron_right_rounded),
                          label: const Text('View Recommendation',
                              style: TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      )
                    else
                      Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed:
                                  _saving ? null : _openSplitBrowserSheet,
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.fitness_center_rounded,
                                  color: GrindColors.red, size: 18),
                              label: Text(
                                _selectedSplitOverride != null
                                    ? 'Choose Different Split'
                                    : 'Browse Other Splits',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: FilledButton.icon(
                              onPressed: _saving ? null : _completeSetup,
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: _saving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.auto_awesome_rounded,
                                      size: 19),
                              label: Text(
                                _saving ? 'Saving Plan...' : 'Accept & Start',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 15),
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline_rounded,
                            size: 13, color: muted),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Your metrics stay private and are used only for your plan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Step 1 of 8: Welcome card matching screenshot
  Widget _buildStep1Welcome(AppState state) {
    final name = (state.currentUser?.name ?? 'Athlete')
        .trim()
        .split(RegExp(r'\s+'))
        .first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      children: [
        GrindTrainingHero(
          photo: GrindPhoto.ember,
          minimumHeight: 330,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Build your training log',
                  style: GrindText.heroDisplay(context, color: Colors.white)),
              const SizedBox(height: 8),
              Text(
                'Set your goals, $name. Keep your routines, lifts and progress in one place.',
                style: GrindText.body(context, color: const Color(0xFFE8DFDB)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: _nextStep, child: const Text('Get started')),
      ],
    );
  }

  /// Keeps the live body in view above the fields, also with the keyboard open.
  Widget _withBody({required bool measured, required Widget child}) {
    final height = _heightCmValue;
    final weight = _toKg(_weightCtrl.text);
    final validHeight = height >= 100 && height <= 250;
    if (validHeight) _bodyHeight = height;
    if (weight >= 25 && weight <= 350) _bodyWeight = weight;
    final fat = _parsedBodyFat;
    return LayoutBuilder(builder: (context, constraints) {
      final stage = (constraints.maxHeight * .48).clamp(0.0, 360.0);
      return Column(
        children: [
          if (stage >= 120)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: SizedBox(
                height: stage,
                width: double.infinity,
                child: Athlete3D(
                  gender: _gender,
                  portrait: !measured,
                  heightCm: _bodyHeight,
                  weightKg: _bodyWeight,
                  bodyFat: fat != null && fat >= 3 && fat <= 65 ? fat : null,
                  age: switch (int.tryParse(_ageCtrl.text.trim())) {
                    final age? when age >= 13 && age <= 100 => age,
                    _ => null,
                  },
                  heightLabel: !measured || !validHeight
                      ? null
                      : _units == 'metric'
                          ? '${_fmtNum(height)} cm'
                          : '${_feetCtrl.text} ft ${_inchCtrl.text.isEmpty ? '0' : _inchCtrl.text} in',
                ),
              ),
            ),
          Expanded(child: child),
        ],
      );
    });
  }

  // Step 2 of 8: Gender & Age
  Widget _buildStep2Basics(Color muted, Color border) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.person_outline_rounded,
              color: GrindColors.red, size: 32),
        ),
        const SizedBox(height: 10),
        const Text('First, the basics',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('These details keep your calorie calculation accurate.',
            style: TextStyle(fontSize: 13.5, color: muted)),
        const SizedBox(height: 18),
        ..._genderOptions.map((g) {
          final selected = _gender == g.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                  color: selected ? GrindColors.red : border,
                  width: selected ? 1.8 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => GrindHaptics.select(_gender, g.id, (next) {
                setState(() {
                  _gender = next;
                  _validationError = '';
                });
              }),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: selected
                            ? GrindColors.red
                            : Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(g.icon,
                          color: selected ? Colors.white : muted, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.label,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          Text('Select',
                              style: TextStyle(fontSize: 12, color: muted)),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_rounded, color: GrindColors.red),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
        TextField(
          controller: _ageCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Age *',
            suffixText: 'years',
            hintText: '13 - 100',
          ),
          // The body ages with the number.
          onChanged: (_) => setState(() => _validationError = ''),
        ),
      ],
    );
  }

  // Step 3 of 8: Body Metrics with Metric/Imperial switch + Live BMI
  Widget _buildStep3BodyMetrics(Color muted, Color border) {
    final hCm = _heightCmValue;
    final wKg = _toKg(_weightCtrl.text);
    final bmiData = (wKg >= 25 && hCm >= 100) ? _bmiInfo(wKg, hCm) : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        Row(
          children: [
            const Icon(Icons.straighten_rounded,
                color: GrindColors.red, size: 30),
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: ['metric', 'imperial'].map((u) {
                  final active = _units == u;
                  return InkWell(
                    onTap: () => _switchUnits(u),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: active ? GrindColors.red : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        u[0].toUpperCase() + u.substring(1),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: active ? Colors.white : muted,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text('Body metrics',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Stored in metric units so progress stays consistent everywhere.',
            style: TextStyle(fontSize: 13, color: muted)),
        const SizedBox(height: 16),
        if (_units == 'metric')
          TextField(
            controller: _heightCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration:
                const InputDecoration(labelText: 'Height *', suffixText: 'cm'),
            onChanged: (_) => setState(() {}),
          )
        else
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _feetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Height *', suffixText: 'ft'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _inchCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Inches', suffixText: 'in'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _weightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Current weight *',
            suffixText: _units == 'metric' ? 'kg' : 'lb',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _targetWeightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Target weight (optional)',
            suffixText: _units == 'metric' ? 'kg' : 'lb',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bodyFatCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Body fat % (optional)',
            suffixText: '%',
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (bmiData != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: bmiData.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.monitor_weight_rounded, color: bmiData.color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Live BMI: ${bmiData.bmi.toStringAsFixed(1)} (${bmiData.label})',
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // Step 4 of 8: Mission / Goal
  Widget _buildStep4Goal(Color muted, Color border) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.local_fire_department_rounded,
              color: GrindColors.red, size: 32),
        ),
        const SizedBox(height: 10),
        const Text("What's the mission?",
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Pick your primary physique or strength focus.',
            style: TextStyle(fontSize: 13.5, color: muted)),
        const SizedBox(height: 16),
        ..._goalOptions.map((opt) {
          final selected = _goal == opt.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                  color: selected ? GrindColors.red : border,
                  width: selected ? 1.8 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => GrindHaptics.select(_goal, opt.id, (next) {
                setState(() {
                  _goal = next;
                  _validationError = '';
                });
              }),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selected
                            ? GrindColors.red
                            : Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(opt.icon,
                          color: selected ? Colors.white : opt.color, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(opt.title,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          Text(opt.subtitle,
                              style: TextStyle(fontSize: 12.5, color: muted)),
                          const SizedBox(height: 4),
                          Text(
                            opt.delta,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: opt.color),
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_rounded, color: GrindColors.red),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // Step 5 of 8: How often can you train? & Experience
  Widget _buildStep5FrequencyAndExperience(Color muted, Color border) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.fitness_center_rounded,
              color: GrindColors.red, size: 32),
        ),
        const SizedBox(height: 10),
        const Text('How often can you train?',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Days per week',
                        style: TextStyle(
                            fontSize: 14,
                            color: muted,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$_trainingFrequency',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: GrindColors.red,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _trainingFrequency.toDouble(),
                  min: 1,
                  max: 7,
                  divisions: 6,
                  activeColor: GrindColors.red,
                  onChanged: (v) => GrindHaptics.select(
                    _trainingFrequency,
                    v.round(),
                    (next) => setState(() {
                      _trainingFrequency = next;
                      _selectedSplitOverride = null;
                    }),
                  ),
                ),
                Text(
                  "We'll recommend ${_recommendedSplit.name}.",
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text('Training experience',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        ..._experienceOptions.map((opt) {
          final selected = _experienceLevel == opt.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                  color: selected ? GrindColors.red : border,
                  width: selected ? 1.8 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => GrindHaptics.select(_experienceLevel, opt.id,
                  (next) => setState(() => _experienceLevel = next)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(opt.title,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          Text(opt.subtitle,
                              style: TextStyle(fontSize: 12, color: muted)),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_rounded, color: GrindColors.red),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // Step 6 of 8: Daily activity level
  Widget _buildStep6Activity(Color muted, Color border) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.bolt_rounded, color: GrindColors.red, size: 32),
        ),
        const SizedBox(height: 10),
        const Text('Daily activity level',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Count life outside planned workouts.',
            style: TextStyle(fontSize: 13.5, color: muted)),
        const SizedBox(height: 16),
        ..._activityOptions.map((opt) {
          final selected = _activityLevel == opt.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                  color: selected ? GrindColors.red : border,
                  width: selected ? 1.8 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => GrindHaptics.select(_activityLevel, opt.id, (next) {
                setState(() {
                  _activityLevel = next;
                  _validationError = '';
                });
              }),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(opt.title,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800)),
                              _SmallPill(
                                  label: opt.mult,
                                  color: GrindColors.neutralMark),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(opt.subtitle,
                              style: TextStyle(fontSize: 12.5, color: muted)),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_rounded, color: GrindColors.red),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // Step 7 of 8: Analyzing profile animated state
  Widget _buildStep7Analyzing(Color muted) {
    const msgs = [
      'Analyzing body composition...',
      'Calculating optimal split...',
      'Building your plan...',
    ];
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: GrindColors.red.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.psychology_rounded,
                  color: GrindColors.red, size: 42),
            ),
            const SizedBox(height: 22),
            const Text(
              'Analyzing your profile...',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: const LinearProgressIndicator(
                minHeight: 7,
                valueColor: AlwaysStoppedAnimation<Color>(GrindColors.red),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              msgs[_analysisMsgIdx],
              style: TextStyle(
                  fontSize: 14, color: muted, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  // Step 8 of 8: Reveal Recommended Split & Targets
  Widget _buildStep8RecommendationReveal(Color muted, Color border) {
    final split = _recommendedSplit;
    final plan = AppState.calculateFitnessPlan(
      weightKg: _parsedWeightKg,
      heightCm: _parsedHeightCm,
      age: _parsedAge,
      gender: _gender,
      activityLevel: _activityLevel,
      goal: _goal,
      trainingFrequency: _trainingFrequency,
    );
    final t = plan.targets;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        Center(
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 38,
            color: _selectedSplitOverride != null
                ? GrindColors.neutralMark
                : GrindColors.red,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            _selectedSplitOverride != null
                ? 'SELECTED TRAINING SPLIT'
                : 'YOUR RECOMMENDED SPLIT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              color: _selectedSplitOverride != null
                  ? GrindColors.neutralMark
                  : GrindColors.red,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          split.name,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          '$_trainingFrequency focused training days per week',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 13.5, color: muted, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        ...List.generate(split.days.length, (i) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: GrindColors.red.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: GrindColors.red,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    split.days[i],
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [GrindColors.redDark, GrindColors.red],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Text(
                '${t.calories.round()} kcal / day  •  TDEE ${plan.tdee}  •  BMR ${plan.bmr}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                'Protein ${t.protein.round()}g  •  Carbs ${t.carbs.round()}g  •  Fat ${t.fat.round()}g',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  Color _muted(BuildContext ctx) => Theme.of(ctx).brightness == Brightness.dark
      ? GrindColors.darkMuted
      : GrindColors.lightMuted;

  Color _border(BuildContext ctx) => Theme.of(ctx).brightness == Brightness.dark
      ? GrindColors.darkBorder
      : GrindColors.lightBorder;
}

class _SmallPill extends StatelessWidget {
  final String label;
  final Color color;

  const _SmallPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style:
            TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900),
      ),
    );
  }
}

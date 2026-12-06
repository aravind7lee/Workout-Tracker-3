import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<({String id, String title, String subtitle, String delta, IconData icon, Color color})>
      _goalOptions = [
    (
      id: 'deficit',
      title: 'Fat Loss / Cut',
      subtitle: 'Lean down while preserving hard-earned muscle mass',
      delta: '-450 kcal/day • High Protein',
      icon: Icons.local_fire_department_rounded,
      color: GrindColors.red,
    ),
    (
      id: 'bulk',
      title: 'Muscle Gain / Bulk',
      subtitle: 'Steady caloric surplus for maximum hypertrophy & size',
      delta: '+300 kcal/day • Growth Surplus',
      icon: Icons.fitness_center_rounded,
      color: GrindColors.emerald,
    ),
    (
      id: 'maintenance',
      title: 'Maintain & Tone',
      subtitle: 'Sustain current physique, energy & athletic performance',
      delta: 'Maintenance TDEE • Balanced',
      icon: Icons.balance_rounded,
      color: GrindColors.blue,
    ),
    (
      id: 'strength',
      title: 'Peak Strength',
      subtitle: 'Fuel heavy compound lifts & progressive PR breakthroughs',
      delta: '+300 kcal/day • Power Focus',
      icon: Icons.bolt_rounded,
      color: GrindColors.amber,
    ),
    (
      id: 'recomposition',
      title: 'Body Recomposition',
      subtitle: 'Simultaneously trim fat & build lean muscle tissue',
      delta: '-150 kcal/day • Precision Cut',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFF8B5CF6),
    ),
  ];

  static const List<({String id, String title, String subtitle, String mult})> _activityOptions = [
    (
      id: 'sedentary',
      title: 'Sedentary',
      subtitle: 'Desk job with minimal daily walking or movement',
      mult: '1.2× BMR',
    ),
    (
      id: 'light',
      title: 'Lightly Active',
      subtitle: 'Light exercise or sports 1–3 days per week',
      mult: '1.375× BMR',
    ),
    (
      id: 'moderate',
      title: 'Moderately Active',
      subtitle: 'Consistent training 3–5 days per week',
      mult: '1.55× BMR',
    ),
    (
      id: 'very',
      title: 'Very Active',
      subtitle: 'Intense lifting or conditioning 6–7 days per week',
      mult: '1.725× BMR',
    ),
    (
      id: 'extra',
      title: 'Extra Active / Athlete',
      subtitle: 'Two-a-day training or physically demanding job',
      mult: '1.9× BMR',
    ),
  ];

  static const List<({String id, String title, String subtitle})> _experienceOptions = [
    (id: 'beginner', title: 'Beginner', subtitle: '< 1 yr lifting'),
    (id: 'intermediate', title: 'Intermediate', subtitle: '1–3 yrs lifting'),
    (id: 'advanced', title: 'Advanced', subtitle: '3+ yrs lifting'),
  ];

  static const List<({String id, String label, IconData icon})> _genderOptions = [
    (id: 'male', label: 'Male', icon: Icons.male_rounded),
    (id: 'female', label: 'Female', icon: Icons.female_rounded),
    (id: 'other', label: 'Other', icon: Icons.transgender_rounded),
  ];

  final GlobalKey<FormState> _metricsFormKey = GlobalKey<FormState>();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _heightCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _targetWeightCtrl = TextEditingController();
  final TextEditingController _bodyFatCtrl = TextEditingController();

  int _step = 0;
  String _goal = 'maintenance';
  String _activityLevel = 'moderate';
  String _experienceLevel = 'intermediate';
  int _trainingFrequency = 4;
  String _gender = 'male';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final user = state.currentUser;

    final validGoals = _goalOptions.map((g) => g.id).toSet();
    final validActivity = _activityOptions.map((a) => a.id).toSet();
    final validExp = _experienceOptions.map((e) => e.id).toSet();
    final validGenders = _genderOptions.map((g) => g.id).toSet();

    if (user != null) {
      if (validGoals.contains(user.goal)) _goal = user.goal;
      if (validActivity.contains(user.activityLevel)) _activityLevel = user.activityLevel;
      if (validExp.contains(user.experienceLevel)) _experienceLevel = user.experienceLevel;
      _trainingFrequency = user.trainingFrequency.clamp(1, 7);
      if (validGenders.contains(user.gender)) _gender = user.gender;
    }

    _ageCtrl.text = (user?.age ?? 25).toString();
    _heightCtrl.text = user?.heightCm != null ? _fmtNum(user!.heightCm!) : '175';
    final fallbackWeight = state.bodyMetrics.isNotEmpty ? state.bodyMetrics.first.weight : 75.0;
    final initialWeight = user?.currentWeightKg ?? fallbackWeight;
    _weightCtrl.text = _fmtNum(initialWeight);
    if (user?.targetWeightKg != null) {
      _targetWeightCtrl.text = _fmtNum(user!.targetWeightKg!);
    }
    if (user?.bodyFatPercentage != null) {
      _bodyFatCtrl.text = _fmtNum(user!.bodyFatPercentage!);
    }
  }

  @override
  void dispose() {
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _targetWeightCtrl.dispose();
    _bodyFatCtrl.dispose();
    super.dispose();
  }

  int get _parsedAge => (int.tryParse(_ageCtrl.text.trim()) ?? 25).clamp(13, 100);
  double get _parsedHeight => (double.tryParse(_heightCtrl.text.trim()) ?? 175).clamp(100, 250);
  double get _parsedWeight => (double.tryParse(_weightCtrl.text.trim()) ?? 75).clamp(25, 350);

  double? get _parsedTargetWeight {
    final raw = _targetWeightCtrl.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  double? get _parsedBodyFat {
    final raw = _bodyFatCtrl.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  bool _validateMetricsStep() {
    if (_step == 2) {
      return _metricsFormKey.currentState?.validate() ?? false;
    }
    final age = int.tryParse(_ageCtrl.text.trim());
    final height = double.tryParse(_heightCtrl.text.trim());
    final weight = double.tryParse(_weightCtrl.text.trim());
    final target = _parsedTargetWeight;
    final bf = _parsedBodyFat;

    if (age == null || age < 13 || age > 100) return false;
    if (height == null || height < 100 || height > 250) return false;
    if (weight == null || weight < 25 || weight > 350) return false;
    if (_targetWeightCtrl.text.trim().isNotEmpty && (target == null || target < 25 || target > 350)) {
      return false;
    }
    if (_bodyFatCtrl.text.trim().isNotEmpty && (bf == null || bf < 3 || bf > 65)) {
      return false;
    }
    return true;
  }

  void _goNext() {
    if (_step == 2) {
      if (!(_metricsFormKey.currentState?.validate() ?? false)) {
        return;
      }
      FocusScope.of(context).unfocus();
    }
    if (_step < 3) {
      setState(() => _step++);
    }
  }

  void _goBack() {
    if (_step > 0) {
      setState(() => _step--);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(false);
    }
  }

  void _jumpToStep(int target) {
    if (target == _step) return;
    if (target == 3 && !_validateMetricsStep()) {
      setState(() => _step = 2);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _metricsFormKey.currentState?.validate();
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step = target);
  }

  Future<void> _applyAndSave() async {
    if (_saving) return;
    if (!_validateMetricsStep()) {
      setState(() => _step = 2);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _metricsFormKey.currentState?.validate();
      });
      return;
    }

    setState(() => _saving = true);
    final state = context.read<AppState>();
    try {
      await state.completeOnboarding(
        goal: _goal,
        activityLevel: _activityLevel,
        experienceLevel: _experienceLevel,
        trainingFrequency: _trainingFrequency,
        age: _parsedAge,
        gender: _gender,
        heightCm: _parsedHeight,
        currentWeightKg: _parsedWeight,
        targetWeightKg: _parsedTargetWeight,
        bodyFatPercentage: _parsedBodyFat,
      );
      if (!mounted) return;
      final msg = state.isCloudUser && state.isOnline
          ? 'Fitness profile & macro targets saved & synced!'
          : 'Fitness profile & macro targets saved offline!';
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(msg)));
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save setup: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  ({double bmi, String label, Color color}) _bmiInfo(double weightKg, double heightCm) {
    final meters = heightCm / 100.0;
    final bmi = meters <= 0 ? 0.0 : weightKg / (meters * meters);
    if (bmi < 18.5) {
      return (bmi: bmi, label: 'Underweight', color: GrindColors.blue);
    }
    if (bmi < 25.0) {
      return (bmi: bmi, label: 'Healthy', color: GrindColors.emerald);
    }
    if (bmi < 30.0) {
      return (bmi: bmi, label: 'Overweight', color: GrindColors.amber);
    }
    return (bmi: bmi, label: 'Obese', color: GrindColors.red);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? GrindColors.darkSurface : GrindColors.lightSurface;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    const stepTitles = ['Goal', 'Activity', 'Metrics', 'Plan'];

    return Scaffold(
      appBar: AppBar(
        title: const Text('FITNESS PROFILE & TDEE'),
        leading: IconButton(
          onPressed: _saving ? null : _goBack,
          icon: Icon(_step == 0 ? Icons.close_rounded : Icons.arrow_back_rounded),
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            decoration: BoxDecoration(
              color: surface,
              border: Border(bottom: BorderSide(color: border)),
            ),
            child: Column(
              children: [
                Row(
                  children: List.generate(4, (index) {
                    final active = index == _step;
                    final done = index < _step;
                    return Expanded(
                      child: GestureDetector(
                        onTap: _saving ? null : () => _jumpToStep(index),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 4,
                                    margin: EdgeInsets.only(right: index < 3 ? 6 : 0),
                                    decoration: BoxDecoration(
                                      color: done || active
                                          ? GrindColors.red
                                          : border,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${index + 1}. ${stepTitles[index]}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: active || done ? FontWeight.w800 : FontWeight.w600,
                                color: active
                                    ? GrindColors.red
                                    : (done ? null : muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: switch (_step) {
                  0 => _buildStep1Goal(muted, border),
                  1 => _buildStep2Activity(muted, border),
                  2 => _buildStep3Metrics(muted, border),
                  _ => _buildStep4Summary(muted, border),
                },
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: BoxDecoration(
                color: surface,
                border: Border(top: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    OutlinedButton(
                      onPressed: _saving ? null : _goBack,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(96, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Back', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : (_step < 3 ? _goNext : _applyAndSave),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(_step < 3 ? Icons.arrow_forward_rounded : Icons.check_circle_rounded),
                      label: Text(
                        _step < 3
                            ? 'Continue'
                            : (_saving ? 'Saving Setup...' : 'Apply & Save Fitness Setup'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: GrindColors.red,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Goal(Color muted, Color border) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const Text(
          'What is your primary goal?',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'We calibrate your daily calories, protein targets, and training split automatically.',
          style: TextStyle(fontSize: 13.5, color: muted),
        ),
        const SizedBox(height: 18),
        ..._goalOptions.map((opt) {
          final selected = _goal == opt.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: selected ? opt.color : border,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _goal = opt.id),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: opt.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(opt.icon, color: opt.color, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            opt.subtitle,
                            style: TextStyle(fontSize: 12.5, color: muted),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: opt.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              opt.delta,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: opt.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: selected ? opt.color : muted,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStep2Activity(Color muted, Color border) {
    final splitPreview = _trainingFrequency >= 6
        ? 'Push / Pull / Legs (6-Day)'
        : _trainingFrequency >= 4
            ? 'Upper / Lower Split (4-Day)'
            : 'Full Body Strength (3-Day)';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const Text(
          'Activity & Training Rhythm',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'Select your daily activity level, lifting experience, and weekly training days.',
          style: TextStyle(fontSize: 13.5, color: muted),
        ),
        const SizedBox(height: 18),
        Text(
          'DAILY ACTIVITY LEVEL',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
            color: muted,
          ),
        ),
        const SizedBox(height: 8),
        ..._activityOptions.map((opt) {
          final selected = _activityLevel == opt.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: selected ? GrindColors.red : border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _activityLevel = opt.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                opt.title,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: GrindColors.blue.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  opt.mult,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: GrindColors.blue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            opt.subtitle,
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: selected ? GrindColors.red : muted,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 16),
        Text(
          'EXPERIENCE LEVEL',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
            color: muted,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: _experienceOptions.map((opt) {
            final selected = _experienceLevel == opt.id;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: opt.id == 'advanced' ? 0 : 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _experienceLevel = opt.id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? GrindColors.red.withValues(alpha: 0.14)
                          : Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? GrindColors.red : border,
                        width: selected ? 1.6 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          opt.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: selected ? GrindColors.red : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          opt.subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'TRAINING FREQUENCY',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: GrindColors.red.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '$_trainingFrequency day${_trainingFrequency == 1 ? '' : 's'}/week',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: GrindColors.red,
                        ),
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
                  label: '$_trainingFrequency days',
                  onChanged: (val) => setState(() => _trainingFrequency = val.round()),
                ),
                Text(
                  'Suggested Split: $splitPreview',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Metrics(Color muted, Color border) {
    final w = double.tryParse(_weightCtrl.text.trim());
    final h = double.tryParse(_heightCtrl.text.trim());
    final bmiData = (w != null && h != null && w >= 25 && h >= 100)
        ? _bmiInfo(w, h)
        : null;

    return Form(
      key: _metricsFormKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          const Text(
            'Your Body Metrics',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            'Used with the Mifflin-St Jeor equation to compute exact BMR, TDEE, and macro targets.',
            style: TextStyle(fontSize: 13.5, color: muted),
          ),
          const SizedBox(height: 18),
          Text(
            'GENDER',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
              color: muted,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: _genderOptions.map((g) {
              final selected = _gender == g.id;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: g.id == 'other' ? 0 : 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _gender = g.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? GrindColors.red.withValues(alpha: 0.14)
                            : Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? GrindColors.red : border,
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            g.icon,
                            size: 18,
                            color: selected ? GrindColors.red : muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            g.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: selected ? GrindColors.red : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _ageCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Age *',
                    suffixText: 'yrs',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    if (n == null || n < 13 || n > 100) {
                      return '13–100 yrs';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _heightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Height *',
                    suffixText: 'cm',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    if (n == null || n < 100 || n > 250) {
                      return '100–250 cm';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Current Weight *',
                    suffixText: 'kg',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    if (n == null || n < 25 || n > 350) {
                      return '25–350 kg';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _targetWeightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Target Weight',
                    hintText: 'Optional',
                    suffixText: 'kg',
                  ),
                  validator: (v) {
                    final trimmed = (v ?? '').trim();
                    if (trimmed.isEmpty) return null;
                    final n = double.tryParse(trimmed);
                    if (n == null || n < 25 || n > 350) {
                      return '25–350 kg';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _bodyFatCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Body Fat Percentage (optional)',
              hintText: 'e.g. 16.5',
              suffixText: '%',
            ),
            validator: (v) {
              final trimmed = (v ?? '').trim();
              if (trimmed.isEmpty) return null;
              final n = double.tryParse(trimmed);
              if (n == null || n < 3 || n > 65) {
                return 'Enter 3–65%';
              }
              return null;
            },
          ),
          if (bmiData != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: bmiData.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bmiData.color.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.monitor_weight_rounded, color: bmiData.color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Live BMI: ${bmiData.bmi.toStringAsFixed(1)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Classification: ${bmiData.label}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: bmiData.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStep4Summary(Color muted, Color border) {
    final plan = AppState.calculateFitnessPlan(
      weightKg: _parsedWeight,
      heightCm: _parsedHeight,
      age: _parsedAge,
      gender: _gender,
      activityLevel: _activityLevel,
      goal: _goal,
      trainingFrequency: _trainingFrequency,
    );
    final bmi = _bmiInfo(_parsedWeight, _parsedHeight);
    final targets = plan.targets;
    final pCal = targets.protein * 4;
    final cCal = targets.carbs * 4;
    final fCal = targets.fat * 9;
    final totalMacroCal = (pCal + cCal + fCal).clamp(1.0, 100000.0);
    final pPct = ((pCal / totalMacroCal) * 100).round();
    final cPct = ((cCal / totalMacroCal) * 100).round();
    final fPct = (100 - pPct - cPct).clamp(0, 100);
    final goalLabel = _goalOptions.firstWhere((g) => g.id == _goal).title;
    final actLabel = _activityOptions.firstWhere((a) => a.id == _activityLevel).title;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const Text(
          'Your Personalized Blueprint',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'Review your calculated nutrition targets and recommended training structure.',
          style: TextStyle(fontSize: 13.5, color: muted),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [GrindColors.redDark, GrindColors.red],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      goalLabel.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.bolt_rounded, color: Colors.white),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${targets.calories.round()} kcal / day',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Recommended Split: ${plan.recommendedSplit}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _BlueprintStatTile(
                label: 'BMR',
                value: '${plan.bmr} kcal',
                subtitle: 'Resting burn',
                color: GrindColors.blue,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BlueprintStatTile(
                label: 'TDEE',
                value: '${plan.tdee} kcal',
                subtitle: 'Maintenance',
                color: GrindColors.amber,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BlueprintStatTile(
                label: 'BMI',
                value: bmi.bmi.toStringAsFixed(1),
                subtitle: bmi.label,
                color: bmi.color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'DAILY MACRO TARGETS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        Expanded(
                          flex: pPct.clamp(1, 98),
                          child: Container(color: GrindColors.red),
                        ),
                        Expanded(
                          flex: cPct.clamp(1, 98),
                          child: Container(color: GrindColors.amber),
                        ),
                        Expanded(
                          flex: fPct.clamp(1, 98),
                          child: Container(color: GrindColors.emerald),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _MacroChip(
                        label: 'Protein',
                        grams: '${targets.protein.round()}g',
                        pct: '$pPct%',
                        color: GrindColors.red,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MacroChip(
                        label: 'Carbs',
                        grams: '${targets.carbs.round()}g',
                        pct: '$cPct%',
                        color: GrindColors.amber,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MacroChip(
                        label: 'Fat',
                        grams: '${targets.fat.round()}g',
                        pct: '$fPct%',
                        color: GrindColors.emerald,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PROFILE SUMMARY',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 10),
                _SummaryRow(label: 'Activity', value: actLabel, muted: muted),
                _SummaryRow(
                  label: 'Experience',
                  value: '${_experienceLevel[0].toUpperCase()}${_experienceLevel.substring(1)}',
                  muted: muted,
                ),
                _SummaryRow(
                  label: 'Schedule',
                  value: '$_trainingFrequency days / week',
                  muted: muted,
                ),
                _SummaryRow(
                  label: 'Measurements',
                  value: '${_fmtNum(_parsedWeight)} kg • ${_fmtNum(_parsedHeight)} cm • $_parsedAge yrs',
                  muted: muted,
                ),
                if (_parsedTargetWeight != null)
                  _SummaryRow(
                    label: 'Target Weight',
                    value: '${_fmtNum(_parsedTargetWeight!)} kg',
                    muted: muted,
                  ),
                if (_parsedBodyFat != null)
                  _SummaryRow(
                    label: 'Body Fat',
                    value: '${_fmtNum(_parsedBodyFat!)}%',
                    muted: muted,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BlueprintStatTile extends StatelessWidget {
  const _BlueprintStatTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: muted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({
    required this.label,
    required this.grams,
    required this.pct,
    required this.color,
  });

  final String label;
  final String grams;
  final String pct;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        children: [
          Text(
            grams,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$label ($pct)',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.muted,
  });

  final String label;
  final String value;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: muted)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

String _fmtNum(double v) => v == v.truncateToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

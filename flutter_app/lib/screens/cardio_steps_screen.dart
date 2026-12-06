import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/gps_tracker_service.dart';
import '../services/step_tracker_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class CardioStepsScreen extends StatefulWidget {
  const CardioStepsScreen({super.key});

  @override
  State<CardioStepsScreen> createState() => _CardioStepsScreenState();
}

class _CardioStepsScreenState extends State<CardioStepsScreen> {
  static const List<({String label, IconData icon})> _activities = [
    (label: 'Running', icon: Icons.directions_run_rounded),
    (label: 'Walking', icon: Icons.directions_walk_rounded),
    (label: 'Cycling', icon: Icons.directions_bike_rounded),
    (label: 'HIIT', icon: Icons.flash_on_rounded),
    (label: 'Rowing', icon: Icons.rowing_rounded),
    (label: 'Jump Rope', icon: Icons.fitness_center_rounded),
  ];

  static const List<String> _intensities = ['Low', 'Moderate', 'Vigorous', 'Intervals'];
  static const List<String> _historyFilters = ['All', 'Measured', 'GPS Route', 'Manual'];

  String _historyFilter = 'All';
  bool _submittingSession = false;

  String _formatClock(int seconds) {
    final hrs = seconds ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hrs > 0) {
      return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatInt(int value) {
    final s = value.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      b.write(s[i]);
      if ((s.length - i) > 1 && (s.length - i) % 3 == 1) {
        b.write(',');
      }
    }
    return b.toString();
  }

  String _formatPace(int seconds, double distanceKm, {required bool isImperial}) {
    final dist = isImperial ? distanceKm * 0.621371 : distanceKm;
    if (dist < 0.05 || seconds <= 0) return '--:--';
    final totalPaceSec = (seconds / dist).round();
    final mins = totalPaceSec ~/ 60;
    final secs = totalPaceSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')} /${isImperial ? 'mi' : 'km'}';
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openEditStepGoalDialog(AppState state) async {
    final ctrl = TextEditingController(text: '${state.dailyStepGoal}');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daily Step Goal', style: TextStyle(fontWeight: FontWeight.w900)),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Target steps per day',
              hintText: 'e.g. 8000',
              suffixText: 'steps',
            ),
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null || n < 1000 || n > 100000) {
                return 'Enter a goal between 1,000 and 100,000';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(ctx).pop(int.parse(ctrl.text.trim()));
              }
            },
            child: const Text('Save Goal'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (saved != null) {
      await state.setDailyStepGoal(saved);
      _showSnack('Daily step goal set to ${_formatInt(saved)} steps.');
    }
  }

  Future<void> _openManualStepsSheet(AppState state) async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final inset = MediaQuery.of(ctx).viewInsets.bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 18 + inset),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Log Manual Steps',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Use when tracking walks or treadmill blocks without your phone in pocket. Manual steps are labeled separately from hardware sensor steps.',
                    style: GrindText.caption(ctx),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Steps to Add',
                      hintText: 'e.g. 2500',
                      prefixIcon: Icon(Icons.directions_walk_rounded),
                    ),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 1 || n > 100000) {
                        return 'Enter steps between 1 and 100,000';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [500, 1000, 2500, 5000]
                        .map(
                          (preset) => ActionChip(
                            label: Text('+${_formatInt(preset)}'),
                            onPressed: () => ctrl.text = '$preset',
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: GrindColors.cyan),
                      onPressed: () {
                        if (formKey.currentState?.validate() == true) {
                          Navigator.of(ctx).pop(int.parse(ctrl.text.trim()));
                        }
                      },
                      child: const Text('Add Manual Steps'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    ctrl.dispose();

    if (added != null && added > 0) {
      await state.addManualSteps(added);
      _showSnack('Added ${_formatInt(added)} manual steps.');
    }
  }

  Future<void> _openLogCardioModal(
    AppState state, {
    required bool fromLiveTimer,
  }) async {
    if (_submittingSession) return;
    final elapsedSec = state.cardioElapsedSeconds;
    final defaultMinutes = fromLiveTimer ? ((elapsedSec / 60).ceil().clamp(1, 1440)) : 30;
    final isImperial = state.settings.units == 'imperial';
    final capturedGpsKm = fromLiveTimer ? state.gpsDistanceKm : 0.0;
    final capturedRoute = fromLiveTimer ? List<CardioRoutePoint>.from(state.gpsRoutePoints) : const <CardioRoutePoint>[];
    final hasGpsCaptured = capturedGpsKm > 0.005 || capturedRoute.length >= 2;

    final titleCtrl = TextEditingController(text: '${state.cardioActivityType} Session');
    final durationCtrl = TextEditingController(text: '$defaultMinutes');
    final distCtrl = TextEditingController(
      text: hasGpsCaptured
          ? (isImperial ? capturedGpsKm * 0.621371 : capturedGpsKm).toStringAsFixed(2)
          : '',
    );
    final calCtrl = TextEditingController();
    final hrCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String modalActivity = state.cardioActivityType;
    String modalIntensity = state.cardioIntensity;
    bool saving = false;

    final savedRecord = await showModalBottomSheet<CardioSessionRecord>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final inset = MediaQuery.of(ctx).viewInsets.bottom;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 18 + inset),
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: GrindColors.mutedOf(ctx).withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                fromLiveTimer ? 'Save Cardio Session' : 'Log Cardio Session',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                              ),
                            ),
                            GrindStatusBadge(
                              label: fromLiveTimer ? 'Timer Measured' : 'Manual Log',
                              icon: fromLiveTimer ? Icons.timer_rounded : Icons.edit_note_rounded,
                              color: fromLiveTimer ? GrindColors.cyan : GrindColors.amber,
                              compact: true,
                            ),
                          ],
                        ),
                        if (hasGpsCaptured) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: GrindColors.emerald.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(GrindRadii.md),
                              border: Border.all(color: GrindColors.emerald.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.route_rounded, color: GrindColors.emerald, size: 17),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'GPS measured ${(isImperial ? capturedGpsKm * 0.621371 : capturedGpsKm).toStringAsFixed(2)} ${isImperial ? 'mi' : 'km'} across ${capturedRoute.length} points.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: GrindColors.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: titleCtrl,
                          decoration: const InputDecoration(labelText: 'Session Title'),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _activities.map((a) {
                              final sel = modalActivity == a.label;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  avatar: Icon(a.icon, size: 15, color: sel ? Colors.white : null),
                                  label: Text(a.label),
                                  selected: sel,
                                  selectedColor: GrindColors.red,
                                  labelStyle: TextStyle(
                                    color: sel ? Colors.white : null,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) {
                                    setSheet(() {
                                      modalActivity = a.label;
                                      titleCtrl.text = '${a.label} Session';
                                    });
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: durationCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                decoration: const InputDecoration(labelText: 'Duration (min)'),
                                validator: (v) {
                                  final m = int.tryParse((v ?? '').trim());
                                  if (m == null || m < 1 || m > 1440) {
                                    return '1-1440 min';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: distCtrl,
                                readOnly: hasGpsCaptured,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  labelText: 'Distance (${isImperial ? 'mi' : 'km'})',
                                  hintText: hasGpsCaptured ? 'GPS measured' : 'Optional',
                                  helperText: hasGpsCaptured ? 'Measured by GPS' : null,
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
                                controller: calCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                decoration: const InputDecoration(
                                  labelText: 'Calories (kcal)',
                                  hintText: 'Optional',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: hrCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                decoration: const InputDecoration(
                                  labelText: 'Avg HR (bpm)',
                                  hintText: 'Optional',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _intensities.map((level) {
                            final sel = modalIntensity == level;
                            return ChoiceChip(
                              label: Text(level),
                              selected: sel,
                              selectedColor: GrindColors.cyan,
                              labelStyle: TextStyle(
                                color: sel ? Colors.white : null,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) => setSheet(() => modalIntensity = level),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: notesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Notes (optional)',
                            hintText: 'Route, treadmill incline, split notes...',
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
                            onPressed: saving
                                ? null
                                : () {
                                    if (formKey.currentState?.validate() != true) return;
                                    setSheet(() => saving = true);
                                    final mins = int.parse(durationCtrl.text.trim());
                                    final distKm = hasGpsCaptured
                                        ? capturedGpsKm
                                        : ((double.tryParse(distCtrl.text.trim()) ?? 0.0) *
                                            (isImperial ? 1.60934 : 1.0));
                                    final distSource = hasGpsCaptured
                                        ? 'gps_measured'
                                        : (distKm > 0 ? 'manual' : 'none');
                                    final rawCal = int.tryParse(calCtrl.text.trim()) ?? 0;
                                    final hr = int.tryParse(hrCtrl.text.trim());
                                    final record = CardioSessionRecord(
                                      localId: 'cardio-${DateTime.now().millisecondsSinceEpoch}',
                                      activityType: modalActivity,
                                      title: titleCtrl.text.trim(),
                                      durationMinutes: mins,
                                      distanceKm: double.parse(distKm.toStringAsFixed(2)),
                                      distanceSource: distSource,
                                      routePoints: capturedRoute,
                                      calories: rawCal,
                                      avgHeartRate: hr != null && hr >= 30 && hr <= 250 ? hr : null,
                                      intensity: modalIntensity,
                                      source: fromLiveTimer ? 'measured_timer' : 'manual',
                                      notes: notesCtrl.text.trim(),
                                      completedAt: DateTime.now(),
                                    );
                                    Navigator.of(ctx).pop(record);
                                  },
                            child: Text(fromLiveTimer ? 'Save Measured Session' : 'Log Cardio Session'),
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

    titleCtrl.dispose();
    durationCtrl.dispose();
    distCtrl.dispose();
    calCtrl.dispose();
    hrCtrl.dispose();
    notesCtrl.dispose();

    if (savedRecord != null) {
      setState(() => _submittingSession = true);
      try {
        await state.logCardioSession(savedRecord);
        if (fromLiveTimer) {
          await state.resetCardioTimer();
        }
        _showSnack('${savedRecord.title} (${savedRecord.durationMinutes} min) saved.');
      } finally {
        if (mounted) setState(() => _submittingSession = false);
      }
    }
  }

  Future<void> _confirmDeleteSession(AppState state, CardioSessionRecord session) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Cardio Session?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: Text('Remove "${session.title}" from cardio history?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GrindColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.deleteCardioSession(session);
      _showSnack('Cardio session removed.');
    }
  }

  void _openRouteDetailSheet(CardioSessionRecord session, bool isImperial) {
    final distVal = isImperial ? session.distanceKm * 0.621371 : session.distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';
    final pace = _formatPace(session.durationMinutes * 60, session.distanceKm, isImperial: isImperial);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(session.title, style: GrindText.pageTitle(ctx)),
              const SizedBox(height: 4),
              Text(
                '${session.activityType} • ${session.intensity} • ${session.routePoints.length} GPS coordinates',
                style: GrindText.caption(ctx),
              ),
              const SizedBox(height: 14),
              if (session.routePoints.length >= 2)
                _RoutePreviewBox(
                  points: session.routePoints,
                  height: 190,
                  accent: GrindColors.emerald,
                )
              else
                const GrindEmptyState(
                  icon: Icons.route_rounded,
                  title: 'Insufficient route coordinates',
                  subtitle: 'Fewer than 2 verified GPS coordinates were captured for this session.',
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: GrindMetricTile(
                      icon: Icons.straighten_rounded,
                      accent: GrindColors.emerald,
                      label: session.distanceSource == 'gps_measured' ? 'GPS Distance' : 'Distance',
                      value: '${distVal.toStringAsFixed(2)} $distUnit',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GrindMetricTile(
                      icon: Icons.speed_rounded,
                      accent: GrindColors.cyan,
                      label: 'Avg Pace',
                      value: pace,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final today = state.todayStepRecord;
    final isImperial = state.settings.units == 'imperial';
    final distValue = isImperial ? today.distanceKm * 0.621371 : today.distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';
    final gutter = GrindLayout.gutter(context);

    final weekCutoff = DateTime.now().subtract(const Duration(days: 7));
    final weekCardioMins = state.cardioSessions
        .where((s) => s.completedAt.isAfter(weekCutoff))
        .fold<int>(0, (acc, s) => acc + s.durationMinutes);

    final filteredSessions = state.cardioSessions.where((s) {
      if (_historyFilter == 'Measured') return s.source == 'measured_timer';
      if (_historyFilter == 'GPS Route') return s.hasGpsRoute;
      if (_historyFilter == 'Manual') return s.source != 'measured_timer';
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('CARDIO & STEPS'),
        actions: [
          IconButton(
            tooltip: 'Sync Cardio Data',
            onPressed: state.isCloudUser && state.isOnline ? state.loadCardioSummary : null,
            icon: const Icon(Icons.sync_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: GrindColors.cyan,
          onRefresh: () async {
            if (state.isCloudUser && state.isOnline) {
              await state.loadCardioSummary();
            }
          },
          child: GrindPageContainer(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 28),
              children: [
                _buildStepRingHero(context, state, today),
                const SizedBox(height: 14),
                _buildStepMetricsGrid(
                  context: context,
                  distText: '${distValue.toStringAsFixed(2)} $distUnit',
                  estCal: today.caloriesBurned,
                  weekCardioMins: weekCardioMins,
                  hasSteps: today.totalSteps > 0,
                ),
                const SizedBox(height: 20),
                _buildLiveCardioTimerCard(context, state, isImperial),
                const SizedBox(height: 20),
                const GrindSectionHeader(
                  title: 'Weekly Step Trend',
                  subtitle: '7-day daily steps measured & logged on device',
                ),
                const SizedBox(height: 10),
                _buildWeeklyStepsChart(context, state),
                const SizedBox(height: 20),
                GrindSectionHeader(
                  title: 'Cardio Activity History',
                  subtitle: '${state.cardioSessions.length} total sessions recorded',
                  actionLabel: 'Log Manual',
                  onActionTap: () => _openLogCardioModal(state, fromLiveTimer: false),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _historyFilters.map((f) {
                      final sel = _historyFilter == f;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(f),
                          selected: sel,
                          selectedColor: GrindColors.cyan,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            color: sel ? Colors.white : null,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _historyFilter = f),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                if (filteredSessions.isEmpty)
                  GrindEmptyState(
                    icon: Icons.directions_run_rounded,
                    title: 'No cardio sessions match',
                    subtitle:
                        'Start the live cardio timer (with optional GPS route) or log a cardio block manually.',
                    actionLabel: 'Log Cardio Session',
                    onAction: () => _openLogCardioModal(state, fromLiveTimer: false),
                  )
                else
                  ...filteredSessions.map(
                    (session) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildCardioHistoryTile(context, state, session, isImperial),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepRingHero(
    BuildContext context,
    AppState state,
    DailyStepRecord today,
  ) {
    final sensorStatus = state.stepSensorStatus;
    final statusBadge = switch (sensorStatus) {
      StepSensorStatus.active => GrindStatusBadge(
          label: state.pedestrianStatus == 'walking' ? 'Sensor • Walking' : 'Hardware Sensor Live',
          icon: Icons.sensors_rounded,
          color: GrindColors.emerald,
        ),
      StepSensorStatus.permissionRequired => const GrindStatusBadge(
          label: 'Permission Required',
          icon: Icons.lock_open_rounded,
          color: GrindColors.amber,
        ),
      StepSensorStatus.permissionPermanentlyDenied => const GrindStatusBadge(
          label: 'Permission Denied',
          icon: Icons.settings_rounded,
          color: GrindColors.red,
        ),
      StepSensorStatus.unsupported => const GrindStatusBadge(
          label: 'Sensor Unavailable',
          icon: Icons.sensors_off_rounded,
          color: GrindColors.amber,
        ),
      StepSensorStatus.error => const GrindStatusBadge(
          label: 'Sensor Error',
          icon: Icons.warning_amber_rounded,
          color: GrindColors.red,
        ),
      StepSensorStatus.uninitialized => const GrindStatusBadge(
          label: 'Checking Sensor',
          icon: Icons.sensors_rounded,
          color: GrindColors.blue,
        ),
    };

    return GrindSurfaceCard(
      radius: GrindRadii.panel,
      accentBorderColor: GrindColors.cyan.withValues(alpha: 0.35),
      gradientColors: Theme.of(context).brightness == Brightness.dark
          ? const [GrindColors.darkHeroCyan, GrindColors.darkHeroSlate]
          : const [GrindColors.lightSurface, GrindColors.lightHeroCyan],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'DAILY MOVEMENT',
                  style: GrindText.eyebrow(GrindColors.cyan),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: statusBadge),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 360;
              final gauge = GrindRadialGauge(
                progress: today.progress,
                size: 140,
                strokeWidth: 12,
                accent: GrindColors.cyan,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatInt(today.totalSteps),
                      style: GrindText.metric(context, size: 25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'of ${_formatInt(today.goalSteps)}',
                      style: GrindText.caption(context),
                    ),
                    Text(
                      '${(today.progress * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: GrindColors.cyan,
                      ),
                    ),
                  ],
                ),
              );

              final breakdown = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StepSourceRow(
                    label: 'Measured (Device)',
                    value: _formatInt(today.measuredSteps),
                    color: GrindColors.emerald,
                    icon: Icons.sensors_rounded,
                  ),
                  const SizedBox(height: 8),
                  _StepSourceRow(
                    label: 'Manual Added',
                    value: _formatInt(today.manualSteps),
                    color: GrindColors.amber,
                    icon: Icons.edit_note_rounded,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openEditStepGoalDialog(state),
                          icon: const Icon(Icons.flag_rounded, size: 16),
                          label: const Text('Goal', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: GrindColors.cyan),
                          onPressed: () => _openManualStepsSheet(state),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Steps', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              );

              if (narrow) {
                return Column(
                  children: [
                    gauge,
                    const SizedBox(height: 14),
                    breakdown,
                  ],
                );
              }
              return Row(
                children: [
                  gauge,
                  const SizedBox(width: 18),
                  Expanded(child: breakdown),
                ],
              );
            },
          ),
          if (sensorStatus != StepSensorStatus.active && state.stepSensorDetail != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GrindColors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(GrindRadii.md),
                border: Border.all(color: GrindColors.amber.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: GrindColors.amber, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      state.stepSensorDetail!,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (sensorStatus == StepSensorStatus.permissionRequired ||
                      sensorStatus == StepSensorStatus.error)
                    TextButton(
                      onPressed: state.requestStepSensorPermission,
                      child: const Text(
                        'Enable',
                        style: TextStyle(color: GrindColors.amber, fontWeight: FontWeight.w900),
                      ),
                    )
                  else if (sensorStatus == StepSensorStatus.permissionPermanentlyDenied)
                    TextButton(
                      onPressed: state.openStepSensorSettings,
                      child: const Text(
                        'Settings',
                        style: TextStyle(color: GrindColors.red, fontWeight: FontWeight.w900),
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

  Widget _buildStepMetricsGrid({
    required BuildContext context,
    required String distText,
    required int estCal,
    required int weekCardioMins,
    required bool hasSteps,
  }) {
    final cols = GrindLayout.gridColumns(context, phone: 3, tablet: 3);
    if (cols == 3 && MediaQuery.sizeOf(context).width >= 410) {
      return Row(
        children: [
          Expanded(
            child: GrindMetricTile(
              icon: Icons.straighten_rounded,
              accent: GrindColors.cyan,
              label: 'Est. Distance',
              value: hasSteps ? distText : '0.00',
              sublabel: 'Step stride est.',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GrindMetricTile(
              icon: Icons.local_fire_department_rounded,
              accent: GrindColors.amber,
              label: 'Est. Burn',
              value: '$estCal kcal',
              sublabel: 'Step weight est.',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GrindMetricTile(
              icon: Icons.timer_rounded,
              accent: GrindColors.emerald,
              label: '7d Cardio',
              value: '$weekCardioMins m',
              sublabel: 'Logged minutes',
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GrindMetricTile(
                icon: Icons.straighten_rounded,
                accent: GrindColors.cyan,
                label: 'Est. Distance',
                value: hasSteps ? distText : '0.00',
                sublabel: 'Estimated from steps',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GrindMetricTile(
                icon: Icons.local_fire_department_rounded,
                accent: GrindColors.amber,
                label: 'Est. Burn',
                value: '$estCal kcal',
                sublabel: 'Estimated from steps',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GrindMetricTile(
          icon: Icons.timer_rounded,
          accent: GrindColors.emerald,
          label: '7-Day Cardio Duration',
          value: '$weekCardioMins minutes',
          sublabel: 'Measured & manually logged sessions',
        ),
      ],
    );
  }

  Widget _buildLiveCardioTimerCard(
    BuildContext context,
    AppState state,
    bool isImperial,
  ) {
    final elapsedSec = state.cardioElapsedSeconds;
    final running = state.cardioRunning;
    final trackGps = state.cardioTrackGps;
    final gpsDist = isImperial ? state.gpsDistanceKm * 0.621371 : state.gpsDistanceKm;
    final distUnit = isImperial ? 'mi' : 'km';
    final gpsStatus = state.gpsStatus;

    final gpsBadge = switch (gpsStatus) {
      GpsTrackerStatus.active => GrindStatusBadge(
          label: state.gpsAccuracyMeters != null
              ? 'GPS Lock ±${state.gpsAccuracyMeters!.round()}m'
              : 'GPS Active',
          icon: Icons.gps_fixed_rounded,
          color: GrindColors.emerald,
          compact: true,
        ),
      GpsTrackerStatus.searching => const GrindStatusBadge(
          label: 'Acquiring GPS...',
          icon: Icons.gps_not_fixed_rounded,
          color: GrindColors.amber,
          compact: true,
        ),
      GpsTrackerStatus.disabledService => const GrindStatusBadge(
          label: 'Location Off',
          icon: Icons.location_off_rounded,
          color: GrindColors.amber,
          compact: true,
        ),
      GpsTrackerStatus.permissionRequired ||
      GpsTrackerStatus.permissionPermanentlyDenied =>
        const GrindStatusBadge(
          label: 'GPS Denied',
          icon: Icons.lock_rounded,
          color: GrindColors.red,
          compact: true,
        ),
      GpsTrackerStatus.unsupported => const GrindStatusBadge(
          label: 'GPS Unsupported',
          icon: Icons.location_disabled_rounded,
          color: GrindColors.amber,
          compact: true,
        ),
      GpsTrackerStatus.error => const GrindStatusBadge(
          label: 'GPS Error',
          icon: Icons.warning_amber_rounded,
          color: GrindColors.red,
          compact: true,
        ),
      GpsTrackerStatus.idle => GrindStatusBadge(
          label: trackGps ? 'GPS Armed' : 'GPS Off',
          icon: Icons.gps_off_rounded,
          color: trackGps ? GrindColors.cyan : GrindColors.mutedOf(context),
          compact: true,
        ),
    };

    return GrindSurfaceCard(
      radius: GrindRadii.panel,
      accentBorderColor: running ? GrindColors.red.withValues(alpha: 0.55) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'LIVE CARDIO SESSION',
                  style: GrindText.eyebrow(GrindColors.red),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatClock(elapsedSec),
                style: GrindText.metric(
                  context,
                  size: 26,
                  color: running ? GrindColors.redBright : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: trackGps,
            activeTrackColor: GrindColors.emerald,
            secondary: Icon(
              Icons.route_rounded,
              color: trackGps ? GrindColors.emerald : GrindColors.mutedOf(context),
            ),
            title: const Text(
              'Track Outdoor GPS Route & Distance',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              trackGps
                  ? 'Uses device GPS while active outdoors (indoor runs leave GPS off)'
                  : 'Elapsed timer only — distance & routes are never fabricated',
              style: GrindText.caption(context),
            ),
            onChanged: state.gpsSupportedPlatform
                ? (v) async {
                    final ok = await state.setCardioTrackGps(v);
                    if (!ok && mounted) {
                      _showSnack(state.gpsStatusDetail ?? 'Could not enable GPS tracking.');
                    }
                  }
                : null,
          ),
          if (trackGps || gpsStatus != GpsTrackerStatus.idle) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GrindColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(GrindRadii.md),
                border: Border.all(color: GrindColors.borderOf(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: gpsBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${gpsDist.toStringAsFixed(2)} $distUnit • ${_formatPace(elapsedSec, state.gpsDistanceKm, isImperial: isImperial)}',
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.ellipsis,
                          style: GrindText.metric(context, size: 14),
                        ),
                      ),
                    ],
                  ),
                  if (state.gpsStatusDetail != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.gpsStatusDetail!,
                            style: GrindText.caption(context),
                          ),
                        ),
                        if (gpsStatus == GpsTrackerStatus.disabledService)
                          TextButton(
                            onPressed: state.openGpsLocationSettings,
                            child: const Text('Location Settings'),
                          )
                        else if (gpsStatus == GpsTrackerStatus.permissionPermanentlyDenied)
                          TextButton(
                            onPressed: state.openGpsPermissionSettings,
                            child: const Text('App Settings'),
                          ),
                      ],
                    ),
                  ],
                  if (state.gpsRoutePoints.length >= 2) ...[
                    const SizedBox(height: 10),
                    _RoutePreviewBox(
                      points: state.gpsRoutePoints,
                      height: 84,
                      accent: GrindColors.emerald,
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _activities.map((a) {
                final sel = state.cardioActivityType == a.label;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(a.icon, size: 15, color: sel ? Colors.white : null),
                    label: Text(a.label),
                    selected: sel,
                    selectedColor: GrindColors.red,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : null,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => state.setCardioActivityAndIntensity(activityType: a.label),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _intensities.map((level) {
                final sel = state.cardioIntensity == level;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(level),
                    selected: sel,
                    selectedColor: GrindColors.cyan,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : null,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                    onSelected: (_) => state.setCardioActivityAndIntensity(intensity: level),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: running ? GrindColors.amber : GrindColors.red,
                  ),
                  onPressed: state.toggleCardioTimer,
                  icon: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  label: Text(running ? 'Pause' : (elapsedSec > 0 ? 'Resume' : 'Start')),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: elapsedSec > 0 || state.cardioHasActiveSession ? state.resetCardioTimer : null,
                child: const Icon(Icons.restart_alt_rounded, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: GrindColors.emerald),
                  onPressed: elapsedSec >= 5 && !_submittingSession
                      ? () => _openLogCardioModal(state, fromLiveTimer: true)
                      : null,
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: const Text('Finish'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyStepsChart(BuildContext context, AppState state) {
    final now = DateTime.now();
    final mapByDate = {for (final r in state.dailySteps) r.dateKey: r};
    final labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final days = List.generate(7, (idx) {
      final dt = now.subtract(Duration(days: 6 - idx));
      final key = StepTrackerService.dateKeyFor(dt);
      final rec = mapByDate[key];
      return (
        label: labels[dt.weekday - 1],
        steps: rec?.totalSteps ?? 0,
      );
    });

    final hasAny = days.any((d) => d.steps > 0);
    if (!hasAny) {
      return const GrindEmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'No step history yet',
        subtitle:
            'Daily measured sensor steps and manually logged step blocks appear here as you move.',
      );
    }

    final maxVal = days.fold<int>(state.dailyStepGoal, (m, d) => d.steps > m ? d.steps : m);
    final muted = GrindColors.mutedOf(context);

    return GrindSurfaceCard(
      child: SizedBox(
        height: 185,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: (maxVal * 1.15).toDouble(),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(
                color: GrindColors.borderOf(context),
                strokeWidth: 1,
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 38,
                  getTitlesWidget: (v, _) => Text(
                    v >= 1000 ? '${(v / 1000).toStringAsFixed(0)}k' : '${v.toInt()}',
                    style: TextStyle(fontSize: 10, color: muted, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= days.length) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        days[i].label,
                        style: TextStyle(fontSize: 11, color: muted, fontWeight: FontWeight.w700),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: List.generate(days.length, (i) {
              final metGoal = days[i].steps >= state.dailyStepGoal;
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: days[i].steps.toDouble(),
                    width: 18,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    color: metGoal ? GrindColors.emerald : GrindColors.cyan,
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildCardioHistoryTile(
    BuildContext context,
    AppState state,
    CardioSessionRecord s,
    bool isImperial,
  ) {
    final isMeasured = s.source == 'measured_timer';
    final isGpsDist = s.distanceSource == 'gps_measured';
    final distVal = isImperial ? s.distanceKm * 0.621371 : s.distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';
    final dt = s.completedAt.toLocal();
    final dateText =
        '${dt.day}/${dt.month} • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    return GrindSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: s.hasGpsRoute ? () => _openRouteDetailSheet(s, isImperial) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: (isMeasured ? GrindColors.cyan : GrindColors.amber)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  s.hasGpsRoute ? Icons.route_rounded : Icons.directions_run_rounded,
                  size: 20,
                  color: isMeasured ? GrindColors.cyan : GrindColors.amber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${s.activityType} • ${s.intensity} • $dateText',
                      style: GrindText.caption(context),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete cardio session',
                onPressed: () => _confirmDeleteSession(state, s),
                icon: Icon(Icons.delete_outline_rounded, size: 19, color: GrindColors.mutedOf(context)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              GrindStatusBadge(
                label: isMeasured ? 'Timer Measured' : 'Manual Log',
                icon: isMeasured ? Icons.timer_rounded : Icons.edit_note_rounded,
                color: isMeasured ? GrindColors.cyan : GrindColors.amber,
                compact: true,
              ),
              GrindStatusBadge(
                label: '${s.durationMinutes} min',
                icon: Icons.schedule_rounded,
                color: GrindColors.blue,
                compact: true,
              ),
              if (s.distanceKm > 0)
                GrindStatusBadge(
                  label: '${distVal.toStringAsFixed(2)} $distUnit${isGpsDist ? ' (GPS)' : ' (Est/Manual)'}',
                  icon: isGpsDist ? Icons.gps_fixed_rounded : Icons.straighten_rounded,
                  color: isGpsDist ? GrindColors.emerald : GrindColors.amber,
                  compact: true,
                ),
              if (s.routePoints.length >= 2)
                const GrindStatusBadge(
                  label: 'Tap for Route',
                  icon: Icons.route_rounded,
                  color: GrindColors.emerald,
                  compact: true,
                ),
              if (s.calories > 0)
                GrindStatusBadge(
                  label: '${s.calories} kcal',
                  icon: Icons.local_fire_department_rounded,
                  color: GrindColors.red,
                  compact: true,
                ),
              if (s.avgHeartRate != null)
                GrindStatusBadge(
                  label: '${s.avgHeartRate} bpm',
                  icon: Icons.favorite_border_rounded,
                  color: GrindColors.violet,
                  compact: true,
                ),
            ],
          ),
          if (s.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(s.notes, style: GrindText.caption(context)),
          ],
        ],
      ),
    );
  }
}

class _RoutePreviewBox extends StatelessWidget {
  final List<CardioRoutePoint> points;
  final double height;
  final Color accent;

  const _RoutePreviewBox({
    required this.points,
    required this.height,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: GrindColors.bgOf(context),
        borderRadius: BorderRadius.circular(GrindRadii.md),
        border: Border.all(color: GrindColors.borderOf(context)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(GrindRadii.md),
        child: CustomPaint(
          painter: _GpsRoutePainter(
            points: points,
            lineColor: accent,
            gridColor: GrindColors.borderOf(context),
          ),
        ),
      ),
    );
  }
}

class _GpsRoutePainter extends CustomPainter {
  final List<CardioRoutePoint> points;
  final Color lineColor;
  final Color gridColor;

  const _GpsRoutePainter({
    required this.points,
    required this.lineColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    for (var i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      final x = size.width * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    var minLat = points.first.lat;
    var maxLat = points.first.lat;
    var minLng = points.first.lng;
    var maxLng = points.first.lng;
    for (final p in points) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLng = math.min(minLng, p.lng);
      maxLng = math.max(maxLng, p.lng);
    }

    const pad = 16.0;
    final drawW = math.max(1.0, size.width - pad * 2);
    final drawH = math.max(1.0, size.height - pad * 2);
    final spanLng = math.max(0.00015, maxLng - minLng);
    final spanLat = math.max(0.00015, maxLat - minLat);
    final scale = math.min(drawW / spanLng, drawH / spanLat);
    final xOffset = pad + (drawW - spanLng * scale) / 2;
    final yOffset = pad + (drawH - spanLat * scale) / 2;

    Offset project(CardioRoutePoint p) => Offset(
          xOffset + (p.lng - minLng) * scale,
          size.height - (yOffset + (p.lat - minLat) * scale),
        );

    final path = Path();
    final first = project(points.first);
    path.moveTo(first.dx, first.dy);
    for (var i = 1; i < points.length; i++) {
      final pt = project(points[i]);
      path.lineTo(pt.dx, pt.dy);
    }

    final glow = Paint()
      ..color = lineColor.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, glow);

    final stroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke);

    final last = project(points.last);
    canvas.drawCircle(first, 4.5, Paint()..color = GrindColors.cyan);
    canvas.drawCircle(last, 5.0, Paint()..color = GrindColors.red);
  }

  @override
  bool shouldRepaint(covariant _GpsRoutePainter old) =>
      old.points.length != points.length || old.lineColor != lineColor;
}

class _StepSourceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StepSourceRow({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: GrindColors.mutedOf(context), fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(value, style: GrindText.metric(context, size: 15)),
      ],
    );
  }
}

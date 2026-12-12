import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/gps_tracker_service.dart';
import '../services/step_tracker_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/cardio_route_map.dart';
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
    (label: 'Trail Run', icon: Icons.terrain_rounded),
    (label: 'Hiking', icon: Icons.hiking_rounded),
    (label: 'Cycling', icon: Icons.directions_bike_rounded),
    (label: 'HIIT', icon: Icons.flash_on_rounded),
    (label: 'Rowing', icon: Icons.rowing_rounded),
    (label: 'Jump Rope', icon: Icons.fitness_center_rounded),
  ];

  static const List<String> _intensities = [
    'Low',
    'Moderate',
    'Vigorous',
    'Intervals'
  ];
  static const List<String> _historyFilters = [
    'All',
    'Measured',
    'GPS Route',
    'Manual'
  ];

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

  String _formatPace(int seconds, double distanceKm,
      {required bool isImperial}) {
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
        title: const Text('Daily Step Goal',
            style: TextStyle(fontWeight: FontWeight.w900)),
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

  Future<void> _openLogCardioModal(AppState state) async {
    if (_submittingSession) return;
    final isImperial = state.settings.units == 'imperial';
    final titleCtrl =
        TextEditingController(text: '${state.cardioActivityType} Session');
    final durationCtrl = TextEditingController(text: '30');
    final distCtrl = TextEditingController();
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
                              color: GrindColors.mutedOf(ctx)
                                  .withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('Log cardio session',
                            style: GrindText.pageTitle(ctx)),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: titleCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Session Title'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter a title'
                              : null,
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
                                  avatar: Icon(a.icon,
                                      size: 15,
                                      color: sel ? Colors.white : null),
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
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
                                decoration: const InputDecoration(
                                    labelText: 'Duration (min)'),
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
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  labelText:
                                      'Distance (${isImperial ? 'mi' : 'km'})',
                                  hintText: 'Optional',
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
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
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
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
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
                              onSelected: (_) =>
                                  setSheet(() => modalIntensity = level),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: notesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Notes (optional)',
                            hintText:
                                'Route, treadmill incline, split notes...',
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: GrindColors.red),
                            onPressed: saving
                                ? null
                                : () {
                                    if (formKey.currentState?.validate() !=
                                        true) {
                                      return;
                                    }
                                    setSheet(() => saving = true);
                                    final mins =
                                        int.parse(durationCtrl.text.trim());
                                    final distance =
                                        double.tryParse(distCtrl.text.trim()) ??
                                            0;
                                    final distKm = distance *
                                        (isImperial ? 1.609344 : 1.0);
                                    final distSource =
                                        distKm > 0 ? 'manual' : 'none';
                                    final rawCal =
                                        int.tryParse(calCtrl.text.trim()) ?? 0;
                                    final hr = int.tryParse(hrCtrl.text.trim());
                                    final record = CardioSessionRecord(
                                      localId:
                                          'cardio-${DateTime.now().millisecondsSinceEpoch}',
                                      activityType: modalActivity,
                                      title: titleCtrl.text.trim(),
                                      durationMinutes: mins,
                                      distanceKm: double.parse(
                                          distKm.toStringAsFixed(2)),
                                      distanceSource: distSource,
                                      calories: rawCal,
                                      avgHeartRate:
                                          hr != null && hr >= 30 && hr <= 250
                                              ? hr
                                              : null,
                                      intensity: modalIntensity,
                                      source: 'manual',
                                      notes: notesCtrl.text.trim(),
                                      completedAt: DateTime.now(),
                                    );
                                    Navigator.of(ctx).pop(record);
                                  },
                            child: Text('Log Cardio Session'),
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
        _showSnack(
            '${savedRecord.title} (${savedRecord.durationMinutes} min) saved.');
      } finally {
        if (mounted) setState(() => _submittingSession = false);
      }
    }
  }

  Future<void> _confirmDeleteSession(
      AppState state, CardioSessionRecord session) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Cardio Session?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: Text('Remove "${session.title}" from cardio history?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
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
    final distVal =
        isImperial ? session.distanceKm * 0.621371 : session.distanceKm;
    final distUnit = isImperial ? 'mi' : 'km';
    final pace = _formatPace(session.durationSeconds, session.distanceKm,
        isImperial: isImperial);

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
                CardioRouteMap(
                  points: session.routePoints,
                  height: 220,
                )
              else
                const GrindEmptyState(
                  icon: Icons.route_rounded,
                  title: 'Insufficient route coordinates',
                  subtitle:
                      'Fewer than 2 verified GPS coordinates were captured for this session.',
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: GrindMetricTile(
                      icon: Icons.straighten_rounded,
                      accent: GrindColors.emerald,
                      label: session.distanceSource == 'gps_measured'
                          ? 'GPS Distance'
                          : 'Distance',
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
    final measuredDistance =
        state.estimateDistanceKmForSteps(today.measuredSteps);
    final distValue =
        isImperial ? measuredDistance * 0.621371 : measuredDistance;
    final distUnit = isImperial ? 'mi' : 'km';
    final gutter = GrindLayout.gutter(context);

    final weekCutoff = DateTime.now().subtract(const Duration(days: 7));
    final weekCardioMins = state.cardioSessions
            .where((s) => s.completedAt.isAfter(weekCutoff))
            .fold<int>(0, (acc, s) => acc + s.durationSeconds) ~/
        60;

    final filteredSessions = state.cardioSessions.where((s) {
      if (_historyFilter == 'Measured') return s.source == 'measured_timer';
      if (_historyFilter == 'GPS Route') return s.hasGpsRoute;
      if (_historyFilter == 'Manual') return s.source != 'measured_timer';
      return true;
    }).toList();

    return Scaffold(
      bottomNavigationBar: state.cardioHasActiveSession
          ? _buildRecordingActions(context, state)
          : null,
      appBar: AppBar(
        title: const Text('Cardio & steps'),
        actions: [
          IconButton(
            tooltip: 'Sync Cardio Data',
            onPressed: state.isCloudUser && state.isOnline
                ? state.loadCardioSummary
                : null,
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
                _buildLiveCardioTimerCard(context, state, isImperial),
                const SizedBox(height: 18),
                _buildDailySteps(context, state, today),
                const SizedBox(height: 14),
                _buildStepMetricsGrid(
                  context: context,
                  distText: '${distValue.toStringAsFixed(2)} $distUnit',
                  estCal: state.estimateCaloriesForSteps(today.measuredSteps),
                  weekCardioMins: weekCardioMins,
                  hasSteps: today.measuredSteps > 0,
                ),
                const SizedBox(height: 20),
                const GrindSectionHeader(
                  title: 'Weekly Step Trend',
                  subtitle: 'Device-recorded steps over the last 7 days',
                ),
                const SizedBox(height: 10),
                _buildWeeklyStepsChart(context, state),
                const SizedBox(height: 20),
                GrindSectionHeader(
                  title: 'Cardio Activity History',
                  subtitle:
                      '${state.cardioSessions.length} total sessions recorded',
                  actionLabel: 'Log Manual',
                  onActionTap: () => _openLogCardioModal(state),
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
                    onAction: () => _openLogCardioModal(state),
                  )
                else
                  ...filteredSessions.map(
                    (session) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildCardioHistoryTile(
                          context, state, session, isImperial),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDailySteps(
    BuildContext context,
    AppState state,
    DailyStepRecord today,
  ) {
    final goal = state.dailyStepGoal;
    final progress = state.dailyStepProgress;
    return GrindSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 4,
            children: [
              Text('Daily steps',
                  style: Theme.of(context).textTheme.titleLarge),
              OutlinedButton.icon(
                onPressed: () => _openEditStepGoalDialog(state),
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Set goal'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_formatInt(today.measuredSteps)} / ${_formatInt(goal)}',
            style: GrindText.metric(context, size: 29),
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: 'Daily step goal',
          ),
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

  Future<void> _toggleRecording(AppState state) async {
    try {
      final changed = await state.toggleCardioTimer();
      if (!changed && mounted) {
        _showSnack((state.cardioTrackGps
                ? state.gpsStatusDetail
                : state.stepSensorDetail) ??
            'Recording could not start. Check device permissions and try again.');
      }
    } catch (_) {
      _showSnack('Unable to change the recording. Try again.');
    }
  }

  Future<void> _finishRecording(AppState state) async {
    if (_submittingSession ||
        state.cardioBusy ||
        !state.cardioHasActiveSession) {
      return;
    }
    setState(() => _submittingSession = true);
    try {
      if (state.cardioRunning && !await state.toggleCardioTimer()) return;
      if (!mounted) return;
      final seconds = state.cardioElapsedSeconds;
      final steps = state.cardioSteps;
      final route = state.gpsRoutePoints;
      final gps = state.cardioTrackGps && route.isNotEmpty;
      final distance = state.cardioTrackGps
          ? state.gpsDistanceKm
          : state.estimateDistanceKmForSteps(steps);
      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Save ${state.cardioActivityType.toLowerCase()}?'),
          content: Text(steps > 0
              ? '${_formatClock(seconds)} active time and ${_formatInt(steps)} steps'
              : '${_formatClock(seconds)} active time'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep paused'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save activity'),
            ),
          ],
        ),
      );
      if (saved != true) return;
      final recording = CardioSessionRecord(
        localId: state.cardioRecordingId!,
        title: state.cardioActivityType,
        activityType: state.cardioActivityType,
        intensity: state.cardioIntensity,
        durationMinutes: (seconds / 60).ceil().clamp(1, 1440),
        recordedSeconds: seconds.clamp(1, 86400),
        distanceKm: distance,
        distanceSource: gps
            ? 'gps_measured'
            : distance > 0
                ? 'step_estimate'
                : 'none',
        routePoints: route,
        steps: steps,
        calories: state.estimateCaloriesForSteps(steps),
        source: 'measured_timer',
        completedAt: DateTime.now(),
      );
      await state.logCardioSession(recording);
      await state.resetCardioTimer();
      _showSnack('Activity saved.');
    } catch (_) {
      _showSnack(
          'Unable to save your activity. Try again from the paused recording.');
    } finally {
      if (mounted) setState(() => _submittingSession = false);
    }
  }

  Future<void> _discardRecording(AppState state) async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this activity?'),
        content: const Text(
            'Recorded steps will still count toward your daily goal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep activity'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard activity'),
          ),
        ],
      ),
    );
    if (discard == true) await state.resetCardioTimer();
  }

  Widget _buildLiveCardioTimerCard(
    BuildContext context,
    AppState state,
    bool isImperial,
  ) {
    final active = state.cardioHasActiveSession;
    final running = state.cardioRunning;
    final busy = state.cardioBusy || _submittingSession;
    final elapsed = state.cardioElapsedSeconds;
    final trackGps = state.cardioTrackGps;
    final route = state.gpsRoutePoints;
    final steps = state.cardioSteps;
    final gpsStatus = state.gpsStatus;
    final distanceKm = trackGps
        ? state.gpsDistanceKm
        : state.estimateDistanceKmForSteps(steps);
    final scale = isImperial ? 0.621371 : 1.0;
    final unit = isImperial ? 'mi' : 'km';
    final speed = state.gpsSpeedMps;
    final locationSettings = switch (gpsStatus) {
      GpsTrackerStatus.disabledService => state.openGpsLocationSettings,
      GpsTrackerStatus.permissionPermanentlyDenied =>
        state.openGpsPermissionSettings,
      _ => null,
    };
    final stepStatus = state.stepSensorStatus;
    final status = !active
        ? 'Ready to start'
        : running
            ? 'Recording'
            : 'Paused';

    return GrindSurfaceCard(
      elevated: true,
      accentBorderColor:
          running ? GrindColors.red.withValues(alpha: 0.55) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(active ? state.cardioActivityType : 'Record activity',
                  style: Theme.of(context).textTheme.headlineSmall),
              GrindStatusBadge(
                label: status,
                color: running
                    ? GrindColors.emeraldTextOf(context)
                    : GrindColors.mutedOf(context),
                icon: running
                    ? Icons.sensors
                    : active
                        ? Icons.pause
                        : Icons.timer_outlined,
                compact: true,
              ),
            ],
          ),
          if (!active) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: state.cardioActivityType,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Activity'),
              items: [
                for (final activity in _activities)
                  DropdownMenuItem(
                    value: activity.label,
                    child: Text(activity.label),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) =>
                      state.setCardioActivityAndIntensity(activityType: value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Outdoor GPS'),
              subtitle: const Text('Record distance, speed and your route'),
              value: trackGps,
              onChanged: busy || !state.gpsSupportedPlatform
                  ? null
                  : state.setCardioTrackGps,
            ),
          ],
          if (trackGps && route.isNotEmpty) ...[
            const SizedBox(height: 16),
            CardioRouteMap(points: route, height: 246, follow: true),
          ],
          if (trackGps && (active || state.gpsStatusDetail != null)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  state.gpsStatusDetail ?? 'GPS ready',
                  style: GrindText.caption(context),
                ),
                if (locationSettings != null)
                  TextButton(
                      onPressed: locationSettings,
                      child: const Text('Location settings')),
              ],
            ),
          ],
          if (active) ...[
            const SizedBox(height: 16),
            Text(_formatClock(elapsed),
                style: GrindText.metric(context, size: 52)),
            Text('Active time', style: GrindText.caption(context)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 22,
              runSpacing: 12,
              children: [
                if (state.cardioUsesSteps)
                  _recordingMetric(context, _formatInt(steps), 'Steps'),
                if (trackGps || steps > 0)
                  _recordingMetric(
                    context,
                    trackGps && route.isEmpty
                        ? '--'
                        : (distanceKm * scale).toStringAsFixed(2),
                    trackGps ? 'Distance ($unit)' : 'Est. distance ($unit)',
                  ),
                if (trackGps)
                  _recordingMetric(
                    context,
                    speed == null
                        ? '--'
                        : (speed * 3.6 * scale).toStringAsFixed(1),
                    'Speed ($unit/h)',
                  ),
                if (trackGps)
                  _recordingMetric(
                    context,
                    _formatPace(elapsed, distanceKm, isImperial: isImperial),
                    'Average pace',
                  ),
              ],
            ),
            if (running && stepStatus == StepSensorStatus.waiting) ...[
              const SizedBox(height: 10),
              Text('Waiting for movement', style: GrindText.caption(context)),
            ],
          ],
          if (state.cardioUsesSteps && state.stepSensorDetail != null) ...[
            const SizedBox(height: 10),
            Text(state.stepSensorDetail!, style: GrindText.caption(context)),
            if (stepStatus == StepSensorStatus.permissionPermanentlyDenied)
              TextButton(
                onPressed: state.openStepSensorSettings,
                child: const Text('Motion settings'),
              ),
          ],
          if (!active) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : () => _toggleRecording(state),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(state.cardioUsesSteps && !trackGps
                    ? 'Start tracking steps'
                    : 'Start recording'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecordingActions(BuildContext context, AppState state) {
    final busy = state.cardioBusy || _submittingSession;
    final running = state.cardioRunning;
    return Material(
      color: GrindColors.surfaceOf(context),
      elevation: 3,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints:
                BoxConstraints(maxWidth: GrindLayout.maxContentWidth(context)),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : () => _toggleRecording(state),
                    icon: Icon(running
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded),
                    label: Text(running ? 'Pause' : 'Resume'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: busy || state.cardioElapsedSeconds < 1
                      ? null
                      : () => _finishRecording(state),
                  child: const Text('Finish'),
                ),
                IconButton(
                  onPressed: busy ? null : () => _discardRecording(state),
                  tooltip: 'Discard activity',
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _recordingMetric(BuildContext context, String value, String label) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: GrindText.metric(context, size: 23)),
          Text(label, style: GrindText.caption(context)),
        ],
      );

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
        steps: rec?.measuredSteps ?? 0,
      );
    });

    final hasAny = days.any((d) => d.steps > 0);
    if (!hasAny) {
      return const GrindEmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'No step history yet',
        subtitle: 'Steps from your recorded activities will appear here.',
      );
    }

    final maxVal = days.fold<int>(
        state.dailyStepGoal, (m, d) => d.steps > m ? d.steps : m);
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
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 38,
                  getTitlesWidget: (v, _) => Text(
                    v >= 1000
                        ? '${(v / 1000).toStringAsFixed(0)}k'
                        : '${v.toInt()}',
                    style: TextStyle(
                        fontSize: 10,
                        color: muted,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= days.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        days[i].label,
                        style: TextStyle(
                            fontSize: 11,
                            color: muted,
                            fontWeight: FontWeight.w700),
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
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(6)),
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
                  s.hasGpsRoute
                      ? Icons.route_rounded
                      : Icons.directions_run_rounded,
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
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w800),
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
                icon: Icon(Icons.delete_outline_rounded,
                    size: 19, color: GrindColors.mutedOf(context)),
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
                icon:
                    isMeasured ? Icons.timer_rounded : Icons.edit_note_rounded,
                color: isMeasured ? GrindColors.cyan : GrindColors.amber,
                compact: true,
              ),
              GrindStatusBadge(
                label: _formatClock(s.durationSeconds),
                icon: Icons.schedule_rounded,
                color: GrindColors.blue,
                compact: true,
              ),
              if (s.steps > 0)
                GrindStatusBadge(
                  label: '${_formatInt(s.steps)} steps',
                  icon: Icons.directions_walk_rounded,
                  color: GrindColors.cyan,
                  compact: true,
                ),
              if (s.distanceKm > 0)
                GrindStatusBadge(
                  label:
                      '${distVal.toStringAsFixed(2)} $distUnit${isGpsDist ? ' (GPS)' : ' (Est/Manual)'}',
                  icon: isGpsDist
                      ? Icons.gps_fixed_rounded
                      : Icons.straighten_rounded,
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

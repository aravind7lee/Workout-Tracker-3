import 'dart:async';
import '../widgets/grind_photo.dart';
import '../widgets/pull_to_load.dart';
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'activity_history_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../data/cardio_feature_metrics.dart';
import '../data/step_features.dart';
import '../widgets/step_feature_cards.dart';
import '../widgets/cardio_route_extras.dart';
import '../services/gps_tracker_service.dart';
import '../services/step_tracker_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/cardio_route_map.dart';
import '../widgets/recorded_route_replay.dart';
import '../widgets/grindx_widgets.dart';

class CardioStepsScreen extends StatefulWidget {
  const CardioStepsScreen({super.key, this.startRun = false});

  final bool startRun;

  @override
  State<CardioStepsScreen> createState() => _CardioStepsScreenState();
}

class _CardioStepsScreenState extends State<CardioStepsScreen>
    with WidgetsBindingObserver {
  static const List<({String label, IconData icon})> _activities = [
    (label: 'Running', icon: Icons.directions_run_rounded),
    (label: 'Walking', icon: Icons.directions_walk_rounded),
    (label: 'Trail Run', icon: Icons.terrain_rounded),
    (label: 'Hiking', icon: Icons.hiking_rounded),
    (label: 'Wheelchair', icon: Icons.accessible_forward_rounded),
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
  int _stepHistoryDays = 7;
  bool _submittingSession = false;
  bool _statsExpanded = false;
  Timer? _hourBoundary;
  CardioSessionRecord? _referenceRoute;
  CardioRoutePoint? _previewPosition;
  StreamSubscription<bool>? _locationSwitch;
  int _previewRun = 0;
  List<CardioRoutePoint>? _raceGuide;
  GhostRace? _race;

  RaceFrame? _raceFrame(AppState state) {
    final points = _referenceRoute?.routePoints;
    if (points != _raceGuide) {
      _raceGuide = points;
      _race = points == null ? null : GhostRace(points);
    }
    return _race?.at(
        state.gpsMovingSeconds.toDouble(),
        state.gpsLivePosition ?? state.gpsRoutePoints.lastOrNull,
        state.gpsDistanceKm * 1000);
  }

  bool _canUseGps(String activity) => const {
        'Running',
        'Walking',
        'Trail Run',
        'Hiking',
        'Wheelchair',
        'Cycling',
      }.contains(activity);

  void _selectActivity(AppState state, String activity) {
    if (activity != state.cardioActivityType) GrindHaptics.selection();
    state.setCardioActivityAndIntensity(activityType: activity);
    state.setCardioTrackGps(state.gpsSupportedPlatform && _canUseGps(activity));
    setState(() {
      _referenceRoute = null;
      _previewPosition = null;
    });
    _autoPreview(state);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      if (state.initialized) _scheduleHourRefresh();
      _locationSwitch = state.gpsServiceChanges.listen((on) {
        if (!mounted || state.cardioHasActiveSession) return;
        if (on) {
          _autoPreview(state, retries: 4);
        } else {
          _previewRun++;
          state.markGpsServiceDisabled();
          setState(() => _previewPosition = null);
        }
      }, onError: (Object _) {});
      if (widget.startRun &&
          !state.cardioHasActiveSession &&
          !state.cardioBusy) {
        _selectActivity(state, 'Running');
        _toggleRecording(state);
      } else {
        _autoPreview(state);
      }
    });
  }

  void _scheduleHourRefresh() {
    _hourBoundary?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day, now.hour + 1);
    _hourBoundary = Timer(next.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _scheduleHourRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _hourBoundary?.cancel();
    if (state == AppLifecycleState.resumed &&
        mounted &&
        context.read<AppState>().initialized) {
      setState(() {});
      _scheduleHourRefresh();
      // Back from system settings: Location or permission may have changed.
      _autoPreview(context.read<AppState>());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hourBoundary?.cancel();
    _locationSwitch?.cancel();
    super.dispose();
  }

  /// Shows the map straight away from the cached location, then sharpens it
  /// with a fresh fix. Silent: never prompts and never blocks the controls.
  Future<void> _autoPreview(AppState state, {int retries = 1}) async {
    if (!state.cardioTrackGps ||
        state.cardioHasActiveSession ||
        !state.gpsSupportedPlatform) {
      return;
    }
    final run = ++_previewRun;
    bool current() =>
        mounted &&
        run == _previewRun &&
        state.cardioTrackGps &&
        !state.cardioHasActiveSession;
    final quick = await state.lastKnownCardioLocation();
    if (!current()) return;
    if (quick != null && _previewPosition == null) {
      setState(() => _previewPosition = quick);
    }
    // A fix right after Location is switched on can take a few tries.
    for (var attempt = 0; attempt < retries; attempt++) {
      try {
        final precise = await state.refineCardioPreview();
        if (!current()) return;
        if (precise != null) {
          setState(() => _previewPosition = precise);
          return;
        }
        if (state.gpsStatus == GpsTrackerStatus.disabledService ||
            state.gpsStatus == GpsTrackerStatus.permissionRequired ||
            state.gpsStatus == GpsTrackerStatus.permissionPermanentlyDenied) {
          setState(() => _previewPosition = null);
          return;
        }
      } catch (_) {}
      if (attempt == retries - 1) return;
      await Future<void>.delayed(Duration(seconds: 2 + attempt * 2));
      if (!current()) return;
    }
  }

  Future<void> _previewGps(AppState state) async {
    final quick = await state.lastKnownCardioLocation();
    if (mounted && quick != null) setState(() => _previewPosition = quick);
    try {
      final point = await state.previewCardioLocation();
      if (!mounted) return;
      if (point == null && _previewPosition == null) {
        _showSnack(
            'No accurate GPS fix yet. Check location access or move outdoors.');
      }
      if (point != null) setState(() => _previewPosition = point);
    } catch (_) {
      _showSnack('Unable to get a GPS fix. Move outdoors and try again.');
    }
  }

  Future<void> _chooseSport(AppState state) async {
    var query = '';
    final selected = await showGlassSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) => Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
          child: FractionallySizedBox(
            heightFactor: .78,
            child: Column(
              children: [
                ListTile(
                  title:
                      Text('Choose a sport', style: GrindText.pageTitle(sheet)),
                  trailing: IconButton(
                    onPressed: () => Navigator.pop(sheet),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    onChanged: (value) =>
                        update(() => query = value.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      labelText: 'Search sports',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                Expanded(
                  child: Builder(builder: (_) {
                    final matches = _activities
                        .where(
                          (sport) => sport.label.toLowerCase().contains(query),
                        )
                        .toList();
                    if (matches.isEmpty) {
                      return const Center(child: Text('No matching sports'));
                    }
                    return ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        for (final sport in matches)
                          ListTile(
                            leading: Icon(sport.icon),
                            title: Text(sport.label),
                            selected: state.cardioActivityType == sport.label,
                            trailing: state.cardioActivityType == sport.label
                                ? const Icon(Icons.check_rounded)
                                : null,
                            onTap: () => Navigator.pop(sheet, sport.label),
                          ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && selected != null) _selectActivity(state, selected);
  }

  Future<void> _chooseReferenceRoute(AppState state) async {
    final routes = state.cardioSessions
        .where((session) => session.routePoints.length >= 2);
    final selected = await showGlassSheet<CardioSessionRecord>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
              title: Text('Previously recorded routes',
                  style: GrindText.body(sheet))),
          if (routes.isEmpty)
            const ListTile(
                title: Text('Record an outdoor activity to add a route here.')),
          for (final route in routes)
            ListTile(
              leading: const Icon(Icons.route_rounded),
              title: Text(route.title),
              subtitle: Text(MaterialLocalizations.of(sheet)
                  .formatShortDate(route.completedAt.toLocal())),
              onTap: () => Navigator.pop(sheet, route),
            ),
        ],
      ),
    );
    if (mounted && selected != null) setState(() => _referenceRoute = selected);
  }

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
      ..showSnackBar(GrindMessage(content: Text(msg)));
  }

  Future<void> _openEditStepGoalDialog(AppState state) async {
    final ctrl = TextEditingController(text: '${state.dailyStepGoal}');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<int>(
      context: context,
      builder: (ctx) => GlassAlert(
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
            style: FilledButton.styleFrom(),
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

    final savedRecord = await showGlassSheet<CardioSessionRecord>(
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
                                  onSelected: GrindHaptics.choice(() {
                                    setSheet(() {
                                      modalActivity = a.label;
                                      titleCtrl.text = '${a.label} Session';
                                    });
                                  }),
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
                              selectedColor: GrindColors.neutralMark,
                              labelStyle: TextStyle(
                                color: sel ? Colors.white : null,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: GrindHaptics.choice(
                                  () => setSheet(() => modalIntensity = level)),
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
                            style: FilledButton.styleFrom(),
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
      builder: (ctx) => GlassAlert(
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

    showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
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
                RecordedRouteReplay(
                  session: session,
                  isImperial: isImperial,
                )
              else
                const GrindEmptyState(
                  icon: Icons.route_rounded,
                  title: 'Insufficient route coordinates',
                  subtitle:
                      'Fewer than 2 verified GPS coordinates were captured for this session.',
                ),
              const SizedBox(height: 14),
              ElevationRibbon(
                  points: session.routePoints, imperial: isImperial),
              if (session.routePoints.length >= 2)
                TextButton.icon(
                  onPressed: () => showRoutePoster(ctx, session, isImperial),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Route poster'),
                ),
              const SizedBox(height: 14),
              GrindAdaptiveTiles(
                minTileWidth: 142,
                children: [
                  GrindMetricTile(
                    icon: Icons.straighten_rounded,
                    accent: GrindColors.neutralMark,
                    label: session.distanceSource == 'gps_measured'
                        ? 'GPS Distance'
                        : 'Distance',
                    value: '${distVal.toStringAsFixed(2)} $distUnit',
                  ),
                  GrindMetricTile(
                    icon: Icons.speed_rounded,
                    accent: GrindColors.neutralMark,
                    label: 'Avg Pace',
                    value: pace,
                  ),
                ],
              ),
              if (session.totalSeconds case final int elapsed)
                Text('Total time ${_formatClock(elapsed)}',
                    style: GrindText.caption(ctx)),
              if (session.elevationGainMeters case final double elevation)
                Text('Est. ascent ${elevation.round()} m',
                    style: GrindText.caption(ctx)),
              if (session.movingSeconds case final int moving) ...[
                const SizedBox(height: 12),
                Text(
                    'Moving time ${_formatClock(moving)} · Active time ${_formatClock(session.durationSeconds)}',
                    style: GrindText.caption(ctx)),
                if (session.laps.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Recorded laps', style: GrindText.sectionTitle(ctx)),
                  for (final (index, lap) in session.laps.indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                          'Lap ${index + 1} · ${(lap.meters / 1000 * (isImperial ? 0.621371 : 1)).toStringAsFixed(2)} $distUnit'),
                      trailing: Text(_formatClock(lap.seconds)),
                    ),
                ],
                if (session.kilometerSplits.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Kilometer splits', style: GrindText.sectionTitle(ctx)),
                  for (final (index, seconds)
                      in session.kilometerSplits.indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('Km ${index + 1}'),
                      trailing: Text(_formatClock(seconds)),
                    ),
                ],
              ],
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

    final rescue = goalRescue(DateTime.now(), today, state.dailySteps,
        recentSessions: state.cardioSessions);

    final filteredSessions = state.cardioSessions.where((s) {
      if (_historyFilter == 'Measured') return s.source == 'measured_timer';
      if (_historyFilter == 'GPS Route') return s.hasGpsRoute;
      if (_historyFilter == 'Manual') return s.source != 'measured_timer';
      return true;
    }).toList();

    if (state.cardioHasActiveSession) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cardio & steps')),
        bottomNavigationBar: _buildRecordingActions(context, state),
        body: SafeArea(
          child: GrindPageContainer(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 20),
                  sliver: SliverFillRemaining(
                    hasScrollBody: false,
                    child: Align(
                      alignment: state.cardioTrackGps && !_statsExpanded
                          ? Alignment.topCenter
                          : const Alignment(0, -.25),
                      child:
                          _buildLiveCardioTimerCard(context, state, isImperial),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cardio & steps'),
        actions: [
          const HistoryCalendarButton(area: HistoryArea.cardio),
          IconButton(
            tooltip: 'Refresh cardio data',
            onPressed: state.isCloudUser && state.isOnline
                ? state.loadCardioSummary
                : null,
            icon: const Icon(Icons.sync_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: PullToLoad(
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
                GrindPhotoBanner(
                  photo: GrindPhoto.treadmills,
                  title: '$weekCardioMins min this week',
                  subtitle: 'Cardio in the last seven days',
                ),
                const SizedBox(height: 14),
                _buildLiveCardioTimerCard(context, state, isImperial),
                const SizedBox(height: 18),
                if (rescue != null)
                  GoalRescueCard(
                    rescue: rescue,
                    onStart: !state.cardioBusy
                        ? () {
                            if (state.cardioHasActiveSession) return;
                            _selectActivity(state, 'Walking');
                            _toggleRecording(state);
                          }
                        : null,
                  ),
                _buildDailySteps(context, state, today),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => ExploredMapScreen(
                                state: state, imperial: isImperial))),
                    icon: const Icon(Icons.explore_outlined),
                    label: const Text('Explored map'),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                VirtualJourneyScreen(state: state))),
                    icon: const Icon(Icons.hiking),
                    label: const Text('Virtual journey'),
                  ),
                ),
                const SizedBox(height: 14),
                _buildStepMetricsGrid(
                  context: context,
                  distText: '${distValue.toStringAsFixed(2)} $distUnit',
                  estCal: state.estimateCaloriesForSteps(today.measuredSteps),
                  weekCardioMins: weekCardioMins,
                  hasSteps: today.measuredSteps > 0,
                ),
                const SizedBox(height: 8),
                Text(
                  'Distance uses 41.5% of height as stride length. Calories use 0.04 kcal per step at 70 kg, scaled by weight. Without profile measurements, estimates use 172 cm and 72 kg.',
                  style: GrindText.caption(context),
                ),
                const SizedBox(height: 20),
                const GrindSectionHeader(title: 'Step history'),
                const SizedBox(height: 6),
                Wrap(spacing: 8, children: [
                  for (final (days, label) in [
                    (1, 'Today'),
                    (7, '7 days'),
                    (30, '30 days')
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: _stepHistoryDays == days,
                      onSelected: GrindHaptics.choice(
                          () => setState(() => _stepHistoryDays = days)),
                    ),
                ]),
                const SizedBox(height: 10),
                if (_stepHistoryDays == 1)
                  HourlyStepRing(
                      day: today,
                      status: state.stepSensorStatus,
                      currentHour: DateTime.now().hour,
                      openSettings: state.openStepSensorSettings)
                else
                  _buildStepHistoryChart(context, state, _stepHistoryDays),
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
                          selectedColor: GrindColors.neutralMark,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            color: sel ? Colors.white : null,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                          onSelected: GrindHaptics.choice(
                              () => setState(() => _historyFilter = f)),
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
          if (state.canTrackDailySteps)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Track outside workouts'),
              value: state.dailyStepTracking,
              onChanged: state.changingDailyStepTracking
                  ? null
                  : (enabled) async {
                      if (enabled == state.dailyStepTracking) return;
                      final changed = await state.setDailyStepTracking(enabled);
                      if (state.dailyStepTracking == enabled) {
                        GrindHaptics.selection();
                      }
                      if (!changed) {
                        _showSnack(state.stepSensorDetail ??
                            'Step tracking is unavailable.');
                      }
                    },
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
              accent: GrindColors.neutralMark,
              label: 'Est. Distance',
              value: hasSteps ? distText : '0.00',
              sublabel: 'Step stride est.',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GrindMetricTile(
              icon: Icons.local_fire_department_rounded,
              accent: GrindColors.neutralMark,
              label: 'Est. Burn',
              value: '$estCal kcal',
              sublabel: 'Step weight est.',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GrindMetricTile(
              icon: Icons.timer_rounded,
              accent: GrindColors.neutralMark,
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
                accent: GrindColors.neutralMark,
                label: 'Est. Distance',
                value: hasSteps ? distText : '0.00',
                sublabel: 'Estimated from steps',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GrindMetricTile(
                icon: Icons.local_fire_department_rounded,
                accent: GrindColors.neutralMark,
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
          accent: GrindColors.neutralMark,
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
      final gps = state.cardioTrackGps && state.gpsDistanceKm > 0;
      final distance =
          gps ? state.gpsDistanceKm : state.estimateDistanceKmForSteps(steps);
      var title = state.cardioActivityType;
      var notes = '';
      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => GlassAlert(
          title: const Text('Save activity'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(steps > 0
                  ? '${_formatClock(seconds)} active time and ${_formatInt(steps)} steps'
                  : '${_formatClock(seconds)} active time'),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: title,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Activity title'),
                onChanged: (value) => title = value.trim(),
              ),
              TextField(
                maxLines: 2,
                maxLength: 250,
                decoration:
                    const InputDecoration(labelText: 'Notes (optional)'),
                onChanged: (value) => notes = value.trim(),
              ),
            ],
          ),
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
        title: title.isEmpty ? state.cardioActivityType : title,
        notes: notes,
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
        startedAt: state.cardioStartedAt,
        completedAt: DateTime.now(),
      );
      final race = gps ? _raceFrame(state) : null;
      await state.logCardioSession(recording);
      await state.resetCardioTimer();
      if (mounted) {
        setState(() {
          _referenceRoute = null;
          _previewPosition = null;
          _statsExpanded = false;
        });
      }
      if (mounted && race != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => GlassAlert(
            title: const Text('Ghost Race result'),
            content: Text(
                raceGapLabel(race.gap, state.settings.units == 'imperial')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done')),
            ],
          ),
        );
      } else {
        _showSnack('Activity saved.');
      }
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
      builder: (context) => GlassAlert(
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
    if (discard == true) {
      await state.resetCardioTimer();
      if (mounted) {
        setState(() {
          _referenceRoute = null;
          _previewPosition = null;
          _statsExpanded = false;
        });
      }
    }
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
            ? state.cardioAutoPaused
                ? 'Auto-paused · waiting for movement'
                : 'Recording'
            : 'Paused';

    final reference = trackGps ? _referenceRoute : null;
    final race = active && reference != null ? _raceFrame(state) : null;
    final theme = Theme.of(context);
    final sportIcon = _activities
        .firstWhere((sport) => sport.label == state.cardioActivityType,
            orElse: () => _activities.first)
        .icon;
    final gpsReady = trackGps && _previewPosition != null;
    final (gpsLabel, gpsColor) = !trackGps
        ? ('GPS off', GrindColors.mutedOf(context))
        : switch (gpsStatus) {
            GpsTrackerStatus.disabledService => (
                'Location off',
                GrindColors.neutralMark
              ),
            GpsTrackerStatus.permissionRequired ||
            GpsTrackerStatus.permissionPermanentlyDenied =>
              ('Location blocked', GrindColors.neutralMark),
            _ when gpsReady || (active && route.isNotEmpty) => (
                'GPS ready',
                GrindColors.neutralMark
              ),
            _ => ('Searching GPS', GrindColors.neutralMark),
          };

    if (!active) {
      final showMap =
          trackGps && (_previewPosition != null || reference != null);
      return GrindSurfaceCard(
        elevated: true,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(GrindRadii.panel)),
              child: Stack(
                children: [
                  if (showMap)
                    CardioRouteMap(
                      key: ValueKey((reference?.localId, _previewPosition)),
                      points: _previewPosition == null
                          ? const []
                          : [_previewPosition!],
                      referencePoints: reference?.routePoints ?? const [],
                      height: 220,
                      follow: true,
                    )
                  else
                    _RecordHeroPlaceholder(
                      icon: trackGps && locationSettings != null
                          ? Icons.location_off_rounded
                          : sportIcon,
                      message: !trackGps
                          ? _canUseGps(state.cardioActivityType)
                              ? 'Indoor mode · steps and time only'
                              : 'Time and effort tracking'
                          : switch (gpsStatus) {
                              GpsTrackerStatus.disabledService =>
                                'Location is off. Turn it on and the map comes back on its own.',
                              GpsTrackerStatus.permissionRequired =>
                                'Allow location access to show your map.',
                              GpsTrackerStatus.permissionPermanentlyDenied =>
                                'Location access is blocked for GrindX.',
                              _ => 'Finding your location…',
                            },
                      actionLabel: !trackGps
                          ? null
                          : switch (gpsStatus) {
                              GpsTrackerStatus.disabledService =>
                                'Turn on Location',
                              GpsTrackerStatus.permissionRequired =>
                                'Allow location',
                              GpsTrackerStatus.permissionPermanentlyDenied =>
                                'Open settings',
                              _ => null,
                            },
                      onAction: busy
                          ? null
                          : locationSettings ??
                              (gpsStatus == GpsTrackerStatus.permissionRequired
                                  ? () => _previewGps(state)
                                  : null),
                    ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _GpsPill(label: gpsLabel, color: gpsColor),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final sport in _activities.take(4))
                        _SportChip(
                          label: sport.label,
                          icon: sport.icon,
                          selected: state.cardioActivityType == sport.label,
                          onTap: busy
                              ? null
                              : () => _selectActivity(state, sport.label),
                        ),
                      if (!_activities
                          .take(4)
                          .any((s) => s.label == state.cardioActivityType))
                        _SportChip(
                          label: state.cardioActivityType,
                          icon: sportIcon,
                          selected: true,
                          onTap: busy ? null : () => _chooseSport(state),
                        ),
                      _SportChip(
                        label: 'More sports',
                        icon: Icons.apps_rounded,
                        selected: false,
                        onTap: busy ? null : () => _chooseSport(state),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _RoundAction(
                          icon: sportIcon,
                          label: state.cardioActivityType,
                          size: 52,
                          onTap: busy ? null : () => _chooseSport(state),
                        ),
                      ),
                      _RoundAction(
                        icon: Icons.play_arrow_rounded,
                        label: state.cardioUsesSteps && !trackGps
                            ? 'Start tracking steps'
                            : 'Start recording',
                        size: 76,
                        primary: true,
                        onTap: busy ? null : () => _toggleRecording(state),
                      ),
                      Expanded(
                        child: _RoundAction(
                          icon: trackGps
                              ? Icons.my_location_rounded
                              : Icons.location_disabled_rounded,
                          label: trackGps ? 'Check GPS' : 'GPS off',
                          size: 52,
                          onTap:
                              busy || !trackGps || !state.gpsSupportedPlatform
                                  ? null
                                  : () => _previewGps(state),
                        ),
                      ),
                    ],
                  ),
                  if (_canUseGps(state.cardioActivityType)) ...[
                    const SizedBox(height: 14),
                    Divider(height: 1, color: GrindColors.borderOf(context)),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.satellite_alt_rounded),
                      title: const Text('Outdoor GPS'),
                      subtitle: Text(state.gpsSupportedPlatform
                          ? 'Map, distance, pace and route'
                          : 'Available on Android and iOS'),
                      value: trackGps,
                      onChanged: GrindHaptics.control(
                          busy || !state.gpsSupportedPlatform
                              ? null
                              : (value) {
                                  state.setCardioTrackGps(value);
                                  setState(() => _previewPosition = null);
                                  _autoPreview(state);
                                }),
                    ),
                    if (trackGps) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary:
                            const Icon(Icons.pause_circle_outline_rounded),
                        title: const Text('Auto-pause'),
                        subtitle: const Text('Pause the clock when you stop'),
                        value: state.cardioAutoPause,
                        onChanged: GrindHaptics.control(
                            busy ? null : state.setCardioAutoPause),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.route_outlined),
                        title:
                            Text(reference?.title ?? 'Follow a recorded route'),
                        subtitle: reference == null
                            ? const Text('Show a past route as a guide')
                            : null,
                        onTap: busy ? null : () => _chooseReferenceRoute(state),
                        trailing: reference == null
                            ? const Icon(Icons.chevron_right_rounded)
                            : IconButton(
                                tooltip: 'Clear reference route',
                                onPressed: busy
                                    ? null
                                    : () =>
                                        setState(() => _referenceRoute = null),
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ],
                  ],
                  ..._sensorNotes(context, state, locationSettings, stepStatus,
                      showGps: _previewPosition != null ||
                          gpsStatus != GpsTrackerStatus.active),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final paused = !running;
    final statusColor = paused
        ? GrindColors.neutralMark
        : state.cardioAutoPaused
            ? GrindColors.neutralMark
            : GrindColors.red;
    final stats = <(String, String)>[
      if (trackGps || steps > 0)
        (
          trackGps ? 'Distance ($unit)' : 'Est. distance ($unit)',
          trackGps && route.isEmpty
              ? '—'
              : (distanceKm * scale).toStringAsFixed(2),
        ),
      if (trackGps && state.cardioActivityType != 'Cycling')
        (
          'Average pace',
          _formatPace(elapsed, distanceKm, isImperial: isImperial),
        ),
      if (trackGps && state.cardioActivityType == 'Cycling')
        (
          'Speed ($unit/h)',
          speed == null || !running
              ? '—'
              : (speed * 3.6 * scale).toStringAsFixed(1),
        ),
      if (state.cardioUsesSteps) ('Steps', _formatInt(steps)),
      if (state.cardioCadence case final int cadence)
        ('30-sec cadence', '$cadence spm'),
      if (trackGps &&
          speed != null &&
          speed > 0 &&
          running &&
          state.cardioActivityType != 'Cycling')
        ('Current pace', _formatPace(60, speed * .06, isImperial: isImperial)),
      if (trackGps && state.gpsMovingSeconds > 0)
        ('GPS moving time', _formatClock(state.gpsMovingSeconds)),
      if (state.cardioTotalSeconds case final int total)
        ('Total time', _formatClock(total)),
    ];
    return GrindSurfaceCard(
      elevated: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 0),
            child: Row(
              children: [
                _GpsPill(label: status, color: statusColor, pulse: !paused),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    state.cardioActivityType,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (trackGps)
                  IconButton(
                    tooltip: _statsExpanded ? 'Show map' : 'Expand metrics',
                    onPressed: () {
                      GrindHaptics.selection();
                      setState(() => _statsExpanded = !_statsExpanded);
                    },
                    icon: Icon(_statsExpanded
                        ? Icons.map_outlined
                        : Icons.open_in_full_rounded),
                  ),
              ],
            ),
          ),
          if (trackGps &&
              !_statsExpanded &&
              (route.isNotEmpty ||
                  reference != null ||
                  state.gpsLivePosition != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: CardioRouteMap(
                ghost: race?.ghost,
                ghostSegment: race?.segment ?? 0,
                animateGhost: state.cardioRunning &&
                    !state.cardioAutoPaused &&
                    ModalRoute.isCurrentOf(context) == true &&
                    (WidgetsBinding.instance.lifecycleState ??
                            AppLifecycleState.resumed) ==
                        AppLifecycleState.resumed,
                // Centre on the latest fix until the first route point lands.
                points: route.isNotEmpty || state.gpsLivePosition == null
                    ? route
                    : [state.gpsLivePosition!],
                referencePoints: reference?.routePoints ?? const [],
                height: (MediaQuery.sizeOf(context).height * .34)
                    .clamp(170.0, 330.0),
                follow: true,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (reference != null)
                  GhostRaceStatus(
                    frame: race,
                    waiting: route.isEmpty,
                    imperial: isImperial,
                  ),
                Text('TIME',
                    textAlign: TextAlign.center,
                    style: GrindText.eyebrow(GrindColors.mutedOf(context))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatClock(elapsed),
                    style: GrindText.metric(context, size: 60).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, color: GrindColors.borderOf(context)),
                  for (var i = 0; i < stats.length; i += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (label, value) in stats.skip(i).take(2))
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      value,
                                      style:
                                          GrindText.metric(context, size: 28),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: GrindText.caption(context),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (i + 1 >= stats.length) const Spacer(),
                      ],
                    ),
                ],
                if (trackGps && running && state.gpsDistanceKm > 0)
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        if (state.markCardioLap()) _showSnack('Lap marked.');
                      },
                      icon: const Icon(Icons.outlined_flag_rounded),
                      label: const Text('Mark lap'),
                    ),
                  ),
                ..._sensorNotes(context, state, locationSettings, stepStatus,
                    showGps: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _sensorNotes(
    BuildContext context,
    AppState state,
    VoidCallback? locationSettings,
    StepSensorStatus? stepStatus, {
    required bool showGps,
  }) =>
      [
        if (state.cardioTrackGps &&
            state.gpsStatusDetail != null &&
            showGps) ...[
          const SizedBox(height: 8),
          Text(state.gpsStatusDetail!, style: GrindText.caption(context)),
          if (locationSettings != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: locationSettings,
                  child: const Text('Location settings')),
            ),
        ],
        if (state.cardioUsesSteps && state.stepSensorDetail != null) ...[
          const SizedBox(height: 8),
          Text(state.stepSensorDetail!, style: GrindText.caption(context)),
          if (stepStatus == StepSensorStatus.permissionPermanentlyDenied)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                  onPressed: state.openStepSensorSettings,
                  child: const Text('Motion settings')),
            ),
        ],
      ];

  Widget _buildRecordingActions(BuildContext context, AppState state) {
    final busy = state.cardioBusy || _submittingSession;
    final running = state.cardioRunning;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GrindColors.surfaceOf(context),
        border: Border(top: BorderSide(color: GrindColors.borderOf(context))),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints:
                BoxConstraints(maxWidth: GrindLayout.maxContentWidth(context)),
            child: running
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RoundAction(
                        icon: Icons.pause_rounded,
                        label: 'Pause',
                        size: 72,
                        primary: true,
                        onTap: busy ? null : () => _toggleRecording(state),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: _RoundAction(
                          icon: Icons.delete_outline_rounded,
                          label: 'Discard',
                          tooltip: 'Discard activity',
                          size: 48,
                          onTap: busy ? null : () => _discardRecording(state),
                        ),
                      ),
                      _RoundAction(
                        icon: Icons.play_arrow_rounded,
                        label: 'Resume',
                        size: 68,
                        primary: true,
                        onTap: busy ? null : () => _toggleRecording(state),
                      ),
                      const SizedBox(width: 20),
                      _RoundAction(
                        icon: Icons.flag_rounded,
                        label: 'Finish',
                        size: 68,
                        dark: true,
                        onTap: busy || state.cardioElapsedSeconds < 1
                            ? null
                            : () => _finishRecording(state),
                      ),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepHistoryChart(
      BuildContext context, AppState state, int daysCount) {
    final now = DateTime.now();
    final mapByDate = {for (final r in state.dailySteps) r.dateKey: r};
    final labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final days = List.generate(daysCount, (idx) {
      final dt = DateTime(now.year, now.month, now.day - daysCount + 1 + idx);
      final key = StepTrackerService.dateKeyFor(dt);
      final rec = mapByDate[key];
      return (
        label: daysCount == 7 ? labels[dt.weekday - 1] : '${dt.day}',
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
                    if (i < 0 ||
                        i >= days.length ||
                        (daysCount == 30 && i % 7 != 0)) {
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
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: days[i].steps.toDouble(),
                    width: daysCount == 7 ? 18 : 5,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(6)),
                    color: GrindColors.mutedOf(context),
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
                  color: GrindColors.neutralMark.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  s.hasGpsRoute
                      ? Icons.route_rounded
                      : Icons.directions_run_rounded,
                  size: 20,
                  color: GrindColors.mutedOf(context),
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
                color: GrindColors.mutedOf(context),
                compact: true,
              ),
              GrindStatusBadge(
                label: _formatClock(s.durationSeconds),
                icon: Icons.schedule_rounded,
                color: GrindColors.neutralMark,
                compact: true,
              ),
              if (s.steps > 0)
                GrindStatusBadge(
                  label: '${_formatInt(s.steps)} steps',
                  icon: Icons.directions_walk_rounded,
                  color: GrindColors.neutralMark,
                  compact: true,
                ),
              if (s.distanceKm > 0)
                GrindStatusBadge(
                  label:
                      '${distVal.toStringAsFixed(2)} $distUnit${isGpsDist ? ' (GPS)' : ' (Est/Manual)'}',
                  icon: isGpsDist
                      ? Icons.gps_fixed_rounded
                      : Icons.straighten_rounded,
                  color: GrindColors.mutedOf(context),
                  compact: true,
                ),
              if (s.routePoints.length >= 2)
                const GrindStatusBadge(
                  label: 'Tap for Route',
                  icon: Icons.route_rounded,
                  color: GrindColors.neutralMark,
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
                  color: GrindColors.neutralMark,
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

/// Map-shaped placeholder shown before a GPS fix or for indoor sports.
class _RecordHeroPlaceholder extends StatelessWidget {
  const _RecordHeroPlaceholder(
      {required this.icon,
      required this.message,
      this.actionLabel,
      this.onAction});

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      color: GrindColors.darkCard,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44, color: GrindColors.darkText),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GrindText.body(context,
                    size: 13, color: GrindColors.darkMuted),
              ),
              if (actionLabel case final label?) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: GrindColors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: onAction,
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(label),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GpsPill extends StatelessWidget {
  const _GpsPill(
      {required this.label, required this.color, this.pulse = false});

  final String label;
  final Color color;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: dark
            ? Colors.black.withValues(alpha: .62)
            : Colors.white.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(GrindRadii.pill),
        border: Border.all(color: color.withValues(alpha: .5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatusDot(color: color, pulse: pulse),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: dark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.color, required this.pulse});

  final Color color;
  final bool pulse;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: .35,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.pulse &&
        !GrindLayout.reduceMotion(context) &&
        TickerMode.of(context) &&
        (ModalRoute.isCurrentOf(context) ?? true)) {
      if (!_blink.isAnimating) _blink.repeat(reverse: true);
    } else {
      _blink.value = 1;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _blink,
        child: DecoratedBox(
          decoration:
              BoxDecoration(color: widget.color, shape: BoxShape.circle),
          child: const SizedBox(width: 8, height: 8),
        ),
      );
}

class _SportChip extends StatelessWidget {
  const _SportChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : GrindColors.textOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? GrindColors.red : GrindColors.cardElevatedOf(context),
        shape: StadiumBorder(
          side: BorderSide(
              color:
                  selected ? GrindColors.red : GrindColors.borderOf(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Large round control with its label underneath; the whole column is the
/// tap target.
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.size,
    required this.onTap,
    this.primary = false,
    this.dark = false,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final double size;
  final VoidCallback? onTap;
  final bool primary;
  final bool dark;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final Color bg;
    final Color fg;
    if (primary) {
      bg = GrindColors.red;
      fg = Colors.white;
    } else if (dark) {
      bg = GrindColors.textOf(context);
      fg = GrindColors.bgOf(context);
    } else {
      bg = GrindColors.cardElevatedOf(context);
      fg = GrindColors.textOf(context);
    }
    final child = Semantics(
      button: true,
      enabled: enabled,
      label: tooltip ?? label,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap == null
              ? null
              : () {
                  GrindHaptics.medium();
                  onTap!();
                },
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: enabled ? 1 : .45,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                      border: primary || dark
                          ? null
                          : Border.all(color: GrindColors.borderOf(context)),
                      boxShadow: primary
                          ? [
                              BoxShadow(
                                color: GrindColors.red.withValues(alpha: .35),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(icon, color: fg, size: size * .46),
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size + 40),
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.15,
                      fontWeight: primary ? FontWeight.w900 : FontWeight.w700,
                      color: GrindColors.textOf(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? child : Tooltip(message: tooltip!, child: child);
  }
}

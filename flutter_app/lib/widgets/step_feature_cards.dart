import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/step_features.dart';
import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../services/step_tracker_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'cardio_route_extras.dart';
import 'glass.dart';
import 'grindx_widgets.dart';

class HourlyStepRing extends StatefulWidget {
  const HourlyStepRing(
      {super.key,
      required this.day,
      required this.status,
      required this.currentHour,
      this.openSettings});

  final DailyStepRecord day;
  final StepSensorStatus status;
  final int currentHour;
  final VoidCallback? openSettings;

  @override
  State<HourlyStepRing> createState() => _HourlyStepRingState();
}

class _HourlyStepRingState extends State<HourlyStepRing> {
  int? _hour;

  String _time(BuildContext context, int hour) =>
      MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay(hour: hour, minute: 0));

  @override
  Widget build(BuildContext context) {
    final counts = widget.day.hourlyMeasuredSteps;
    final selected = _hour ?? widget.currentHour;
    final permission = widget.status == StepSensorStatus.permissionRequired ||
        widget.status == StepSensorStatus.permissionPermanentlyDenied;
    if (counts.isEmpty) {
      return GrindEmptyState(
        icon: Icons.schedule_rounded,
        title: 'No hourly samples',
        subtitle: permission
            ? 'Allow motion access to record hourly steps on a supported device.'
            : 'Hourly totals require individual step timestamps. Daily totals can still be available.',
        actionLabel:
            permission && widget.openSettings != null ? 'Open settings' : null,
        onAction: permission ? widget.openSettings : null,
      );
    }
    return GrindSurfaceCard(
      child: Column(children: [
        Text('24-hour ring', style: GrindText.sectionTitle(context)),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(builder: (context, constraints) {
              final center =
                  Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
              return GestureDetector(
                excludeFromSemantics: true,
                onTapUp: (tap) {
                  final p = tap.localPosition - center;
                  if (p.distance < center.dx * .55) return;
                  final radians =
                      (math.atan2(p.dy, p.dx) + math.pi / 2 + 2 * math.pi) %
                          (math.pi * 2);
                  final hour = (radians / (math.pi * 2) * 24).floor();
                  GrindHaptics.select(
                      selected, hour, (next) => setState(() => _hour = next));
                },
                child: RepaintBoundary(
                    child: CustomPaint(
                  painter: _HoursPainter(
                      counts,
                      widget.currentHour,
                      selected,
                      GrindColors.redTextOf(context),
                      GrindColors.mutedOf(context)),
                )),
              );
            }),
          ),
        ),
        Row(children: [
          IconButton(
            tooltip: 'Previous hour',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const Icon(Icons.chevron_left),
            onPressed: () => GrindHaptics.select(selected, (selected + 23) % 24,
                (next) => setState(() => _hour = next)),
          ),
          Expanded(
              child: Semantics(
            liveRegion: true,
            child: Text(
              '${_time(context, selected)}${selected == widget.currentHour ? ' · Now' : ''} · '
              '${MaterialLocalizations.of(context).formatDecimal(counts[selected] ?? 0)} steps',
              textAlign: TextAlign.center,
            ),
          )),
          IconButton(
            tooltip: 'Next hour',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const Icon(Icons.chevron_right),
            onPressed: () => GrindHaptics.select(selected, (selected + 1) % 24,
                (next) => setState(() => _hour = next)),
          ),
        ]),
        TextButton(
          onPressed: () => _pickHour(context, selected),
          child: const Text('Choose hour'),
        ),
      ]),
    );
  }

  Future<void> _pickHour(BuildContext context, int selected) async {
    final picked = await showGlassSheet<int>(
      context: context,
      useSafeArea: true,
      builder: (context) => ListView(children: [
        for (var hour = 0; hour < 24; hour++)
          ListTile(
            title: Text(_time(context, hour)),
            subtitle: Text('${widget.day.hourlyMeasuredSteps[hour] ?? 0} steps'
                '${hour == widget.currentHour ? ' · Current hour' : ''}'),
            selected: hour == selected,
            onTap: () => Navigator.pop(context, hour),
          ),
      ]),
    );
    if (mounted && picked != null) {
      GrindHaptics.select(
          selected, picked, (value) => setState(() => _hour = value));
    }
  }
}

class _HoursPainter extends CustomPainter {
  _HoursPainter(
      this.counts, this.current, this.selected, this.accent, this.muted);
  final Map<int, int> counts;
  final int current, selected;
  final Color accent, muted;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) * .40;
    final circle = Rect.fromCircle(center: middle, radius: radius);
    final maxCount = counts.values.fold<int>(1, math.max);
    const arc = math.pi / 12;
    for (var hour = 0; hour < 24; hour++) {
      final angle = hour * arc - math.pi / 2;
      final density = (counts[hour] ?? 0) / maxCount;
      canvas.drawArc(
          circle,
          angle + .02,
          arc - .04,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = hour == selected ? 17 : 8 + 6 * density
            ..color = density == 0
                ? muted.withValues(alpha: .23)
                : accent.withValues(alpha: .42 + density * .58));
      if (hour == current || hour == selected) {
        final direction =
            Offset(math.cos(angle + arc / 2), math.sin(angle + arc / 2));
        canvas.drawCircle(
            middle + direction * (radius + (hour == current ? 14 : -15)),
            3,
            Paint()..color = hour == current ? accent : muted);
      }
    }
  }

  @override
  bool shouldRepaint(_HoursPainter old) =>
      counts != old.counts ||
      current != old.current ||
      selected != old.selected ||
      accent != old.accent ||
      muted != old.muted;
}

class VirtualJourneyScreen extends StatefulWidget {
  const VirtualJourneyScreen({super.key, required this.state});

  final AppState state;

  @override
  State<VirtualJourneyScreen> createState() => _VirtualJourneyScreenState();
}

class _VirtualJourneyScreenState extends State<VirtualJourneyScreen> {
  static const _key = 'stepJourneys';
  late var _load = _read();
  bool _writing = false;
  int _scheduledMilestone = 0;

  Future<
      ({
        List<StepJourney> journeys,
        List<DailyStepRecord> steps,
        List<String> awards
      })> _read() async {
    final (features, cardio) = await (
      widget.state.loadFeatureData(),
      widget.state.loadCardioBackup()
    ).wait;
    final steps = [widget.state.todayStepRecord, ...cardio.steps];
    final journeys = StepJourney.decode(features[_key]);
    final active = journeys.where((item) => !item.finished).firstOrNull;
    final awards = <String>[];
    if (active != null) {
      final reached = active.reached(active.distance(steps));
      if (reached > active.celebrated) {
        final raw = await widget.state.updateFeatureData(_key, (value) {
          final latest = StepJourney.decode(value);
          return [
            for (final item in latest)
              if (!item.finished &&
                  item.start == active.start &&
                  item.trail == active.trail &&
                  reached > item.celebrated)
                (() {
                  awards.addAll([
                    for (var i = item.celebrated; i < reached; i++)
                      i == 3
                          ? '${item.trail.title} completed'
                          : item.trail.milestones[i],
                  ]);
                  return item.mark(reached).toJson();
                })()
              else
                item.toJson(),
          ];
        });
        return (
          journeys: StepJourney.decode(raw),
          steps: steps,
          awards: awards
        );
      }
    }
    return (journeys: journeys, steps: steps, awards: awards);
  }

  Future<void> _start(JourneyTrail trail, StepJourney? active) async {
    if (_writing) return;
    if (active != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => GlassAlert(
          title: const Text('Switch trails?'),
          content: Text('Start ${trail.title}? Completed trails are kept.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep trail')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Switch')),
          ],
        ),
      );
      if (!mounted || confirmed != true || _writing) return;
    }
    setState(() => _writing = true);
    try {
      final today = widget.state.todayStepRecord;
      final start = StepJourney(trail, today.dateKey, today.distanceKm);
      await widget.state.updateFeatureData(
          _key,
          (value) => [
                for (final journey in StepJourney.decode(value))
                  if (journey.finished) journey.toJson(),
                start.toJson(),
              ]);
      if (mounted) {
        GrindHaptics.light();
        setState(() {
          _scheduledMilestone = 0;
          _load = _read();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
            content: const Text('Could not save the trail. Try again.')));
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imperial = widget.state.settings.units == 'imperial';
    return Scaffold(
      appBar: AppBar(title: const Text('Virtual journey')),
      body: SafeArea(
          child: GrindPageContainer(
              child: AnimatedBuilder(
                  animation: widget.state,
                  builder: (context, _) => FutureBuilder(
                        future: _load,
                        builder: (context, snapshot) {
                          final data = snapshot.data;
                          final active = data?.journeys
                              .where((item) => !item.finished)
                              .firstOrNull;
                          final distance = active?.distance([
                                widget.state.todayStepRecord,
                                ...?data?.steps,
                              ]) ??
                              0.0;
                          if (active != null &&
                              !_writing &&
                              ModalRoute.isCurrentOf(context) == true) {
                            final next = active.reached(distance);
                            if (next > active.celebrated &&
                                next > _scheduledMilestone) {
                              _scheduledMilestone = next;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!mounted) return;
                                setState(() {
                                  _load = _read();
                                });
                              });
                            }
                          }
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              if (snapshot.hasError)
                                GrindEmptyState(
                                    icon: Icons.hiking,
                                    title: 'Could not load trails',
                                    subtitle:
                                        'Try loading your local step history again.',
                                    actionLabel: 'Retry',
                                    onAction: () => setState(() {
                                          _load = _read();
                                        }))
                              else if (data == null)
                                const GrindSkeletonState(
                                    label: 'Loading trails',
                                    layout: GrindSkeletonLayout.timeline)
                              else ...[
                                if (data.awards.isNotEmpty)
                                  Semantics(
                                      liveRegion: true,
                                      child: GrindSurfaceCard(
                                          child: Text(
                                              'Milestones reached · ${data.awards.join(' · ')}'))),
                                if (active == null)
                                  const Text(
                                      'Pick a trail. Your measured step distance will move you along it.')
                                else
                                  GrindSurfaceCard(
                                      child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(active.trail.title,
                                          style:
                                              GrindText.sectionTitle(context)),
                                      Text(
                                          '${routeDistance(distance * 1000, imperial)} of about '
                                          '${routeDistance(active.trail.km * 1000.0, imperial)}'),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                          height: 72,
                                          width: double.infinity,
                                          child: CustomPaint(
                                              painter: _TrailPainter(
                                                  distance / active.trail.km,
                                                  GrindColors.redTextOf(
                                                      context),
                                                  GrindColors.mutedOf(
                                                      context)))),
                                      for (final (i, name)
                                          in active.trail.milestones.indexed)
                                        Text(
                                            '${active.celebrated > i ? 'Reached' : 'Ahead'} · $name'),
                                    ],
                                  )),
                                const SizedBox(height: 12),
                                for (final trail in JourneyTrail.values
                                    .where((trail) => trail != active?.trail))
                                  ListTile(
                                    title: Text(trail.title),
                                    subtitle: Text(
                                        'Approx. ${routeDistance(trail.km * 1000.0, imperial)}'),
                                    trailing: Icon(active?.trail == trail
                                        ? Icons.check_circle_outline
                                        : Icons.chevron_right),
                                    enabled:
                                        !_writing && active?.trail != trail,
                                    onTap: () => _start(trail, active),
                                  ),
                                if (data.journeys
                                    .any((item) => item.finished)) ...[
                                  Text('Completed trails',
                                      style: GrindText.sectionTitle(context)),
                                  for (final journey in data.journeys
                                      .where((item) => item.finished))
                                    ListTile(
                                        leading:
                                            const Icon(Icons.flag_outlined),
                                        title: Text(journey.trail.title)),
                                ],
                              ],
                            ],
                          );
                        },
                      )))),
    );
  }
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter(this.progress, this.accent, this.muted);

  final double progress;
  final Color accent, muted;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(8, size.height * .68)
      ..cubicTo(size.width * .30, size.height, size.width * .22, 0,
          size.width * .5, size.height * .44)
      ..cubicTo(size.width * .72, size.height * .96, size.width * .65, 0,
          size.width - 8, size.height * .18);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = muted);
    for (final stop in [.25, .5, .75, 1.0]) {
      final at = metric.getTangentForOffset(metric.length * stop)?.position;
      if (at != null) {
        canvas.drawCircle(
            at, 4, Paint()..color = stop <= progress ? accent : muted);
      }
    }
    final marker =
        metric.getTangentForOffset(metric.length * progress)?.position;
    if (marker != null) canvas.drawCircle(marker, 7, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.progress != progress || old.accent != accent || old.muted != muted;
}

class GoalRescueCard extends StatelessWidget {
  const GoalRescueCard(
      {super.key, required this.rescue, required this.onStart});

  final ({int steps, int minutes}) rescue;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) => GrindSurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Goal rescue', style: GrindText.sectionTitle(context)),
          Text(
              '${MaterialLocalizations.of(context).formatDecimal(rescue.steps)} steps left · about a ${rescue.minutes}-minute walk'),
          TextButton.icon(
              icon: const Icon(Icons.directions_walk),
              label: const Text('Start walking'),
              onPressed: onStart),
        ]),
      );
}

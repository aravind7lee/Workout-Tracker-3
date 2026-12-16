import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import '../screens/cardio_steps_screen.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/cardio_feature_metrics.dart';
import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'cardio_route_map.dart';
import 'glass.dart';
import 'grindx_widgets.dart';

String routeDistance(double meters, bool imperial) =>
    '${(meters / (imperial ? 1609.344 : 1000)).toStringAsFixed(2)} ${imperial ? 'mi' : 'km'}';

String raceGapLabel(RaceGap? gap, bool imperial) {
  if (gap == null) return 'Off route';
  final time = gap.seconds.round();
  final distance = gap.meters.round();
  final distanceLabel = distance.abs() < 100
      ? (imperial
          ? '${(distance.abs() * 3.28084).round()} ft'
          : '${distance.abs()} m')
      : routeDistance(distance.abs().toDouble(), imperial);
  return '${time == 0 ? 'Even on time' : '${time.abs()} s ${time > 0 ? 'ahead' : 'behind'}'} · '
      '${distance == 0 ? 'even on distance' : '$distanceLabel ${distance > 0 ? 'ahead' : 'behind'}'}';
}

({double total, double latest, List<CardioRoutePoint> points}) _explore(
    List<CardioSessionRecord> sessions) {
  final distance = ExploredDistance.fromSessions(sessions);
  return (
    total: distance.totalMeters,
    latest: distance.latestMeters,
    points: [
      for (final session in sessions)
        for (final (index, point) in session.routePoints.indexed)
          if (index == 0)
            CardioRoutePoint(
                lat: point.lat, lng: point.lng, startsSegment: true)
          else
            point,
    ],
  );
}

class ExploredMapScreen extends StatefulWidget {
  const ExploredMapScreen(
      {super.key, required this.state, required this.imperial});

  final AppState state;
  final bool imperial;

  @override
  State<ExploredMapScreen> createState() => _ExploredMapScreenState();
}

class _ExploredMapScreenState extends State<ExploredMapScreen> {
  late var _data = _load();

  Future<({double total, double latest, List<CardioRoutePoint> points})>
      _load() async {
    final history = await widget.state.loadCardioBackup();
    return compute(_explore, history.sessions);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Explored map')),
        body: SafeArea(
          child: GrindPageContainer(
            child: FutureBuilder(
              future: _data,
              builder: (context, snapshot) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (snapshot.hasError)
                    GrindEmptyState(
                      icon: Icons.map_outlined,
                      title: 'Could not load saved routes',
                      subtitle: 'Your saved activities are unchanged.',
                      actionLabel: 'Retry',
                      onAction: () => setState(() {
                        _data = _load();
                      }),
                    )
                  else if (snapshot.data case final data?)
                    if (data.points.length < 2)
                      GrindEmptyState(
                        icon: Icons.route_outlined,
                        title: 'No paths explored yet',
                        subtitle:
                            'Save an activity with GPS to light up its route.',
                        actionLabel: 'Record a run',
                        onAction: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) =>
                                    const CardioStepsScreen(startRun: true))),
                      )
                    else ...[
                      Text(routeDistance(data.total, widget.imperial),
                          style: GrindText.pageTitle(context)),
                      const Text('Unique distance explored'),
                      const SizedBox(height: 8),
                      Text(
                          '${routeDistance(data.latest, widget.imperial)} new in the latest route'),
                      const SizedBox(height: 16),
                      CardioRouteMap(
                          points: data.points,
                          height: 300,
                          recorded: true,
                          dimmed: true),
                    ]
                  else
                    const GrindSkeletonState(
                        label: 'Loading saved routes',
                        layout: GrindSkeletonLayout.history),
                ],
              ),
            ),
          ),
        ),
      );
}

class ElevationRibbon extends StatefulWidget {
  const ElevationRibbon(
      {super.key, required this.points, required this.imperial});

  final List<CardioRoutePoint> points;
  final bool imperial;

  @override
  State<ElevationRibbon> createState() => _ElevationRibbonState();
}

class _ElevationRibbonState extends State<ElevationRibbon> {
  late var _elevation = RouteElevation(widget.points);
  final _rotation = ValueNotifier<double>(0);

  @override
  void didUpdateWidget(ElevationRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) {
      _elevation = RouteElevation(widget.points);
    }
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  void _rotate(double delta) {
    GrindHaptics.selection();
    _rotation.value += delta;
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.imperial ? 'ft' : 'm';
    String height(double value) =>
        '${(value * (widget.imperial ? 3.28084 : 1)).round()} $unit';
    return GrindSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Elevation ribbon', style: GrindText.sectionTitle(context)),
          if (_elevation.segments.isEmpty)
            const Text('Altitude data is unavailable for this route.')
          else ...[
            Text(
                'Climb ${height(_elevation.climb)} · High ${height(_elevation.high)} · Low ${height(_elevation.low)}'),
            const SizedBox(height: 8),
            Semantics(
              image: true,
              label:
                  'Elevation ribbon. Highest point ${height(_elevation.high)}.',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragUpdate: (drag) =>
                    _rotation.value += drag.delta.dx / 100,
                child: RepaintBoundary(
                  child: SizedBox(
                    key: const ValueKey('elevation-drawing'),
                    width: double.infinity,
                    height: 236,
                    child: CustomPaint(
                      painter: _RibbonPainter(
                        _elevation,
                        _rotation,
                        GrindColors.redTextOf(context),
                        GrindColors.textOf(context),
                        GrindColors.surfaceOf(context),
                        'High ${height(_elevation.high)}',
                        MediaQuery.textScalerOf(context),
                        Directionality.of(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Text('○ Start    ◆ Finish'),
            Wrap(children: [
              IconButton(
                  tooltip: 'Rotate left',
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  onPressed: () => _rotate(-math.pi / 6),
                  icon: const Icon(Icons.rotate_left)),
              IconButton(
                  tooltip: 'Rotate right',
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  onPressed: () => _rotate(math.pi / 6),
                  icon: const Icon(Icons.rotate_right)),
            ]),
          ]
        ],
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.data, this.angle, this.color, this.ink, this.surface,
      this.highLabel, this.textScaler, this.direction)
      : super(repaint: angle) {
    final projection = _RouteProjection(
        data.segments.expand((run) => run.map((sample) => sample.point)));
    _runs = [
      for (final run in data.segments)
        [
          for (final sample in run)
            (point: projection.normalize(sample.point), meters: sample.meters)
        ]
    ];
  }

  final RouteElevation data;
  final ValueNotifier<double> angle;
  final Color color, ink, surface;
  final String highLabel;
  final TextScaler textScaler;
  final TextDirection direction;
  late final List<List<({Offset point, double meters})>> _runs;

  @override
  void paint(Canvas canvas, Size size) {
    final cosine = math.cos(angle.value);
    final sine = math.sin(angle.value);
    Offset ground(Offset point) => Offset(
          point.dx * cosine - point.dy * sine,
          (point.dx * sine + point.dy * cosine) * .54,
        );
    final projected = [
      for (final run in _runs)
        [
          for (final sample in run)
            (
              ground: ground(sample.point),
              rise: .16 +
                  .85 *
                      (sample.meters - data.low) /
                      math.max(8, data.high - data.low),
              high: sample.meters == data.high,
            ),
        ],
    ];
    var left = double.infinity;
    var right = double.negativeInfinity;
    var top = double.infinity;
    var bottom = double.negativeInfinity;
    for (final sample in projected.expand((run) => run)) {
      left = math.min(left, sample.ground.dx);
      right = math.max(right, sample.ground.dx);
      top = math.min(top, sample.ground.dy - sample.rise);
      bottom = math.max(bottom, sample.ground.dy);
    }
    final label = TextPainter(
      text: TextSpan(
          text: highLabel,
          style: TextStyle(
              color: ink,
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700)),
      textScaler: textScaler,
      textDirection: direction,
      textAlign: TextAlign.center,
    )..layout(maxWidth: math.max(1, size.width - 22));
    final bounds = Rect.fromLTRB(left, top, right, bottom);
    final frame = Rect.fromLTRB(14, 13, size.width - 14, size.height - 13);
    final scale = math.min(
      frame.width / math.max(.001, bounds.width),
      frame.height / math.max(.001, bounds.height),
    );
    Offset fit(Offset p) => frame.center + (p - bounds.center) * scale;
    final runs = [
      for (final run in projected)
        [
          for (final sample in run)
            (
              base: fit(sample.ground),
              edge: fit(sample.ground.translate(0, -sample.rise)),
              high: sample.high
            ),
        ],
    ];

    final groundStroke = Paint()
      ..color = ink.withValues(alpha: .28)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    final topStroke = Paint()
      ..color = Color.lerp(color, Colors.white, .42)!
      ..strokeWidth = 2.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    Offset? highest;
    for (final run in runs) {
      final trail = Path()..moveTo(run.first.base.dx, run.first.base.dy);
      for (final sample in run.skip(1)) {
        trail.lineTo(sample.base.dx, sample.base.dy);
      }
      canvas.drawPath(trail, groundStroke);
    }
    // Draw far faces first when lines cross. Breaks remain separate runs.
    final faces = [
      for (final run in runs)
        for (var i = 1; i < run.length; i++) (run[i - 1], run[i]),
    ]..sort((a, b) =>
        (a.$1.base.dy + a.$2.base.dy).compareTo(b.$1.base.dy + b.$2.base.dy));
    for (final (previous, next) in faces) {
      final face = Path()
        ..moveTo(previous.edge.dx, previous.edge.dy)
        ..lineTo(next.edge.dx, next.edge.dy)
        ..lineTo(next.base.dx, next.base.dy)
        ..lineTo(previous.base.dx, previous.base.dy)
        ..close();
      final faceBounds = face.getBounds();
      if (faceBounds.width <= 0 || faceBounds.height <= 0) continue;
      final glow = next.edge.dx > previous.edge.dx ? .88 : .64;
      canvas.drawPath(
          face,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: glow),
                color.withValues(alpha: .24)
              ],
            ).createShader(faceBounds));
    }
    for (final run in runs) {
      final edge = Path()..moveTo(run.first.edge.dx, run.first.edge.dy);
      for (final sample in run) {
        edge.lineTo(sample.edge.dx, sample.edge.dy);
        if (sample.high && (highest == null || sample.edge.dy < highest.dy)) {
          highest = sample.edge;
        }
      }
      canvas.drawPath(edge, topStroke);
    }

    final start = runs.first.first.edge;
    final finish = runs.last.last.edge;
    canvas.drawCircle(start, 5, Paint()..color = ink);
    canvas.drawCircle(start, 2.5, Paint()..color = surface);
    // A diamond remains distinguishable when an out-and-back shares endpoints.
    final end =
        (start - finish).distance < 11 ? finish.translate(8, 0) : finish;
    canvas.drawPath(
        Path()
          ..moveTo(end.dx, end.dy - 5)
          ..lineTo(end.dx + 5, end.dy)
          ..lineTo(end.dx, end.dy + 5)
          ..lineTo(end.dx - 5, end.dy)
          ..close(),
        Paint()..color = ink);
    if (highest case final peak?) {
      final badgeX =
          (peak.dx - label.width / 2).clamp(7.0, size.width - label.width - 7);
      final badgeY = (peak.dy - label.height - 10)
          .clamp(3.0, size.height - label.height - 4);
      canvas.drawLine(
          peak,
          Offset(peak.dx.clamp(badgeX, badgeX + label.width),
              badgeY + label.height),
          Paint()
            ..color = ink
            ..strokeWidth = 1);
      canvas.drawCircle(peak, 3, Paint()..color = topStroke.color);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(
                  badgeX - 4, badgeY - 2, label.width + 8, label.height + 4),
              const Radius.circular(5)),
          Paint()..color = surface);
      label.paint(canvas, Offset(badgeX, badgeY));
    }
    label.dispose();
  }

  @override
  bool shouldRepaint(_RibbonPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.color != color ||
      oldDelegate.ink != ink ||
      oldDelegate.surface != surface ||
      oldDelegate.highLabel != highLabel ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.direction != direction;
}

class _RouteProjection {
  _RouteProjection(Iterable<CardioRoutePoint> input) {
    final points = input.toList();
    final first = points.first;
    origin = first.lng;
    longitudeScale = math.cos(first.lat * math.pi / 180);
    final offsets = points.map(_coordinate).toList();
    final xs = offsets.map((point) => point.dx);
    final ys = offsets.map((point) => point.dy);
    final bounds = Rect.fromLTRB(xs.reduce(math.min), ys.reduce(math.min),
        xs.reduce(math.max), ys.reduce(math.max));
    center = bounds.center;
    radius = math.max(bounds.width, bounds.height) / 2;
  }

  late final double origin, longitudeScale, radius;
  late final Offset center;

  Offset _coordinate(CardioRoutePoint point) => Offset(
      ((point.lng - origin + 540) % 360 - 180) * longitudeScale, -point.lat);

  Offset normalize(CardioRoutePoint point) =>
      radius == 0 ? Offset.zero : (_coordinate(point) - center) / radius;
}

Future<void> showRoutePoster(
        BuildContext context, CardioSessionRecord session, bool imperial) =>
    showGlassSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _RoutePoster(session: session, imperial: imperial),
    );

class _RoutePoster extends StatefulWidget {
  const _RoutePoster({required this.session, required this.imperial});
  final CardioSessionRecord session;
  final bool imperial;

  @override
  State<_RoutePoster> createState() => _RoutePosterState();
}

class _RoutePosterState extends State<_RoutePoster> {
  bool _hide = true;
  bool _busy = false;
  String? _status;

  String get _stats {
    final session = widget.session;
    final seconds = session.movingSeconds ?? session.durationSeconds;
    final unit = widget.imperial ? 'mi' : 'km';
    final distance = session.distanceKm * (widget.imperial ? .621371 : 1);
    String clock(int value) =>
        '${value ~/ 60}:${(value % 60).toString().padLeft(2, '0')}';
    return '${routeDistance(session.distanceKm * 1000, widget.imperial)}   '
        '${clock(seconds)}   ${distance > 0 ? '${clock((seconds / distance).round())}/$unit' : 'Pace unavailable'}';
  }

  Future<void> _export(_PosterPainter painter, {required bool save}) async {
    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(2);
      painter.paint(canvas, const Size.square(540));
      final picture = recorder.endRecording();
      final image = await picture.toImage(1080, 1080);
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('PNG encoding failed');
      final bytes = data.buffer.asUint8List();
      final name = 'grindx-route-${DateTime.now().microsecondsSinceEpoch}.png';
      if (save && !kIsWeb) {
        final folder = await getApplicationDocumentsDirectory();
        final file = File('${folder.path}/$name');
        await file.writeAsBytes(bytes, flush: true);
        if (mounted) {
          setState(
              () => _status = 'Saved in the app’s Documents folder as $name.');
        }
      } else {
        await Share.shareXFiles(
          [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: [name],
          sharePositionOrigin: origin,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Could not export the image. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = posterRoute(widget.session.routePoints, hideEnds: _hide);
    final painter = _PosterPainter(
        points,
        widget.session.title,
        MaterialLocalizations.of(context)
            .formatMediumDate(widget.session.completedAt.toLocal()),
        _stats);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text('Route poster', style: GrindText.pageTitle(context)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hide start and end'),
            subtitle: Text(widget.imperial
                ? 'Trims about 0.12 mi from each end'
                : 'Trims about 200 m from each end'),
            value: _hide,
            onChanged: _busy
                ? null
                : (value) => GrindHaptics.select(
                    _hide, value, (next) => setState(() => _hide = next)),
          ),
          if (points.length < 2)
            const Text('This route is too short to draw after trimming.')
          else ...[
            Center(
                child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AspectRatio(
                aspectRatio: 1,
                child: Semantics(
                    image: true,
                    label:
                        '${painter.title}, ${painter.date}, ${painter.stats}',
                    child: CustomPaint(painter: painter)),
              ),
            )),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                  onPressed: _busy ? null : () => _export(painter, save: false),
                  child: const Text('Share image')),
              OutlinedButton(
                  onPressed: _busy ? null : () => _export(painter, save: true),
                  child: const Text('Save image')),
            ]),
          ],
          if (_busy)
            const LinearProgressIndicator(semanticsLabel: 'Exporting poster'),
          if (_status case final status?)
            Semantics(liveRegion: true, child: Text(status)),
        ],
      ),
    );
  }
}

class _PosterPainter extends CustomPainter {
  const _PosterPainter(this.points, this.title, this.date, this.stats);
  final List<CardioRoutePoint> points;
  final String title, date, stats;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 540, size.height / 540);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 540, 540),
        Paint()..color = GrindColors.darkBg);
    final projection = _RouteProjection(points);
    final path = Path();
    for (final (index, point) in points.indexed) {
      final pixel = const Offset(270, 287) + projection.normalize(point) * 144;
      if (index == 0 || point.startsSegment) {
        path.moveTo(pixel.dx, pixel.dy);
      } else {
        path.lineTo(pixel.dx, pixel.dy);
      }
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
        path,
        stroke
          ..strokeWidth = 11
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9)
          ..color = GrindColors.red);
    canvas.drawPath(
        path,
        stroke
          ..strokeWidth = 3
          ..maskFilter = null
          ..color = GrindColors.redBright);
    void text(String value, double size, double y, {int lines = 1}) {
      final painter = TextPainter(
        text: TextSpan(
            text: value,
            style: TextStyle(
                color: GrindColors.darkText,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
                fontSize: size)),
        maxLines: lines,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 468);
      painter.paint(canvas, Offset(36, y));
      painter.dispose();
    }

    text(title, 27, 34, lines: 2);
    text(date, 17, 106);
    text(stats, 18, 470);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PosterPainter oldDelegate) =>
      points != oldDelegate.points ||
      title != oldDelegate.title ||
      date != oldDelegate.date ||
      stats != oldDelegate.stats;
}

class GhostRaceStatus extends StatelessWidget {
  const GhostRaceStatus(
      {super.key,
      required this.frame,
      required this.waiting,
      required this.imperial});

  final RaceFrame? frame;
  final bool waiting, imperial;

  @override
  Widget build(BuildContext context) => Text(
        frame == null
            ? 'Ghost Race unavailable · this guide has no route timing'
            : waiting
                ? 'Ghost Race · waiting for GPS'
                : 'Ghost Race · ${raceGapLabel(frame!.gap, imperial)}',
        style: GrindText.body(context),
      );
}

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/route_replay.dart';
import '../theme/app_theme.dart';

Color routePaceColor(BuildContext context, RoutePaceBand? band) =>
    switch (band) {
      RoutePaceBand.faster => GrindColors.deltaOf(context),
      RoutePaceBand.average => GrindColors.textOf(context),
      RoutePaceBand.slower => GrindColors.redTextOf(context),
      null => GrindColors.red,
    };

class CardioReplayOverlay extends StatefulWidget {
  const CardioReplayOverlay({
    super.key,
    required this.replay,
    required this.progress,
    required this.showFullRoute,
  });

  final RouteReplay replay;
  final ValueListenable<double> progress;
  final bool showFullRoute;

  @override
  State<CardioReplayOverlay> createState() => _CardioReplayOverlayState();
}

class _CardioReplayOverlayState extends State<CardioReplayOverlay> {
  _RouteProjection? _projection;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final colors = [
      routePaceColor(context, null),
      for (final band in RoutePaceBand.values) routePaceColor(context, band),
    ];
    var projection = _projection;
    if (projection == null ||
        projection.camera != camera ||
        projection.replay != widget.replay ||
        !listEquals(projection.colors, colors)) {
      projection?.dispose();
      projection = _projection = _RouteProjection(
        camera,
        widget.replay,
        colors,
      );
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ReplayPainter(
            projection,
            widget.progress,
            widget.showFullRoute,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _projection?.dispose();
    super.dispose();
  }
}

class _RouteProjection {
  _RouteProjection(this.camera, this.replay, this.colors) {
    points = [
      for (final point in replay.points)
        camera.latLngToScreenOffset(
            LatLng(point.lat.clamp(-85.05, 85.05), point.lng)),
    ];
    final outline = ui.Path();
    final paths = List<ui.Path>.generate(colors.length, (_) => ui.Path());
    // Cache bounded chunks so a recorded route never needs a full rebuild on
    // every animation frame. Partial chunks still use the exact sampled edge.
    for (var first = 1; first < points.length; first += chunkSize) {
      outline.reset();
      for (final path in paths) {
        path.reset();
      }
      final end = (first + chunkSize).clamp(0, points.length);
      for (var i = first; i < end; i++) {
        if (replay.points[i].startsSegment) continue;
        final a = points[i - 1];
        final b = points[i];
        outline
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
        paths[_colorIndex(i)]
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      }
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawPath(outline, trackHalo);
      canvas.drawPath(outline, trackBorder);
      for (final (index, path) in paths.indexed) {
        canvas.drawPath(path, trackColor(colors[index]));
      }
      pictures.add(recorder.endRecording());
    }
  }

  static const chunkSize = 64;
  final MapCamera camera;
  final RouteReplay replay;
  final List<Color> colors;
  late final List<Offset> points;
  final pictures = <ui.Picture>[];

  int _colorIndex(int edge) => (replay.paceBands[edge]?.index ?? -1) + 1;

  Paint get trackHalo => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8
    ..strokeCap = StrokeCap.round
    ..color = GrindColors.lightSurface;

  Paint get trackBorder => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6.5
    ..strokeCap = StrokeCap.round
    ..color = GrindColors.lightText;

  Paint trackColor(Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.5
    ..strokeCap = StrokeCap.round
    ..color = color;

  void drawPartial(Canvas canvas, RouteReplayFrame frame) {
    final chunks = frame.index ~/ chunkSize;
    for (var i = 0; i < chunks; i++) {
      canvas.drawPicture(pictures[i]);
    }
    final lines = <(Offset, Offset, int)>[
      for (var i = chunks * chunkSize + 1; i <= frame.index; i++)
        if (!replay.points[i].startsSegment) (points[i - 1], points[i], i),
      if (frame.fraction > 0)
        (
          points[frame.index],
          Offset.lerp(
              points[frame.index], points[frame.index + 1], frame.fraction)!,
          frame.index + 1,
        ),
    ];
    final halo = trackHalo;
    final border = trackBorder;
    for (final (a, b, _) in lines) {
      canvas.drawLine(a, b, halo);
    }
    for (final (a, b, _) in lines) {
      canvas.drawLine(a, b, border);
    }
    final inks = colors.map(trackColor).toList();
    for (final (a, b, i) in lines) {
      canvas.drawLine(a, b, inks[_colorIndex(i)]);
    }
  }

  void dispose() {
    for (final picture in pictures) {
      picture.dispose();
    }
  }
}

class _ReplayPainter extends CustomPainter {
  _ReplayPainter(this.route, this.progress, this.showFullRoute)
      : super(repaint: progress);

  final _RouteProjection route;
  final ValueListenable<double> progress;
  final bool showFullRoute;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = route.replay.frame(progress.value);
    if (showFullRoute || progress.value >= 1) {
      for (final picture in route.pictures) {
        canvas.drawPicture(picture);
      }
    } else {
      route.drawPartial(canvas, frame);
    }
    final position = frame.fraction == 0
        ? route.points[frame.index]
        : Offset.lerp(route.points[frame.index], route.points[frame.index + 1],
            frame.fraction)!;
    canvas.drawCircle(
      position,
      13,
      Paint()
        ..color = GrindColors.redBright.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(position, 7.5, Paint()..color = GrindColors.lightSurface);
    canvas.drawCircle(position, 5, Paint()..color = GrindColors.red);
  }

  @override
  bool shouldRepaint(_ReplayPainter oldDelegate) =>
      route != oldDelegate.route ||
      progress != oldDelegate.progress ||
      showFullRoute != oldDelegate.showFullRoute;
}

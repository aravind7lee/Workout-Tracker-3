import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../data/muscle_focus.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'visual_viewport.dart';

class MuscleFocusDiagram extends StatelessWidget {
  const MuscleFocusDiagram(
      {super.key, required this.regions, this.height = 110});

  final Set<MuscleRegion> regions;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 1.12,
          child: CustomPaint(
            size: Size(height * 1.12, height),
            painter: _MusclePainter(
              regions,
              colors.onSurface.withValues(alpha: .12),
              colors.onSurface.withValues(alpha: .25),
              GrindColors.red,
            ),
          ),
        ),
      ),
    );
  }
}

enum MuscleSide { front, back }

/// The same bilateral anatomy and coordinate transform used by the painter.
abstract final class MuscleDiagramGeometry {
  static Map<MuscleRegion, List<Path>> _paths(MuscleSide side) =>
      side == MuscleSide.front ? _MusclePainter._front : _MusclePainter._back;

  static Iterable<MuscleRegion> regions(MuscleSide side) => _paths(side).keys;

  static double _scale(Size size) =>
      math.min(size.width / 84, size.height / 182);

  static Offset _origin(Size size, double scale) =>
      Offset((size.width - 84 * scale) / 2, (size.height - 182 * scale) / 2);

  static final _hitRegions = {
    for (final side in MuscleSide.values)
      side: [
        for (final entry in _paths(side).entries.toList().reversed)
          for (final path in entry.value)
            (region: entry.key, path: path, bounds: path.getBounds()),
      ],
  };
  static final _edges = <Path, List<Offset>>{};
  static final _positions = <(MuscleSide, MuscleRegion), Offset?>{};

  /// A point inside the painted muscle, in the single figure's logical pixels.
  /// Returns null when the region is not visible on this side.
  static Offset? positionFor(
    MuscleSide side,
    Size size,
    MuscleRegion region, {
    bool rightHalf = false,
  }) {
    final scale = _scale(size);
    if (scale <= 0 || !scale.isFinite) return null;
    final position = _positions.putIfAbsent((side, region), () {
      for (final path in _paths(side)[region] ?? const <Path>[]) {
        final bounds = path.getBounds();
        final center = bounds.center;
        const anatomySize = Size(84, 182);
        if (hitTest(side, anatomySize, center, tolerance: 0) == region) {
          return center;
        }
        // A narrow or concave region can have a bounding-box center outside
        // its visible fill. Find the closest pixel inside its actual path.
        Offset? nearest;
        var distance = double.infinity;
        for (var y = bounds.top; y < bounds.bottom; y += .5) {
          for (var x = bounds.left; x < bounds.right; x += .5) {
            final point = Offset(x, y);
            final delta = (point - center).distanceSquared;
            if (delta < distance &&
                path.contains(point) &&
                hitTest(side, anatomySize, point, tolerance: 0) == region) {
              distance = delta;
              nearest = point;
            }
          }
        }
        if (nearest != null) return nearest;
      }
      return null;
    });
    if (position == null) return null;
    final point = rightHalf ? Offset(84 - position.dx, position.dy) : position;
    return _origin(size, scale) + point * scale;
  }

  /// Exact filled paths take precedence over the nearest boundary. Coordinates
  /// and tolerance are in logical pixels in the single figure's paint box.
  static MuscleRegion? hitTest(
    MuscleSide side,
    Size size,
    Offset position, {
    double tolerance = 8,
  }) {
    final scale = _scale(size);
    if (scale <= 0 || !scale.isFinite) return null;
    final point = (position - _origin(size, scale)) / scale;
    final folded = Offset(math.min(point.dx, 84 - point.dx), point.dy);
    var best = tolerance / scale;
    MuscleRegion? nearest;
    for (final item in _hitRegions[side]!) {
      if (item.bounds.contains(folded) && item.path.contains(folded)) {
        return item.region;
      }
      if (best == 0 || !item.bounds.inflate(best).contains(folded)) continue;
      final edge = _edges.putIfAbsent(
          item.path,
          () => [
                for (final metric in item.path.computeMetrics())
                  for (double step = 0; step < metric.length; step++)
                    metric.getTangentForOffset(step)!.position,
              ]);
      for (final sample in edge) {
        final distance = (sample - folded).distance;
        if (distance < best) {
          best = distance;
          nearest = item.region;
        }
      }
    }
    return nearest;
  }
}

/// A single front or back projection. Pair it with labelled muscle controls
/// when the figure is interactive.
class MuscleBodyFigure extends StatelessWidget {
  const MuscleBodyFigure({
    super.key,
    required this.side,
    this.regions = const {},
    this.earlier = const {},
    this.selected,
  });

  final MuscleSide side;
  final Set<MuscleRegion> regions;
  final Set<MuscleRegion> earlier;
  final MuscleRegion? selected;

  @override
  Widget build(BuildContext context) {
    final ink = GrindColors.textOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _MusclePainter(
            regions,
            ink.withValues(alpha: .16),
            ink.withValues(alpha: .36),
            GrindColors.red,
            side: side,
            earlier: earlier,
            selected: selected,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class LiquidMuscleDiagram extends StatefulWidget {
  const LiquidMuscleDiagram(
      {super.key, required this.counts, this.side, this.selected});

  final Map<MuscleRegion, int> counts;
  final MuscleSide? side;
  final MuscleRegion? selected;

  @override
  State<LiquidMuscleDiagram> createState() => _LiquidMuscleDiagramState();
}

class _LiquidMuscleDiagramState extends State<LiquidMuscleDiagram>
    with WidgetsBindingObserver, VisualViewport<LiquidMuscleDiagram> {
  final _tilt = ValueNotifier<double>(0);
  StreamSubscription<AccelerometerEvent>? _subscription;
  var _sideLaidOut = false;
  bool _motionEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.side != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _sideLaidOut = true;
        checkVisualViewport();
        _updateMotion();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionEnabled = TickerMode.of(context) &&
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _updateMotion();
  }

  @override
  void didUpdateWidget(covariant LiquidMuscleDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _updateMotion();

  @override
  bool get tracksVisualViewport => widget.side != null;

  @override
  void visualViewportChanged() => _updateMotion();

  void _updateMotion() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final supported = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!supported ||
        !_motionEnabled ||
        (widget.side != null && (!_sideLaidOut || !insideVisualViewport)) ||
        widget.counts.isEmpty ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _tilt.value = 0;
      return;
    }
    _subscription ??= accelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 70),
    ).listen((event) {
      final desired = (event.x / 9.81).clamp(-1, 1);
      final next = _tilt.value * .72 + desired * .28;
      if ((next - _tilt.value).abs() > .015) _tilt.value = next;
    }, onError: (Object _) {
      _tilt.value = 0;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription?.cancel());
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final figure = ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _MusclePainter(
            widget.counts.keys.toSet(),
            ink.withValues(alpha: .12),
            ink.withValues(alpha: .25),
            GrindColors.red,
            counts: widget.counts,
            tilt: _tilt,
            side: widget.side,
            selected: widget.selected,
          ),
          child: widget.side == null ? null : const SizedBox.expand(),
        ),
      ),
    );
    return widget.side == null
        ? AspectRatio(aspectRatio: 1.12, child: figure)
        : figure;
  }
}

/// A compact, single-view crop for exercise lists and pickers.
class ExerciseMuscleThumbnail extends StatelessWidget {
  const ExerciseMuscleThumbnail({super.key, required this.exercise});

  final ExerciseItem exercise;

  @override
  Widget build(BuildContext context) {
    final ink = GrindColors.textOf(context);
    final regions = MuscleFocus.forExercise(
        [exercise], exercise.name, exercise.muscleGroup);
    final equipment = exercise.equipment.trim();
    final symbol = switch (equipment.toLowerCase()) {
      'barbell' || 'ez bar' || 'ez-bar' || 'trap bar' => _Equipment.barbell,
      'dumbbell' => _Equipment.dumbbell,
      'machine' || 'smith machine' => _Equipment.machine,
      'cable' => _Equipment.cable,
      'bodyweight' || 'body weight' => _Equipment.bodyweight,
      _ => _Equipment.other,
    };
    return Semantics(
      label: equipment.isEmpty
          ? 'Equipment not specified'
          : 'Equipment: $equipment',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: 60,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: GrindColors.cardElevatedOf(context),
              child: Stack(fit: StackFit.expand, children: [
                if (regions.isEmpty)
                  Icon(Icons.fitness_center_rounded, color: ink, size: 23)
                else
                  CustomPaint(
                    painter: _MusclePainter(
                        regions,
                        ink.withValues(alpha: .16),
                        ink.withValues(alpha: .30),
                        GrindColors.redTextOf(context),
                        cropped: true),
                  ),
                PositionedDirectional(
                  end: 2,
                  bottom: 2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: GrindColors.bgOf(context),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: CustomPaint(
                        size: const Size.square(15),
                        painter: _EquipmentPainter(symbol, ink),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Equipment { barbell, dumbbell, machine, cable, bodyweight, other }

class _EquipmentPainter extends CustomPainter {
  const _EquipmentPainter(this.symbol, this.ink);

  final _Equipment symbol;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 16, size.height / 16);
    final paint = Paint()
      ..color = ink
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round;
    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);

    switch (symbol) {
      case _Equipment.barbell:
        line(1, 8, 15, 8);
        line(4, 3, 4, 13);
        line(12, 3, 12, 13);
        line(6, 5, 6, 11);
        line(10, 5, 10, 11);
      case _Equipment.dumbbell:
        line(4, 8, 12, 8);
        line(3, 5.5, 3, 10.5);
        line(13, 5.5, 13, 10.5);
        line(5.5, 4, 5.5, 12);
        line(10.5, 4, 10.5, 12);
      case _Equipment.machine:
        line(3, 13.5, 14, 13.5);
        line(5, 2, 5, 13.5);
        line(5, 2, 13, 2);
        line(13, 2, 13, 8);
        line(9, 9, 14, 9);
        line(7, 7, 7, 12);
      case _Equipment.cable:
        canvas.drawCircle(
            const Offset(5, 4), 2, paint..style = PaintingStyle.stroke);
        line(5, 6, 11, 10);
        canvas.drawCircle(const Offset(12, 12), 2, paint);
      case _Equipment.bodyweight:
        canvas.drawCircle(const Offset(8, 3), 1.5, paint);
        line(8, 6, 8, 9.5);
        line(4, 6.5, 12, 6.5);
        line(8, 9.5, 4.5, 14);
        line(8, 9.5, 11.5, 14);
      case _Equipment.other:
        line(4, 8, 12, 8);
        line(8, 4, 8, 12);
        canvas.drawCircle(
            const Offset(8, 8), 6.5, paint..style = PaintingStyle.stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EquipmentPainter oldDelegate) =>
      symbol != oldDelegate.symbol || ink != oldDelegate.ink;
}

// The front and back use the same original silhouette. Each independently
// outlined region is mirrored so its position and emphasis stay consistent.
class _MusclePainter extends CustomPainter {
  _MusclePainter(this.regions, this.muscle, this.line, this.accent,
      {this.cropped = false,
      this.counts,
      this.tilt,
      this.side,
      this.earlier = const {},
      this.selected})
      : super(repaint: tilt);

  final bool cropped;
  final MuscleSide? side;
  final Set<MuscleRegion> earlier;
  final MuscleRegion? selected;
  final Map<MuscleRegion, int>? counts;
  final ValueListenable<double>? tilt;

  final Set<MuscleRegion> regions;
  final Color muscle;
  final Color line;
  final Color accent;

  static final _outline = Path()
    ..moveTo(42, 3)
    ..cubicTo(32, 3, 31, 17, 36, 23)
    ..lineTo(35, 28)
    ..lineTo(21, 33)
    ..quadraticBezierTo(12, 34, 10, 47)
    ..lineTo(7, 64)
    ..lineTo(4, 78)
    ..lineTo(3, 93)
    ..lineTo(1, 102)
    ..lineTo(5, 109)
    ..lineTo(9, 106)
    ..lineTo(10, 98)
    ..lineTo(14, 86)
    ..lineTo(20, 66)
    ..lineTo(23, 60)
    ..quadraticBezierTo(26, 72, 25, 77)
    ..quadraticBezierTo(18, 93, 22, 113)
    ..lineTo(25, 128)
    ..quadraticBezierTo(24, 139, 29, 153)
    ..lineTo(30, 169)
    ..lineTo(25, 176)
    ..quadraticBezierTo(25, 182, 35, 179)
    ..lineTo(39, 175)
    ..lineTo(38, 160)
    ..lineTo(41, 141)
    ..lineTo(39, 129)
    ..lineTo(42, 105)
    ..close();

  static final _head = Path()
    ..moveTo(42, 5)
    ..cubicTo(33, 5, 33, 17, 37, 23)
    ..quadraticBezierTo(42, 28, 47, 23)
    ..cubicTo(51, 17, 51, 5, 42, 5)
    ..close();

  // Each row follows the left half of the figure clockwise.
  static final _front = _makePaths({
    MuscleRegion.upperChest: [
      [23, 42, 28, 34, 37, 34, 41, 39, 41, 46, 30, 46]
    ],
    MuscleRegion.midChest: [
      [23, 44, 30, 48, 41, 48, 41, 53, 35, 57, 27, 55]
    ],
    MuscleRegion.lowerChest: [
      [25, 54, 35, 59, 41, 55, 40, 61, 33, 63, 27, 60]
    ],
    MuscleRegion.frontDelts: [
      [15, 41, 22, 35, 27, 35, 22, 43, 19, 53, 15, 51]
    ],
    MuscleRegion.sideDelts: [
      [13, 41, 17, 38, 14, 51, 12, 56, 10, 51]
    ],
    MuscleRegion.biceps: [
      [13, 55, 19, 53, 21, 57, 16, 71, 11, 72, 11, 64]
    ],
    MuscleRegion.forearms: [
      [10, 73, 15, 73, 14, 81, 9, 96, 5, 95, 6, 83]
    ],
    MuscleRegion.abdominals: [
      [33, 65, 41, 63, 41, 70, 33, 71],
      [33, 73, 41, 72, 41, 78, 34, 80],
      [34, 82, 41, 80, 41, 94, 37, 90]
    ],
    MuscleRegion.obliques: [
      [26, 61, 31, 65, 32, 79, 36, 91, 28, 86, 26, 78]
    ],
    MuscleRegion.quadriceps: [
      [27, 88, 34, 94, 35, 106, 34, 119, 30, 127, 26, 119, 23, 103]
    ],
    MuscleRegion.adductors: [
      [35, 95, 41, 98, 39, 114, 34, 126, 36, 110]
    ],
    MuscleRegion.calves: [
      [27, 131, 31, 133, 34, 144, 34, 160, 30, 153, 27, 141]
    ],
  });
  static final _back = _makePaths({
    MuscleRegion.traps: [
      [36, 27, 42, 28, 42, 50, 37, 47, 30, 36, 23, 34]
    ],
    MuscleRegion.upperBack: [
      [25, 36, 30, 39, 37, 49, 41, 51, 41, 62, 36, 58, 30, 53, 25, 49]
    ],
    MuscleRegion.lats: [
      [23, 48, 30, 55, 37, 61, 38, 66, 34, 76, 27, 70, 26, 59]
    ],
    MuscleRegion.lowerBack: [
      [40, 60, 41, 62, 41, 88, 35, 85, 34, 78, 39, 70]
    ],
    MuscleRegion.rearDelts: [
      [18, 36, 24, 35, 24, 43, 21, 53, 15, 49]
    ],
    MuscleRegion.sideDelts: [
      [13, 41, 17, 38, 14, 51, 12, 56, 10, 51]
    ],
    MuscleRegion.triceps: [
      [13, 54, 19, 51, 21, 56, 18, 64, 14, 72, 10, 72, 11, 61]
    ],
    MuscleRegion.forearms: [
      [10, 74, 15, 73, 14, 82, 9, 96, 5, 95, 6, 83]
    ],
    MuscleRegion.glutes: [
      [28, 80, 35, 85, 41, 89, 41, 99, 35, 102, 27, 99, 24, 92]
    ],
    MuscleRegion.hamstrings: [
      [24, 101, 32, 104, 39, 102, 38, 113, 35, 125, 29, 128, 26, 119]
    ],
    MuscleRegion.calves: [
      [28, 130, 35, 129, 39, 136, 39, 144, 35, 159, 30, 151, 27, 139]
    ],
  });

  static Map<MuscleRegion, List<Path>> _makePaths(
    Map<MuscleRegion, List<List<double>>> points,
  ) =>
      points.map((region, shapes) => MapEntry(region, [
            for (final p in shapes) _roundedRegion(p),
          ]));

  static Path _roundedRegion(List<double> points) {
    final path = Path();
    final last = points.length - 2;
    path.moveTo(
        (points[last] + points[0]) / 2, (points[last + 1] + points[1]) / 2);
    for (var i = 0; i < points.length; i += 2) {
      final next = (i + 2) % points.length;
      path.quadraticBezierTo(
          points[i],
          points[i + 1],
          (points[i] + points[next]) / 2,
          (points[i + 1] + points[next + 1]) / 2);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (side case final view?) {
      final scale = MuscleDiagramGeometry._scale(size);
      final origin = MuscleDiagramGeometry._origin(size, scale);
      canvas.translate(origin.dx, origin.dy);
      canvas.scale(scale);
      _figure(canvas, MuscleDiagramGeometry._paths(view));
      return;
    }
    if (cropped) {
      final frontCount = regions.where(_front.containsKey).length;
      final backCount = regions.where(_back.containsKey).length;
      final anatomy = backCount > frontCount ? _back : _front;
      Rect? bounds;
      for (final region in regions) {
        for (final path in anatomy[region] ?? const <Path>[]) {
          final regionBounds = path.getBounds();
          final bilateral = Rect.fromLTRB(regionBounds.left, regionBounds.top,
              84 - regionBounds.left, regionBounds.bottom);
          bounds = bounds?.expandToInclude(bilateral) ?? bilateral;
        }
      }
      if (bounds != null) {
        final crop = bounds.inflate(9);
        final scale =
            (size.width / crop.width).clamp(0.0, size.height / crop.height);
        canvas.translate(size.width / 2, size.height / 2);
        canvas.scale(scale);
        canvas.translate(-crop.center.dx, -crop.center.dy);
        _figure(canvas, anatomy);
        return;
      }
    }
    final scale = size.height / 182;
    canvas.translate((size.width - scale * 198) / 2, 0);
    canvas.scale(scale);
    _figure(canvas, _front);
    canvas.translate(114, 0);
    _figure(canvas, _back);
  }

  void _figure(Canvas canvas, Map<MuscleRegion, List<Path>> anatomy) {
    final fill = Paint()..color = muscle.withValues(alpha: .55 * muscle.a);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = line;
    for (var side = 0; side < 2; side++) {
      canvas.save();
      if (side == 1) {
        canvas.translate(84, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawPath(_outline, fill);
      canvas.drawPath(_outline, stroke);
      for (final entry in anatomy.entries) {
        final paint = Paint()
          ..color = counts == null && regions.contains(entry.key)
              ? accent
              : earlier.contains(entry.key)
                  ? accent.withValues(alpha: .45)
                  : muscle;
        for (final path in entry.value) {
          final focused = selected == entry.key;
          if (focused) {
            canvas.save();
            canvas.translate(0, -2);
            canvas.drawPath(
              path,
              Paint()
                ..color = accent.withValues(alpha: .72)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
            );
          }
          canvas.drawPath(path, focused ? (Paint()..color = accent) : paint);
          final count = counts?[entry.key] ?? 0;
          if (count > 0 && !focused) {
            _drawLiquid(canvas, path, count, side == 1);
          }
          canvas.drawPath(path, stroke);
          if (focused) canvas.restore();
        }
      }
      canvas.restore();
    }
    canvas.drawPath(_head, fill);
    canvas.drawPath(_head, stroke);
  }

  void _drawLiquid(Canvas canvas, Path shape, int count, bool mirrored) {
    final bounds = shape.getBounds();
    final level = (count / 10).clamp(0.0, 1.0);
    final motion = (tilt?.value ?? 0) * (mirrored ? -1 : 1);
    final top = bounds.bottom - bounds.height * level;
    canvas.save();
    canvas.clipPath(shape);
    final colors = [Color.lerp(accent, Colors.white, .24)!, accent];
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(bounds);
    if (level == 1) {
      canvas.drawRect(bounds, paint);
    } else {
      final surface = Path()
        ..moveTo(bounds.left, top - motion * bounds.height * .3);
      for (var i = 1; i <= 12; i++) {
        final position = i / 12;
        surface.lineTo(
            bounds.left + bounds.width * position,
            top +
                motion * bounds.height * (.60 * position - .30) +
                math.sin(position * math.pi * 2) * (1 + motion.abs()));
      }
      surface.lineTo(bounds.right, bounds.bottom);
      surface.lineTo(bounds.left, bounds.bottom);
      surface.close();
      canvas.drawPath(surface, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MusclePainter oldDelegate) =>
      !mapEquals(oldDelegate.counts, counts) ||
      !setEquals(regions, oldDelegate.regions) ||
      cropped != oldDelegate.cropped ||
      side != oldDelegate.side ||
      !setEquals(earlier, oldDelegate.earlier) ||
      selected != oldDelegate.selected ||
      muscle != oldDelegate.muscle ||
      line != oldDelegate.line ||
      accent != oldDelegate.accent;
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/muscle_focus.dart';
import '../theme/app_theme.dart';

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

// The front and back use the same original silhouette. Each independently
// outlined region is mirrored so its position and emphasis stay consistent.
class _MusclePainter extends CustomPainter {
  _MusclePainter(this.regions, this.muscle, this.line, this.accent);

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
          ..color = regions.contains(entry.key) ? accent : muscle;
        for (final path in entry.value) {
          canvas.drawPath(path, paint);
          canvas.drawPath(path, stroke);
        }
      }
      canvas.restore();
    }
    canvas.drawPath(_head, fill);
    canvas.drawPath(_head, stroke);
  }

  @override
  bool shouldRepaint(_MusclePainter oldDelegate) =>
      !setEquals(regions, oldDelegate.regions) ||
      muscle != oldDelegate.muscle ||
      line != oldDelegate.line ||
      accent != oldDelegate.accent;
}

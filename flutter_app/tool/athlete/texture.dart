// ignore_for_file: curly_braces_in_flow_control_structures
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'render.dart' show png;
import 'sdf.dart';

/// Bakes one 1024 px picture per body:
/// face and ears, unrolled around the head   (0, 0) 768 x 704
/// hair, mirrored, rolled front to back      (768, 0) 256 x 704
/// studio lighting by surface direction      (0, 704) 320 x 320
const size = 1024, high = 704, faceW = 768;

/// The same layout is read by lib/widgets/athlete_figure.dart.
(double, double) faceAt(double i, double j) =>
    ((i / faceW - .5) * 3.84, 182 - j / high * 25.2);
(double, double) hairAt(double i, double j) =>
    (i / 256 * 8.8, (j / high * 300 - 30) * pi / 180);

List<double> unit(double x, double y, double z) {
  final l = sqrt(x * x + y * y + z * z);
  return [x / l, y / l, z / l];
}

final key = unit(-.45, .62, .64), fill = unit(.8, .1, .55);
final red = unit(.75, .25, -.6), cool = unit(-.8, .2, -.55);
final half = unit(-.45, .62, 1.64);

/// Warm key, cool fill and a red edge. Shadows stay warm, as skin does.
List<double> light(double x, double y) {
  final r = sqrt(x * x + y * y);
  if (r > 1) {
    x /= r;
    y /= r;
  }
  final z = sqrt(max(0, 1 - x * x - y * y));
  double dot(List<double> v) => x * v[0] + y * v[1] + z * v[2];
  final k = max(0.0, dot(key)), f = max(0.0, dot(fill));
  final fresnel = pow(1 - z, 3);
  final rr = fresnel * max(0.0, dot(red) + .25);
  final rc = fresnel * max(0.0, dot(cool) + .1);
  final gloss = pow(max(0.0, dot(half)), 26) * .15;
  final sky = .15 + .13 * (.5 + .5 * y);
  double tone(double a, double b, double c, double d, double p) =>
      pow((k * a + f * b + sky + gloss + rr * c + rc * d) / 1.22, p)
          .clamp(0, 1)
          .toDouble();
  return [
    tone(1.06, .27, 1.7, .4, 1 / 1.78),
    tone(1.0, .28, .32, .42, 1 / 1.60),
    tone(.95, .32, .2, .47, 1 / 1.54),
  ];
}

void main(List<String> a) async {
  final g = double.parse(a[0]);
  final rgb = Uint8List(size * size * 3);
  final n = Platform.numberOfProcessors;
  final parts = await Future.wait([
    for (var t = 0; t < n; t++)
      Isolate.run(() {
        final s = Shape(g: g, mus: .5, fat: .2)..build();
        final tmp = Float64List(3);
        final o = Uint8List(size * size * 3);
        // Walks in from outside until it meets the surface.
        List<double>? find(
            double ox, double oy, double oz, double dx, double dy, double dz) {
          var r = 13.5;
          for (var i = 0; i < 90 && r > 1; i++) {
            final d = s.eval(ox + dx * r, oy + dy * r, oz + dz * r);
            if (d < .006) break;
            r -= max(.006, d * .7);
          }
          return [ox + dx * r, oy + dy * r, oz + dz * r];
        }

        for (var j = t; j < size; j += n)
          for (var i = 0; i < size; i++) {
            var c = const [0.0, 0.0, 0.0];
            if (j >= high) {
              if (i < 320) {
                c = light((i + .5 - 32) / 256 * 2.04 - 1.02,
                    1.02 - (j + .5 - high - 32) / 256 * 2.04);
              }
            } else {
              final isHair = i >= faceW;
              late List<double> p;
              if (isHair) {
                final (x, angle) = hairAt(i + .5 - faceW, j + .5);
                p = find(min(x, 7.4), 171, -1.5, 0, sin(angle), cos(angle))!;
              } else {
                final (angle, y) = faceAt(i + .5, j + .5);
                p = find(0, y, -1, sin(angle), 0, cos(angle))!;
              }
              s.eval(p[0], p[1], p[2], tmp);
              final m = s.normal(p[0], p[1], p[2], .05);
              var ao = s.occlusion(p[0], p[1], p[2], m);
              // small creases the mesh is too coarse to hold
              var fine = 0.0;
              for (final e in [.12, .3]) {
                fine +=
                    (e - s.eval(p[0] + m.x * e, p[1] + m.y * e, p[2] + m.z * e))
                            .clamp(0, e) /
                        e;
              }
              ao *= 1 - fine / 2 * .38 * Shape.ramp(159, 161, p[1]);
              c = s.headColor(p[0], p[1], p[2], isHair);
              // deep creases glow red instead of turning grey
              c = isHair
                  ? [for (final q in c) q * ao]
                  : [c[0] * pow(ao, .82), c[1] * ao, c[2] * pow(ao, 1.06)];
            }
            for (var q = 0; q < 3; q++) {
              o[(j * size + i) * 3 + q] = (c[q].clamp(0, 1) * 255).round();
            }
          }
        return o;
      })
  ]);
  for (var t = 0; t < n; t++)
    for (var j = t; j < size; j += n) {
      rgb.setRange(j * size * 3, (j + 1) * size * 3, parts[t], j * size * 3);
    }
  png(a[1], size, size, rgb);
}

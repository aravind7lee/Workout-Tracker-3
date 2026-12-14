import 'dart:math';
import 'dart:typed_data';

/// Part ids for painter ordering.
enum L {
  none,
  upperChest,
  midChest,
  lowerChest,
  frontDelts,
  sideDelts,
  rearDelts,
  traps,
  upperBack,
  lats,
  lowerBack,
  biceps,
  triceps,
  forearms,
  abdominals,
  obliques,
  glutes,
  quadriceps,
  adductors,
  hamstrings,
  calves,
  cloth,
  hair,
  shoe,
  trim,
  sole
}

class V {
  final double x, y, z;
  const V(this.x, this.y, this.z);
  V operator +(V o) => V(x + o.x, y + o.y, z + o.z);
  V operator -(V o) => V(x - o.x, y - o.y, z - o.z);
  V operator *(double s) => V(x * s, y * s, z * s);
  double dot(V o) => x * o.x + y * o.y + z * o.z;
  double get len => sqrt(dot(this));
  V get unit => this * (1 / max(len, 1e-9));
}

double smin(double a, double b, double k) {
  if (k <= 0) return min(a, b);
  final h = max(k - (a - b).abs(), 0.0) / k;
  return min(a, b) - h * h * k * .25;
}

double smax(double a, double b, double k) => -smin(-a, -b, k);

abstract class Prim {
  double d(double x, double y, double z);
  late V c;
  late double br;
}

/// A muscle belly between two tendons, optionally flattened along n.
class M extends Prim {
  final V a, b, n;
  final double r0, rm, r1, flat, pw;
  late final V ab = b - a;
  late final double l2 = ab.dot(ab);
  M(this.a, this.b, this.r0, this.rm, this.r1,
      {V? n, this.flat = 1, double peak = .5})
      : n = (n ?? const V(0, 0, 1)).unit,
        pw = log(.5) / log(peak) {
    c = (a + b) * .5;
    br = (b - a).len / 2 + max(rm, max(r0, r1));
  }
  @override
  double d(double x, double y, double z) {
    final px = x - a.x, py = y - a.y, pz = z - a.z;
    final t = ((px * ab.x + py * ab.y + pz * ab.z) / l2).clamp(0.0, 1.0);
    final ox = px - ab.x * t, oy = py - ab.y * t, oz = pz - ab.z * t;
    final e = r0 + (r1 - r0) * t;
    final r = e + (rm - e) * sin(pi * pow(t, pw));
    if (flat == 1) return sqrt(ox * ox + oy * oy + oz * oz) - r;
    final dn = ox * n.x + oy * n.y + oz * n.z;
    final l = ox * ox + oy * oy + oz * oz;
    final q = sqrt(max(0, l - dn * dn) + dn * dn / (flat * flat));
    if (q < 1e-6) return -r * flat;
    final s = sqrt(l) / q; // local compression keeps the field near-metric
    return (q - r) * max(s, flat);
  }
}

class E extends Prim {
  final V o, r;
  E(this.o, this.r) {
    c = o;
    br = max(r.x, max(r.y, r.z));
  }
  @override
  double d(double x, double y, double z) {
    final px = x - o.x, py = y - o.y, pz = z - o.z;
    final a = px / r.x, b = py / r.y, e = pz / r.z;
    final k0 = sqrt(a * a + b * b + e * e);
    final a2 = a / r.x, b2 = b / r.y, e2 = e / r.z;
    final k1 = sqrt(a2 * a2 + b2 * b2 + e2 * e2);
    if (k1 < 1e-9) return -min(r.x, min(r.y, r.z));
    return k0 * (k0 - 1) / k1;
  }
}

class G {
  final L label;
  final double k;
  final List<Prim> p;
  late final V c;
  late final double br;
  final List<L>? each;
  L near(double x, double y, double z) {
    final e = each;
    if (e == null) return label;
    var b = 1e9, bi = 0;
    for (var i = 0; i < p.length; i++) {
      final v = p[i].d(x, y, z);
      if (v < b) {
        b = v;
        bi = i;
      }
    }
    return e[bi];
  }

  G(this.label, this.k, this.p, [this.each]) {
    var s = const V(0, 0, 0);
    for (final q in p) {
      s = s + q.c;
    }
    c = s * (1 / p.length);
    br = p.map((q) => (q.c - c).len + q.br).reduce(max);
  }
  double d(double x, double y, double z) {
    var r = 1e9;
    for (final q in p) {
      r = smin(r, q.d(x, y, z), k);
    }
    return r;
  }
}

class Shape {
  Shape({required this.g, this.mus = .5, this.fat = .2});

  /// 0 male .. 1 female
  final double g;
  final double mus, fat;
  double f(double m, double w) => m + (w - m) * g;

  late final List<Prim> core; // torso/limb volume
  late final List<G> groups;
  late final List<Prim> head;
  late final double mk; // crease sharpness between muscles
  late final double bk;

  // Muscle definition: 0 covered, 1 carved.
  late final double def = (mus * 1.15 - fat * 1.2 + .42).clamp(0.0, 1.0);

  void build() {
    final soft = fat;
    // radius scales
    final big = .76 + mus * .42; // muscles
    final arm = big * f(1, .74), leg = (.82 + mus * .32) * f(1, .93);
    final tw = f(1, .86), td = f(1, .90); // torso width/depth
    final sh = f(0, -3.9) + (mus - .5) * 1.6 + soft * .8; // shoulder shift
    final ar = arm + soft * .30, lr = leg + soft * .26;
    mk = .75 + (1 - def) * 3.2;
    bk = 1.5 + (1 - def) * 3.0;

    V t(double x, double y, double z) => V(x * tw, y, z * td);
    V s(double x, double y, double z) =>
        V(x + sh, y, z * f(1, .9)); // arm space
    final hip = f(0, .5) + soft * .9;
    V h(double x, double y, double z) => V(x + hip, y, z); // leg space

    final waist = f(11.5, 9.6) + soft * 5.0 + (mus - .6) * 1.4;
    final waistD = f(8.6, 7.3) + soft * 4.6;
    core = [
      E(
          V(0, 131, -1),
          V(f(14.6, 12.2) + (mus - .4) * 2.2 + soft * 2.2, 19.5,
              f(10.3, 8.9) + mus * .5 + soft * 2)),
      E(V(0, 110.5, -.3 + soft * 1.2), V(waist, 17, waistD)),
      E(V(0, 94.5, -1),
          V(f(14.4, 15.4) + soft * 3.2, 12.5, f(9.2, 9.0) + soft * 2.4)),
      E(V(0, 118, -2.4),
          V(f(13.0, 10.9) + soft * 3.4, 15, f(7.6, 6.6) + soft * 2.2)),
      M(V(0, 146, -2.4), V(0, 162.5, -1.5), f(6.4, 4.7) + soft * 1.1,
          f(5.5, 4.05) + mus * .6 + soft * 1.0, f(4.9, 3.8) + soft * 1.0),
      M(V(0, 147, -2.4), s(16.5, 146.6, -1.6), 5 * td, 4.6, 4.2 * arm),
      M(V(0, 153, -3.2), s(12.5, 148.6, -2.6), 4.4 * f(1, .8), 3.4 * f(1, .8),
          2.2),
      // arm
      M(s(19, 146, -1), s(26.6, 118, -1.6), 3.8 * ar, 3.5 * ar, 3.2 * ar),
      M(s(26.6, 118, -1.6), s(31.6, 93, 3), 3.3 * ar, 3.3 * ar,
          f(2.35, 1.95) + soft * .35),
      // leg
      M(h(9.3, 92, -.2), h(9.0, 50, .3), 7.4 * lr, 6.6 * lr, 4.3 * lr),
      M(h(9.0, 50, .3), h(9.2, 7, -2), 4.3 * lr, 3.5 * lr,
          f(2.75, 2.35) + soft * .4),
      E(h(9.0, 51, 3.6), V(3.1, 4, 2.3)),
      if (soft > .25)
        E(V(0, 104.5, 4 + soft * 3.4), V(waist * .84, 12, 5.5 + soft * 3.6)),
      if (soft > .25) E(V(11 + soft * 2, 101, -3), V(5.5, 6.5, 6.5)),
    ];

    final cr = big * f(1, .80) + soft * .16; // chest
    final br = big * f(1, .80) + soft * .12; // back
    final qr = lr;
    groups = [
      G(L.midChest, 2.6, [
        M(t(3.6, 145.8, 5.6), s(16.6, 142.6, 2.6), .9, 3.9 * cr, 1.8,
            n: V(.2, .45, 1), flat: .62),
        M(t(2.8, 140.2, 7.9), s(17.0, 141, 3.2), 2.3 * cr, 4.9 * cr, 1.9,
            n: V(.25, .1, 1), flat: .62, peak: .42),
        M(t(4.0, 135.0, 8.4), s(16.2, 138.8, 3.2), 1.6 * cr, 4.4 * cr, 1.8,
            n: V(.3, -.2, 1), flat: .62, peak: .42),
      ], const [
        L.upperChest,
        L.midChest,
        L.lowerChest
      ]),
      G(L.sideDelts, 1.3, [
        M(s(15.4, 145.2, .4), s(22.2, 130.5, .6), 2.2 * arm, 4.5 * ar, .6,
            peak: .34),
        M(s(17.6, 147.6, -1.2), s(23.6, 130.5, -.7), 2.6 * arm, 5.0 * ar, 1.1,
            peak: .36),
        M(s(13.8, 146.8, -5.0), s(22.4, 132.2, -2.6), 2.2 * arm, 4.2 * ar, 1.1,
            peak: .38),
      ], const [
        L.frontDelts,
        L.sideDelts,
        L.rearDelts
      ]),
      G(L.traps, 1.6, [
        M(V(f(3.4, 2.2), f(158.5, 158), -3.2), s(15.0, 149.4, -2.4),
            2.6 * f(1, .7), (2.5 + mus * 1.1) * f(1, .66), 2.0),
        M(t(2.0, 149, -8), s(14.5, 147.8, -6), 2.4, 3.0 * br, 1.6,
            n: V(0, .2, -1), flat: .6),
        M(t(1.8, 127, -9.3), t(9.5, 146, -8.6), 1.0, 3.6 * br, 2.2,
            n: V(0, 0, -1), flat: .5),
      ]),
      G(L.upperBack, 1.2, [
        M(t(6.4, 138.5, -9.6), s(16.4, 143, -5.6), 2.2, 3.6 * br, 1.6,
            n: V(.3, 0, -1), flat: .7),
        M(t(8.6, 132.5, -9.2), s(16.8, 139.3, -4.8), 2.0, 3.2 * br, 1.6,
            n: V(.4, 0, -1), flat: .75),
      ]),
      G(L.lats, 2.5, [
        M(s(16.2, 138.5, -4.2), t(5.4, 108, -6.2), 2.2, 6.0 * br, 1.4,
            n: V(.75, 0, -1), flat: .52, peak: .38),
        M(s(15.4, 138, -2.2), t(9.6, 112, -2.2), 2.0, 3.9 * br, 1.4,
            n: V(1, 0, -.3), flat: .6, peak: .4),
      ]),
      G(L.lowerBack, 1, [
        M(t(2.9, 128, -9), V(3.2, 97, f(-8.4, -7.6) - soft * 1.6), 1.6,
            3.1 * br, 2.0,
            peak: .62),
      ]),
      G(L.biceps, .8, [
        M(s(19.6, 142.5, 2), s(26.4, 118.8, 2.0), 1.7 * arm, 4.05 * ar, 1.25,
            peak: .56),
      ]),
      G(L.triceps, 1.0, [
        M(s(18.6, 141.5, -4.2), s(25.6, 121, -4.0), 1.9 * arm, 3.95 * ar, 1.6,
            peak: .45),
        M(s(22.6, 139, -3.4), s(27.2, 122, -3.4), 1.4 * arm, 3.35 * ar, 1.3,
            peak: .42),
      ]),
      G(L.forearms, .7, [
        M(s(26.6, 124, .4), s(31.8, 99, 3.8), 1.3, 2.95 * ar, 1.2, peak: .36),
        M(s(24.9, 117.8, .4), s(30.2, 98, 3.4), 1.8, 3.1 * ar, 1.2, peak: .33),
        M(s(28.0, 119, -3.2), s(32.2, 99, 1.2), 1.6, 2.8 * ar, 1.1, peak: .33),
      ]),
      G(L.abdominals, 1.5 + (1 - def) * 3, [
        for (final (y, r, zz) in [
          (124.0, 3.9, 8.1),
          (117.2, 3.8, 8.1),
          (110.2, 3.8, 7.9)
        ])
          E(V(f(3.7, 3.1), y, zz * f(1, .86) + soft * 4.0 - .5),
              V(f(4.0, 3.3), r, f(1.7, 1.1) + mus * .7)),
        M(V(f(3.0, 2.6), 104, f(7.7, 6.7) + soft * 4.4),
            V(1.9, 90.5, f(6.6, 6.2) + soft * 2), f(3.1, 2.6), f(3.0, 2.5), 1.5,
            flat: .6),
      ]),
      G(L.obliques, 1.0, [
        M(t(12.4, 126, 2.4), V(f(9.8, 10.2) + soft * 3.2, 99, 2.2 + soft), 2.0,
            f(3.5, 2.3) * (.9 + mus * .2), 2.0,
            n: V(1, 0, .5), flat: .62, peak: .55),
        if (g < .8)
          for (var i = 0; i < 3; i++)
            M(
                t(14.1 - i * .5, 133.0 - i * 3.7, 1.4),
                t(11.4 - i * .4, 129.8 - i * 3.7, 6.0),
                .7,
                1.4 * big * f(1, .6),
                .6),
      ]),
      G(L.glutes, 2, [
        E(
            h(7.3, f(91.5, 91.0), f(-6.6, -6.9) - soft * .8),
            V(f(7.8, 8.3) + soft * 1.2, f(9.2, 9.6),
                (f(7.0, 7.2) + soft * 1.6) * (.92 + mus * .16))),
        E(h(10.6, 96.5, -3.0), V(4.4, 6.0, 5.4)),
      ]),
      G(L.quadriceps, .75, [
        M(h(9.9, 95, 4.6), h(9.3, 53, 3.8), 2.2, 5.2 * qr, 1.2, peak: .46),
        M(h(13.6, 89, 1.4), h(11.4, 53, 2.2), 2.4, 5.2 * qr, 1.0, peak: .52),
        M(h(6.4, 78, 4.2), h(7.0, 52, 2.6), 1.8, 4.4 * qr, 1.2, peak: .58),
      ]),
      G(L.adductors, 2, [
        M(h(3.6, 87, .6), h(6.0, 62, 1.0), 3.2, 4.9 * qr, 2.4, peak: .38),
      ]),
      G(L.hamstrings, .7, [
        M(h(10.6, 85, -4.6), h(12.0, 46, -2.0), 2.2, 4.8 * qr, .9, peak: .44),
        M(h(5.9, 85, -4.4), h(6.2, 46, -1.8), 2.2, 4.6 * qr, .9, peak: .44),
      ]),
      G(L.calves, .6, [
        M(h(6.4, 48, -2.8), h(8.6, 12, -3.2), 1.7, 4.3 * lr, .7, peak: .28),
        M(h(11.5, 48, -2.8), h(9.6, 13, -3.2), 1.7, 3.9 * lr, .7, peak: .27),
        M(h(10.7, 46, 1.8), h(9.5, 11, -.4), 1.4, 2.6 * lr, .6, peak: .3),
      ]),
    ];
    for (final p in core) {
      p.br += 0;
    }
    hs = f(1, .93);
    headO = V(0, f(0, -.6), 0);
    neckK = 2.2;
    shiftArm = sh;
    shiftHip = hip;
    limb = ar;
  }

  late double hs, neckK, shiftArm, shiftHip, limb;
  late V headO;

  // ---- head, in cm around the male head ----
  // Landmarks: eye line 170.3, nose base 166, lips 164, chin 159.3.
  static const eyeX = 3.2, eyeY = 170.3;

  /// Signed height of a point outside the eyelid opening (negative inside).
  double lidGap(double x, double y) {
    final ex = (x - eyeX) / f(1.52, 1.6);
    final ey = y - eyeY - ex * f(.10, .20);
    final bow = max(0.0, 1 - ex * ex);
    // The upper lid peaks towards the nose, the lower one away from it.
    final up = f(.50, .62) * pow(bow, .62) * (1 - .16 * ex);
    final low = -f(.42, .46) * pow(bow, .8) * (1 + .20 * ex);
    if (ex.abs() >= 1) return (ex.abs() - 1) * 1.5 + ey.abs() * .6;
    return max(ey - up, low - ey);
  }

  double face(double x, double y0, double z0) {
    final s = hs;
    final y = (y0 - 160 - headO.y) / s + 160, z = z0 / s;
    x = x / s;
    double e(double cx, double cy, double cz, double rx, double ry, double rz) {
      final a = (x - cx) / rx, b = (y - cy) / ry, c = (z - cz) / rz;
      final k0 = sqrt(a * a + b * b + c * c);
      final k1 = sqrt(a * a / rx / rx + b * b / ry / ry + c * c / rz / rz);
      return k1 < 1e-9 ? -min(rx, min(ry, rz)) : k0 * (k0 - 1) / k1;
    }

    double c(double ax, double ay, double az, double bx, double by, double bz,
        double r0, double r1) {
      final dx = bx - ax, dy = by - ay, dz = bz - az;
      final t = (((x - ax) * dx + (y - ay) * dy + (z - az) * dz) /
              (dx * dx + dy * dy + dz * dz))
          .clamp(0.0, 1.0);
      final ox = x - ax - dx * t, oy = y - ay - dy * t, oz = z - az - dz * t;
      return sqrt(ox * ox + oy * oy + oz * oz) - r0 - (r1 - r0) * t;
    }

    final jw = f(1, .88);
    var d = e(0, 173.3, -.8, 7.2, 8.2, 9.1); // cranium
    d = smin(d, e(0, 174.4, 2.3, 6.2, 5.4, 6.2), 2); // forehead
    d = smin(d, e(0, 168.2, 1.9, f(5.7, 5.5), 7.0, 6.0), 2.2); // midface
    d = smin(d, e(f(4.75, 4.7), 168.2, 4.4, f(1.75, 1.6), 1.6, 2.3),
        2.6); // cheekbone
    d = smin(d, e(5.5, 168.6, 1.2, 1.35, 2.2, 3.2), 2.4);
    d = smin(d, e(0, 165.0, 4.1, f(3.3, 3.0), f(3.0, 2.8), 4.55), 1.8); // mouth
    d = smin(
        d,
        c(f(5.3, 5.4) * jw, 168.5, -.6, f(4.75, 4.6) * jw, f(163.7, 164.7), -.1,
            1.2, f(1.45, 1.25)),
        1.8); // back of the jaw
    d = smin(
        d,
        c(f(4.75, 4.6) * jw, f(163.7, 164.7), -.1, f(1.6, 1.0), f(160.7, 161.2),
            6.6, f(1.45, 1.2), f(1.6, 1.35)),
        f(1.5, 1.9)); // jaw line
    d = smin(d, e(0, 163.6, 3, 3.6, 2.7, 4.6), 2); // floor of the mouth
    d = smin(
        d,
        e(0, f(160.75, 161.1), f(7.15, 6.9), f(1.95, 1.35), f(1.45, 1.25),
            f(1.75, 1.65)),
        1.2); // chin
    if (g < .9) {
      d = smin(d, c(1.0, 172.25, 8.0, 4.7, 172.75, 6.1, .55 * (1 - g), .4),
          1.5); // brow ridge
    }
    d = smin(
        d,
        e(f(3.7, 3.6), f(165.6, 165.9), f(3.55, 3.75), f(2.3, 2.25), 3.5, 3.3),
        2.0); // cheek
    // eye sockets
    d = smax(
        d,
        -e(eyeX + .15, f(170.85, 170.95), f(9.75, 9.95), f(1.95, 1.9),
            f(1.15, 1.2), f(1.75, 1.7)),
        1.5);
    // nose
    d = smin(
        d,
        c(0, 171.6, f(8.05, 7.9), 0, 167.9, f(10.05, 9.75), f(.5, .34),
            f(.62, .46)),
        f(.95, .8));
    d = smin(d, e(0, 167.35, f(10.3, 9.95), f(.86, .7), f(.72, .6), .82), .55);
    d = smin(
        d,
        e(f(1.08, .88), 166.98, f(9.2, 8.95), f(.56, .46), f(.56, .48),
            f(.95, .85)),
        .85);
    d = smin(d, c(0, 166.75, 9.7, 0, 166.4, 8.8, .3, .4), .7);
    d = smax(d, -e(f(.58, .5), 166.3, f(9.6, 9.3), .24, .3, .42), .25);
    // furrow from the nose to the mouth
    d = smax(d, -c(1.85, 166.6, 9.35, 3.05, 164.3, 8.5, .08, .05), f(.8, .9));
    d = smax(d, -c(0, 165.8, 9.75, 0, 165.2, 9.8, .12, .14), .4); // philtrum
    // lips: full in the middle, thin at the corners
    final w = f(2.35, 2.2);
    d = smin(
        d, c(.3, 164.58, f(8.75, 8.7), w, 164.02, 7.6, f(.36, .42), .16), .32);
    d = smin(
        d,
        c(.1, 163.42, f(8.62, 8.58), w - .25, 163.92, 7.5, f(.46, .54), .14),
        .34);
    d = smax(d, -c(0, 164.03, 9.4, w, 163.98, 8.0, .07, .03), .12);
    // eyes
    final lid = e(eyeX, eyeY, 6.95, 1.95, 1.36, 1.36);
    d = smin(d, lid, .5);
    final ball = e(eyeX, eyeY, 6.88, 1.8, 1.24, 1.24);
    d = smax(d, -max(lidGap(x, y), 6.6 - z), .08);
    d = min(d, ball);
    // ears
    var ear = e(7.3, 169.5, -1.2, .62, 2.75, 1.65);
    ear = smax(ear, -e(7.95, 169.9, -.95, .62, 1.75, .95), .35);
    ear = smin(ear, c(7.15, 168.6, .05, 7.25, 169.8, .1, .35, .3), .3);
    d = smin(d, ear, .5);
    return d * s;
  }

  late final skin = [f(.80, .85), f(.595, .655), f(.48, .55)];

  static double _h(int n) {
    final v = sin(n * 127.1) * 43758.5453;
    return v - v.floorToDouble();
  }

  static double noise(double x, double y, double z) {
    final i = x.floor(), j = y.floor(), k = z.floor();
    double s(double t) => t * t * (3 - 2 * t);
    final a = s(x - i), b = s(y - j), c = s(z - k);
    double at(int p, int q, int r) =>
        _h((i + p) * 157 + (j + q) * 113 + (k + r) * 271);
    double mix(double u, double v, double t) => u + (v - u) * t;
    return mix(
        mix(mix(at(0, 0, 0), at(1, 0, 0), a), mix(at(0, 1, 0), at(1, 1, 0), a),
            b),
        mix(mix(at(0, 0, 1), at(1, 0, 1), a), mix(at(0, 1, 1), at(1, 1, 1), a),
            b),
        c);
  }

  static double ramp(double a, double b, double v) {
    final t = ((v - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// Natural colours of the head, as screen values from 0 to 1.
  List<double> headColor(double rx, double y0, double z0, bool isHair) {
    final s = hs;
    final y = (y0 - 160 - headO.y) / s + 160, z = z0 / s;
    final sx = rx / s, x = sx.abs();
    var o = isHair ? [f(.20, .30), f(.145, .205), f(.115, .145)] : skin;
    void to(List<double> c, double t) {
      if (t <= 0) return;
      t = min(t, 1);
      o = [for (var i = 0; i < 3; i++) o[i] + (c[i] - o[i]) * t];
    }

    if (isHair) {
      // Strands sweep back from the hairline.
      final along = atan2(y - 171, z + 1.5) * 4;
      final across = x + sin(along * 1.3) * .12;
      final v = noise(across * 7, along * .8, 3) * .55 +
          noise(across * 19, along * 1.7, 9) * .45;
      return [for (final c in o) c * (.62 + v * .8)];
    }
    double blob(double cx, double cy, double rx, double ry) {
      final a = (x - cx) / rx, b = (y - cy) / ry;
      return exp(-(a * a + b * b));
    }

    final front = ramp(0, 4, z);
    // Blood under thin skin: cheeks, nose and ears run warmer.
    const warm = [.80, .45, .37];
    to(warm, .30 * blob(4.6, 167.6, 2.1, 1.7) * front);
    to(warm, .32 * blob(0, 167.2, 1.3, 1.0) * front);
    to(warm, .30 * ramp(6.9, 7.8, x));
    to(const [.66, .44, .37], 0.06 * blob(eyeX, 169.7, 2.0, .9) * front);
    final pores = noise(sx * 5, y * 5, z * 5) - .5;
    final fine = noise(sx * 16, y * 16, z * 16) - .5;
    o = [for (final c in o) c * (1 + pores * .05 + fine * .05)];
    // Beard shadow along the jaw, chin and upper lip.
    if (g < .65) {
      final jaw = 1 - ramp(163.4, 166.0, y - max(0, x - 3.4) * .95);
      final lipZone = blob(0, 165.3, 2.7, .62);
      final free = 1 - blob(0, 164.0, 2.5, .85);
      final mass =
          max(jaw * ramp(158.4, 160.4, y + max(0, z - 2.5) * .4), lipZone * .9);
      final hairs = noise(sx * 22, y * 13, z * 22);
      to(const [.23, .17, .145],
          mass * free * (1 - g) * (.40 + hairs * .42) * ramp(-2.4, .2, z));
    }
    // lips
    final w = f(2.4, 2.28);
    if (z > 5 && x < w) {
      final t = x / w;
      final top =
          164.02 + f(.80, .98) * pow(1 - t, .62) * (1 - .22 * exp(-t * t * 60));
      final low = 164.0 - f(.92, 1.08) * pow(1 - t * t, .75);
      final inside = min(top - y, y - low);
      to(g > .6 ? const [.74, .34, .34] : const [.68, .40, .36],
          ramp(-.07, .13, inside) * f(.72, .92));
      final line = (y - 164.03 + .07 * cos(t * 5)).abs();
      to(const [.26, .11, .10], (1 - ramp(.03, .16, line)) * .9 * (1 - t * .3));
    }
    // brows: short strokes that thin out towards the temple
    {
      final t = ((x - 1.25) / f(4.0, 4.0)).clamp(0.0, 1.0);
      final mid = f(171.95, 172.45) +
          f(.50, .74) * sin(min(t * 1.45, 1) * pi / 2) -
          max(0.0, t - .68) * f(1.5, 2.0);
      final half = f(.52, .29) * (t < .12 ? .62 + t * 3.1 : 1) * (1 - t * .62);
      final in0 = ramp(1.0, 1.5, x) * (1 - ramp(5.0, 5.5, x));
      final hairs = noise(sx * 7 - y * 5, y * 4 + sx * 2, 5);
      to(
          g > .6 ? const [.27, .175, .13] : const [.17, .12, .10],
          (1 - ramp(half * .55, half * 1.25, (y - mid).abs())) *
              in0 *
              (.62 + hairs * .5) *
              front);
    }
    // eyes
    final gap = z > 5 ? lidGap(x, y) : 9.0;
    if (gap < .5 && (x - eyeX).abs() < 2) {
      if (gap <= 0) {
        final q = x - eyeX, r = y - eyeY - .04;
        final rr = sqrt(q * q + r * r);
        o = [.90, .875, .85];
        to(const [.80, .52, .47], ramp(1.0, 1.5, q.abs()) * .55);
        const ir = .60;
        final spoke = noise(atan2(r, q) * 7, rr * 3, 2);
        final iris = g > .6
            ? [.30 + spoke * .16, .42 + spoke * .16, .33 + spoke * .10]
            : [.33 + spoke * .16, .21 + spoke * .11, .12 + spoke * .06];
        to(iris, 1 - ramp(ir - .05, ir + .03, rr));
        to(const [.06, .045, .04],
            ramp(ir - .17, ir - .03, rr) * (1 - ramp(ir, ir + .05, rr)) * .75);
        to(const [.02, .02, .02], 1 - ramp(.23, .28, rr));
        // the upper lid casts a shadow on the eye
        final ex = q / 1.5;
        final lidY = f(.50, .62) * pow(max(0.0, 1 - ex * ex), .62);
        o = [for (final c in o) c * (.45 + .55 * ramp(0, .42, lidY - r))];
        // one bright reflection of the key light
        final gx = sx + (sx > 0 ? -eyeX : eyeX) + .20, gy = r - .20;
        to(const [1, 1, 1], 1 - ramp(.08, .15, sqrt(gx * gx + gy * gy)));
      }
      // lash line, heavier above
      final upper = y > eyeY + (x - eyeX) * .08;
      final lash = upper ? f(.12, .21) : f(.05, .08);
      to(const [.07, .05, .045],
          (1 - ramp(lash * .45, lash, gap.abs())) * (upper ? .95 : .55));
      if (g > .6 && upper && x > eyeX + .9) {
        to(const [.07, .05, .045], (1 - ramp(.08, .26, gap)) * .8);
      }
    }
    // soft shadow where the hair begins
    final hr = hair(x, y0, z0) / s;
    to(const [.22, .155, .12], (1 - ramp(0, .55, hr)) * .62);
    return o;
  }

  double hair(double x, double y0, double z0) {
    final s = hs;
    final y = (y0 - 160 - headO.y) / s + 160, z = z0 / s;
    final xx = x / s;
    final flow = xx * 6.5 + z * .5 + sin(z * .7 + y * .5) * .7;
    final wave = (.045 * sin(flow) + .03 * sin(flow * 2.3 + 1)) *
        ((y - 171) / 6).clamp(0.0, 1.0);
    final skull =
        E(const V(0, 173.3, -.9), V(f(7.75, 7.95), f(8.9, 9.1), f(9.6, 9.8)))
                .d(xx, y, z) +
            wave;
    // hairline: forehead, temple notch, in front of the ear, down to the nape.
    double line;
    final front =
        f(177.4, 177.0) - max(0.0, xx - 4.2) * 1.3 - xx * xx * .02 + f(0, .25);
    final side = 173.6 + (z - 3) * 1.2;
    final back = 167.36 + (z + 2.2) * .72;
    if (z > 1) {
      final t = ((z - 1) / 4).clamp(0.0, 1.0);
      line = side + (front - side) * t * t * (3 - 2 * t);
      if (z > 5) line = front;
    } else {
      line = z > -2.2 ? side : back;
    }
    var d = smax(skull, line - y, .7);
    if (g < .35) {
      // fade on the sides, swept volume on top
      final top =
          E(const V(0, 178.0, 1.0), const V(6.7, 4.9, 8.9)).d(xx, y, z) +
              wave * 2.6;
      d = smin(d + .22, smax(top, 176.4 - z * .06 - y, 1.0), 1.4);
    } else if (g > .65) {
      final tie =
          E(const V(0, 178.2, -10.0), const V(1.8, 1.8, 1.5)).d(xx, y, z);
      final st = .14 * sin(xx * 6);
      final tail = smin(
          M(const V(0, 179, -11.2), const V(0, 168, -15.8), 1.4, 2.9, 2.6)
                  .d(xx, y, z) +
              st,
          M(const V(0, 168, -15.8), const V(0, 152, -13.0), 2.6, 2.4, .4)
                  .d(xx, y, z) +
              st,
          1);
      d = smin(d, smin(tie, tail, .6), .6);
    } else {
      final top =
          E(const V(0, 177.6, 1.0), const V(7.2, 5.4, 8.8)).d(xx, y, z) +
              wave * 1.6;
      d = smin(d, smax(top, 175.4 - y, .8), 1.2);
    }
    return d * s;
  }

  /// Loose hair behind the skull keeps its own colour instead of the texture.
  bool isTail(double x, double y, double z) {
    final yy = (y - 160 - headO.y) / hs + 160, zz = z / hs;
    return g > .65 &&
        E(const V(0, 173.3, -.9), V(f(7.75, 7.95), f(8.9, 9.1), f(9.6, 9.8)))
                .d(x.abs() / hs, yy, zz) >
            .35;
  }

  /// How strongly creases darken: gentle on the face, full on the body.
  static double creases(double y) => .72 - .42 * ramp(157, 161.5, y);

  double occlusion(double x, double y, double z, V n) {
    var ao = 0.0;
    for (final e in [.8, 2.0, 4.5]) {
      ao += (e - eval(x + n.x * e, y + n.y * e, z + n.z * e)).clamp(0, e) / e;
    }
    return pow((1 - ao / 3 * .95).clamp(.1, 1), creases(y)).toDouble();
  }

  double hand(double x, double y, double z) {
    // relaxed half-closed hand at the wrist
    final r = f(1, .84);
    final w = V(31.6 + shiftArm, 93, 3 * f(1, .9));
    final px = (x - w.x) / r, py = (y - w.y) / r, pz = (z - w.z) / r;
    double c(double ax, double ay, double az, double bx, double by, double bz,
        double r0, double r1) {
      final dx = bx - ax, dy = by - ay, dz = bz - az;
      final t = (((px - ax) * dx + (py - ay) * dy + (pz - az) * dz) /
              (dx * dx + dy * dy + dz * dz))
          .clamp(0.0, 1.0);
      final ox = px - ax - dx * t, oy = py - ay - dy * t, oz = pz - az - dz * t;
      return sqrt(ox * ox + oy * oy + oz * oz) - r0 - (r1 - r0) * t;
    }

    var d = c(0, 2, 0, .6, -3, .6, 2.1, 2.0);
    // palm, thin in x
    d = smin(
        d,
        M(const V(.5, -2.5, .6), const V(1.5, -8.6, 1.4), 2.9, 4.1, 3.9,
                n: const V(1, .1, -.05), flat: .42)
            .d(px, py, pz),
        1.4);
    for (var i = 0; i < 4; i++) {
      final zz = 4.1 - i * 1.95, ln = const [.94, 1.04, 1.0, .84][i];
      final kx = 1.8, ky = -9.0 + (i == 3 ? .7 : 0);
      final my = ky - 4.0 * ln, ty = my - 2.9 * ln;
      var fi = c(kx - .1, ky, zz, kx + .1, my, zz * .95 + .5, .95, .86);
      fi = smin(
          fi,
          c(kx + .1, my, zz * .95 + .5, kx - 1.7, ty, zz * .9 + .9, .86, .74),
          .25);
      fi = smin(
          fi,
          c(kx - 1.7, ty, zz * .9 + .9, kx - 3.2, ty + .1, zz * .86 + 1.0, .74,
              .64),
          .25);
      d = smin(d, fi, .28);
    }
    var th = c(.2, -3.4, 2.6, -.4, -7.2, 5.6, 1.5, 1.15);
    th = smin(th, c(-.4, -7.2, 5.6, -.7, -10.4, 6.1, 1.1, .8), .3);
    d = smin(d, th, .9);
    return d * r;
  }

  (double, L) shoe(double x, double y, double z) {
    // trainer, toes slightly out
    final cx = 9.3 + shiftHip;
    final r = f(1, .90);
    final a = .16;
    final dx = x - cx, dz0 = z + 2;
    final px = (dx * cos(a) - dz0 * sin(a)) / r,
        pz = (dx * sin(a) + dz0 * cos(a)) / r,
        py = y / r;
    var up = E(const V(0, 4.2, 1.5), const V(4.3, 4.2, 8.5)).d(px, py, pz);
    up = smin(up,
        E(const V(-.2, 2.9, 9.5), const V(4.6, 3.1, 7.0)).d(px, py, pz), 2.5);
    up = smin(up,
        E(const V(0, 5.2, -2.6), const V(3.7, 5.4, 4.6)).d(px, py, pz), 1.8);
    up = smin(
        up,
        M(const V(0, 9.5, -.6), const V(0, 6.2, 5.2), 3.7, 3.7, 3.0)
            .d(px, py, pz),
        1.6);
    up = smax(up, -(py - 1.7), .3);
    var so = E(const V(0, 1.4, 1.2), const V(4.6, 6, 9.6)).d(px, py, pz);
    so = smin(
        so, E(const V(-.2, 1.4, 9.5), const V(5.0, 6, 7.6)).d(px, py, pz), 3);
    so = smax(so, (py - 1.25).abs() - 1.25, .5);
    final d = smin(up, so, .7);
    return (d * r, py < 2.35 ? L.sole : L.shoe);
  }

  /// Nearest muscle name and the gap to its closest neighbour.
  (L, double) plate(double x, double y, double z, double base) {
    x = sqrt(x * x + .12);
    final near = List.filled(L.values.length, 1e9);
    near[0] = base + .5;
    for (final q in groups) {
      for (var i = 0; i < q.p.length; i++) {
        final l = (q.each?[i] ?? q.label).index;
        near[l] = smin(near[l], q.p[i].d(x, y, z), 1.6);
      }
    }
    var b = 0;
    for (var i = 1; i < near.length; i++) {
      if (near[i] < near[b]) b = i;
    }
    var second = 1e9;
    for (var i = 0; i < near.length; i++) {
      if (i != b) second = min(second, near[i]);
    }
    return (L.values[b], second - near[b]);
  }

  static const inf = 1e9;

  /// distance, label, label field helper
  static const _arm = {
    L.frontDelts,
    L.sideDelts,
    L.rearDelts,
    L.biceps,
    L.triceps,
    L.forearms
  };
  late final _trunkCore = [
    for (final p in core)
      if (p.c.x < 18 + shiftArm) p
  ];
  late final _trunkGroups = [
    for (final q in groups)
      if (!_arm.contains(q.label)) q
  ];

  /// The body without arms, with muscle detail mostly bridged, never under
  /// the real skin so fabric always covers it.
  double trunk(double x, double y, double z) {
    var base = inf, m = inf, mm = inf;
    for (final p in _trunkCore) {
      base = smin(base, p.d(x, y, z), 4.5);
    }
    for (final q in _trunkGroups) {
      final v = q.d(x, y, z);
      m = smin(m, v, mk);
      mm = smin(mm, v, 2.6);
    }
    return min(smin(base, m, bk), smin(base, mm, max(bk, 3)));
  }

  double eval(double x, double y, double z, [Float64List? out]) {
    final wide = sqrt(x * x + 2.2);
    final slim = sqrt(x * x + .004);
    x = sqrt(x * x + .12);
    var base = inf;
    for (final p in core) {
      final lb = sqrt((x - p.c.x) * (x - p.c.x) +
              (y - p.c.y) * (y - p.c.y) +
              (z - p.c.z) * (z - p.c.z)) -
          p.br;
      if (lb > base + 4.6 || lb > 14) continue;
      base = smin(base, p.d(x, y, z), 4.5);
    }
    if (base > 1e8) base = 12;
    var m = inf, best = inf, second = inf;
    var bi = -1;
    for (var i = 0; i < groups.length; i++) {
      final q = groups[i];
      final lb = sqrt((x - q.c.x) * (x - q.c.x) +
              (y - q.c.y) * (y - q.c.y) +
              (z - q.c.z) * (z - q.c.z)) -
          q.br;
      if (lb > 9) continue;
      final d = q.d(x, y, z);
      m = smin(m, d, mk);
      if (d < best) {
        second = best;
        best = d;
        bi = i;
      } else if (d < second) {
        second = d;
      }
    }
    var d = smin(base, m, bk);
    var label =
        best < base + .55 && best < 3 ? groups[bi].near(x, y, z) : L.none;

    // Cloth follows a smoothed copy of the body.
    if (y > 60 && y < 158 && x < 24 + shiftArm) {
      final hug = ((y - 138) / 6).clamp(0.0, 1.0);
      var sm = trunk(wide, y, z) * (1 - hug) + d * hug;
      final legX = 9.3 + shiftHip;
      final thick = g > .6 ? .4 : .6 + .9 * ((92 - y) / 22).clamp(0.0, 1.0);
      // shorts
      final hem = (g > .6 ? 75.0 : 69.0) + (x - 9) * .12;
      final top = 101.5 + (x * x) * .012;
      final inside = max(hem - y, y - top);
      var bulge = 0.0;
      if (g < .6 && y > 80 && y < 98 && z > 0) {
        bulge = 0;
      }
      // fabric thins to the skin at its edges, so hems stay clean
      final edge = (-inside / 2.2).clamp(0.0, 1.0);
      var sh = smax(sm - .12 - (thick - .12) * edge - bulge, inside, .12);
      // fill the gap between the glutes and the front so fabric spans it
      final span =
          E(V(0, 88.5, f(1.2, .4)), V(6.5, 8.5, f(7.2, 6.4))).d(x, y, z);
      sh = smin(sh, smax(span, inside, .35), 1.6);
      final seat =
          E(V(0, 91, f(-5.6, -6.0) - fat), V(8.5, 10.5, f(7.6, 8.2) + fat))
              .d(x, y, z);
      sh = smin(sh, smax(seat, inside, .35), 2.4);
      // The whole edge of the fabric belongs to the fabric.
      if (inside < .3 && sh < d + .3) {
        label = (top - y) < 3.0 ? L.trim : L.cloth;
      }
      d = min(d, sh);
      if (legX < 0) d = d;
      if (g > .3) {
        // sports top with a racer back
        final w = f(1, .86);
        var bust = E(
                V(6.4 * w + .4, 135.2, 6.2),
                V(5.9 + fat * 1.6, 5.6 + fat * 1.2,
                    (4.9 + fat * 2.2) * (.35 + .65 * g)))
            .d(x, y, z);
        bust =
            smin(bust, E(V(0, 135, 5.2), const V(7, 5, 4.4)).d(x, y, z), 2.2);
        final body = smin(sm, bust, 2.4);
        final low = 126.0;
        double el(double cx, double cy, double rx, double ry) {
          final a = (x - cx) / rx, b = (y - cy) / ry;
          return (1 - sqrt(a * a + b * b)) * min(rx, ry);
        }

        final ax = 14.9 + shiftArm * .9;
        final strap = ((x -
                            8.2 -
                            ((y - 141) / 12).clamp(0.0, 1.0) * 1.9 +
                            (z < -3 ? ((152 - y) * .28).clamp(0.0, 2.6) : 0))
                        .abs() -
                    1.75) *
                ((y - 141) / 5).clamp(0.0, 1.0) -
            3 * (1 - ((y - 141) / 5).clamp(0.0, 1.0));
        final cut = z > -1.5
            ? smax(el(0, 152, 7.4, 12.0), el(ax + 4.4, 146, 7.6, 11.5), .4)
            : smax(el(0, 153, 5.0, 8.0), el(ax + 4.6, 143, 9.6, 12.5), .4);
        final up = max(cut, strap);
        final rim = max(low - y, up);
        final t =
            smax(body - .12 - .3 * (-rim / 1.6).clamp(0.0, 1.0), rim, .12);
        // soft tissue below the top stays covered by it
        if (rim < .3 && t < d + .3) label = y - low < 2.4 ? L.trim : L.cloth;
        d = min(d, t);
      }
    }
    if (y > 150) {
      final h = face(slim, y, z);
      d = smin(d, h, neckK);
      if (h < 1.5 && y > 158) label = L.none;
      final hr = hair(x, y, z);
      if (hr < d) {
        label = L.hair;
        d = hr;
      }
    }
    if (y < 98 && y > 66 && x > 22 + shiftArm) {
      final hh = hand(x, y, z);
      if (hh < d) label = L.none;
      d = smin(d, hh, .9);
    }
    if (y < 18) {
      final (sd, l) = shoe(x, y, z);
      if (sd < d) {
        d = sd;
        label = l;
      }
    }
    if (out != null) {
      out[0] = label.index.toDouble();
      out[1] = min(second, base + .55) - best;
      out[2] = base;
    }
    return d;
  }

  V normal(double x, double y, double z, [double e = .12]) {
    final a = eval(x + e, y, z) - eval(x - e, y, z);
    final b = eval(x, y + e, z) - eval(x, y - e, z);
    final c = eval(x, y, z + e) - eval(x, y, z - e);
    return V(a, b, c).unit;
  }
}

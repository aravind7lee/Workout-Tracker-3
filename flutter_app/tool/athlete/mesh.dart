// ignore_for_file: avoid_print, non_constant_identifier_names, curly_braces_in_flow_control_structures
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'sdf.dart';
import 'texture.dart' show light;

List<double> axis(List<(double, double)> seg, double start) {
  final o = [start];
  var p = start;
  for (final (end, h) in seg) {
    final n = ((end - p) / h).round();
    for (var i = 1; i <= n; i++) {
      o.add(p + (end - p) * i / n);
    }
    p = end;
  }
  return o;
}

int mat(int l) => l == L.cloth.index
    ? 1
    : l == L.trim.index
        ? 2
        : l == L.hair.index
            ? 3
            : l == L.shoe.index
                ? 4
                : l == L.sole.index
                    ? 5
                    : 0;

/// parallel map over vertices
Future<Float64List> par(
    Float64List v,
    int out,
    double g,
    double mus,
    double fat,
    void Function(Shape, double, double, double, Float64List, int) f) async {
  final n = v.length ~/ 3, c = Platform.numberOfProcessors, s = (n / c).ceil();
  final r = await Future.wait([
    for (var t = 0; t < c; t++)
      if (t * s < n)
        Isolate.run(() {
          final sh = Shape(g: g, mus: mus, fat: fat)..build();
          final a = t * s, b = min(n, a + s);
          final o = Float64List((b - a) * out);
          for (var i = a; i < b; i++) {
            f(sh, v[i * 3], v[i * 3 + 1], v[i * 3 + 2], o, (i - a) * out);
          }
          return o;
        })
  ]);
  final o = Float64List(n * out);
  var k = 0;
  for (final x in r) {
    o.setAll(k, x);
    k += x.length;
  }
  return o;
}

void project(Shape s, double x, double y, double z, Float64List o, int i) {
  for (var k = 0; k < 5; k++) {
    final d = s.eval(x, y, z);
    if (d.abs() < .004) break;
    final n = s.normal(x, y, z, .06);
    final m = d.clamp(-.45, .45) * .9;
    x -= n.x * m;
    y -= n.y * m;
    z -= n.z * m;
  }
  o[i] = x;
  o[i + 1] = y;
  o[i + 2] = z;
}

void main(List<String> a) async {
  final g = double.parse(a[0]);
  final out = a[1];
  const bm = .5, bf = .2;
  final sh = Shape(g: g, mus: bm, fat: bf)..build();
  final xs0 = axis([(7.8, .98), (25, 1.5), (36, .86)], 0),
      xs = [...xs0.skip(1).toList().reversed.map((e) => -e), ...xs0];
  final ys =
      axis([(12, 1.2), (73, 2.0), (94, 1.0), (156, 1.5), (184, .72)], -1);
  final zs = axis([(-9, 1.5), (13, 1.06), (20, 1.5)], -21);
  final nx = xs.length, ny = ys.length, nz = zs.length;
  final pts = Float64List(nx * ny * nz * 3);
  var q = 0;
  for (final y in ys)
    for (final z in zs) {
      for (final x in xs) {
        pts[q++] = x;
        pts[q++] = y;
        pts[q++] = z;
      }
    }
  final f = await par(
      pts, 1, g, bm, bf, (s, x, y, z, o, i) => o[i] = s.eval(x, y, z));
  int id(int x, int y, int z) => (y * nz + z) * nx + x;
  final cell = <int, int>{};
  final vs = <double>[];
  final tri = <int>[];
  for (var y = 0; y < ny - 1; y++)
    for (var z = 0; z < nz - 1; z++) {
      for (var x = 0; x < nx - 1; x++) {
        var m = 0;
        double sx = 0, sy = 0, sz = 0;
        final c = [
          for (var i = 0; i < 8; i++)
            f[id(x + (i & 1), y + (i >> 1 & 1), z + (i >> 2 & 1))]
        ];
        final neg = c.where((e) => e < 0).length;
        if (neg == 0 || neg == 8) continue;
        for (var i = 0; i < 8; i++)
          for (final b in [1, 2, 4]) {
            if (i & b == 0) {
              final j = i | b;
              if ((c[i] < 0) != (c[j] < 0)) {
                final t = c[i] / (c[i] - c[j]);
                double p(int bit) =>
                    (i & bit != 0 ? 1.0 : 0.0) + (b == bit ? t : 0);
                sx += p(1);
                sy += p(2);
                sz += p(4);
                m++;
              }
            }
          }
        cell[id(x, y, z)] = vs.length ~/ 3;
        vs.add(xs[x] + (xs[x + 1] - xs[x]) * sx / m);
        vs.add(ys[y] + (ys[y + 1] - ys[y]) * sy / m);
        vs.add(zs[z] + (zs[z + 1] - zs[z]) * sz / m);
      }
    }
  void quad(int a, int b, int c, int d, bool flip) {
    double dist(int i, int j) =>
        pow(vs[i * 3] - vs[j * 3], 2) +
        pow(vs[i * 3 + 1] - vs[j * 3 + 1], 2) +
        pow(vs[i * 3 + 2] - vs[j * 3 + 2], 2).toDouble();
    final t = dist(a, c) < dist(b, d) ? [a, b, c, a, c, d] : [a, b, d, b, c, d];
    if (flip) {
      for (var i = 0; i < 6; i += 3) {
        tri.addAll([t[i], t[i + 2], t[i + 1]]);
      }
    } else {
      tri.addAll(t);
    }
  }

  for (var y = 1; y < ny - 1; y++)
    for (var z = 1; z < nz - 1; z++) {
      for (var x = 1; x < nx - 1; x++) {
        final o = f[id(x, y, z)] < 0;
        if (o != (f[id(x + 1, y, z)] < 0)) {
          quad(cell[id(x, y - 1, z - 1)]!, cell[id(x, y, z - 1)]!,
              cell[id(x, y, z)]!, cell[id(x, y - 1, z)]!, !o);
        }
        if (o != (f[id(x, y + 1, z)] < 0)) {
          quad(cell[id(x - 1, y, z - 1)]!, cell[id(x - 1, y, z)]!,
              cell[id(x, y, z)]!, cell[id(x, y, z - 1)]!, !o);
        }
        if (o != (f[id(x, y, z + 1)] < 0)) {
          quad(cell[id(x - 1, y - 1, z)]!, cell[id(x, y - 1, z)]!,
              cell[id(x, y, z)]!, cell[id(x - 1, y, z)]!, !o);
        }
      }
    }
  var v = Float64List.fromList(vs);
  v = await par(v, 3, g, bm, bf, project);
  // drop tiny islands / interior shells
  {
    final p = List.generate(v.length ~/ 3, (i) => i);
    int fnd(int i) {
      while (p[i] != i) {
        p[i] = p[p[i]];
        i = p[i];
      }
      return i;
    }

    for (var i = 0; i < tri.length; i += 3) {
      p[fnd(tri[i])] = fnd(tri[i + 1]);
      p[fnd(tri[i])] = fnd(tri[i + 2]);
    }
    final cnt = <int, int>{};
    for (var i = 0; i < p.length; i++) {
      cnt.update(fnd(i), (e) => e + 1, ifAbsent: () => 1);
    }
    final top = cnt.entries.reduce((a, b) => a.value > b.value ? a : b).key;
    final k = <int>[];
    for (var i = 0; i < tri.length; i += 3) {
      if (fnd(tri[i]) == top) k.addAll(tri.sublist(i, i + 3));
    }
    tri
      ..clear()
      ..addAll(k);
  }
  final tmp = Float64List(3);
  // Returns the material of the surface at a point. The head is textured:
  // 6 is the face and ears, 7 the hair on the skull.
  int lab(double x, double y, double z) {
    sh.eval(x, y, z, tmp);
    final m = mat(tmp[0].toInt());
    if (m == 3) return sh.isTail(x, y, z) ? 3 : 7;
    if (m == 0 && y > 158.2 && atan2(x.abs(), z + 1) < 1.88) return 6;
    return m;
  }

  // The face gets small triangles where its features are.
  double target(double x, double y, double z) {
    if (y < 158.5 || z < 1 || y > 178) return 9;
    final s = sh.hs, yy = (y - 160 - sh.headO.y) / s + 160, ax = x.abs() / s;
    final eyes = (ax - 3.2).abs() < 2.1 && (yy - 170.4).abs() < 1.4;
    final nose = ax < 2.1 && yy > 165.2 && yy < 169.5;
    final lips = ax < 3 && yy > 162.2 && yy < 165.4;
    return eyes || nose || lips ? .34 : .62;
  }

  for (var pass = 0; pass < 6; pass++) {
    final at = v.toList();
    final split = <int, int>{};
    int? middle(int a, int b) {
      if (a > b) (a, b) = (b, a);
      final key = a * 1000003 + b;
      final known = split[key];
      if (known != null) return known < 0 ? null : known;
      final p = [for (var k = 0; k < 3; k++) (v[a * 3 + k] + v[b * 3 + k]) / 2];
      var l = 0.0;
      for (var k = 0; k < 3; k++) {
        l += pow(v[a * 3 + k] - v[b * 3 + k], 2);
      }
      if (sqrt(l) <= target(p[0], p[1], p[2])) {
        split[key] = -1;
        return null;
      }
      at.addAll(p);
      return split[key] = at.length ~/ 3 - 1;
    }

    final next = <int>[];
    for (var i = 0; i < tri.length; i += 3) {
      final t = [tri[i], tri[i + 1], tri[i + 2]];
      final mid = [for (var k = 0; k < 3; k++) middle(t[k], t[(k + 1) % 3])];
      final n = mid.whereType<int>().length;
      if (n == 0) {
        next.addAll(t);
      } else if (n == 3) {
        final (a, b, c) = (mid[0]!, mid[1]!, mid[2]!);
        next.addAll([t[0], a, c, a, t[1], b, c, b, t[2], a, b, c]);
      } else if (n == 1) {
        final k = mid.indexWhere((e) => e != null);
        final o = t[(k + 2) % 3];
        next.addAll([t[k], mid[k]!, o, mid[k]!, t[(k + 1) % 3], o]);
      } else {
        // two split edges meet at corner c
        final k = mid.indexWhere((e) => e == null);
        final p = t[k], q = t[(k + 1) % 3], c = t[(k + 2) % 3];
        final qc = mid[(k + 1) % 3]!, cp = mid[(k + 2) % 3]!;
        next.addAll([c, cp, qc, cp, p, q, cp, q, qc]);
      }
    }
    if (at.length == v.length) break;
    tri
      ..clear()
      ..addAll(next);
    v = await par(Float64List.fromList(at), 3, g, bm, bf, project);
  }

  // crisp material edges: cut triangles where the material changes
  final P = v.toList();
  final M = [
    for (var i = 0; i < P.length ~/ 3; i++)
      lab(P[i * 3], P[i * 3 + 1], P[i * 3 + 2])
  ];
  final cut = <int, int>{};
  final T = <int>[];
  final TM = <int>[];
  int edge(int a, int b) {
    if (a > b) {
      final t = a;
      a = b;
      b = t;
    }
    return cut.putIfAbsent(a * 1000003 + b, () {
      var lo = 0.0, hi = 1.0;
      double at(int k, double t) =>
          P[a * 3 + k] + (P[b * 3 + k] - P[a * 3 + k]) * t;
      for (var i = 0; i < 12; i++) {
        final m = (lo + hi) / 2;
        if (lab(at(0, m), at(1, m), at(2, m)) == M[a]) {
          lo = m;
        } else {
          hi = m;
        }
      }
      final o = Float64List(3);
      project(sh, at(0, lo), at(1, lo), at(2, lo), o, 0);
      P.addAll(o);
      M.add(-1);
      return P.length ~/ 3 - 1;
    });
  }

  for (var i = 0; i < tri.length; i += 3) {
    final t = tri.sublist(i, i + 3);
    final m = [for (final e in t) M[e]];
    if (m.toSet().length == 1) {
      T.addAll(t);
      TM.add(m[0]);
      continue;
    }
    if (m.toSet().length == 3) {
      T.addAll(t);
      TM.add(m[0]);
      continue;
    }
    final k = m[0] == m[1]
        ? 2
        : m[0] == m[2]
            ? 1
            : 0;
    final A = t[k], B = t[(k + 1) % 3], C = t[(k + 2) % 3];
    final ab = edge(A, B), ac = edge(A, C);
    T.addAll([A, ab, ac]);
    TM.add(m[k]);
    T.addAll([ab, B, C]);
    TM.add(m[(k + 1) % 3]);
    T.addAll([ab, C, ac]);
    TM.add(m[(k + 1) % 3]);
  }
  // compact welded vertices
  final W = <int, int>{};
  final WP = <double>[];
  final WT = [
    for (final t in T)
      W.putIfAbsent(t, () {
        WP.addAll(P.sublist(t * 3, t * 3 + 3));
        return WP.length ~/ 3 - 1;
      })
  ];
  final nw = WP.length ~/ 3;
  final base = Float64List.fromList(WP);
  final adj = List.generate(nw, (_) => <int>{});
  for (var i = 0; i < WT.length; i += 3)
    for (var k = 0; k < 3; k++) {
      adj[WT[i + k]].add(WT[i + (k + 1) % 3]);
      adj[WT[i + (k + 1) % 3]].add(WT[i + k]);
    }
  final border = List.filled(nw, false);
  {
    final mm = List<int>.filled(nw, -1);
    for (var i = 0; i < WT.length; i++) {
      final m = TM[i ~/ 3];
      if (mm[WT[i]] < 0) {
        mm[WT[i]] = m;
      } else if (mm[WT[i]] != m) border[WT[i]] = true;
    }
  }
  Future<Float64List> morph(double mus, double fat) async {
    var p = Float64List.fromList(base);
    const st = 14;
    for (var s = 1; s <= st; s++) {
      final m = bm + (mus - bm) * s / st, fa = bf + (fat - bf) * s / st;
      p = await par(p, 3, g, m, fa, project);
      // relax displacement only, so detail stays put
      final d = Float64List(p.length);
      for (var i = 0; i < p.length; i++) {
        d[i] = p[i] - base[i];
      }
      final r = Float64List.fromList(p);
      for (var i = 0; i < nw; i++) {
        if (border[i]) continue;
        for (var k = 0; k < 3; k++) {
          var u = 0.0;
          for (final j in adj[i]) {
            u += d[j * 3 + k];
          }
          r[i * 3 + k] =
              base[i * 3 + k] + d[i * 3 + k] * .6 + u / adj[i].length * .4;
        }
      }
      p = r;
    }
    return p;
  }

  final morphs = [
    await morph(.12, 0),
    await morph(.40, 1),
    await morph(1, .05)
  ]; // lean, heavy, muscular
  // attributes
  final at = await par(base, 3, g, bm, bf, (s, x, y, z, o, i) {
    final t = Float64List(3);
    s.eval(x, y, z, t);
    final n = s.normal(x, y, z);
    final m = s.plate(x, y, z, t[2]);
    o[i] = t[0] <= 22 && y < 157 ? m.$1.index.toDouble() : t[0];
    o[i + 1] = m.$2;
    o[i + 2] = s.occlusion(x, y, z, n);
  });
  // split by material
  final S = <int, int>{};
  final src = <int>[], sm = <int>[];
  final F = <int>[];
  for (var i = 0; i < WT.length; i++) {
    final m = TM[i ~/ 3];
    F.add(S.putIfAbsent(WT[i] * 8 + m, () {
      src.add(WT[i]);
      sm.add(m);
      return src.length - 1;
    }));
  }
  final n = src.length;
  print('verts $n tris ${F.length ~/ 3}');
  for (var k = 0; k < 8; k++)
    print('material $k: ${TM.where((e) => e == k).length}');
  if (n > 52000) throw 'too many';
  // file: magic,n,t | int16 pos (1/160 cm) | 3 x int8 delta (per-axis /scale) | u8 material<<5|label | u8 margin | u8 ao | u16 idx | u16 weld
  double dm = 0;
  for (final m in morphs)
    for (var i = 0; i < m.length; i++) {
      dm = max(dm, (m[i] - base[i]).abs());
    }
  print('max delta $dm');
  final b = BytesBuilder();
  void i32(int v) =>
      b.add((ByteData(4)..setInt32(0, v, Endian.little)).buffer.asUint8List());
  i32(0x32484147);
  i32(n);
  i32(F.length ~/ 3);
  i32((dm * 1000).round());
  b.add([for (final c in sh.skin) (c * 255).round(), 0]);
  final pos = Int16List(n * 3);
  for (var i = 0; i < n; i++)
    for (var k = 0; k < 3; k++) {
      pos[i * 3 + k] = (base[src[i] * 3 + k] * 160).round();
    }
  b.add(pos.buffer.asUint8List());
  b.add(Uint16List.fromList(F).buffer.asUint8List());
  b.add(Uint16List.fromList(src).buffer.asUint8List());
  for (final m in morphs) {
    b.add(Int8List.fromList([
      for (var i = 0; i < n; i++)
        for (var k = 0; k < 3; k++)
          ((m[src[i] * 3 + k] - base[src[i] * 3 + k]) / dm * 127).round()
    ]).buffer.asUint8List());
  }
  b.add([
    for (var i = 0; i < n; i++)
      sm[i] == 0
          ? (at[src[i] * 3] <= 20 ? at[src[i] * 3].toInt() : 0)
          : 20 + sm[i]
  ]);
  b.add([
    for (var i = 0; i < n; i++) (at[src[i] * 3 + 1].clamp(0, 4) * 60).round()
  ]);
  b.add([for (var i = 0; i < n; i++) (at[src[i] * 3 + 2] * 255).round()]);
  // studio light by surface direction, for the textured head
  b.add([
    for (var j = 0; j < 64; j++)
      for (var i = 0; i < 64; i++)
        for (final c in light((i + .5) / 32 - 1, 1 - (j + .5) / 32))
          (c * 255).round()
  ]);
  File(out).writeAsBytesSync(b.toBytes());
  print('${b.length} bytes');
}

// ignore_for_file: curly_braces_in_flow_control_structures
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'sdf.dart';

int crc(List<int> d) {
  var c = 0xffffffff;
  for (final b in d) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xffffffff;
}

void png(String path, int w, int h, Uint8List rgb) {
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    raw.add(Uint8List.sublistView(rgb, y * w * 3, (y + 1) * w * 3));
  }
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void ch(String t, List<int> d) {
    final b = [...t.codeUnits, ...d];
    final l = ByteData(4)..setUint32(0, d.length);
    final c = ByteData(4)..setUint32(0, crc(b));
    out
      ..add(l.buffer.asUint8List())
      ..add(b)
      ..add(c.buffer.asUint8List());
  }

  final hd = ByteData(13)
    ..setUint32(0, w)
    ..setUint32(4, h)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  ch('IHDR', hd.buffer.asUint8List());
  ch('IDAT', zlib.encode(raw.toBytes()));
  ch('IEND', []);
  File(path).writeAsBytesSync(out.toBytes());
}

List<double> albedo(L l) => switch (l) {
      L.none => [.50, .46, .44],
      L.cloth => [.10, .095, .10],
      L.trim => [.62, .12, .08],
      L.hair => [.13, .10, .09],
      L.shoe => [.16, .155, .16],
      L.sole => [.75, .73, .70],
      _ => [.60, .55, .525]
    };

List<double> shade(V n, L l, double ao, List<double> skin) {
  final a = l.index <= 20 || l == L.hair ? skin : albedo(l);
  final k = max(0.0, n.dot(const V(-.45, .62, .64).unit)),
      fl = max(0.0, n.dot(const V(.8, .1, .55).unit));
  final hemi = .5 + .5 * n.y;
  final fr = pow(1 - max(0.0, n.z), 3).toDouble();
  final rim = fr * max(0.0, n.dot(const V(.75, .25, -.6).unit) + .25);
  final rim2 = fr * max(0.0, n.dot(const V(-.8, .2, -.55).unit) + .1);
  final sp = pow(max(0.0, n.dot(V(-.45, .62, 1.64).unit)), 28) * .22;
  List<double> o = [0, 0, 0];
  const key = [1.0, .96, .92],
      fil = [.30, .34, .42],
      rc = [1.5, .30, .18],
      r2 = [.75, .8, .9];
  for (var i = 0; i < 3; i++) {
    o[i] =
        a[i] * ao * (key[i] * k * 1.05 + fil[i] * fl * .8 + .16 + .12 * hemi) +
            sp * ao +
            rim * rc[i] * .7 +
            rim2 * r2[i] * .35;
  }
  return o;
}

void main(List<String> a) async {
  final out = a[0];
  final specs = a.skip(1).toList(); // g,mus,fat,yaw[,y0,y1]
  const h = 620;
  final tiles = <(int, Uint8List)>[];
  for (final s in specs) {
    final p = s.split(',').map(double.parse).toList();
    final y0 = p.length > 4 ? p[4] : -3.0,
        y1 = p.length > 5 ? p[5] : 184.0,
        cx = p.length > 6 ? p[6] : 0.0;
    final w = p.length > 4 ? h : 420;
    final rgb = Uint8List(w * h * 3);
    final n = Platform.numberOfProcessors;
    final parts = await Future.wait([
      for (var t = 0; t < n; t++)
        Isolate.run(() {
          final sh = Shape(g: p[0], mus: p[1], fat: p[2])..build();
          final o = Uint8List(w * h * 3);
          final tmp = Float64List(3);
          final c = cos(p[3] * pi / 180),
              sn = sin(p[3] * pi / 180),
              px = (y1 - y0) / h;
          for (var j = t; j < h; j += n)
            for (var i = 0; i < w; i++) {
              final sx = (i + .5 - w / 2) * px + cx, sy = y1 - (j + .5) * px;
              var z = 48.0;
              var hit = false;
              for (var k = 0; k < 110 && z > -48; k++) {
                final d = sh.eval(sx * c + z * sn, sy, -sx * sn + z * c);
                if (d < .03) {
                  hit = true;
                  break;
                }
                z -= min(max(d * .75, .03), 6);
              }
              var col = [
                .045 +
                    .05 *
                        exp(-pow((i - w * .6) / w * 2, 2) -
                            pow((j - h * .45) / h * 2, 2)),
                .04,
                .04
              ];
              if (hit) {
                final x3 = sx * c + z * sn, z3 = -sx * sn + z * c;
                sh.eval(x3, sy, z3, tmp);
                final m = sh.normal(x3, sy, z3, p.length > 4 ? .04 : .12);
                final v = V(m.x * c - m.z * sn, m.y, m.x * sn + m.z * c);
                var ao = 0.0;
                for (final e in [1.0, 2.5, 5.0]) {
                  ao += (e - sh.eval(x3 + m.x * e, sy + m.y * e, z3 + m.z * e))
                          .clamp(0, e) /
                      e;
                }
                ao = (1 - ao / 3 * .9).clamp(0.15, 1);
                final lb = L.values[tmp[0].toInt()];
                final hc = sy > 157.5 && (lb == L.none || lb == L.hair)
                    ? sh.headColor(x3, sy, z3, lb == L.hair)
                    : sh.skin;
                col = shade(
                    v, lb, ao, [for (final q in hc) pow(q, 2.0).toDouble()]);
              }
              for (var q = 0; q < 3; q++) {
                o[(j * w + i) * 3 + q] =
                    (pow(col[q].clamp(0, 1), 1 / 1.9) * 255).round();
              }
            }
          return o;
        })
    ]);
    for (var t = 0; t < n; t++)
      for (var j = t; j < h; j += n) {
        rgb.setRange(j * w * 3, (j + 1) * w * 3, parts[t], j * w * 3);
      }
    tiles.add((w, rgb));
  }
  final W = tiles.fold(0, (s, t) => s + t.$1);
  final all = Uint8List(W * h * 3);
  var x = 0;
  for (final (w, r) in tiles) {
    for (var j = 0; j < h; j++) {
      all.setRange((j * W + x) * 3, (j * W + x + w) * 3, r, j * w * 3);
    }
    x += w;
  }
  png(out, W, h, all);
}

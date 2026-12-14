import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';

/// How far the sculpt moves towards its lean, heavy and muscular forms.
@immutable
class AthleteShape {
  const AthleteShape({this.lean = 0, this.heavy = 0, this.muscular = 0});

  /// Estimates a build from profile values. It is an illustration only.
  factory AthleteShape.of({
    required String gender,
    required double heightCm,
    required double weightKg,
    double? bodyFat,
  }) {
    final meters = heightCm.clamp(100.0, 250.0) / 100;
    final bmi = weightKg.clamp(25.0, 350.0) / (meters * meters);
    final lean = ((22 - bmi) / 5.5).clamp(0.0, 1.0);
    final size = ((bmi - 22) / 15).clamp(0.0, 1.0);
    final typical = switch (gender) { 'male' => 18, 'female' => 26, _ => 22 };
    // Without a body-fat value, part of the extra weight is read as muscle
    // near the middle of the range and little of it at the top.
    final share = bodyFat == null
        ? .45 * (1 - size)
        : (.5 + (typical - bodyFat) / 16).clamp(0.0, 1.0);
    final cut = bodyFat == null
        ? 0.0
        : ((typical - bodyFat) / 12).clamp(0.0, 1.0) * .45 * (1 - lean);
    final soft = bodyFat == null
        ? 0.0
        : ((bodyFat - typical) / 25).clamp(0.0, 1.0) * .5 * (1 - lean);
    final muscular = math.min(1.0, size * share * 1.3 + cut);
    return AthleteShape(
      lean: lean,
      heavy: math.min(1 - muscular * .5, size * (1 - share) + soft),
      muscular: muscular,
    );
  }

  final double lean, heavy, muscular;

  static AthleteShape lerp(AthleteShape a, AthleteShape b, double t) =>
      AthleteShape(
        lean: ui.lerpDouble(a.lean, b.lean, t)!,
        heavy: ui.lerpDouble(a.heavy, b.heavy, t)!,
        muscular: ui.lerpDouble(a.muscular, b.muscular, t)!,
      );

  @override
  bool operator ==(Object other) =>
      other is AthleteShape &&
      other.lean == lean &&
      other.heavy == heavy &&
      other.muscular == muscular;

  @override
  int get hashCode => Object.hash(lean, heavy, muscular);
}

/// A full 3D character that turns under the finger and follows the profile.
class AthleteFigure extends StatefulWidget {
  const AthleteFigure({
    super.key,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    this.bodyFat,
    this.heightLabel,
    this.portrait = false,
  });

  final String gender;
  final double heightCm;
  final double weightKg;
  final double? bodyFat;

  /// Shows a measuring line at head height when set.
  final String? heightLabel;

  /// Rests closer to the face and chest instead of on the whole body.
  final bool portrait;

  @override
  State<AthleteFigure> createState() => _AthleteFigureState();
}

class _AthleteFigureState extends State<AthleteFigure>
    with TickerProviderStateMixin {
  static const _rest = -.36, _bust = .52;

  late final _yaw = AnimationController.unbounded(vsync: this, value: _rest);
  late final _change = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420), value: 1)
    ..addListener(_applyShape);
  // 0 shows the whole body, 1 fills the stage with the face.
  late final _zoom = AnimationController(vsync: this, value: _restZoom);
  double get _restZoom => widget.portrait ? _bust : 0;
  late AthleteShape _from, _to;
  late double _fromHeight, _toHeight;
  _Model? _model;
  String? _loading;
  bool _failed = false;
  final _frame = ValueNotifier<int>(0);

  bool get _still => MediaQuery.disableAnimationsOf(context);

  AthleteShape get _target => AthleteShape.of(
        gender: widget.gender,
        heightCm: widget.heightCm,
        weightKg: widget.weightKg,
        bodyFat: widget.bodyFat,
      );
  AthleteShape get _shape => AthleteShape.lerp(
      _from, _to, Curves.easeOutCubic.transform(_change.value));
  double get _height => ui.lerpDouble(
      _fromHeight, _toHeight, Curves.easeOutCubic.transform(_change.value))!;

  @override
  void initState() {
    super.initState();
    _from = _to = _target;
    _fromHeight = _toHeight = widget.heightCm;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load(spin: true));
    });
  }

  Future<void> _load({required bool spin}) async {
    final name = switch (widget.gender) {
      'male' => 'male',
      'female' => 'female',
      _ => 'neutral',
    };
    if (_loading == name) return;
    _loading = name;
    try {
      final mesh = _Mesh.ready[name] ?? await _Mesh.load(name);
      if (!mounted || _loading != name) return;
      setState(() {
        _failed = false;
        _model = _Model(mesh)..shape(_shape);
      });
      if (spin && !_still) {
        // One full turn introduces the character, then it faces the user.
        // The camera starts on the face and pulls back during the turn.
        _zoom.value = 1;
        _zoomTo(_restZoom, const Duration(milliseconds: 1700));
        _yaw.value = _rest - math.pi * 2;
        unawaited(_yaw.animateTo(_rest,
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeOutCubic));
      }
    } catch (error) {
      debugPrint('Athlete figure unavailable: $error');
      if (mounted && _loading == name) {
        setState(() {
          _failed = true;
          _loading = null;
        });
      }
    }
  }

  void _applyShape() {
    _model?.shape(_shape);
    _frame.value++;
  }

  @override
  void didUpdateWidget(covariant AthleteFigure oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _target;
    if (target != _to || widget.heightCm != _toHeight) {
      _from = _shape;
      _fromHeight = _height;
      _to = target;
      _toHeight = widget.heightCm;
      if (_still) {
        _change.value = 1;
        _applyShape();
      } else {
        _change.forward(from: 0);
      }
    }
    if (widget.gender != oldWidget.gender) {
      unawaited(_load(spin: true));
    } else if (widget.portrait != oldWidget.portrait) {
      _zoomTo(_restZoom);
    }
  }

  @override
  void dispose() {
    _yaw.dispose();
    _change.dispose();
    _zoom.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _zoomTo(double value, [Duration? duration]) {
    if (_still) {
      _zoom.value = value;
    } else {
      _zoom.animateTo(value,
          duration: duration ?? const Duration(milliseconds: 460),
          curve: Curves.easeInOutCubic);
    }
  }

  void _toggleZoom() {
    GrindHaptics.selection();
    _zoomTo(_zoom.value > .8 ? 0 : 1);
  }

  void _turn(double by) {
    GrindHaptics.selection();
    final next = _yaw.value + by;
    if (_still) {
      _yaw.value = next;
    } else {
      _yaw.animateTo(next,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final model = _model;
    final body = switch (widget.gender) {
      'male' => 'Male',
      'female' => 'Female',
      _ => 'Neutral',
    };
    return Semantics(
      container: true,
      label: '$body 3D body. Turns to show every side.',
      value: widget.heightLabel ?? 'Front',
      onTap: _toggleZoom,
      onTapHint: 'move between the face and the whole body',
      onIncrease: () => _turn(math.pi / 2),
      onDecrease: () => _turn(-math.pi / 2),
      increasedValue: 'Turned right',
      decreasedValue: 'Turned left',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GrindColors.borderOf(context)),
            gradient: RadialGradient(
              center: const Alignment(0, -.1),
              radius: .95,
              colors: dark
                  ? const [Color(0xFF33201C), Color(0xFF121110)]
                  : const [Colors.white, GrindColors.lightCard],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: LayoutBuilder(builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleZoom,
                onHorizontalDragStart: (_) => _yaw.stop(),
                onHorizontalDragUpdate: (event) => _yaw.value +=
                    event.delta.dx / math.min(width, 360) * math.pi * 1.5,
                onHorizontalDragEnd: (event) {
                  final speed = event.velocity.pixelsPerSecond.dx /
                      math.min(width, 360) *
                      math.pi *
                      1.5;
                  if (_still || speed.abs() < .4) return;
                  _yaw.animateWith(FrictionSimulation(
                      .04, _yaw.value, speed.clamp(-16.0, 16.0)));
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (model != null)
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _FigurePainter(
                            model: model,
                            yaw: _yaw,
                            zoom: _zoom,
                            frame: _frame,
                            height: () => _height,
                            label: widget.heightLabel,
                            dark: dark,
                            ink: GrindColors.textOf(context),
                            labelStyle: DefaultTextStyle.of(context)
                                .style
                                .merge(GrindText.caption(context))
                                .copyWith(
                                  color: GrindColors.textOf(context),
                                  fontWeight: FontWeight.w800,
                                ),
                            scaler: MediaQuery.textScalerOf(context)
                                .clamp(maxScaleFactor: 1.5),
                          ),
                        ),
                      )
                    else if (_failed)
                      Center(
                        child: Icon(Icons.person_outline_rounded,
                            size: 72, color: GrindColors.mutedOf(context)),
                      ),
                    PositionedDirectional(
                      end: 10,
                      bottom: 10,
                      child: Icon(Icons.threesixty_rounded,
                          size: 22, color: GrindColors.mutedOf(context)),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// The sculpted surface and its three alternative builds.
/// Generated by tool/athlete/mesh.dart.
class _Mesh {
  _Mesh._(
      this.count,
      this.base,
      this.triangles,
      this.weld,
      this.deltas,
      this.deltaScale,
      this.labels,
      this.margins,
      this.shade,
      this.skin,
      this.light,
      this.shader) {
    _findSeams();
    _mapHead();
  }

  static const _unit = 160.0;
  static final _cache = <String, Future<_Mesh>>{};
  static final ready = <String, _Mesh>{};

  static Future<_Mesh> load(String name) async {
    final pending = _cache[name] ??= _read(name);
    try {
      return ready[name] = await pending;
    } catch (_) {
      unawaited(_cache.remove(name));
      rethrow;
    }
  }

  static Future<_Mesh> _read(String name) async {
    final (data, picture) = await (
      rootBundle.load('assets/athlete/$name.bin'),
      rootBundle.load('assets/athlete/$name.webp'),
    ).wait;
    final codec = await ui.instantiateImageCodec(picture.buffer
        .asUint8List(picture.offsetInBytes, picture.lengthInBytes));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final bytes = data.buffer.asUint8List(data.offsetInBytes);
    final header = ByteData.sublistView(bytes, 0, 20);
    if (header.getInt32(0, Endian.little) != 0x32484147) {
      throw const FormatException('Unknown athlete mesh');
    }
    final count = header.getInt32(4, Endian.little);
    final triangles = header.getInt32(8, Endian.little);
    var at = 20;
    Uint8List take(int length) =>
        Uint8List.fromList(Uint8List.sublistView(bytes, at, at += length));

    final raw = take(count * 6).buffer.asInt16List();
    final index = take(triangles * 6).buffer.asUint16List();
    final weld = take(count * 2).buffer.asUint16List();
    final deltas = [
      for (var i = 0; i < 3; i++) take(count * 3).buffer.asInt8List()
    ];
    final labels = take(count), margins = take(count), shade = take(count);
    final base = Float32List(count * 3);
    for (var i = 0; i < base.length; i++) {
      base[i] = raw[i] / _unit;
    }
    return _Mesh._(
      count,
      base,
      index,
      weld,
      deltas,
      header.getInt32(12, Endian.little) / 1000 / 127,
      labels,
      margins,
      shade,
      [for (var i = 16; i < 19; i++) bytes[i] / 255],
      take(lightSize * lightSize * 3),
      // Kept for the life of the app. On the web, disposing an ImageShader
      // also destroys its picture, which broke every following frame.
      ui.ImageShader(
          image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
          filterQuality: FilterQuality.medium),
    );
  }

  static const lightSize = 64;

  final int count;
  final Float32List base;
  final Uint16List triangles;
  final Uint16List weld;
  final List<Int8List> deltas;
  final double deltaScale;
  final Uint8List labels, margins, shade;
  final List<double> skin;

  /// Studio lighting by surface direction, for the textured head.
  final Uint8List light;

  /// Skin, hair and lighting picture, baked by tool/athlete/texture.dart.
  final ui.ImageShader shader;

  /// Vertices of the face and hair, with their fixed place in the picture.
  late final Uint16List head;
  late final Float32List headAt;

  static bool isHead(int label) => label == 26 || label == 27;

  void _mapHead() {
    head = Uint16List.fromList([
      for (var i = 0; i < count; i++)
        if (isHead(labels[i])) i
    ]);
    headAt = Float32List(head.length * 2);
    for (var k = 0; k < head.length; k++) {
      final i = head[k];
      final x = base[i * 3], y = base[i * 3 + 1], z = base[i * 3 + 2];
      if (labels[i] == 26) {
        headAt[k * 2] = (math.atan2(x, z + 1) / 3.84 + .5) * 768;
        headAt[k * 2 + 1] = (182 - y) / 25.2 * 704;
      } else {
        var angle = math.atan2(y - 171, z + 1.5) * 180 / math.pi;
        if (angle < -30) angle += 360;
        headAt[k * 2] = 768 + math.min(x.abs() / 8.8 * 256, 250);
        headAt[k * 2 + 1] = math.min((angle + 30) / 300 * 704, 696);
      }
    }
  }

  /// Muscle outlines: pairs of points, each on a mesh edge (a, b, t).
  late final Uint16List seamEdges;
  late final Float32List seamAt;

  void _findSeams() {
    final edges = <int>[];
    final at = <double>[];
    for (var i = 0; i < triangles.length; i += 3) {
      final found = <(int, int, double)>[];
      for (var k = 0; k < 3; k++) {
        final a = triangles[i + k], b = triangles[i + (k + 1) % 3];
        if (labels[a] == labels[b] || labels[a] > 20 || labels[b] > 20) {
          continue;
        }
        final sum = margins[a] + margins[b];
        found.add((a, b, sum == 0 ? .5 : margins[a] / sum));
      }
      if (found.length != 2) continue;
      for (final (a, b, t) in found) {
        edges
          ..add(a)
          ..add(b);
        at.add(t);
      }
    }
    seamEdges = Uint16List.fromList(edges);
    seamAt = Float32List.fromList(at);
  }
}

/// A mesh in its current build, ready to draw from any angle.
class _Model {
  _Model(this.mesh)
      : points = Float32List(mesh.count * 3),
        normals = Float32List(mesh.count * 3),
        colors = Int32List(mesh.count + mesh.seamAt.length * 2),
        _welded = Float32List(mesh.count * 3),
        _screen = Float32List((mesh.count + mesh.seamAt.length * 2) * 2),
        _light = Float32List((mesh.count + mesh.seamAt.length * 2) * 2),
        _depth = Float32List(mesh.count),
        _next = Int32List(mesh.triangles.length ~/ 3 + mesh.seamAt.length),
        _buckets = Int32List(_layers),
        _order = Uint16List(mesh.triangles.length + mesh.seamAt.length * 3);

  static const _layers = 1536;

  final _Mesh mesh;
  final Float32List points, normals;
  final Int32List colors;
  final Float32List _welded, _screen, _light, _depth;
  final Int32List _next, _buckets;
  final Uint16List _order;
  double top = 180;

  void shape(AthleteShape shape) {
    final weights = [shape.lean, shape.heavy, shape.muscular];
    final length = mesh.count * 3;
    points.setAll(0, mesh.base);
    for (var m = 0; m < 3; m++) {
      final weight = weights[m] * mesh.deltaScale;
      if (weight == 0) continue;
      final delta = mesh.deltas[m];
      for (var i = 0; i < length; i++) {
        points[i] += delta[i] * weight;
      }
    }
    _welded.fillRange(0, length, 0);
    final t = mesh.triangles, w = mesh.weld;
    for (var i = 0; i < t.length; i += 3) {
      final a = t[i] * 3, b = t[i + 1] * 3, c = t[i + 2] * 3;
      final ux = points[b] - points[a],
          uy = points[b + 1] - points[a + 1],
          uz = points[b + 2] - points[a + 2];
      final vx = points[c] - points[a],
          vy = points[c + 1] - points[a + 1],
          vz = points[c + 2] - points[a + 2];
      final nx = uy * vz - uz * vy,
          ny = uz * vx - ux * vz,
          nz = ux * vy - uy * vx;
      for (var k = 0; k < 3; k++) {
        final at = w[t[i + k]] * 3;
        _welded[at] += nx;
        _welded[at + 1] += ny;
        _welded[at + 2] += nz;
      }
    }
    top = 0;
    for (var i = 0; i < mesh.count; i++) {
      final from = w[i] * 3, at = i * 3;
      final x = _welded[from], y = _welded[from + 1], z = _welded[from + 2];
      final l = math.max(1e-6, math.sqrt(x * x + y * y + z * z));
      normals[at] = x / l;
      normals[at + 1] = y / l;
      normals[at + 2] = z / l;
      if (points[at + 1] > top) top = points[at + 1];
      if (mesh.labels[i] == 26 && mesh.base[at + 1] > 161) {
        // Bounce light under the nose and lips, as a studio reflector would.
        normals[at + 1] = math.max(normals[at + 1], -.18);
      }
    }
    _paint(shape);
  }

  void _paint(AthleteShape shape) {
    // Muscle plates read clearly on a trained body and soften with mass.
    final carved = (1 - shape.heavy * 1.15).clamp(0.0, 1.0);
    final skin = mesh.skin;
    for (var i = 0; i < mesh.count; i++) {
      final label = mesh.labels[i];
      if (_Mesh.isHead(label)) continue; // lit every frame
      final lift = 1 + .05 * carved;
      final (double r, double g, double b) = switch (label) {
        21 => (.335, .325, .335),
        22 => (.84, .30, .24),
        23 => (skin[0] * .39, skin[1] * .34, skin[2] * .30),
        24 => (.42, .41, .42),
        25 => (.93, .915, .90),
        0 => (skin[0], skin[1], skin[2]),
        _ => (
            math.min(1, skin[0] * lift),
            skin[1] * lift,
            skin[2] * lift,
          ),
      };
      final occlusion = mesh.shade[i] / 255;
      // Shadows on skin keep some red, as light passes through it.
      final red = label <= 20 ? math.pow(occlusion, .82) : occlusion;
      colors[i] = 0xFF000000 |
          (r * red * 255).round() << 16 |
          (g * occlusion * 255).round() << 8 |
          (b * occlusion * 255).round();
    }
    final line = ((.12 + .26 * carved) * 255).round() << 24 | 0x5E2F22;
    colors.fillRange(mesh.count, colors.length, line);
  }

  /// Projects, culls and orders every face for this angle.
  ui.Vertices project({
    required double yaw,
    required double scale,
    required Offset foot,
    required double seamWidth,
    required Size view,
  }) {
    const tilt = .085, lens = 620.0;
    final c = math.cos(yaw), s = math.sin(yaw);
    final ct = math.cos(tilt), st = math.sin(tilt);
    final count = mesh.count;
    const light = 256 / 2.04, cx = 32.0, cy = 736.0;
    for (var i = 0; i < count; i++) {
      final at = i * 3;
      final x0 = points[at], y0 = points[at + 1], z0 = points[at + 2];
      final x = x0 * c + z0 * s, z1 = z0 * c - x0 * s;
      final z = y0 * st + z1 * ct;
      final y = y0 * ct - z1 * st;
      final p = scale * lens / (lens - z);
      _screen[i * 2] = foot.dx + x * p;
      _screen[i * 2 + 1] = foot.dy - y * p;
      _depth[i] = z;
      final nx0 = normals[at], ny0 = normals[at + 1], nz0 = normals[at + 2];
      final nx = nx0 * c + nz0 * s, nz = nz0 * c - nx0 * s;
      final ny = ny0 * ct - nz * st;
      _light[i * 2] = cx + (nx + 1.02) * light;
      _light[i * 2 + 1] = cy + (1.02 - ny) * light;
    }
    // The head wears its own picture, so its light goes into the colours.
    final head = mesh.head, headAt = mesh.headAt, table = mesh.light;
    const cells = _Mesh.lightSize;
    for (var k = 0; k < head.length; k++) {
      final i = head[k];
      final u = ((_light[i * 2] - cx) / light - .02) * cells / 2 - .5;
      final v = ((_light[i * 2 + 1] - cy) / light - .02) * cells / 2 - .5;
      final u0 = u.toInt().clamp(0, cells - 2);
      final v0 = v.toInt().clamp(0, cells - 2);
      final fu = (u - u0).clamp(0.0, 1.0), fv = (v - v0).clamp(0.0, 1.0);
      final p = (v0 * cells + u0) * 3, q = p + cells * 3;
      var color = 0xFF;
      for (var c = 0; c < 3; c++) {
        final top = table[p + c] + (table[p + c + 3] - table[p + c]) * fu;
        final low = table[q + c] + (table[q + c + 3] - table[q + c]) * fu;
        color = color << 8 | (top + (low - top) * fv).toInt();
      }
      colors[i] = color;
      _light[i * 2] = headAt[k * 2];
      _light[i * 2 + 1] = headAt[k * 2 + 1];
    }

    _buckets.fillRange(0, _layers, -1);
    final t = mesh.triangles;
    final faces = t.length ~/ 3;
    final bottom = view.height;
    var drawn = 0;
    int layer(double depth) =>
        ((depth + 60) * (_layers / 120)).toInt().clamp(0, _layers - 1);
    for (var f = 0; f < faces; f++) {
      final a = t[f * 3], b = t[f * 3 + 1], d = t[f * 3 + 2];
      final ax = _screen[a * 2], ay = _screen[a * 2 + 1];
      final area = (_screen[b * 2] - ax) * (_screen[d * 2 + 1] - ay) -
          (_screen[b * 2 + 1] - ay) * (_screen[d * 2] - ax);
      if (area >= 0) continue;
      // Skip what the close-up leaves outside the stage.
      final by = _screen[b * 2 + 1], dy = _screen[d * 2 + 1];
      if ((ay > bottom && by > bottom && dy > bottom) ||
          (ay < 0 && by < 0 && dy < 0)) {
        continue;
      }
      final at = layer((_depth[a] + _depth[b] + _depth[d]) / 3);
      _next[f] = _buckets[at];
      _buckets[at] = f;
      drawn++;
    }

    final e = mesh.seamEdges, q = mesh.seamAt;
    for (var i = 0; i < q.length; i += 2) {
      final a = e[i * 2], b = e[i * 2 + 1], g = e[i * 2 + 2], h = e[i * 2 + 3];
      final u = q[i], v = q[i + 1];
      double mix(Float32List from, int k, int m, double w) =>
          from[k] + (from[m] - from[k]) * w;
      final x0 = mix(_screen, a * 2, b * 2, u);
      final y0 = mix(_screen, a * 2 + 1, b * 2 + 1, u);
      final x1 = mix(_screen, g * 2, h * 2, v);
      final y1 = mix(_screen, g * 2 + 1, h * 2 + 1, v);
      final lx = mix(_light, a * 2, b * 2, u);
      final ly = mix(_light, a * 2 + 1, b * 2 + 1, u);
      final nx = (lx - cx) / light - 1.02, ny = 1.02 - (ly - cy) / light;
      final rim = nx * nx + ny * ny;
      final normal = normals[a * 3 + 2] * c - normals[a * 3] * s;
      if (normal <= .02) continue;
      final dx = x1 - x0, dy = y1 - y0;
      final l = math.sqrt(dx * dx + dy * dy);
      if (l < 1e-4) continue;
      // Lines thin out as the surface turns away.
      final w = seamWidth * math.sqrt(math.max(0, 1 - rim)) / 2 / l;
      final base = count + i * 2;
      final ox = -dy * w, oy = dx * w;
      for (final (k, x, y) in [
        (0, x0 + ox, y0 + oy),
        (1, x0 - ox, y0 - oy),
        (2, x1 + ox, y1 + oy),
        (3, x1 - ox, y1 - oy),
      ]) {
        _screen[(base + k) * 2] = x;
        _screen[(base + k) * 2 + 1] = y;
        _light[(base + k) * 2] = lx;
        _light[(base + k) * 2 + 1] = ly;
      }
      final at =
          layer(math.max(mix(_depth, a, b, u), mix(_depth, g, h, v)) + .9);
      final id = faces + i;
      _next[id] = _buckets[at];
      _buckets[at] = id;
      drawn += 2;
    }

    var out = 0;
    for (var at = 0; at < _layers; at++) {
      for (var id = _buckets[at]; id >= 0; id = _next[id]) {
        if (id < faces) {
          _order[out++] = t[id * 3];
          _order[out++] = t[id * 3 + 1];
          _order[out++] = t[id * 3 + 2];
        } else {
          final base = count + (id - faces) * 2;
          _order[out++] = base;
          _order[out++] = base + 1;
          _order[out++] = base + 2;
          _order[out++] = base + 2;
          _order[out++] = base + 1;
          _order[out++] = base + 3;
        }
      }
    }
    assert(out == drawn * 3);
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      _screen,
      textureCoordinates: _light,
      colors: colors,
      indices: Uint16List.sublistView(_order, 0, out),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.model,
    required this.yaw,
    required this.zoom,
    required this.frame,
    required this.height,
    required this.label,
    required this.dark,
    required this.ink,
    required this.labelStyle,
    required this.scaler,
  }) : super(repaint: Listenable.merge([yaw, zoom, frame]));

  final _Model model;
  final Animation<double> yaw, zoom;
  final ValueListenable<int> frame;
  final double Function() height;
  final String? label;
  final bool dark;
  final Color ink;
  final TextStyle labelStyle;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    var foot = Offset(size.width / 2, size.height - size.height * .075 - 4);
    // A 200 cm person fills the stage; everyone else is drawn to scale.
    final room = foot.dy - 8;
    final tall = height().clamp(130.0, 215.0);
    final stature = room * (.78 + .22 * (tall - 130) / 85);
    var scale = stature / model.top;
    final near = zoom.value;
    if (near > 0) {
      // Move in on the face: 36 cm fill the stage at full zoom.
      final crown = ui.lerpDouble(foot.dy - stature, size.height * .09, near)!;
      scale *= math.pow(size.height / 36 / scale, near);
      foot = Offset(foot.dx, crown + model.top * scale);
    }
    _floor(canvas, foot, scale);

    final vertices = model.project(
      yaw: yaw.value,
      scale: scale,
      foot: foot,
      seamWidth: math.max(.9, scale * .34),
      view: size,
    );
    canvas.drawVertices(
        vertices, BlendMode.modulate, Paint()..shader = model.mesh.shader);
    vertices.dispose();
    if (near > 0) return;
    if (label case final text?) {
      _measure(canvas, size, foot, stature, text);
    }
  }

  void _floor(Canvas canvas, Offset foot, double scale) {
    final rx = 47 * scale, ry = rx * .19;
    canvas.drawOval(
      Rect.fromCenter(center: foot, width: rx * 1.5, height: ry * 1.7),
      Paint()
        ..color = Colors.black.withValues(alpha: dark ? .55 : .22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * scale + 2),
    );
    final ring = Rect.fromCenter(center: foot, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = GrindColors.red.withValues(alpha: .55),
    );
    // Turntable marks move with the body so the turn is easy to read.
    final mark = Paint()
      ..strokeWidth = 1.2
      ..color = ink.withValues(alpha: .34);
    for (var i = 0; i < 36; i++) {
      final a = i / 36 * math.pi * 2 + yaw.value;
      final inner = i % 9 == 0 ? .86 : .93;
      final x = math.sin(a), y = math.cos(a);
      canvas.drawLine(foot + Offset(x * rx * inner, y * ry * inner),
          foot + Offset(x * rx, y * ry), mark);
    }
  }

  void _measure(
      Canvas canvas, Size size, Offset foot, double stature, String text) {
    final x = math.max(18.0, foot.dx - size.width * .36);
    final top = foot.dy - stature;
    final line = Paint()
      ..strokeWidth = 1.4
      ..color = ink.withValues(alpha: .38);
    canvas.drawLine(Offset(x, top), Offset(x, foot.dy), line);
    for (var i = 0; i <= 20; i++) {
      final y = foot.dy - stature * i / 20;
      canvas.drawLine(Offset(x, y), Offset(x + (i % 5 == 0 ? 9 : 5), y), line);
    }
    final accent = Paint()
      ..strokeWidth = 2
      ..color = GrindColors.red;
    canvas.drawLine(Offset(x, top), Offset(x + 20, top), accent);
    final painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: size.width * .3);
    painter.paint(canvas, Offset(x + 14, top + 7));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.model != model ||
      old.label != label ||
      old.dark != dark ||
      old.ink != ink ||
      old.scaler != scaler;
}

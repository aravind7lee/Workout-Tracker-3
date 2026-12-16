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
  const AthleteShape(
      {this.lean = 0, this.heavy = 0, this.muscular = 0, this.grey = 0});

  /// Estimates a build from profile values. It is an illustration only.
  factory AthleteShape.of({
    required String gender,
    required double heightCm,
    required double weightKg,
    double? bodyFat,
    int? age,
  }) {
    final meters = heightCm.clamp(100.0, 250.0) / 100;
    final kg = weightKg.clamp(25.0, 350.0);
    final bmi = kg / (meters * meters);
    double lean, heavy, muscular;
    if (bodyFat == null) {
      lean = ((22 - bmi) / 5.5).clamp(0.0, 1.0);
      final size = ((bmi - 22) / 15).clamp(0.0, 1.0);
      // Part of the extra weight is read as muscle near the middle of the
      // range and little of it at the top.
      final share = .45 * (1 - size);
      muscular = math.min(1.0, size * share * 1.3);
      heavy = math.min(1 - muscular * .5, size * (1 - share));
    } else {
      // Body fat splits the weight into lean mass and fat. Lean mass per
      // height squared (FFMI) sets the muscle, the fat share sets softness.
      final fat = bodyFat.clamp(3.0, 65.0);
      final ffmi = kg * (1 - fat / 100) / (meters * meters);
      final (typicalFfmi, typicalFat) = switch (gender) {
        'male' => (18.5, 16.0),
        'female' => (15.0, 25.0),
        _ => (16.8, 20.5),
      };
      // A low body fat shows every muscle, so it reads as more muscular.
      final cut = ((typicalFat - fat) / 9).clamp(0.0, 1.0);
      heavy = ((fat - typicalFat) / 16).clamp(0.0, 1.0);
      muscular = (((ffmi - typicalFfmi + 1.5) / 4.5).clamp(0.0, 1.0) * .7 +
              cut * .55) *
          (1 - heavy * .6);
      lean = ((typicalFfmi - 1.5 - ffmi) / 3).clamp(0.0, 1.0) *
          (1 - heavy) *
          (1 - cut * .5);
      muscular = muscular.clamp(0.0, 1.0);
      heavy = math.min(heavy, 1 - muscular * .5);
    }
    // From the late thirties muscle fades, the middle softens and hair greys.
    final years = (age ?? 30).clamp(13, 100);
    final older = ((years - 35) / 40).clamp(0.0, 1.0);
    if (older > 0) {
      muscular *= 1 - .45 * older;
      heavy = math.min(1.0, heavy + .2 * older * (1 - lean));
    }
    return AthleteShape(
      lean: lean,
      heavy: heavy,
      muscular: muscular,
      grey: ((years - 38) / 30).clamp(0.0, 1.0),
    );
  }

  final double lean, heavy, muscular;

  /// 0 keeps the hair colour, 1 is fully grey.
  final double grey;

  static AthleteShape lerp(AthleteShape a, AthleteShape b, double t) =>
      AthleteShape(
        lean: ui.lerpDouble(a.lean, b.lean, t)!,
        heavy: ui.lerpDouble(a.heavy, b.heavy, t)!,
        muscular: ui.lerpDouble(a.muscular, b.muscular, t)!,
        grey: t < .5 ? a.grey : b.grey,
      );

  @override
  bool operator ==(Object other) =>
      other is AthleteShape &&
      other.lean == lean &&
      other.heavy == heavy &&
      other.muscular == muscular &&
      other.grey == grey;

  @override
  int get hashCode => Object.hash(lean, heavy, muscular, grey);
}

/// A full 3D character that turns under the finger and follows the profile.
class AthleteFigure extends StatefulWidget {
  const AthleteFigure({
    super.key,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    this.bodyFat,
    this.age,
    this.heightLabel,
    this.portrait = false,
  });

  final String gender;
  final double heightCm;
  final double weightKg;
  final double? bodyFat;

  /// Greys the hair and softens the build from the late thirties.
  final int? age;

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
        age: widget.age,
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
      _matchSkin();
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
    _matchSkin();
  }

  /// Swaps in the picture with the hair colour for this age.
  void _matchSkin() {
    final model = _model;
    if (model == null) return;
    final level = (_to.grey * _Mesh.greyLevels).round();
    if (model.skin.level == level) return;
    unawaited(model.mesh.skinFor(level).then((skin) {
      if (!mounted || _model != model) return;
      final wanted = (_to.grey * _Mesh.greyLevels).round();
      if (skin.level != wanted) return;
      model.useSkin(skin);
      _frame.value++;
    },
        onError: (Object error) =>
            debugPrint('Athlete skin unavailable: $error')));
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
    _zoomTo(_zoom.value > .9 ? _restZoom : 1);
  }

  double _pinchFrom = 0;
  int _fingers = 0;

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
      onTapHint: 'zoom between the face and the whole body',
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
              final turn = math.pi * 1.5 / math.min(width, 360);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: _toggleZoom,
                // One finger turns the body, two fingers zoom.
                onScaleStart: (event) {
                  _yaw.stop();
                  _zoom.stop();
                  _pinchFrom = _zoom.value;
                  _fingers = event.pointerCount;
                },
                onScaleUpdate: (event) {
                  if (event.pointerCount > 1) {
                    _fingers = event.pointerCount;
                    _zoom.value = (_pinchFrom + math.log(event.scale) * .9)
                        .clamp(0.0, 1.0);
                  } else if (_fingers < 2) {
                    _yaw.value += event.focalPointDelta.dx * turn;
                  }
                },
                onScaleEnd: (event) {
                  if (_fingers > 1) return;
                  final speed = event.velocity.pixelsPerSecond.dx * turn;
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
                    if (model != null)
                      PositionedDirectional(
                        end: 2,
                        top: 2,
                        child: AnimatedBuilder(
                          animation: _zoom,
                          builder: (context, _) => IconButton(
                            tooltip: _zoom.value > .9
                                ? 'Show the whole body'
                                : 'Zoom in on the face',
                            onPressed: _toggleZoom,
                            color: GrindColors.mutedOf(context),
                            icon: Icon(_zoom.value > .9
                                ? Icons.zoom_out_map_rounded
                                : Icons.zoom_in_rounded),
                          ),
                        ),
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
      this.pixels,
      ui.ImageShader shader) {
    _findSeams();
    _mapHead();
    _blendHead();
    _skins[0] = Future.value(base0 = _Skin(0, shader, _texels(pixels)));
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
    final bytes = data.buffer.asUint8List(data.offsetInBytes);
    final codec = await ui.instantiateImageCodec(picture.buffer
        .asUint8List(picture.offsetInBytes, picture.lengthInBytes));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (rgba == null || image.width != atlas || image.height != atlas) {
      throw const FormatException('Unknown athlete picture');
    }
    final pixels =
        rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes);
    final skin = <double>[for (var i = 16; i < 19; i++) bytes[i] / 255];
    // The baked beard is a solid patch; thin it to stubble.
    _towards(pixels, skin, (_) => skin, .3);
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        pixels, atlas, atlas, ui.PixelFormat.rgba8888, done.complete);
    image.dispose();
    final softened = await done.future;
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
      skin,
      take(lightSize * lightSize * 3),
      pixels,
      // Kept for the life of the app. On the web, disposing an ImageShader
      // also destroys its picture, which broke every following frame.
      ui.ImageShader(
          softened, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
          filterQuality: FilterQuality.medium),
    );
  }

  static const lightSize = 64, atlas = 1024;

  /// Hair colours between dark and fully grey.
  static const greyLevels = 4;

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
  final Uint8List pixels;
  late final _Skin base0;
  final _skins = <int, Future<_Skin>>{};

  /// The picture with hair greyed to [level] of [greyLevels].
  Future<_Skin> skinFor(int level) =>
      _skins[level] ??= _greyed(level).catchError((Object error) {
        _skins.remove(level);
        throw error;
      });

  Future<_Skin> _greyed(int level) async {
    final grey = level / greyLevels;
    final out = Uint8List.fromList(pixels);
    double lum(int at) =>
        (.3 * out[at] + .59 * out[at + 1] + .11 * out[at + 2]) / 255;
    // Hair keeps its strands and turns lighter and colder.
    for (var y = 0; y < 704; y++) {
      for (var x = 768; x < atlas; x++) {
        final at = (y * atlas + x) * 4;
        final l = lum(at);
        final silver = math.min(.93, .4 + l * 1.35) * 255;
        for (final (c, tint) in [(0, 1.0), (1, .975), (2, .94)]) {
          out[at + c] = (out[at + c] + (silver * tint - out[at + c]) * grey)
              .round()
              .clamp(0, 255);
        }
      }
    }
    // Stubble below the nose greys too; red lips and creases stay.
    final skinLum = .3 * skin[0] + .59 * skin[1] + .11 * skin[2];
    _towards(
        out, skin, (_) => [skinLum, skinLum * .97, skinLum * .93], grey * .85);
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
        out, atlas, atlas, ui.PixelFormat.rgba8888, done.complete);
    final image = await done.future;
    return _Skin(
      level,
      // Kept for the life of the app, as the first picture is.
      ui.ImageShader(
          image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage,
          filterQuality: FilterQuality.medium),
      _texels(out),
    );
  }

  /// Moves stubble below the nose towards [target]; red lips stay.
  static void _towards(Uint8List out, List<double> skin,
      List<double> Function(int at) target, double amount) {
    if (amount <= 0) return;
    final skinLum = .3 * skin[0] + .59 * skin[1] + .11 * skin[2];
    final dark = skinLum * .86;
    for (var y = 436; y < 704; y++) {
      for (var x = 0; x < 768; x++) {
        final at = (y * atlas + x) * 4;
        final r = out[at], g = out[at + 1];
        if (g == 0 || r / g > 1.55) continue;
        final l = (.3 * r + .59 * g + .11 * out[at + 2]) / 255;
        final t = ((dark - l) / (dark - .19)).clamp(0.0, 1.0) *
            amount *
            math.min(1, (y - 436) / 40);
        if (t == 0) continue;
        final to = target(at);
        for (var c = 0; c < 3; c++) {
          out[at + c] = (out[at + c] + (to[c] * 255 - out[at + c]) * t)
              .round()
              .clamp(0, 255);
        }
      }
    }
  }

  /// The picture's colour at each head vertex.
  Int32List _texels(Uint8List rgba) {
    final out = Int32List(count);
    for (var k = 0; k < head.length; k++) {
      final u = (headAt[k * 2] - .5).clamp(0.0, atlas - 2.0);
      final v = (headAt[k * 2 + 1] - .5).clamp(0.0, atlas - 2.0);
      final u0 = u.toInt(), v0 = v.toInt();
      final fu = u - u0, fv = v - v0;
      var color = 0xFF;
      for (var c = 0; c < 3; c++) {
        int at(int du, int dv) => rgba[((v0 + dv) * atlas + u0 + du) * 4 + c];
        final top = at(0, 0) + (at(1, 0) - at(0, 0)) * fu;
        final low = at(0, 1) + (at(1, 1) - at(0, 1)) * fu;
        color = color << 8 | (top + (low - top) * fv).round().clamp(0, 255);
      }
      out[head[k]] = color;
    }
    return out;
  }

  /// Triangles as drawn: head faces near a border use [plain] copies.
  late final Uint16List draw;

  /// Copies of head vertices drawn with a colour instead of the picture,
  /// so the face, hair and neck meet without a visible edge.
  late final Uint16List plain;

  /// For each copy: the vertex it blends towards, how, and how much of its
  /// own picture colour it keeps.
  late final Int32List plainSeed, plainFrom;
  late final Uint8List plainKind;
  late final Float32List plainKeep;

  int get total => count + plain.length;

  static const _band = 8;

  /// Neck and shoulder vertices that blend towards the face, with the
  /// border pair they follow and how much of their own colour they keep.
  late final Int32List neck, neckBody, neckHead;
  late final Float32List neckKeep;

  void _blendHead() {
    // Directions of the sculpt at rest, to find where the face picture,
    // which is projected straight in from the front, does not fit.
    final summed = Float32List(count * 3);
    for (var i = 0; i < triangles.length; i += 3) {
      final a = triangles[i] * 3, b = triangles[i + 1] * 3;
      final c = triangles[i + 2] * 3;
      final ux = base[b] - base[a], uy = base[b + 1] - base[a + 1];
      final uz = base[b + 2] - base[a + 2];
      final vx = base[c] - base[a], vy = base[c + 1] - base[a + 1];
      final vz = base[c + 2] - base[a + 2];
      for (var k = 0; k < 3; k++) {
        final at = weld[triangles[i + k]] * 3;
        summed[at] += uy * vz - uz * vy;
        summed[at + 1] += uz * vx - ux * vz;
        summed[at + 2] += ux * vy - uy * vx;
      }
    }
    // The nearest surface in each part of the face picture. Anything well
    // behind it, such as under the chin, only received the colour in front.
    const cell = 12.0, columns = 64;
    final front = Float32List(columns * 60);
    int cellOf(int k) =>
        (headAt[k * 2 + 1] / cell).floor().clamp(0, 59) * columns +
        (headAt[k * 2] / cell).floor().clamp(0, columns - 1);
    double reach(int i) {
      final x = base[i * 3], z = base[i * 3 + 2] + 1;
      return math.sqrt(x * x + z * z);
    }

    for (var k = 0; k < head.length; k++) {
      if (labels[head[k]] != 26) continue;
      final at = cellOf(k);
      front[at] = math.max(front[at], reach(head[k]));
    }
    bool fits(int i, int k) {
      if (reach(i) < front[cellOf(k)] - .6) return false;
      final x = base[i * 3], z = base[i * 3 + 2];
      final at = weld[i] * 3;
      final nx = summed[at], ny = summed[at + 1], nz = summed[at + 2];
      final l = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (l == 0) return true;
      final a = math.atan2(x, z + 1);
      return (nx * math.sin(a) + nz * math.cos(a)) / l > .2;
    }

    final group = <int, List<int>>{};
    for (var i = 0; i < count; i++) {
      (group[weld[i]] ??= []).add(i);
    }
    // Face and hair meet over a narrow band to keep the hairline crisp.
    int spread(int kind) => kind == 1 ? 3 : _band;
    final ring = Int32List(count)..fillRange(0, count, _band);
    final seed = Int32List(count)..fillRange(0, count, -1);
    final from = Int32List(count)..fillRange(0, count, -1);
    final kind = Uint8List(count);
    final queue = <int>[];
    for (var h = 0; h < head.length; h++) {
      final i = head[h];
      var k = -1, j = -1;
      for (final o in group[weld[i]]!) {
        if (labels[o] == labels[i]) continue;
        j = o;
        k = isHead(labels[o]) ? 1 : 0;
        if (k == 0) break;
      }
      if (k < 0 && labels[i] == 26 && !fits(i, h)) k = 2;
      if (k < 0) continue;
      ring[i] = 0;
      seed[i] = i;
      from[i] = j;
      kind[i] = k;
      queue.add(i);
    }
    final next = <int, List<int>>{};
    for (var i = 0; i < triangles.length; i += 3) {
      if (!isHead(labels[triangles[i]])) continue;
      for (var k = 0; k < 3; k++) {
        final a = triangles[i + k], b = triangles[i + (k + 1) % 3];
        (next[a] ??= []).add(b);
        (next[b] ??= []).add(a);
      }
    }
    for (var q = 0; q < queue.length; q++) {
      final i = queue[q];
      if (ring[i] + 1 >= spread(kind[i])) continue;
      for (final n in next[i] ?? const <int>[]) {
        if (ring[n] <= ring[i] + 1) continue;
        ring[n] = ring[i] + 1;
        seed[n] = seed[i];
        from[n] = from[i];
        kind[n] = kind[i];
        queue.add(n);
      }
    }

    final copy = Int32List(count)..fillRange(0, count, -1);
    final copies = <int>[], seeds = <int>[], froms = <int>[], kinds = <int>[];
    final keeps = <double>[];
    final drawn = Uint16List.fromList(triangles);
    for (var i = 0; i < triangles.length; i += 3) {
      final a = triangles[i], b = triangles[i + 1], c = triangles[i + 2];
      if (!isHead(labels[a]) ||
          [a, b, c].every((v) => ring[v] >= spread(kind[v]))) {
        continue;
      }
      for (var k = 0; k < 3; k++) {
        final v = triangles[i + k];
        if (copy[v] < 0) {
          copy[v] = count + copies.length;
          copies.add(v);
          seeds.add(seed[v]);
          froms.add(from[v]);
          kinds.add(kind[v]);
          final t = math.min(1.0, ring[v] / spread(kind[v]));
          keeps.add(seed[v] < 0 ? 1 : t * t * (3 - 2 * t));
        }
        drawn[i + k] = copy[v];
      }
    }
    // The neck meets the face halfway, so the border has no edge.
    final bodyRing = Int32List(count)..fillRange(0, count, _band);
    final bodySeed = Int32List(count)..fillRange(0, count, -1);
    final bodyHead = Int32List(count)..fillRange(0, count, -1);
    final reached = <int>[];
    for (final i in head) {
      if (kind[i] != 0 || ring[i] != 0) continue;
      final j = from[i];
      if (bodyRing[j] == 0) continue;
      bodyRing[j] = 0;
      bodySeed[j] = j;
      bodyHead[j] = i;
      reached.add(j);
    }
    final around = <int, List<int>>{};
    for (var i = 0; i < triangles.length; i += 3) {
      if (isHead(labels[triangles[i]])) continue;
      for (var k = 0; k < 3; k++) {
        final a = triangles[i + k], b = triangles[i + (k + 1) % 3];
        (around[a] ??= []).add(b);
        (around[b] ??= []).add(a);
      }
    }
    for (var q = 0; q < reached.length; q++) {
      final i = reached[q];
      if (bodyRing[i] + 1 >= _band) continue;
      for (final n in around[i] ?? const <int>[]) {
        if (bodyRing[n] <= bodyRing[i] + 1) continue;
        bodyRing[n] = bodyRing[i] + 1;
        bodySeed[n] = bodySeed[i];
        bodyHead[n] = bodyHead[i];
        reached.add(n);
      }
    }
    neck = Int32List.fromList(reached);
    neckBody = Int32List.fromList([for (final v in reached) bodySeed[v]]);
    neckHead = Int32List.fromList([for (final v in reached) bodyHead[v]]);
    neckKeep = Float32List.fromList([
      for (final v in reached)
        () {
          final t = bodyRing[v] / _band;
          return t * t * (3 - 2 * t);
        }()
    ]);

    draw = drawn;
    plain = Uint16List.fromList(copies);
    plainSeed = Int32List.fromList(seeds);
    plainFrom = Int32List.fromList(froms);
    plainKind = Uint8List.fromList(kinds);
    plainKeep = Float32List.fromList(keeps);
  }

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

/// One version of the picture, with its colour at each head vertex.
class _Skin {
  _Skin(this.level, this.shader, this.texel);
  final int level;
  final ui.ImageShader shader;
  final Int32List texel;
}

/// A mesh in its current build, ready to draw from any angle.
class _Model {
  _Model(this.mesh)
      : skin = mesh.base0,
        points = Float32List(mesh.count * 3),
        normals = Float32List(mesh.count * 3),
        colors = Int32List(mesh.total + mesh.seamAt.length * 2),
        _welded = Float32List(mesh.count * 3),
        _screen = Float32List((mesh.total + mesh.seamAt.length * 2) * 2),
        _light = Float32List((mesh.total + mesh.seamAt.length * 2) * 2),
        _depth = Float32List(mesh.total),
        _next = Int32List(mesh.draw.length ~/ 3 + mesh.seamAt.length),
        _buckets = Int32List(_layers),
        _order = Uint16List(mesh.draw.length + mesh.seamAt.length * 3) {
    assert(mesh.total + mesh.seamAt.length * 2 <= 65536);
  }

  _Skin skin;
  AthleteShape _last = const AthleteShape();

  void useSkin(_Skin next) {
    skin = next;
    _paint(_last);
  }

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
    _last = shape;
    // Muscle plates read clearly on a lean, trained body and fade with fat.
    final carved =
        (.4 + shape.muscular * .6 - shape.heavy * 1.15).clamp(0.0, 1.0);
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
    // Near a border the head is drawn in colour, blending its picture into
    // the neck, the hair or plain skin where the picture does not fit.
    final texel = this.skin.texel;
    int mix(int a, int b, double t) {
      var out = 0xFF;
      for (var shift = 16; shift >= 0; shift -= 8) {
        final x = a >> shift & 0xFF, y = b >> shift & 0xFF;
        out = out << 8 | (x + (y - x) * t).round();
      }
      return out;
    }

    // Under the jaw: plain skin with a gentler shadow than the sculpt has,
    // so the coarse jaw edge does not draw a line.
    int plainSkin(int i) {
      final occlusion = math.sqrt(mesh.shade[i] / 255) * .94;
      return 0xFF000000 |
          (skin0(0) * math.pow(occlusion, .82) * 255).round() << 16 |
          (skin0(1) * occlusion * 255).round() << 8 |
          (skin0(2) * occlusion * 255).round();
    }

    for (var k = 0; k < mesh.plain.length; k++) {
      final own = texel[mesh.plain[k]];
      final keep = mesh.plainKeep[k];
      final seed = mesh.plainSeed[k], from = mesh.plainFrom[k];
      colors[mesh.count + k] = keep >= 1
          ? own
          : mix(
              switch (mesh.plainKind[k]) {
                0 => mix(colors[from], texel[seed], .5),
                1 => mix(texel[seed], texel[from], .5),
                _ => plainSkin(seed),
              },
              own,
              keep);
    }
    final border = [
      for (var k = 0; k < mesh.neck.length; k++)
        mix(colors[mesh.neckBody[k]], texel[mesh.neckHead[k]], .5)
    ];
    for (var k = 0; k < mesh.neck.length; k++) {
      final v = mesh.neck[k];
      colors[v] = mix(border[k], colors[v], mesh.neckKeep[k]);
    }
    final line = ((.08 + .3 * carved) * 255).round() << 24 | 0x5E2F22;
    colors.fillRange(mesh.total, colors.length, line);
  }

  double skin0(int c) => mesh.skin[c];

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
    for (var k = 0; k < mesh.plain.length; k++) {
      final i = mesh.plain[k], at = count + k;
      _screen[at * 2] = _screen[i * 2];
      _screen[at * 2 + 1] = _screen[i * 2 + 1];
      _light[at * 2] = _light[i * 2];
      _light[at * 2 + 1] = _light[i * 2 + 1];
      _depth[at] = _depth[i];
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
    final t = mesh.draw, total = mesh.total;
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
      final base = total + i * 2;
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
          final base = total + (id - faces) * 2;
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
    final stature = room * (.64 + .36 * (tall - 130) / 85);
    var scale = stature / model.top;
    final near = zoom.value;
    if (near > 0) {
      // Move in on the face: 36 cm fill the stage at full zoom.
      final crown = ui.lerpDouble(foot.dy - stature, size.height * .11, near)!;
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
        vertices, BlendMode.modulate, Paint()..shader = model.skin.shader);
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

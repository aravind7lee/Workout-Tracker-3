import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';
import 'athlete_figure.dart';
import 'athlete_stage.dart';

/// A realistic 3D character that turns, zooms and follows the profile.
///
/// The characters are Microsoft Rocketbox avatars (MIT licence) drawn by
/// three.js in assets/athlete3d. Where that page cannot run, and while it
/// loads, the sculpted [AthleteFigure] stands in.
class Athlete3D extends StatefulWidget {
  const Athlete3D({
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
  final int? age;
  final String? heightLabel;

  /// Rests on the face and chest instead of the whole body.
  final bool portrait;

  @override
  State<Athlete3D> createState() => _Athlete3DState();
}

class _Athlete3DState extends State<Athlete3D> {
  AthleteStage? _stage;
  bool _booted = false, _drawn = false, _failed = false, _zoomed = false;

  String get _body => widget.gender == 'female' ? 'female' : 'male';

  Map<String, Object?> get _settings {
    final shape = AthleteShape.of(
      gender: widget.gender,
      heightCm: widget.heightCm,
      weightKg: widget.weightKg,
      bodyFat: widget.bodyFat,
      age: widget.age,
    );
    return {
      'gender': _body,
      'height': widget.heightCm,
      'lean': shape.lean,
      'heavy': shape.heavy,
      'muscular': shape.muscular,
      'grey': shape.grey,
      'rest': widget.portrait ? .45 : 0.0,
    };
  }

  void _send() {
    if (_booted) _stage?.send(_settings);
  }

  void _onMessage(Map<String, Object?> message) {
    if (message['booted'] == true) {
      _booted = true;
      _send();
    }
    if (message.containsKey('error')) {
      debugPrint('Athlete 3D unavailable: ${message['error']}');
      setState(() => _failed = true);
    }
    if (message['ready'] != null && !_drawn) setState(() => _drawn = true);
    if (message['zoom'] case final num zoom) {
      setState(() => _zoomed = zoom > .9);
    }
  }

  @override
  void didUpdateWidget(covariant Athlete3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.portrait != widget.portrait) _zoomed = false;
    _send();
  }

  void _toggleZoom() {
    GrindHaptics.selection();
    _stage?.send({'toggle': true});
  }

  @override
  Widget build(BuildContext context) {
    final fallback = AthleteFigure(
      gender: widget.gender,
      heightCm: widget.heightCm,
      weightKg: widget.weightKg,
      bodyFat: widget.bodyFat,
      age: widget.age,
      heightLabel: widget.heightLabel,
      portrait: widget.portrait,
    );
    if (!athleteStageSupported || _failed) return fallback;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = GrindColors.mutedOf(context);
    final label = widget.heightLabel;
    return Semantics(
      container: true,
      label: '${_body == 'female' ? 'Female' : 'Male'} 3D character. '
          'Drag to turn, pinch to zoom.',
      value: label,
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
          child: Stack(
            fit: StackFit.expand,
            children: [
              athleteStageView(
                onCreated: (stage) => _stage = stage,
                onMessage: _onMessage,
              ),
              // The sculpt holds the place until the character is drawn.
              IgnorePointer(
                ignoring: _drawn,
                child: AnimatedOpacity(
                  opacity: _drawn ? 0 : 1,
                  duration: const Duration(milliseconds: 380),
                  child: _drawn ? const SizedBox.shrink() : fallback,
                ),
              ),
              if (_drawn && label != null && !_zoomed)
                PositionedDirectional(
                  start: 12,
                  top: 12,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: dark ? .35 : .08),
                        borderRadius: BorderRadius.circular(10),
                        border: const BorderDirectional(
                            start:
                                BorderSide(color: GrindColors.red, width: 3)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
                        child: Text(label,
                            style: GrindText.caption(context).copyWith(
                                color: GrindColors.textOf(context),
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ),
              if (_drawn) ...[
                // On the web the page draws this button itself, because
                // the page sits above Flutter for taps.
                if (!kIsWeb)
                  PositionedDirectional(
                    end: 2,
                    top: 2,
                    child: IconButton(
                      tooltip: _zoomed
                          ? 'Show the whole body'
                          : 'Zoom in on the face',
                      onPressed: _toggleZoom,
                      color: muted,
                      icon: Icon(_zoomed
                          ? Icons.zoom_out_map_rounded
                          : Icons.zoom_in_rounded),
                    ),
                  ),
                PositionedDirectional(
                  end: 10,
                  bottom: 10,
                  child: IgnorePointer(
                    child:
                        Icon(Icons.threesixty_rounded, size: 22, color: muted),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

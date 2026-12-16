import 'package:flutter/widgets.dart';

import 'athlete_stage_io.dart'
    if (dart.library.js_interop) 'athlete_stage_web.dart' as impl;

/// Sends settings to the 3D athlete page.
abstract class AthleteStage {
  void send(Map<String, Object?> settings);
}

/// Whether this platform can show the 3D athlete page.
bool get athleteStageSupported => impl.supported;

/// The 3D athlete page from assets/athlete3d, drawn by three.js.
Widget athleteStageView({
  required ValueChanged<AthleteStage> onCreated,
  required ValueChanged<Map<String, Object?>> onMessage,
}) =>
    impl.view(onCreated: onCreated, onMessage: onMessage);

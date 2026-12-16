import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'athlete_stage.dart';

bool get supported => true;

Widget view({
  required ValueChanged<AthleteStage> onCreated,
  required ValueChanged<Map<String, Object?>> onMessage,
}) =>
    _Stage(onCreated: onCreated, onMessage: onMessage);

class _Stage extends StatefulWidget {
  const _Stage({required this.onCreated, required this.onMessage});
  final ValueChanged<AthleteStage> onCreated;
  final ValueChanged<Map<String, Object?>> onMessage;

  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> implements AthleteStage {
  web.HTMLIFrameElement? _frame;
  late final JSFunction _listener = ((web.MessageEvent event) {
    final frame = _frame;
    if (frame == null || event.source != frame.contentWindow) return;
    final data = event.data.dartify();
    if (data is Map && data['athlete3d'] is Map && mounted) {
      widget.onMessage(
          jsonDecode(jsonEncode(data['athlete3d'])) as Map<String, Object?>);
    }
  }).toJS;

  @override
  void initState() {
    super.initState();
    web.window.addEventListener('message', _listener);
    widget.onCreated(this);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _listener);
    super.dispose();
  }

  @override
  void send(Map<String, Object?> settings) {
    _frame?.contentWindow
        ?.postMessage({'athlete3d': settings}.jsify(), '*'.toJS);
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
        tagName: 'iframe',
        onElementCreated: (element) {
          final frame = element as web.HTMLIFrameElement
            ..src =
                '${ui_web.assetManager.getAssetUrl('assets/athlete3d/index.html')}'
                    '?controls=1'
            ..style.border = '0'
            ..style.width = '100%'
            ..style.height = '100%'
            ..style.background = 'transparent';
          frame.setAttribute('allowtransparency', 'true');
          _frame = frame;
        },
      );
}

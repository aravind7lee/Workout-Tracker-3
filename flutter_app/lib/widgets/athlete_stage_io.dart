import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'athlete_stage.dart';

bool get supported =>
    !kIsWeb &&
    (Platform.isAndroid || Platform.isIOS) &&
    WebViewPlatform.instance != null;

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
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(const Color(0x00000000))
    ..addJavaScriptChannel('Athlete', onMessageReceived: (message) {
      final data = jsonDecode(message.message);
      if (mounted && data is Map<String, Object?>) widget.onMessage(data);
    })
    ..loadFlutterAsset('assets/athlete3d/index.html');

  @override
  void initState() {
    super.initState();
    widget.onCreated(this);
  }

  @override
  void send(Map<String, Object?> settings) {
    _controller
        .runJavaScript('window.athlete && athlete.set(${jsonEncode(settings)})')
        .catchError((Object error) => debugPrint('Athlete page: $error'));
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(
        controller: _controller,
        // Every touch on the stage turns or zooms the body.
        gestureRecognizers: {
          Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
        },
      );
}

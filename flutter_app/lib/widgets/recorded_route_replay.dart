import 'package:flutter/material.dart';

import '../data/route_replay.dart';
import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';
import 'cardio_replay_overlay.dart';
import 'cardio_route_map.dart';
import 'visual_viewport.dart';

class RecordedRouteReplay extends StatefulWidget {
  const RecordedRouteReplay({
    super.key,
    required this.session,
    required this.isImperial,
  });

  final CardioSessionRecord session;
  final bool isImperial;

  @override
  State<RecordedRouteReplay> createState() => _RecordedRouteReplayState();
}

class _RecordedRouteReplayState extends State<RecordedRouteReplay>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        VisualViewport<RecordedRouteReplay> {
  late final _replay = RouteReplay(
    widget.session.routePoints,
    sessionMeters: widget.session.distanceKm * 1000,
    sessionMovingSeconds: widget.session.routePoints.lastOrNull?.movingSeconds,
  );
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
    value: 1,
  )..addStatusListener(_statusChanged);
  var _opened = false;
  var _playing = false;
  var _visible = false;
  var _reduced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (!_visible || _reduced) _pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _playing) {
      setState(_pause);
    }
  }

  @override
  void visualViewportChanged() {
    if (!insideVisualViewport && _playing) setState(_pause);
  }

  void _statusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && _playing && mounted) {
      setState(() => _playing = false);
    }
  }

  void _pause() {
    _playing = false;
    _progress.stop();
  }

  void _play({bool restart = false}) {
    GrindHaptics.selection();
    setState(() {
      _opened = true;
      if (restart || _progress.value >= 1) _progress.value = _reduced ? 1 : 0;
      if (!_reduced && _visible) {
        _playing = true;
        _progress.forward();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progress.dispose();
    super.dispose();
  }

  String _clock(double seconds) {
    final total = seconds.round();
    final minutes = total ~/ 60;
    final remainder = '${total % 60}'.padLeft(2, '0');
    return '$minutes:$remainder';
  }

  @override
  Widget build(BuildContext context) {
    final frameDistance = widget.isImperial ? 1609.344 : 1000;
    final unit = widget.isImperial ? 'mi' : 'km';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardioRouteMap(
          points: _replay.points,
          recorded: true,
          height: 220,
          replayOverlay: !_opened
              ? null
              : CardioReplayOverlay(
                  replay: _replay,
                  progress: _progress,
                  showFullRoute: _reduced,
                ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (!_opened)
              FilledButton.icon(
                onPressed: () => _play(restart: true),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Replay'),
              )
            else ...[
              if (!_reduced)
                FilledButton.icon(
                  onPressed: _playing
                      ? () {
                          GrindHaptics.selection();
                          setState(_pause);
                        }
                      : _play,
                  icon: Icon(_playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded),
                  label: Text(_playing ? 'Pause' : 'Play'),
                ),
              OutlinedButton.icon(
                onPressed: _reduced
                    ? () {
                        GrindHaptics.select(_progress.value, 0.0,
                            (value) => _progress.value = value);
                      }
                    : () => _play(restart: true),
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Restart'),
              ),
            ],
          ],
        ),
        if (_opened) ...[
          if (_replay.hasPace)
            Semantics(
              container: true,
              label: 'Pace compared with the session average',
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  for (final band in RoutePaceBand.values)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          switch (band) {
                            RoutePaceBand.faster => Icons.arrow_upward_rounded,
                            RoutePaceBand.average => Icons.remove_rounded,
                            RoutePaceBand.slower =>
                              Icons.arrow_downward_rounded,
                          },
                          size: 16,
                          color: routePaceColor(context, band),
                        ),
                        const SizedBox(width: 4),
                        Text(band.label, style: GrindText.caption(context)),
                      ],
                    ),
                ],
              ),
            )
          else
            Text('Pace unavailable for this recording.',
                style: GrindText.caption(context)),
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, _) {
                final frame = _replay.frame(_progress.value);
                final pace = frame.secondsPerMeter;
                final moving = frame.movingSeconds;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Slider(
                      value: _progress.value,
                      semanticFormatterCallback: (value) =>
                          'Route progress, ${(value * 100).round()} percent',
                      onChangeStart: (_) {
                        if (_playing) setState(_pause);
                      },
                      onChanged: (value) => _progress.value = value,
                    ),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        _metric(context, 'Distance',
                            '${(frame.meters / frameDistance).toStringAsFixed(2)} $unit'),
                        _metric(context, 'Moving time',
                            moving == null ? 'Unavailable' : _clock(moving)),
                        _metric(
                            context,
                            'Current pace',
                            pace == null
                                ? 'Unavailable'
                                : '${_clock(pace * frameDistance)} /$unit'),
                        if (frame.band case final band?)
                          _metric(context, 'Pace band', band.label),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _metric(BuildContext context, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GrindText.caption(context)),
          Text(value, style: GrindText.mono(context)),
        ],
      );
}

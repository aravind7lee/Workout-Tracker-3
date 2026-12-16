import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../models/pr_capsule.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/grindx_widgets.dart';
import '../widgets/workout_motion_visibility.dart';

class PrCapsulesScreen extends StatefulWidget {
  const PrCapsulesScreen({super.key});

  @override
  State<PrCapsulesScreen> createState() => _PrCapsulesScreenState();
}

mixin _CapsulePlayback<T extends StatefulWidget> on State<T> {
  late final _state = context.read<AppState>();
  AudioPlayer? _player;
  String? _playing;
  File? _playbackFile;
  bool _workingPlayback = false;

  void _message(String text);

  Future<void> _removePlaybackFile() async {
    final file = _playbackFile;
    _playbackFile = null;
    if (file != null && await file.exists()) await file.delete();
  }

  Future<void> _play(PrCapsule capsule) async {
    if (_workingPlayback) return;
    _workingPlayback = true;
    try {
      final wasPlaying = _playing == capsule.id;
      await _player?.stop();
      await _removePlaybackFile();
      if (!mounted) return;
      if (_playing != null) setState(() => _playing = null);
      if (wasPlaying) return;
      final audio = await _state.prCapsuleAudio(capsule.id);
      if (!mounted) return;
      if (audio == null) {
        _message('The note is unavailable on this device.');
        return;
      }
      final directory = await getTemporaryDirectory();
      if (!mounted) return;
      final file = File('${directory.path}/grindx-play-${capsule.id}.m4a');
      _playbackFile = file;
      await file.writeAsBytes(audio, flush: true);
      if (!mounted) {
        if (await file.exists()) await file.delete();
        return;
      }
      final player = _player ??= _makePlayer();
      await player.play(DeviceFileSource(file.path, mimeType: 'audio/mp4'));
      if (mounted) setState(() => _playing = capsule.id);
    } catch (_) {
      await _removePlaybackFile();
      if (mounted) _message('The voice note could not be played.');
    } finally {
      _workingPlayback = false;
    }
  }

  AudioPlayer _makePlayer() {
    final player = AudioPlayer();
    player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = null);
      unawaited(_removePlaybackFile());
    });
    return player;
  }

  @override
  void dispose() {
    final player = _player;
    if (player != null) {
      unawaited(player.dispose().whenComplete(_removePlaybackFile));
    }
    super.dispose();
  }
}

class _PrCapsulesScreenState extends State<PrCapsulesScreen>
    with _CapsulePlayback<PrCapsulesScreen> {
  late var _capsules = _state.prCapsules();

  void _reload() => setState(() => _capsules = _state.prCapsules());

  @override
  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(GrindMessage(content: Text(text)));

  Future<void> _record(bool imperial) async {
    final saved = await showGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NewCapsule(state: _state, imperial: imperial),
    );
    if (mounted && saved == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final imperial = context.watch<AppState>().settings.units == 'imperial';
    return Scaffold(
      appBar: AppBar(title: const Text('PR Time Capsule')),
      body: GrindPageContainer(
        child: FutureBuilder<List<PrCapsule>>(
          future: _capsules,
          builder: (context, snapshot) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                  'Record a note for a lift you’re working toward. It unlocks when you reach the target in a saved working set.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.mic_none_rounded),
                onPressed: kIsWeb ? null : () => _record(imperial),
                label: const Text('Record a capsule'),
              ),
              if (kIsWeb)
                const Text('Recording is available in the mobile app.'),
              if (snapshot.connectionState != ConnectionState.done)
                const GrindSkeletonState(
                    label: 'Loading capsules',
                    layout: GrindSkeletonLayout.routine)
              else if (snapshot.hasError)
                GrindErrorState(
                    message: 'Capsules couldn’t be loaded.', onRetry: _reload)
              else if (snapshot.data?.isEmpty ?? true)
                GrindEmptyState(
                  compact: true,
                  icon: Icons.hourglass_empty_rounded,
                  title: 'No time capsules yet',
                  subtitle:
                      'Leave a voice note for a lift you are chasing. It opens when you hit it.',
                  actionLabel: kIsWeb ? null : 'Record your first capsule',
                  onAction: kIsWeb ? null : () => _record(imperial),
                )
              else
                for (final capsule in snapshot.data!)
                  ListTile(
                    leading: Icon(capsule.unlocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded),
                    title: Text(capsule.exercise),
                    subtitle: Text(
                        '${(capsule.targetKg * (imperial ? 2.20462 : 1)).toStringAsFixed(1)} ${imperial ? 'lb' : 'kg'} · ${capsule.unlocked ? 'Unlocked' : 'Locked'}'),
                    onTap: capsule.unlocked ? () => _play(capsule) : null,
                    trailing: Wrap(
                      children: [
                        if (capsule.unlocked)
                          IconButton(
                            tooltip: _playing == capsule.id
                                ? 'Stop note'
                                : 'Play note',
                            onPressed: () => _play(capsule),
                            icon: Icon(_playing == capsule.id
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded),
                          ),
                        IconButton(
                          tooltip: 'Delete capsule',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            final remove = await showDialog<bool>(
                              context: context,
                              builder: (context) => GlassAlert(
                                title: const Text('Delete this capsule?'),
                                content: const Text(
                                    'The stored voice note will be erased.'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Cancel')),
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Delete')),
                                ],
                              ),
                            );
                            if (remove != true || !mounted) return;
                            try {
                              if (_playing == capsule.id) {
                                await _player?.stop();
                                await _removePlaybackFile();
                                _playing = null;
                              }
                              await _state.deletePrCapsule(capsule.id);
                              if (mounted) _reload();
                            } catch (_) {
                              if (mounted) {
                                _message('Could not delete the capsule.');
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showCapsuleUnlocks(
    BuildContext context, AppState state, List<PrCapsule> capsules) async {
  for (final capsule in capsules) {
    if (!context.mounted) return;
    final show = await state.revealPrCapsule(capsule.id);
    if (!context.mounted) return;
    if (!show) continue;
    final route = RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: Colors.black54,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      transitionBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (_, __, ___) =>
          SafeArea(child: _CapsuleUnlockDialog(capsule: capsule)),
    );
    await Navigator.of(context, rootNavigator: true).push(route);
    await route.completed;
  }
}

class _CapsuleUnlockDialog extends StatefulWidget {
  const _CapsuleUnlockDialog({required this.capsule});
  final PrCapsule capsule;

  @override
  State<_CapsuleUnlockDialog> createState() => _CapsuleUnlockDialogState();
}

class _CapsuleUnlockDialogState extends State<_CapsuleUnlockDialog>
    with
        _CapsulePlayback<_CapsuleUnlockDialog>,
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        WorkoutMotionVisibility<_CapsuleUnlockDialog> {
  late final _opening = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) setState(() {});
    });
  String? _error;
  @override
  void didChangeDependencies() {
    if (MediaQuery.disableAnimationsOf(context)) _opening.value = 1;
    super.didChangeDependencies();
  }

  @override
  void workoutMotionVisibilityChanged() {
    if (!workoutMotionVisible) {
      _opening.stop();
    } else if (!_opening.isCompleted && !_opening.isAnimating) {
      _opening.forward();
    }
  }

  @override
  void _message(String text) => setState(() => _error = text);

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final capsule = widget.capsule;
    final imperial = _state.settings.units == 'imperial';
    final weight = (capsule.targetKg * (imperial ? 2.20462 : 1))
        .toStringAsFixed(1)
        .replaceFirst(RegExp(r'\.0$'), '');
    return GlassAlert(
      title: const Text('Time capsule unlocked'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 144,
            width: 216,
            child: AnimatedBuilder(
              animation: _opening,
              builder: (_, __) => CustomPaint(
                key: const ValueKey('vault-opening'),
                painter: _VaultOpening(_opening.value),
              ),
            ),
          ),
          Text(capsule.exercise,
              textAlign: TextAlign.center,
              style: GrindText.sectionTitle(context)),
          Text('$weight ${imperial ? 'lb' : 'kg'} target reached'),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
        ],
      ),
      actions: [
        if (!_opening.isCompleted)
          TextButton(
              onPressed: () => _opening.value = 1,
              child: const Text('Skip animation')),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later')),
        FilledButton.icon(
          onPressed: () {
            if (!_opening.isCompleted) _opening.value = 1;
            _play(capsule);
          },
          icon: Icon(
              _playing == null ? Icons.play_arrow_rounded : Icons.stop_rounded),
          label: Text(_playing == null ? 'Play note' : 'Stop note'),
        ),
      ],
    );
  }
}

class _VaultOpening extends CustomPainter {
  const _VaultOpening(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * .5, size.height * .50);
    final scale = size.shortestSide / 144;
    canvas.scale(scale);
    final swing = const Interval(.28, .93, curve: Curves.easeInOutCubic)
        .transform(progress);
    final wheel = const Interval(0, .43, curve: Curves.easeInOutCubic)
        .transform(progress);
    final spill =
        const Interval(.34, .95, curve: Curves.easeOut).transform(progress);
    final frame = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-54, -61, 108, 122), const Radius.circular(17));
    canvas.drawRRect(frame, Paint()..color = const Color(0xff232120));
    canvas.drawRRect(
        frame.deflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xff9d938e));
    const chamber = Rect.fromLTWH(-43, -48, 86, 96);
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        Color.lerp(const Color(0xff281611), const Color(0xffffb88b), spill)!,
        const Color(0xff371914),
      ]).createShader(chamber);
    canvas.drawRRect(
        RRect.fromRectAndRadius(chamber, const Radius.circular(9)), glow);
    if (spill > 0) {
      final beam = Path()
        ..moveTo(-21, -36)
        ..lineTo(101, -58)
        ..lineTo(101, 64)
        ..lineTo(-18, 36)
        ..close();
      canvas.drawPath(
          beam,
          Paint()
            ..shader = LinearGradient(colors: [
              const Color(0xffff9c6d).withValues(alpha: .70 * spill),
              Colors.transparent,
            ]).createShader(const Rect.fromLTWH(-25, -55, 126, 115)));
    }
    canvas.save();
    canvas.translate(-44, 0);
    canvas.scale(1 - 1.19 * swing, 1 - .08 * swing);
    const door = Rect.fromLTWH(0, -50, 88, 100);
    canvas.drawRRect(
        RRect.fromRectAndRadius(door, const Radius.circular(10)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff77716e), Color(0xff373433), Color(0xff262221)],
          ).createShader(door));
    canvas.translate(44, 0);
    canvas.rotate(wheel * 2.5);
    final spoke = Paint()
      ..color = const Color(0xffd0c6bd)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < 3; index++) {
      canvas.drawLine(const Offset(-16, 0), const Offset(16, 0), spoke);
      canvas.rotate(1.0472);
    }
    spoke.style = PaintingStyle.stroke;
    canvas.drawCircle(Offset.zero, 18, spoke);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_VaultOpening oldDelegate) =>
      progress != oldDelegate.progress;
}

class _NewCapsule extends StatefulWidget {
  const _NewCapsule({required this.state, required this.imperial});

  final AppState state;
  final bool imperial;

  @override
  State<_NewCapsule> createState() => _NewCapsuleState();
}

class _NewCapsuleState extends State<_NewCapsule> {
  final _recorder = AudioRecorder();
  final _target = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _exercise, _error, _path;
  bool _recording = false, _busy = false, _recorded = false;
  Timer? _limit;

  Future<void> _toggleRecording() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_recording) {
        _limit?.cancel();
        final output = await _recorder.stop();
        _recorded = output != null;
        _recording = false;
      } else {
        if (!await _recorder.hasPermission()) {
          if (mounted) {
            _error = 'Allow microphone access in Settings to record a note.';
          }
          return;
        }
        await _removeTemporaryFile();
        _recorded = false;
        final directory = await getTemporaryDirectory();
        if (!mounted) return;
        _path =
            '${directory.path}/grindx-capsule-${DateTime.now().microsecondsSinceEpoch}.m4a';
        await _recorder.start(
            const RecordConfig(
                encoder: AudioEncoder.aacLc,
                bitRate: 48000,
                sampleRate: 22050,
                numChannels: 1),
            path: _path!);
        if (!mounted) return;
        _recording = true;
        _limit = Timer(const Duration(seconds: 45), _toggleRecording);
      }
    } catch (_) {
      _error = 'Could not record this voice note.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeTemporaryFile() async {
    final path = _path;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || !_recorded || _path == null) return;
    setState(() => _busy = true);
    try {
      final weight = double.parse(_target.text.trim().replaceAll(',', '.'));
      final audio = await File(_path!).readAsBytes();
      if (audio.isEmpty || audio.length > 1000000) {
        throw const FormatException('Invalid audio size');
      }
      await widget.state.addPrCapsule(
        PrCapsule(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            exercise: _exercise!,
            targetKg: weight / (widget.imperial ? 2.20462 : 1)),
        audio,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not save the capsule. Try recording again.';
        });
      }
    }
  }

  @override
  void dispose() {
    _limit?.cancel();
    _target.dispose();
    unawaited(_recorder.dispose().whenComplete(_removeTemporaryFile));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.state.exercises.map((e) => e.name).toSet().toList()
      ..sort();
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('New time capsule',
                    style: GrindText.sectionTitle(context)),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _exercise,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Exercise'),
                  items: [
                    for (final name in names)
                      DropdownMenuItem(
                          value: name,
                          child: Text(name, overflow: TextOverflow.ellipsis))
                  ],
                  onChanged: (name) => _exercise = name,
                  validator: (name) =>
                      name == null ? 'Choose an exercise' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _target,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText:
                          'Target weight (${widget.imperial ? 'lb' : 'kg'})'),
                  validator: (text) {
                    final weight = double.tryParse(
                        text?.trim().replaceAll(',', '.') ?? '');
                    return weight == null || !weight.isFinite || weight <= 0
                        ? 'Enter a positive weight'
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _toggleRecording,
                  icon: Icon(
                      _recording ? Icons.stop_rounded : Icons.mic_none_rounded),
                  label: Text(_recording
                      ? 'Stop recording'
                      : _recorded
                          ? 'Record again'
                          : 'Record up to 45 seconds'),
                ),
                if (_error != null)
                  Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 8),
                FilledButton(
                    onPressed: _busy || _recording || !_recorded ? null : _save,
                    child: const Text('Lock capsule')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

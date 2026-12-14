import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../services/grind_haptics.dart';
import '../services/gym_arrival.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class GymArrivalSettings extends StatefulWidget {
  const GymArrivalSettings({super.key});

  @override
  State<GymArrivalSettings> createState() => _GymArrivalSettingsState();
}

class _GymArrivalSettingsState extends State<GymArrivalSettings> {
  late final _state = context.read<AppState>();
  late final _owner = _state.currentUser?.id ?? 'device';
  late final _gym = GymArrival(_owner);
  bool _enabled = false;
  bool _hasGym = false;
  bool _busy = true;
  GymLocationProblem? _problem;

  bool get _canApply =>
      mounted && (_state.currentUser?.id ?? 'device') == _owner;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final enabled = await _gym.enabled();
      final gym = await _gym.savedPoint();
      if (!_canApply) return;
      setState(() {
        _enabled = enabled;
        _hasGym = gym != null;
      });
    } catch (_) {
      if (_canApply) setState(() => _problem = GymLocationProblem.unavailable);
    } finally {
      if (_canApply) setState(() => _busy = false);
    }
  }

  Future<void> _change(Future<void> Function() operation) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await operation();
    } on GymLocationProblem catch (problem) {
      if (_canApply) setState(() => _problem = problem);
    } catch (_) {
      if (_canApply) setState(() => _problem = GymLocationProblem.unavailable);
    } finally {
      if (_canApply) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(bool enabled) => _change(() async {
        if (enabled == _enabled) return;
        if (enabled) {
          final problem = await _gym.access(request: true);
          if (problem != null) throw problem;
        }
        if (!_canApply) return;
        await _gym.setEnabled(enabled);
        if (_canApply) {
          unawaited(GrindHaptics.selection());
          setState(() => _enabled = enabled);
        }
      });

  Future<void> _save() => _change(() async {
        final point = await _gym.currentPoint();
        if (!_canApply) return;
        await _gym.savePoint(point);
        if (!_canApply) return;
        setState(() => _hasGym = true);
        unawaited(GrindHaptics.light());
      });

  Future<void> _remove() => _change(() async {
        await _gym.removePoint();
        if (_canApply) setState(() => _hasGym = false);
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gym Arrival')),
        body: GrindPageContainer(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              GrindLayout.gutter(context),
              12,
              GrindLayout.gutter(context),
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              GrindSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Gym Arrival'),
                      subtitle: const Text(
                        'Offer today’s workout when you open GRIND-X near your gym.',
                      ),
                      value: _enabled,
                      onChanged: _busy ? null : _toggle,
                    ),
                    if (_problem case final problem?) ...[
                      const SizedBox(height: 6),
                      Semantics(liveRegion: true, child: Text(problem.message)),
                      if (problem == GymLocationProblem.blocked)
                        TextButton(
                          onPressed: Geolocator.openAppSettings,
                          child: const Text('Open system settings'),
                        ),
                      if (problem == GymLocationProblem.disabled)
                        TextButton(
                          onPressed: Geolocator.openLocationSettings,
                          child: const Text('Open location settings'),
                        ),
                    ],
                    const SizedBox(height: 12),
                    if (_hasGym)
                      const Text('Gym location saved on this device.'),
                    FilledButton.icon(
                      onPressed: _enabled && !_busy ? _save : null,
                      icon: const Icon(Icons.my_location),
                      label: Text(_hasGym
                          ? 'Update gym location'
                          : 'Use my current location as my gym'),
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48)),
                    ),
                    if (_hasGym)
                      TextButton(
                        onPressed: _busy ? null : _remove,
                        style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48)),
                        child: const Text('Remove gym location'),
                      ),
                    if (_busy)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Semantics(
                          liveRegion: true,
                          child: const Text('Checking gym settings…'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

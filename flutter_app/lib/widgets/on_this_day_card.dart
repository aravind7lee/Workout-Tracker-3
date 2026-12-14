import 'glass.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../data/on_this_day.dart';
import '../data/weight_format.dart';
import '../screens/library_screen.dart';
import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'grind_card_transition.dart';
import 'grindx_widgets.dart';

class OnThisDayCard extends StatefulWidget {
  const OnThisDayCard({super.key, required this.state});

  final AppState state;

  @override
  State<OnThisDayCard> createState() => _OnThisDayCardState();
}

class _OnThisDayCardState extends State<OnThisDayCard>
    with WidgetsBindingObserver {
  static const _key = 'onThisDayDismissed';
  Timer? _midnight;
  bool _loaded = false;
  String? _dismissed;
  bool _saving = false;
  DateTime _now = DateTime.now();

  String get _today => '${_now.year}-${_now.month}-${_now.day}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
    unawaited(_load());
  }

  void _schedule() {
    _midnight?.cancel();
    final now = DateTime.now();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        setState(() => _now = DateTime.now());
        _schedule();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _now = DateTime.now());
      _schedule();
    }
  }

  Future<void> _load() async {
    try {
      final value = (await widget.state.loadFeatureData())[_key];
      if (!mounted) return;
      setState(() {
        _dismissed = value is String ? value : null;
        _loaded = true;
      });
    } catch (_) {
      // Avoid redisplaying a card whose stored dismissal could not be read.
    }
  }

  Future<void> _dismiss() async {
    if (_saving) return;
    setState(() => _saving = true);
    GrindHaptics.selection();
    final day = _today;
    try {
      await widget.state.updateFeatureData(_key, (_) => day);
      if (mounted) setState(() => _dismissed = day);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          GrindMessage(
              content: const Text('Could not dismiss this comparison.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _dismissed == _today) return const SizedBox.shrink();
    final comparison =
        onThisDay(widget.state.workouts, widget.state.exercises, _now);
    if (comparison == null) return const SizedBox.shrink();
    final imperial = widget.state.settings.units == 'imperial';
    String format(HistoricalLift lift) {
      final weight = formatWorkoutWeight(
        lift.set.weight * (imperial ? 2.20462 : 1),
      );
      return '$weight ${imperial ? 'lb' : 'kg'} × ${lift.set.reps}';
    }

    final dates = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GrindCardTransition<void>(
        destination: (_) => ExerciseDetailScreen(exercise: comparison.exercise),
        card: (context, open) => GrindSurfaceCard(
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text('On this day',
                          style: GrindText.sectionTitle(context))),
                  IconButton(
                    tooltip: 'Dismiss comparison for today',
                    onPressed: _saving ? null : _dismiss,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(comparison.exercise.name,
                  style: GrindText.sectionTitle(context)),
              const SizedBox(height: 6),
              Text(
                  '${dates.formatShortMonthDay(comparison.then.date)} · ${format(comparison.then)}'),
              Text(
                  '${dates.formatShortMonthDay(comparison.now.date)} · ${format(comparison.now)}'),
              if (comparison.gain > 0) ...[
                const SizedBox(height: 6),
                Text('Your recent best improved.',
                    style: GrindText.caption(context)),
              ],
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: open,
                  child: const Text('View exercise'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

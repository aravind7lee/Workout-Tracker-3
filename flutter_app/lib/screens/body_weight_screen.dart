import 'activity_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/grind_photo.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class BodyWeightScreen extends StatefulWidget {
  const BodyWeightScreen({super.key});

  @override
  State<BodyWeightScreen> createState() => _BodyWeightScreenState();
}

class _BodyWeightScreenState extends State<BodyWeightScreen> {
  final _form = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _bodyFat = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  double get _factor =>
      context.read<AppState>().settings.units == 'imperial' ? 2.20462 : 1;

  @override
  void initState() {
    super.initState();
    final entries = context.read<AppState>().bodyMetrics;
    BodyMetricRecord? latest;
    for (final entry in entries) {
      if (latest == null || entry.date.isAfter(latest.date)) latest = entry;
    }
    if (latest != null && latest.weight.isFinite && latest.weight > 0) {
      _weight.text = (latest.weight * _factor).toStringAsFixed(1);
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _bodyFat.dispose();
    _notes.dispose();
    super.dispose();
  }

  double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final now = DateTime.now();
    try {
      await context.read<AppState>().logBodyMetric(BodyMetricRecord(
            localId: 'bm-${now.microsecondsSinceEpoch}',
            weight: _parse(_weight.text)! / _factor,
            bodyFatPercentage: _parse(_bodyFat.text),
            notes: _notes.text.trim(),
            date: now,
          ));
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save your weight. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final factor = _factor;
    final unit = factor == 1 ? 'kg' : 'lb';
    final min = (20 * factor * 10).ceil() / 10;
    final max = (350 * factor * 10).floor() / 10;
    final parsed = _parse(_weight.text);
    final selected = parsed != null && parsed.isFinite ? parsed : null;
    final value = (selected ?? min).clamp(min, max).toDouble();
    return Scaffold(
      appBar: AppBar(title: const Text('Log body weight'), actions: [
        if (context.watch<AppState>().bodyMetrics.fold<BodyMetricRecord?>(
                null,
                (newest, m) =>
                    newest == null || m.date.isAfter(newest.date) ? m : newest)
            case final latest?)
          SendToUsersButton(
            summary:
                'Body weight · ${MaterialLocalizations.of(context).formatMediumDate(latest.date.toLocal())}\n'
                '${(latest.weight * factor).toStringAsFixed(1)} $unit'
                '${latest.bodyFatPercentage == null ? '' : ' · ${latest.bodyFatPercentage}% body fat'}',
          ),
        const HistoryCalendarButton(area: HistoryArea.body),
      ]),
      body: GrindPageContainer(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              const GrindDataNotice(),
              GrindPhotoBanner(
                photo: context.read<AppState>().currentUser?.gender == 'female'
                    ? GrindPhoto.mirror
                    : GrindPhoto.silhouette,
                title: 'Body weight',
              ),
              const SizedBox(height: 14),
              GrindSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        selected == null
                            ? 'Set your weight'
                            : '${selected.toStringAsFixed(1)} $unit',
                        style: GrindText.pageTitle(context)),
                    const SizedBox(height: 12),
                    Semantics(
                      label: 'Weight ruler',
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackShape: const _RulerTrack(),
                          inactiveTrackColor: GrindColors.mutedOf(context),
                          tickMarkShape: SliderTickMarkShape.noTickMark,
                          thumbColor: GrindColors.red,
                          overlayColor: GrindColors.red.withValues(alpha: .1),
                        ),
                        child: Slider(
                          min: min,
                          max: max,
                          divisions: ((max - min) * 10).round(),
                          value: value,
                          semanticFormatterCallback: (v) =>
                              '${v.toStringAsFixed(1)} $unit',
                          onChanged: _saving
                              ? null
                              : (v) {
                                  setState(() =>
                                      _weight.text = v.toStringAsFixed(1));
                                },
                        ),
                      ),
                    ),
                    TextFormField(
                      controller: _weight,
                      enabled: !_saving,
                      decoration: InputDecoration(labelText: 'Weight ($unit)'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (text) {
                        final weight = _parse(text ?? '');
                        if (weight == null ||
                            !weight.isFinite ||
                            weight < min ||
                            weight > max) {
                          return 'Enter ${min.toStringAsFixed(1)}–${max.toStringAsFixed(1)} $unit.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _bodyFat,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Body fat % (optional)',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (text) {
                  if (text == null || text.trim().isEmpty) return null;
                  final value = _parse(text);
                  if (value == null ||
                      !value.isFinite ||
                      value < 2 ||
                      value > 70) {
                    return 'Enter 2–70%.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                enabled: !_saving,
                decoration:
                    const InputDecoration(labelText: 'Notes (optional)'),
                maxLines: 2,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                GrindErrorState(message: _error!),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                child: Text(_saving ? 'Saving…' : 'Save weight'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RulerTrack extends RoundedRectSliderTrackShape {
  const _RulerTrack();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    required TextDirection textDirection,
    double additionalActiveTrackHeight = 2,
  }) {
    final rect = getPreferredRect(
        parentBox: parentBox,
        offset: offset,
        sliderTheme: sliderTheme,
        isEnabled: isEnabled,
        isDiscrete: isDiscrete);
    final paint = Paint()
      ..color = sliderTheme.inactiveTrackColor ?? Colors.grey
      ..strokeWidth = 1.5;
    for (var tick = 0; tick <= 40; tick++) {
      final x = rect.left + rect.width * tick / 40;
      final length = tick % 5 == 0 ? 20.0 : 10.0;
      context.canvas.drawLine(Offset(x, rect.center.dy - length / 2),
          Offset(x, rect.center.dy + length / 2), paint);
    }
  }
}

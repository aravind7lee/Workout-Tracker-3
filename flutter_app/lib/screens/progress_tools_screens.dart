import 'activity_history_screen.dart';
import 'workout_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/grind_photo.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

const _kgToLb = 2.20462;

String _fmt(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// Epley estimate; a single rep is the weight itself.
double estimateOneRepMax(double weight, int reps) =>
    reps <= 1 ? weight : weight * (1 + reps / 30);

class OneRepMaxScreen extends StatefulWidget {
  const OneRepMaxScreen({super.key});

  @override
  State<OneRepMaxScreen> createState() => _OneRepMaxScreenState();
}

class _OneRepMaxScreenState extends State<OneRepMaxScreen> {
  final _weight = TextEditingController(text: '80');
  final _reps = TextEditingController(text: '8');

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imperial = context.watch<AppState>().settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    final w = double.tryParse(_weight.text) ?? 0;
    final r = (int.tryParse(_reps.text) ?? 0).clamp(0, 30);
    final oneRm = w > 0 && r > 0 ? estimateOneRepMax(w, r) : 0.0;
    final text = GrindColors.textOf(context);
    final muted = GrindColors.mutedOf(context);

    Widget field(String label, TextEditingController c, String suffix) {
      return Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label, suffixText: suffix),
        ),
      );
    }

    return Scaffold(
      backgroundColor: GrindColors.bgOf(context),
      appBar: AppBar(title: const Text('1RM calculator')),
      body: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              GrindLayout.gutter(context), 8, GrindLayout.gutter(context), 28),
          children: [
            Row(children: [
              field('Weight lifted', _weight, unit),
              const SizedBox(width: 12),
              field('Reps', _reps, 'reps'),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: GrindColors.darkCard,
                borderRadius: BorderRadius.circular(GrindRadii.panel),
              ),
              child: Semantics(
                label: 'Estimated one rep max ${_fmt(oneRm)} $unit',
                child: Column(children: [
                  Text('ESTIMATED 1RM',
                      style: GrindText.mono(context,
                          size: 11, color: GrindColors.darkMuted)),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(oneRm > 0 ? _fmt(oneRm) : '—',
                            style: GrindText.heroDisplay(context,
                                color: GrindColors.darkText)),
                        const SizedBox(width: 6),
                        Text(unit,
                            style: GrindText.mono(context,
                                color: GrindColors.darkMuted)),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            Text('TRAINING PERCENTAGES',
                style: GrindText.mono(context, size: 11, color: muted)),
            const SizedBox(height: 8),
            for (final pct in const [100, 95, 90, 85, 80, 75, 70, 65, 60])
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: GrindColors.cardOf(context),
                  borderRadius: BorderRadius.circular(GrindRadii.md),
                ),
                child: Row(children: [
                  Text('$pct%',
                      style: GrindText.mono(context,
                          size: 13, color: text, weight: FontWeight.w800)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        oneRm > 0 ? '${_fmt(oneRm * pct / 100)} $unit' : '—',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GrindText.metric(context, size: 16)),
                  ),
                ]),
              ),
            const SizedBox(height: 6),
            Text('Epley formula. Estimates are most accurate under 10 reps.',
                style: GrindText.caption(context, color: muted)),
          ],
        ),
      ),
    );
  }
}

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final imperial = state.settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    final prs = state.personalRecords.values.toList()
      ..sort((a, b) => b.achievedAt.compareTo(a.achievedAt));
    return Scaffold(
      backgroundColor: GrindColors.bgOf(context),
      appBar: AppBar(
          title: const Text('Records'),
          actions: const [HistoryCalendarButton(area: HistoryArea.records)]),
      body: GrindPageContainer(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: GrindDataNotice(),
            ),
            Expanded(
              child: prs.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (state.isOnline && state.isSyncing)
                          const GrindSkeletonState(
                              label: 'Loading records',
                              layout: GrindSkeletonLayout.records)
                        else
                          GrindEmptyState(
                            icon: Icons.emoji_events_outlined,
                            photo: GrindPhoto.ember,
                            title: 'No records yet',
                            subtitle:
                                'Log a weighted set to see your best lifts.',
                            actionLabel: 'Start a workout',
                            onAction: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const WorkoutSessionScreen())),
                          ),
                      ],
                    )
                  : GridView.builder(
                      padding: EdgeInsets.fromLTRB(GrindLayout.gutter(context),
                          8, GrindLayout.gutter(context), 28),
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent:
                            MediaQuery.textScalerOf(context).scale(220),
                        mainAxisExtent:
                            MediaQuery.textScalerOf(context).scale(150),
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                      ),
                      itemCount: prs.length,
                      itemBuilder: (context, i) => _RecordTile(
                          record: prs[i], imperial: imperial, unit: unit),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile(
      {required this.record, required this.imperial, required this.unit});

  final PersonalRecord record;
  final bool imperial;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    final w = imperial ? record.maxWeight * _kgToLb : record.maxWeight;
    final d = record.achievedAt;
    return Semantics(
      label:
          '${record.exerciseName}, ${_fmt(w)} $unit for ${record.maxReps} reps',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: GrindColors.cardOf(context),
          borderRadius: BorderRadius.circular(GrindRadii.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.emoji_events_rounded,
                  size: 16, color: GrindColors.red),
              const SizedBox(width: 6),
              Expanded(
                child: Text('PR',
                    style: GrindText.mono(context,
                        size: 10.5, color: GrindColors.redTextOf(context))),
              ),
            ]),
            const SizedBox(height: 6),
            Text(record.exerciseName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GrindText.body(context)
                    .copyWith(fontWeight: FontWeight.w800)),
            const Spacer(),
            Text.rich(TextSpan(
              text: _fmt(w),
              style: GrindText.metric(context, size: 26),
              children: [
                TextSpan(
                    text: ' $unit',
                    style: GrindText.mono(context, size: 10, color: muted)),
              ],
            )),
            Text('× ${record.maxReps}  |  ${d.day}/${d.month}/${d.year % 100}',
                style: GrindText.mono(context, size: 10, color: muted)),
          ],
        ),
      ),
    );
  }
}

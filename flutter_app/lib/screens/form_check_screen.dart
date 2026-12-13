import '../widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

/// ROOK-style "Form check": photo header, a recent-sessions load chart built
/// from the athlete's own logs, then numbered coach cues and common mistakes.
class FormCheckScreen extends StatelessWidget {
  const FormCheckScreen({super.key, required this.exercise, this.setLabel});

  final ExerciseItem exercise;

  /// Optional context such as "SET 2 OF 4" when opened mid-workout.
  final String? setLabel;

  Future<void> _openVideo(BuildContext context) async {
    final ex = exercise;
    final raw = ex.videoUrl.trim();
    final uri = raw.isEmpty
        ? Uri.https('www.youtube.com', '/results',
            {'search_query': '${ex.name} proper form'})
        : Uri.tryParse(raw);
    var ok = false;
    if (uri != null) {
      try {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        ok = false;
      }
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        GrindMessage(
            content: Text('Unable to open video — search "${ex.name} form"')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ex = exercise;
    final imperial = state.settings.units == 'imperial';
    final unit = imperial ? 'lb' : 'kg';
    final history = state.exerciseHistoryFor(ex.name);
    final recent = history.length > 8
        ? history.sublist(history.length - 8)
        : List.of(history);
    final pr = state.personalRecords[ex.name];
    final muted = GrindColors.mutedOf(context);
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: GrindColors.bgOf(context),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 300 + topPad,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/strength-equipment.jpg',
                    cacheWidth: 1000,
                    gaplessPlayback: true,
                    fit: BoxFit.cover,
                    color: Colors.black.withValues(alpha: 0.45),
                    colorBlendMode: BlendMode.darken,
                    errorBuilder: (_, __, ___) =>
                        const ColoredBox(color: Colors.black),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x66000000), Color(0xCC000000)],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, topPad + 8, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Back',
                              onPressed: () => Navigator.of(context).maybePop(),
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.16),
                              ),
                              icon: const Icon(Icons.arrow_back_rounded,
                                  color: Colors.white, size: 20),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Watch form video',
                              onPressed: () => _openVideo(context),
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.16),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded,
                                  color: Colors.white, size: 22),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                  color: GrindColors.red,
                                  shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                [
                                  'QUICK PEEK',
                                  if (setLabel != null) setLabel!,
                                  ex.name.toUpperCase(),
                                ].join('  |  '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GrindText.mono(context,
                                    size: 10.5,
                                    color: const Color(0xD9FFFFFF)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('Form check',
                            style: GrindText.heroDisplay(context,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -18),
              child: Container(
                decoration: BoxDecoration(
                  color: GrindColors.bgOf(context),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _LoadTrendCard(
                          points: recent,
                          imperial: imperial,
                          unit: unit,
                          prWeight: pr == null
                              ? null
                              : (imperial
                                  ? pr.maxWeight * 2.20462
                                  : pr.maxWeight),
                        ),
                        const SizedBox(height: 20),
                        Text('Coach cues',
                            style: GrindText.sectionTitle(context)),
                        const SizedBox(height: 10),
                        if (ex.formTips.isEmpty)
                          Text(
                            'Brace before each rep, control the lowering phase and keep the bar path consistent.',
                            style: GrindText.body(context, color: muted),
                          )
                        else
                          for (var i = 0; i < ex.formTips.length; i++)
                            _CueRow(index: i + 1, text: ex.formTips[i]),
                        if (ex.commonMistakes.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text('Watch out for',
                              style: GrindText.sectionTitle(context)),
                          const SizedBox(height: 10),
                          for (final m in ex.commonMistakes)
                            _CueRow(text: m, warning: true),
                        ],
                        if (ex.breathingTip.trim().isNotEmpty ||
                            ex.restPeriodTip.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          GrindSurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (ex.breathingTip.trim().isNotEmpty) ...[
                                  Text('BREATHING',
                                      style: GrindText.mono(context,
                                          size: 10, color: muted)),
                                  const SizedBox(height: 4),
                                  Text(ex.breathingTip,
                                      style: GrindText.body(context)),
                                ],
                                if (ex.breathingTip.trim().isNotEmpty &&
                                    ex.restPeriodTip.trim().isNotEmpty)
                                  const SizedBox(height: 12),
                                if (ex.restPeriodTip.trim().isNotEmpty) ...[
                                  Text('REST',
                                      style: GrindText.mono(context,
                                          size: 10, color: muted)),
                                  const SizedBox(height: 4),
                                  Text(ex.restPeriodTip,
                                      style: GrindText.body(context)),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton.icon(
                          onPressed: () => _openVideo(context),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Watch form video'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadTrendCard extends StatelessWidget {
  const _LoadTrendCard({
    required this.points,
    required this.imperial,
    required this.unit,
    required this.prWeight,
  });

  final List<({DateTime date, double bestWeight, double volume, int reps})>
      points;
  final bool imperial;
  final String unit;
  final double? prWeight;

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    final weights = [
      for (final p in points) imperial ? p.bestWeight * 2.20462 : p.bestWeight
    ];
    final maxW = weights.fold<double>(0, (m, w) => w > m ? w : m);
    String fmt(double v) =>
        v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

    final String headline;
    if (weights.length >= 2) {
      final delta = weights.last - weights[weights.length - 2];
      headline = delta > 0
          ? 'Up ${fmt(delta)} $unit since last session'
          : delta < 0
              ? 'Down ${fmt(-delta)} $unit since last session'
              : 'Holding at ${fmt(weights.last)} $unit';
    } else if (weights.length == 1) {
      headline = 'First session logged at ${fmt(weights.single)} $unit';
    } else {
      headline = 'No sets logged for this lift yet';
    }

    return GrindSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LOAD TREND · LAST ${points.length} SESSIONS',
              style: GrindText.mono(context, size: 10, color: muted)),
          const SizedBox(height: 4),
          Text(headline, style: GrindText.sectionTitle(context)),
          const SizedBox(height: 14),
          SizedBox(
            height: 90,
            child: weights.isEmpty
                ? Center(
                    child: Text('Log a set to start the chart',
                        style: GrindText.caption(context, color: muted)),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < weights.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            label:
                                'Session ${i + 1}: ${fmt(weights[i])} $unit',
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(fmt(weights[i]),
                                    style: GrindText.mono(context,
                                        size: 9.5, color: muted)),
                                const SizedBox(height: 4),
                                Flexible(
                                  child: FractionallySizedBox(
                                    heightFactor: maxW <= 0
                                        ? 0.1
                                        : (0.15 + 0.85 * weights[i] / maxW)
                                            .clamp(0.1, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: i == weights.length - 1
                                            ? GrindColors.red
                                            : GrindColors.textOf(context),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          if (prWeight != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: GrindColors.red,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('PR',
                      style: GrindText.mono(context,
                          size: 10,
                          color: Colors.white,
                          weight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                Text('${fmt(prWeight!)} $unit',
                    style: GrindText.mono(context,
                        size: 11.5, weight: FontWeight.w800)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CueRow extends StatelessWidget {
  const _CueRow({this.index, required this.text, this.warning = false});

  final int? index;
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: warning
                  ? GrindColors.red.withValues(alpha: 0.14)
                  : GrindColors.cardOf(context),
              shape: BoxShape.circle,
            ),
            child: warning
                ? const Icon(Icons.priority_high_rounded,
                    size: 14, color: GrindColors.red)
                : Text('$index',
                    style: GrindText.mono(context,
                        size: 11, weight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(text, style: GrindText.body(context)),
            ),
          ),
        ],
      ),
    );
  }
}

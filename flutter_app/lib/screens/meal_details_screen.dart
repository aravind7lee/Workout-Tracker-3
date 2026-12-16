import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../theme/app_theme.dart';
import '../widgets/grind_count_up.dart';
import '../widgets/grind_photo.dart';
import '../widgets/grindx_widgets.dart';

/// What a logged meal pops back with.
enum MealDetailAction { logAgain, saveTemplate, duplicate, delete }

/// A logged meal opened from its card: calories, the macro split and the
/// actions for it. The nutrition screen performs the chosen action.
class MealDetailsScreen extends StatelessWidget {
  const MealDetailsScreen({
    super.key,
    required this.meal,
    required this.mealTypeLabel,
    required this.savedAsTemplate,
  });

  final MealLogRecord meal;
  final String mealTypeLabel;
  final bool savedAsTemplate;

  @override
  Widget build(BuildContext context) {
    final local = meal.consumedAt.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    final macroKcal = meal.protein * 4 + meal.carbs * 4 + meal.fat * 9;
    final macros = [
      ('Protein', meal.protein, 4, GrindColors.red),
      ('Carbs', meal.carbs, 4, GrindColors.deltaOf(context)),
      ('Fat', meal.fat, 9, GrindColors.fuelFatOf(context)),
    ];
    void done(MealDetailAction action) => Navigator.of(context).pop(action);

    return Scaffold(
      appBar: AppBar(title: const Text('Meal')),
      body: GrindPageContainer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              GrindLayout.gutter(context), 4, GrindLayout.gutter(context), 24),
          children: [
            GrindPhotoBanner(
              photo: GrindPhoto.forMeal(meal.mealType),
              title: meal.name,
              subtitle: '$mealTypeLabel · ${local.day}/${local.month} · $time',
            ),
            const SizedBox(height: 16),
            GrindSurfaceCard(
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ENERGY',
                      style: GrindText.mono(context,
                          size: 10.5, color: GrindColors.mutedOf(context))),
                  GrindCountUp(
                    value: meal.calories.round(),
                    format: (v) => '$v kcal',
                    style: GrindText.metric(context, size: 40),
                  ),
                  const SizedBox(height: 14),
                  for (final (label, grams, perGram, color) in macros) ...[
                    _MacroRow(
                      label: label,
                      grams: grams,
                      share: macroKcal <= 0 ? 0 : grams * perGram / macroKcal,
                      color: color,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => done(MealDetailAction.logAgain),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Log again'),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: savedAsTemplate
                      ? null
                      : () => done(MealDetailAction.saveTemplate),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                  icon: Icon(savedAsTemplate
                      ? Icons.bookmark_added_rounded
                      : Icons.bookmark_add_outlined),
                  label: Text(savedAsTemplate ? 'Template saved' : 'Template'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => done(MealDetailAction.duplicate),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                  icon: const Icon(Icons.content_copy_rounded),
                  label: const Text('Duplicate'),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => done(MealDetailAction.delete),
              style: TextButton.styleFrom(
                foregroundColor: GrindColors.redTextOf(context),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete meal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  const _MacroRow(
      {required this.label,
      required this.grams,
      required this.share,
      required this.color});

  final String label;
  final double grams;
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final percent = (share * 100).round();
    return Semantics(
      label:
          '$label ${grams.toStringAsFixed(1)} grams, $percent percent of calories',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(label,
                style: GrindText.body(context, size: 14)
                    .copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            Text('${grams.toStringAsFixed(grams < 10 ? 1 : 0)} g · $percent%',
                style: GrindText.body(context,
                    size: 13, color: GrindColors.mutedOf(context))),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: share.clamp(0.0, 1.0)),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                color: color,
                backgroundColor: GrindColors.cardElevatedOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/qr_plan.dart';
import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/food_barcode_scanner.dart';
import '../widgets/glass.dart';

Future<void> sharePlanQr(BuildContext context, WorkoutPlanRecord plan) async {
  String payload;
  try {
    payload = QrPlan.encode(plan);
  } on FormatException {
    ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
        content: const Text(
            'This plan cannot fit in a valid QR code. Check its exercise names, sets and reps.')));
    return;
  }
  await showGlassSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Text('Share by QR', style: GrindText.pageTitle(context)),
              Text(plan.name),
              const SizedBox(height: 12),
              Center(
                  child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: AspectRatio(
                    aspectRatio: 1,
                    child: QrImageView(
                      data: payload,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.L,
                      semanticsLabel: 'Plan QR code for ${plan.name}',
                      errorStateBuilder: (_, __) => const Center(
                          child: Text('Could not draw this plan code.')),
                    )),
              )),
              const SizedBox(height: 12),
              const Text(
                  'Scan from another device in Routines. The code contains no weights or account details.'),
            ],
          ));
}

Future<void> scanPlanQr(BuildContext context, AppState state) async {
  final owner = state.currentUser?.id;
  final raw = await Navigator.of(context).push<String>(MaterialPageRoute(
    builder: (_) => const FoodBarcodeScanner(scanPlan: true),
  ));
  if (!context.mounted || raw == null || state.currentUser?.id != owner) return;
  await previewPlanQr(context, state, raw);
}

Future<void> previewPlanQr(
    BuildContext context, AppState state, String raw) async {
  final owner = state.currentUser?.id;
  final WorkoutPlanRecord draft;
  try {
    draft = QrPlan.decode(raw);
  } on FormatException {
    ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
        content: const Text(
            'Invalid or unsupported plan QR code. Scan a GRIND-X plan.')));
    return;
  }
  final accept = await showGlassSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text('Preview plan', style: GrindText.pageTitle(context)),
          Text(draft.name, style: GrindText.sectionTitle(context)),
          for (final item in draft.exercises)
            ListTile(
                title: Text(item.name),
                subtitle: Text(
                    '${item.sets} × ${item.reps} · ${item.rest} s rest · ${item.muscle}')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import as new plan')),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
        ]),
  );
  if (!context.mounted || accept != true || state.currentUser?.id != owner) {
    return;
  }
  try {
    final existing = state.plans.map((item) => item.localId).toSet();
    var id = draft.localId;
    var copy = 2;
    while (existing.contains(id)) {
      id = '${draft.localId}-${copy++}';
    }
    await state.savePlan(draft.copyWith(localId: id));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          GrindMessage(content: const Text('Imported a new plan.')));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
          content: const Text('Could not import the plan. Try again.')));
    }
  }
}

import 'package:flutter/material.dart';

import '../data/energy_battery.dart';
import '../theme/app_theme.dart';
import 'glass.dart';
import 'grindx_widgets.dart';

class EnergyBatteryCard extends StatelessWidget {
  const EnergyBatteryCard(
      {super.key,
      required this.energy,
      required this.onSetWeight,
      required this.onSetTarget});
  final EnergyBattery energy;
  final VoidCallback onSetWeight, onSetTarget;

  @override
  Widget build(BuildContext context) {
    final level = energy.level;
    return GrindSurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const GrindSectionHeader(title: 'Energy battery', subtitle: 'Estimate'),
        const SizedBox(height: 8),
        if (level == null) ...[
          if (!energy.hasWeight)
            TextButton(
                onPressed: onSetWeight, child: const Text('Add body weight')),
          if (!energy.hasTarget)
            TextButton(
                onPressed: onSetTarget,
                child: const Text('Set a calorie target')),
        ] else
          TweenAnimationBuilder<double>(
            tween: Tween(end: level),
            duration: GrindLayout.reduceMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            builder: (context, value, _) => Semantics(
              label: 'Estimated energy',
              value: '${(level * 100).round()}%',
              child: ExcludeSemantics(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${(value * 100).round()}%',
                      style: GrindText.pageTitle(context)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 30,
                    width: double.infinity,
                    child: CustomPaint(
                        painter: _BatteryPainter(
                            value,
                            GrindColors.redTextOf(context),
                            GrindColors.mutedOf(context))),
                  ),
                ],
              )),
            ),
          ),
        TextButton(
            onPressed: () => _breakdown(context),
            child: const Text('View breakdown')),
      ]),
    );
  }

  Future<void> _breakdown(BuildContext context) => showGlassSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text('Energy estimate', style: GrindText.pageTitle(context)),
            const SizedBox(height: 10),
            Text('Food · +${energy.eaten.round()} kcal'),
            Text('Lifting · −${energy.lifting.round()} kcal'),
            Text('Cardio · −${energy.cardio.round()} kcal'),
            Text(energy.hasWeight
                ? 'Steps outside sessions · −${energy.stepCalories.round()} kcal'
                : 'Steps outside sessions · add body weight for an estimate'),
            if (energy.hasTarget)
              Text('Calorie target · ${energy.target!.round()} kcal'),
            if (energy.level != null) Text('Net · ${energy.net.round()} kcal'),
            const SizedBox(height: 10),
            const Text(
                'Steps use 0.04 kcal per step at 70 kg, scaled by body weight. Recorded cardio steps are excluded from the separate step estimate.'),
          ],
        ),
      );
}

class _BatteryPainter extends CustomPainter {
  const _BatteryPainter(this.level, this.charge, this.ink);
  final double level;
  final Color charge, ink;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Rect.fromLTWH(1, 1, size.width - 10, size.height - 2);
    final shape = RRect.fromRectAndRadius(outline, const Radius.circular(8));
    canvas.drawRRect(
        shape,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(
                size.width - 6, size.height * .32, 6, size.height * .36),
            const Radius.circular(2)),
        Paint()..color = ink);
    if (level <= 0) return;
    final fill = outline.deflate(4);
    final clip = RRect.fromRectAndRadius(fill, const Radius.circular(4));
    canvas.save();
    canvas.clipRRect(clip);
    for (var i = 0; i < 10; i++) {
      final width = fill.width / 10;
      final fraction = (level * 10 - i).clamp(0.0, 1.0);
      if (fraction <= 0) break;
      final bar = Rect.fromLTWH(
          fill.left + i * width, fill.top, (width - 2) * fraction, fill.height);
      canvas.drawRect(
          bar,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [charge, charge.withValues(alpha: .55)],
            ).createShader(bar));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BatteryPainter old) =>
      old.level != level || old.charge != charge || old.ink != ink;
}

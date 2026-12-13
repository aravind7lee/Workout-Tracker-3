import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glass.dart';

typedef GrindGlassButton = GlassButton;

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
    this.emphasis = false,
  });

  final VoidCallback? onPressed;
  final Widget label;
  final Widget? icon;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final tint = emphasis ? GrindColors.red : GrindColors.actionOf(context);
    final style = FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      backgroundColor: Colors.transparent,
      foregroundColor:
          emphasis ? Colors.white : GrindColors.onActionOf(context),
      shape: const StadiumBorder(),
    );
    final button = icon == null
        ? FilledButton(onPressed: onPressed, style: style, child: label)
        : FilledButton.icon(
            onPressed: onPressed, style: style, icon: icon!, label: label);
    if (onPressed == null) return button;
    return GlassPress(
      child: GlassSurface(
        radius: 40,
        tint: tint,
        child: button,
      ),
    );
  }
}

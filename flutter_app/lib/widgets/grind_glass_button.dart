import 'package:flutter/material.dart';

class GrindGlassButton extends StatelessWidget {
  const GrindGlassButton({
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground =
        emphasis || dark ? Colors.white : const Color(0xFF201D1A);
    final colors = emphasis
        ? const [Color(0xFFB22D1F), Color(0xFF821F17)]
        : dark
            ? const [Color(0xFF413C38), Color(0xFF262321)]
            : const [Colors.white, Color(0xFFECE7E2)];
    final style = FilledButton.styleFrom(
      minimumSize: const Size(48, 50),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      backgroundColor: Colors.transparent,
      foregroundColor: foreground,
      disabledForegroundColor: Theme.of(context).disabledColor,
      shape: const StadiumBorder(),
    ).copyWith(
      backgroundBuilder: (context, states, child) {
        if (states.contains(WidgetState.disabled)) return child!;
        return DecoratedBox(
          decoration: ShapeDecoration(
            shape: StadiumBorder(
              side: BorderSide(
                color:
                    foreground.withValues(alpha: dark || emphasis ? .22 : .16),
              ),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
            ),
          ),
          child: child,
        );
      },
    );
    final leading = icon;
    if (leading == null) {
      return FilledButton(onPressed: onPressed, style: style, child: label);
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: leading,
      label: label,
    );
  }
}

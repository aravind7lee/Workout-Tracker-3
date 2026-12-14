import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';
import '../theme/grind_motion.dart';

class GrindCardTransition<T> extends StatelessWidget {
  const GrindCardTransition({
    super.key,
    required this.destination,
    required this.card,
    this.onClosed,
    this.onResult,
    this.glass = false,
  });

  final WidgetBuilder destination;
  final Widget Function(BuildContext, VoidCallback) card;
  final VoidCallback? onClosed;
  final ValueChanged<T?>? onResult;
  final bool glass;

  @override
  Widget build(BuildContext context) => OpenContainer<T>(
        closedElevation: 0,
        openElevation: 0,
        closedColor: glass ? Colors.transparent : GrindColors.cardOf(context),
        openColor: GrindColors.bgOf(context),
        closedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GrindRadii.card),
        ),
        transitionDuration: GrindMotion.duration(context, GrindMotion.open),
        tappable: false,
        onClosed: (result) {
          onResult?.call(result);
          onClosed?.call();
        },
        openBuilder: (context, _) => destination(context),
        closedBuilder: (context, open) => GrindCardPress(
          child: card(context, () {
            GrindHaptics.selection();
            open();
          }),
        ),
      );
}

class GrindCardPress extends StatefulWidget {
  const GrindCardPress({super.key, required this.child});

  final Widget child;

  @override
  State<GrindCardPress> createState() => _GrindCardPressState();
}

class _GrindCardPressState extends State<GrindCardPress> {
  int? _pointer;
  Offset? _origin;

  void _release(int pointer) {
    if (_pointer == pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (event) {
          if (_pointer != null || MediaQuery.disableAnimationsOf(context)) {
            return;
          }
          _origin = event.position;
          setState(() => _pointer = event.pointer);
        },
        onPointerMove: (event) {
          if (_pointer == event.pointer &&
              (_origin! - event.position).distance > 9) {
            _release(event.pointer);
          }
        },
        onPointerCancel: (event) => _release(event.pointer),
        onPointerUp: (event) => _release(event.pointer),
        child: AnimatedScale(
          scale: _pointer == null || MediaQuery.disableAnimationsOf(context)
              ? 1
              : GrindMotion.pressedScale,
          duration: GrindMotion.duration(context, GrindMotion.press),
          curve: GrindMotion.curve,
          child: widget.child,
        ),
      );
}

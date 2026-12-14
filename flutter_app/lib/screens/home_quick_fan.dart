import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';

import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import 'cardio_steps_screen.dart';
import 'library_screen.dart';
import 'my_profile_screen.dart';
import 'nutrition_screen.dart';

enum _QuickAction {
  set('Log set', Icons.fitness_center),
  meal('Log meal', Icons.restaurant_outlined),
  water('Add water', Icons.water_drop_outlined),
  weight('Log weight', Icons.monitor_weight_outlined),
  run('Start run', Icons.directions_run);

  const _QuickAction(this.label, this.icon);
  final String label;
  final IconData icon;
}

Future<void> showHomeQuickFan(BuildContext context, AppState state,
    {Rect? anchor,
    bool rail = false,
    HomeFanDrag? drag,
    HomeQuickFanHostState? host}) async {
  final owner = state.currentUser?.id;
  Future<bool> recordHint() async {
    var first = false;
    try {
      await state.updateFeatureData('quickFanHint', (value) {
        first = value != true;
        return true;
      });
    } catch (_) {
      // A local write failure must not prevent access to shortcuts.
    }
    return first;
  }

  final hint = recordHint();
  final selection = await (host != null
      ? host._open(anchor: anchor, rail: rail, drag: drag, hint: hint)
      : Navigator.of(context, rootNavigator: true).push(
          RawDialogRoute<_QuickAction>(
            barrierColor: Colors.transparent,
            barrierDismissible: false,
            barrierLabel: 'Quick actions',
            transitionDuration: GrindLayout.reduceMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 280),
            transitionBuilder: (_, a, b, child) => child,
            pageBuilder: (routeContext, animation, secondary) =>
                _HomeFanOverlay(
              anchor: anchor,
              rail: rail,
              drag: drag,
              animation: animation,
              hint: hint,
              onClose: (action) => Navigator.pop(routeContext, action),
            ),
          ),
        ));
  if (!context.mounted || selection == null || state.currentUser?.id != owner) {
    return;
  }
  try {
    switch (selection) {
      case _QuickAction.set:
        final exercise = await showGlassSheet<ExerciseItem>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (_) => _QuickSetPicker(exercises: state.exercises),
        );
        if (exercise != null &&
            context.mounted &&
            state.currentUser?.id == owner) {
          await openQuickLogSetDialog(context, exercise);
        }
      case _QuickAction.meal:
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const NutritionScreen(openCustomMeal: true)));
      case _QuickAction.water:
        await state.addWaterMl(250);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              GrindMessage(content: const Text('Added 250 ml of water.')));
        }
      case _QuickAction.weight:
        await openLogBodyMetricsSheet(context, state);
      case _QuickAction.run:
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const CardioStepsScreen(startRun: true)));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
          content: const Text('Could not complete this action. Try again.')));
    }
  }
}

class _QuickSetPicker extends StatefulWidget {
  const _QuickSetPicker({required this.exercises});
  final List<ExerciseItem> exercises;

  @override
  State<_QuickSetPicker> createState() => _QuickSetPickerState();
}

class _QuickSetPickerState extends State<_QuickSetPicker> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.exercises
        .where((item) => item.name.toLowerCase().contains(_search))
        .toList();
    return FractionallySizedBox(
        heightFactor: .76,
        child: Column(children: [
          Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration:
                    const InputDecoration(labelText: 'Find exercise to log'),
                onChanged: (value) =>
                    setState(() => _search = value.toLowerCase().trim()),
              )),
          Expanded(
              child: ListView.builder(
            itemCount: matches.isEmpty ? 1 : matches.length,
            itemBuilder: (context, index) => matches.isEmpty
                ? const ListTile(title: Text('No matching exercises'))
                : ListTile(
                    title: Text(matches[index].name),
                    subtitle: Text(matches[index].muscleGroup),
                    onTap: () => Navigator.pop(context, matches[index]),
                  ),
          )),
        ]));
  }
}

/// An overlay keeps the original long-press pointer alive. Pushing a route
/// during that gesture would cause Navigator to cancel the active pointer.
class HomeQuickFanHost extends StatefulWidget {
  const HomeQuickFanHost({super.key, required this.child});
  final Widget child;

  @override
  State<HomeQuickFanHost> createState() => HomeQuickFanHostState();
}

class HomeQuickFanHostState extends State<HomeQuickFanHost>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  late final _animation = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 280));
  Completer<_QuickAction?>? _result;
  LocalHistoryEntry? _back;
  ModalRoute<dynamic>? _route;
  Widget? _fan;
  _QuickAction? _selection;
  bool _reduced = false;

  Future<_QuickAction?> _open({
    required Rect? anchor,
    required bool rail,
    required HomeFanDrag? drag,
    required Future<bool> hint,
  }) {
    if (_result != null) return Future.value();
    final completion = Completer<_QuickAction?>();
    _result = completion;
    _reduced = GrindLayout.reduceMotion(context);
    _selection = null;
    final route = ModalRoute.of(context);
    if (route != null) {
      _route = route;
      _back = LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () {
          _back = null;
          _route = null;
          _collapse();
        },
      );
      route.addLocalHistoryEntry(_back!);
    }
    _fan = _HomeFanOverlay(
      key: ObjectKey(completion),
      anchor: anchor,
      rail: rail,
      drag: drag,
      hint: hint,
      animation: _animation,
      onClose: (action) {
        _selection = action;
        dismiss();
      },
    );
    _portal.show();
    if (_reduced) {
      _animation.value = 1;
    } else {
      _animation.forward(from: 0);
    }
    return completion.future;
  }

  void dismiss() {
    if (_back case final entry?) {
      entry.remove();
    } else if (_result != null &&
        _animation.status != AnimationStatus.reverse) {
      _collapse();
    }
  }

  Future<void> _collapse() async {
    if (!mounted || _result == null) return;
    if (!_reduced) {
      try {
        await _animation.reverse().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted || _result == null) return;
    _portal.hide();
    _fan = null;
    final result = _result!;
    _result = null;
    result.complete(_selection);
  }

  @override
  void dispose() {
    // Resolve the invoking action before disposing the overlay and ticker.
    _result?.complete(null);
    _result = null;
    final back = _back;
    final route = _route;
    _back = null;
    _route = null;
    if (back != null && route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.navigator?.mounted == true && route.isActive) back.remove();
      });
    }
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (_) => _fan ?? const SizedBox.shrink(),
        child: widget.child,
      );
}

/// Pointer events stay with the Home gesture after the popup is pushed.
class HomeFanDrag extends ChangeNotifier {
  Offset? position;
  bool released = false;

  void update(Offset? point, {bool end = false}) {
    position = point;
    released = end;
    notifyListeners();
  }
}

typedef OpenHomeFan = void Function(Rect anchor, HomeFanDrag? drag);

class HomeRailAction extends StatefulWidget {
  const HomeRailAction({super.key, required this.child, required this.onOpen});
  final Widget child;
  final OpenHomeFan onOpen;

  @override
  State<HomeRailAction> createState() => _HomeRailActionState();
}

class _HomeRailActionState extends State<HomeRailAction> {
  final _drag = HomeFanDrag();

  void _open({required bool holding}) {
    final box = context.findRenderObject()! as RenderBox;
    widget.onOpen(
        box.localToGlobal(Offset.zero) & box.size, holding ? _drag : null);
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Quick actions'): () =>
              _open(holding: false),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onLongPressStart: (event) {
            _drag.update(event.globalPosition);
            GrindHaptics.selection();
            _open(holding: true);
          },
          onLongPressMoveUpdate: (event) => _drag.update(event.globalPosition),
          onLongPressEnd: (event) =>
              _drag.update(event.globalPosition, end: true),
          onLongPressCancel: () => _drag.update(null),
          child: widget.child,
        ),
      );
}

class _HomeFanOverlay extends StatefulWidget {
  const _HomeFanOverlay({
    super.key,
    required this.anchor,
    required this.rail,
    required this.drag,
    required this.animation,
    required this.hint,
    required this.onClose,
  });

  final Rect? anchor;
  final bool rail;
  final HomeFanDrag? drag;
  final Animation<double> animation;
  final Future<bool> hint;
  final ValueChanged<_QuickAction?> onClose;

  @override
  State<_HomeFanOverlay> createState() => _HomeFanOverlayState();
}

class _HomeFanOverlayState extends State<_HomeFanOverlay> {
  List<Rect> _targets = const [];
  Offset _origin = Offset.zero;
  _QuickAction? _hover;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.drag?.addListener(_track);
  }

  @override
  void dispose() {
    widget.drag?.removeListener(_track);
    super.dispose();
  }

  void _track() {
    final point = widget.drag?.position;
    _QuickAction? action;
    if (point != null && (point - _origin).distance > 27) {
      for (final (index, target) in _targets.indexed) {
        if (target.contains(point)) {
          action = _QuickAction.values[index];
          break;
        }
      }
    }
    if (widget.drag?.released == true && action != null) {
      _close(action);
    } else if (action != _hover && !_closing) {
      setState(() => _hover = action);
    }
  }

  void _close([_QuickAction? action]) {
    if (_closing || widget.animation.status == AnimationStatus.reverse) return;
    _closing = true;
    if (action != null) GrindHaptics.selection();
    widget.onClose(action);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) =>
            _layout(context, constraints.biggest),
      );

  Widget _layout(BuildContext context, Size view) {
    final padding = MediaQuery.paddingOf(context);
    final safe = Rect.fromLTRB(padding.left + 6, padding.top + 6,
        view.width - padding.right - 6, view.height - padding.bottom - 6);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final supplied = widget.anchor?.center ??
        Offset(
            (view.width - math.min(440.0, view.width - 24)) / 2 +
                math.min(440.0, view.width - 24) / 10,
            safe.bottom - 37);
    final origin = Offset(
      (widget.anchor == null && rtl ? view.width - supplied.dx : supplied.dx)
          .clamp(safe.left + 24, safe.right - 24),
      supplied.dy.clamp(safe.top + 24, safe.bottom - 24),
    );
    final rail = widget.rail;
    final fromRight = origin.dx > view.width / 2;
    final itemWidth = math.min(106.0, safe.width / (rail ? 3 : 5));
    final scaler = MediaQuery.textScalerOf(context);
    final tightLabels = !rail && itemWidth < 80 && scaler.scale(11) > 18;
    final labelPadding = tightLabels ? .5 : 2.0;
    final labelStyle = GrindText.caption(context).copyWith(
      fontFamily: 'Inter',
      fontSize: tightLabels ? (itemWidth < 66 ? 9 : 10) : 11,
      decoration: TextDecoration.none,
      letterSpacing: 0,
      fontWeight: FontWeight.w700,
      color: GrindColors.textOf(context),
    );
    final line = scaler.scale(labelStyle.fontSize ?? 12);
    final itemHeight = 52 + line * 2.65;
    final railHeight = math.min(safe.height, itemHeight * 5);
    final railStep = (railHeight - itemHeight) / 4;
    final railTop =
        (origin.dy - railHeight / 2).clamp(safe.top, safe.bottom - railHeight);
    final horizontalSpan = rail ? 0.0 : itemWidth * 4;
    final arcLeft = (origin.dx - itemWidth / 2).clamp(safe.left,
        safe.left + math.max(0, safe.width - horizontalSpan - itemWidth));
    final arcTop = math.max(safe.top + math.min(76, safe.height * .24),
        origin.dy - itemHeight - 132);
    final arcDepth = math.max(
        0.0,
        math.min(
            126.0,
            math.min(
                origin.dy - arcTop - 54, safe.bottom - arcTop - itemHeight)));

    final destinations = [
      for (var i = 0; i < 5; i++)
        if (rail)
          Offset(
            (origin.dx +
                    (fromRight ? -1 : 1) *
                        (84 + math.sin(i * math.pi / 4) * 108))
                .clamp(safe.left + itemWidth / 2, safe.right - itemWidth / 2),
            railTop + railStep * i + 24,
          )
        else
          Offset(
            arcLeft +
                itemWidth / 2 +
                horizontalSpan * (fromRight ? 4 - i : i) / 4,
            arcTop + 24 + arcDepth * (.58 * i / 4 + .42 * math.pow(i / 4, 2)),
          ),
    ];
    _origin = origin;
    final reduced = GrindLayout.reduceMotion(context);
    return AnimatedBuilder(
      animation: widget.animation,
      builder: (context, _) {
        final value = reduced ? 1.0 : widget.animation.value;
        final exiting = widget.animation.status == AnimationStatus.reverse;
        const delays = [0.0, .13, .24, .33, .40];
        final progress = [
          for (final delay in delays)
            Curves.easeOutCubic.transform(
                exiting ? value : ((value - delay) / (1 - delay)).clamp(0, 1)),
        ];
        final centers = [
          for (final (i, point) in destinations.indexed)
            Offset.lerp(origin, point, progress[i])!,
        ];
        _targets = [
          for (final (i, point) in centers.indexed)
            if (progress[i] > 0 && !exiting)
              Rect.fromCenter(
                center: point.translate(0, -12 * (1 - progress[i])),
                width: 52,
                height: 52,
              )
            else
              Rect.zero,
        ];
        return Stack(
          children: [
            Positioned.fill(
                child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _close,
              child: ColoredBox(
                  color: Colors.black.withValues(
                      alpha: (Theme.of(context).brightness == Brightness.dark
                              ? .66
                              : .40) *
                          value)),
            )),
            Positioned(
              left: origin.dx - 24,
              top: origin.dy - 24,
              child: Semantics(
                label: 'Close quick actions',
                child: Material(
                  shape: const CircleBorder(),
                  color: GrindColors.cardOf(context),
                  child: IconButton(
                    key: const ValueKey('quick-fan-home'),
                    tooltip: 'Close quick actions',
                    icon: const Icon(Icons.home_rounded),
                    onPressed: _close,
                    constraints:
                        const BoxConstraints.tightFor(width: 48, height: 48),
                  ),
                ),
              ),
            ),
            for (final (i, action) in _QuickAction.values.indexed)
              Builder(builder: (context) {
                final t = progress[i];
                final point = centers[i];
                return Positioned(
                  left: point.dx - itemWidth / 2,
                  top: point.dy - 24,
                  width: itemWidth,
                  child: IgnorePointer(
                    ignoring: t <= 0 || exiting,
                    child: ExcludeSemantics(
                      excluding: t <= 0 || exiting,
                      child: Opacity(
                        opacity: (t * 2).clamp(0, 1),
                        child: Transform.scale(
                          scale: .5 + .5 * t,
                          alignment: Alignment.topCenter,
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Material(
                              elevation: 5,
                              shadowColor: Colors.black54,
                              shape: CircleBorder(
                                  side: BorderSide(
                                      color: _hover == action
                                          ? GrindColors.redTextOf(context)
                                          : GrindColors.borderOf(context))),
                              color: _hover == action
                                  ? GrindColors.accentTintOf(context)
                                  : GrindColors.surfaceOf(context),
                              child: IconButton(
                                key: ValueKey('quick-fan-${action.name}'),
                                tooltip: action.label,
                                color: GrindColors.redTextOf(context),
                                constraints: const BoxConstraints.tightFor(
                                    width: 48, height: 48),
                                onPressed: () => _close(action),
                                icon: Icon(action.icon),
                              ),
                            ),
                            const SizedBox(height: 4),
                            ExcludeSemantics(
                              child: GestureDetector(
                                onTap: () => _close(action),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: GrindColors.surfaceOf(context),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: labelPadding, vertical: 2),
                                    child: Text(action.label,
                                        textAlign: TextAlign.center,
                                        style: labelStyle),
                                  ),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            Positioned(
              top: safe.top + 4,
              left: safe.left + 8,
              right: safe.right < view.width ? view.width - safe.right + 8 : 8,
              child: IgnorePointer(
                child: Opacity(
                  opacity: value,
                  child: Center(
                    child: Material(
                      color: GrindColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        child: FutureBuilder<bool>(
                          future: widget.hint,
                          builder: (context, snapshot) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Quick actions', style: labelStyle),
                              if (snapshot.data == true)
                                Text(
                                    'Hold Home, then slide to a shortcut or tap it.',
                                    textAlign: TextAlign.center,
                                    style: labelStyle),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

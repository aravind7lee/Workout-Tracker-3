import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = EdgeInsets.zero,
    this.floating = false,
    this.dark = false,
    this.blur = true,
    this.tint,
    this.ambient = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool floating;
  final bool dark;
  final bool blur;
  final Color? tint;
  final bool ambient;

  static bool opaqueOf(BuildContext context) =>
      (Theme.of(context).extension<GrindGlassTheme>()?.reduceTransparency ??
          false) ||
      (MediaQuery.maybeOf(context)?.highContrast ?? false);

  @override
  Widget build(BuildContext context) {
    final isDark = dark || Theme.of(context).brightness == Brightness.dark;
    final solid = opaqueOf(context) || !blur;
    final fill = tint ??
        (isDark
            ? GrindGlassTheme.darkGlassBase
            : GrindGlassTheme.lightGlassBase);
    final corners = BorderRadius.circular(radius);
    final darkAmbient = ambient && isDark && tint == null && !solid;
    final opacity = tint != null
        ? .98
        : isDark
            ? (darkAmbient
                ? GrindGlassTheme.darkAmbientOpacity
                : GrindGlassTheme.darkOpacity)
            : GrindGlassTheme.lightOpacity;
    Widget content = Material(
      type: MaterialType.transparency,
      child: Padding(padding: padding, child: child),
    );
    if (darkAmbient) {
      content = CustomPaint(painter: const _DarkGlassSheen(), child: content);
    }
    Widget surface = CustomPaint(
      foregroundPainter: _GlassEdge(radius, isDark, solid),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: solid ? fill : null,
          gradient: solid
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(
                            fill,
                            Colors.white,
                            tint != null
                                ? .025
                                : isDark
                                    ? (darkAmbient ? .018 : .065)
                                    : .85)!
                        .withValues(alpha: opacity),
                    fill.withValues(alpha: opacity),
                    if (ambient && tint == null && !darkAmbient)
                      Color.lerp(
                        fill,
                        isDark
                            ? GrindColors.darkEmberCorner
                            : GrindColors.lightCardElevated,
                        isDark ? .47 : .58,
                      )!
                          .withValues(alpha: isDark ? .87 : .93),
                  ],
                ),
        ),
        child: content,
      ),
    );
    if (!solid) {
      surface = BackdropFilter(
        filter: darkAmbient ? _darkAmbientFilter : _filter,
        child: surface,
      );
      if (ambient) {
        surface = Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: darkAmbient
                        ? const Alignment(.74, -.24)
                        : const Alignment(.92, -.82),
                    radius: darkAmbient ? .98 : 1.16,
                    colors: [
                      (darkAmbient
                              ? GrindGlassTheme.darkGlassGlow
                              : isDark
                                  ? GrindColors.redDark
                                  : GrindColors.lightBorder)
                          .withValues(
                              alpha: darkAmbient
                                  ? .95
                                  : isDark
                                      ? .47
                                      : .76),
                      if (darkAmbient)
                        GrindColors.redDark.withValues(alpha: .53),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            surface,
          ],
        );
      }
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: floating
            ? [
                if (darkAmbient)
                  const BoxShadow(
                    color: Color(0x28D03323),
                    blurRadius: 29,
                    spreadRadius: -6,
                    offset: Offset(8, 4),
                  ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? .56 : .16),
                  blurRadius: darkAmbient ? 24 : 20,
                  offset: Offset(0, darkAmbient ? 9 : 6),
                ),
              ]
            : null,
      ),
      child: ClipRRect(borderRadius: corners, child: surface),
    );
  }

  static final _filter = ui.ImageFilter.compose(
    outer: const ui.ColorFilter.matrix([
      1.06,
      -.04,
      -.02,
      0,
      0,
      -.02,
      1.04,
      -.02,
      0,
      0,
      -.02,
      -.04,
      1.06,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]),
    inner: ui.ImageFilter.blur(
        sigmaX: GrindGlassTheme.blurSigma, sigmaY: GrindGlassTheme.blurSigma),
  );
  // Limit how much a bright scrolled backdrop can lift the dark text surface.
  static final _darkAmbientFilter = ui.ImageFilter.compose(
    outer: const ui.ColorFilter.matrix([
      .39,
      -.02,
      -.01,
      0,
      0,
      -.01,
      .38,
      -.01,
      0,
      0,
      -.01,
      -.02,
      .39,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]),
    inner: ui.ImageFilter.blur(
        sigmaX: GrindGlassTheme.blurSigma, sigmaY: GrindGlassTheme.blurSigma),
  );
}

class _DarkGlassSheen extends CustomPainter {
  const _DarkGlassSheen();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    if (bounds.isEmpty) return;
    const reflectedGlow = RadialGradient(
      center: Alignment(.68, -.2),
      radius: .95,
      colors: [Color(0x31DE4A37), Color(0x10A62A1E), Colors.transparent],
      stops: [0, .6, 1],
    );
    canvas.drawRect(
        bounds, Paint()..shader = reflectedGlow.createShader(bounds));
    const sheen = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment(.72, 1),
      stops: [0, .20, .35, .48, 1],
      colors: [
        Color(0x16FFFFFF),
        Color(0x0CFFFFFF),
        Color(0x10FFFFFF),
        Color(0x02FFFFFF),
        Colors.transparent,
      ],
    );
    canvas.drawRect(bounds, Paint()..shader = sheen.createShader(bounds));
  }

  @override
  bool shouldRepaint(_DarkGlassSheen oldDelegate) => false;
}

class _GlassEdge extends CustomPainter {
  const _GlassEdge(this.radius, this.dark, this.solid);
  final double radius;
  final bool dark;
  final bool solid;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(.6);
    if (bounds.isEmpty) return;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = (dark ? Colors.white : Colors.black)
          .withValues(alpha: dark ? .22 : .18);
    if (!solid) {
      final inner = bounds.deflate(1.2);
      if (!inner.isEmpty) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(inner, Radius.circular(radius)),
          Paint()
            ..style = PaintingStyle.stroke
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: dark ? .49 : .96),
                Colors.white.withValues(alpha: dark ? .15 : .20),
                Colors.transparent,
              ],
            ).createShader(inner),
        );
      }
      edge.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: dark ? .77 : .96),
          edge.color,
        ],
      ).createShader(bounds);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, Radius.circular(radius)),
      edge,
    );
  }

  @override
  bool shouldRepaint(_GlassEdge old) =>
      radius != old.radius || dark != old.dark || solid != old.solid;
}

class GlassBar extends StatelessWidget {
  const GlassBar({super.key, required this.child, this.rail = false});
  final Widget child;
  final bool rail;

  @override
  Widget build(BuildContext context) => GlassSurface(
        radius: rail ? 26 : 40,
        padding: const EdgeInsets.all(4),
        floating: true,
        child: child,
      );
}

class GlassSheet extends StatelessWidget {
  const GlassSheet({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      GlassSurface(radius: 28, ambient: true, floating: true, child: child);
}

class GlassPress extends StatefulWidget {
  const GlassPress({super.key, required this.child});
  final Widget child;

  @override
  State<GlassPress> createState() => _GlassPressState();
}

class _GlassPressState extends State<GlassPress> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? .96 : 1,
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            if (_pressed && !reduceMotion)
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: StadiumBorder(),
                      color: Color(0x12FFFFFF),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool? showDragHandle,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
  Color? barrierColor,
  bool useRootNavigator = false,
  BoxConstraints? constraints,
  ShapeBorder? shape,
  Clip? clipBehavior,
}) =>
    showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: barrierColor ?? Colors.black.withValues(alpha: .40),
      useRootNavigator: useRootNavigator,
      constraints: constraints,
      shape: shape,
      clipBehavior: clipBehavior,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: false,
      sheetAnimationStyle:
          (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
              ? AnimationStyle.noAnimation
              : null,
      builder: (context) => GlassSheet(
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(top: (showDragHandle ?? false) ? 14 : 0),
              child: builder(context),
            ),
            if (showDragHandle ?? false)
              const Positioned(
                top: 7,
                left: 0,
                right: 0,
                child: IgnorePointer(child: Center(child: _SheetHandle())),
              ),
          ],
        ),
      ),
    );

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 3,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .35),
          borderRadius: BorderRadius.circular(2),
        ),
      );
}

class GrindMessage extends SnackBar {
  GrindMessage({
    super.key,
    required Widget content,
    SnackBarAction? action,
    Color? backgroundColor,
    super.duration = const Duration(seconds: 4),
  }) : super(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          content: GlassSurface(
            radius: 20,
            floating: true,
            child: Builder(builder: (context) {
              final color = Theme.of(context).colorScheme.onSurface;
              return DefaultTextStyle.merge(
                style: TextStyle(color: color),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(children: [
                    Icon(
                        backgroundColor == null
                            ? Icons.info_outline
                            : Icons.error_outline,
                        size: 20,
                        color: color),
                    const SizedBox(width: 10),
                    Expanded(child: content),
                    if (action != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: color,
                          minimumSize: const Size(44, 44),
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          action.onPressed();
                        },
                        child: Text(action.label),
                      ),
                  ]),
                ),
              );
            }),
          ),
        );
}

class GlassAlert extends StatelessWidget {
  const GlassAlert({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.insetPadding =
        const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final EdgeInsets insetPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: insetPadding,
      constraints: const BoxConstraints(maxWidth: 420),
      child: GlassSurface(
        radius: 24,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: DefaultTextStyle.merge(
                  style: theme.textTheme.titleLarge!,
                  child: title,
                ),
              ),
              const SizedBox(height: 12),
              DefaultTextStyle.merge(
                style: theme.textTheme.bodyMedium!,
                child: content,
              ),
              const SizedBox(height: 16),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 6,
                children: actions,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GlassHeader extends StatelessWidget {
  const GlassHeader({super.key});

  @override
  Widget build(BuildContext context) =>
      const GlassSurface(radius: 0, child: SizedBox.expand());
}

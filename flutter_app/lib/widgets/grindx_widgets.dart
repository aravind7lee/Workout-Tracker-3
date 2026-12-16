import 'glass.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show MatrixUtils, OverflowBoxFit, RenderAbstractViewport;
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../screens/body_fat_guide_screen.dart';
import '../theme/app_theme.dart';
import 'grind_photo.dart';

/// Gives tab changes the same feedback whether tapped or swiped.
class GrindTabSelection extends StatefulWidget implements PreferredSizeWidget {
  const GrindTabSelection({super.key, this.controller, required this.child});

  final TabBar child;
  final TabController? controller;

  @override
  Size get preferredSize => child.preferredSize;

  @override
  State<GrindTabSelection> createState() => _GrindTabSelectionState();
}

class _GrindTabSelectionState extends State<GrindTabSelection> {
  TabController? _controller;
  int? _index;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen();
  }

  @override
  void didUpdateWidget(covariant GrindTabSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _listen();
  }

  void _listen() {
    final controller = widget.controller ?? DefaultTabController.of(context);
    if (controller == _controller) return;
    _controller?.removeListener(_changed);
    _controller = controller;
    _index = controller.index;
    controller.addListener(_changed);
  }

  void _changed() {
    final index = _controller!.index;
    GrindHaptics.select(_index, index, (next) => _index = next);
  }

  @override
  void dispose() {
    _controller?.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

const grindLogoImage =
    ResizeImage(AssetImage('assets/images/logo.png'), width: 640);
const grindTrainingFloorImage =
    ResizeImage(AssetImage('assets/photos/floor.webp'), width: 1280);
const grindStrengthImage =
    ResizeImage(AssetImage('assets/photos/dumbbells.webp'), width: 1280);

const grindMonochrome = ColorFilter.matrix(<double>[
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

/// Keeps the tab's title and wordmark distinct at compact widths.
class GrindBrandedTitle extends StatelessWidget {
  const GrindBrandedTitle(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          if (constraints.maxWidth < 76 + 84 * scale) {
            return Semantics(
              label: '$label, GrindX',
              excludeSemantics: true,
              child: const GrindBrandLogo(height: 22, maxWidth: 92),
            );
          }
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GrindBrandLogo(height: 20, maxWidth: 68),
              const SizedBox(width: 10),
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );
        },
      );
}

/// Displays the official GRIND-X wordmark logo (`assets/images/logo.png`) with
/// a crisp typographic fallback if decoding fails.
class GrindBrandLogo extends StatelessWidget {
  final double height;
  final double? maxWidth;

  const GrindBrandLogo({
    super.key,
    this.height = 28,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: height,
        maxWidth: maxWidth ?? height * 4.4,
      ),
      child: Image(
        image: grindLogoImage,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => FittedBox(
          fit: BoxFit.scaleDown,
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: height * 0.86,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.6,
              ),
              children: const [
                TextSpan(
                    text: 'GRIND', style: TextStyle(color: GrindColors.red)),
                TextSpan(
                    text: 'X',
                    style: TextStyle(color: GrindColors.neutralMark)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Decodes a user profile image (`data:image/...;base64,...`, HTTP(S) URL, or
/// initials fallback) with an optional live status dot.
class GrindUserAvatar extends StatelessWidget {
  final UserProfile? user;
  final double radius;
  final bool showOnlineDot;
  final bool isOnlineDot;
  final Color? borderColor;
  final double borderWidth;

  const GrindUserAvatar({
    super.key,
    required this.user,
    this.radius = 18,
    this.showOnlineDot = false,
    this.isOnlineDot = false,
    this.borderColor,
    this.borderWidth = 1.6,
  });

  static String initialsFor(String? rawName) {
    final trimmed = (rawName ?? '').trim();
    if (trimmed.isEmpty) return 'GX';
    final parts =
        trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'GX';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static final _decoded = <String, Uint8List?>{};

  static Uint8List? tryDecodeDataUri(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (!raw.startsWith('data:image')) return null;
    if (_decoded.containsKey(raw)) return _decoded[raw];
    final comma = raw.indexOf(',');
    Uint8List? bytes;
    if (comma > 0 && comma + 1 < raw.length) {
      try {
        bytes = base64Decode(raw.substring(comma + 1));
      } catch (_) {}
    }
    // Same bytes instance => MemoryImage hits the image cache on rebuilds.
    if (_decoded.length > 48) _decoded.remove(_decoded.keys.first);
    return _decoded[raw] = bytes;
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final rawImg = user?.profileImage?.trim() ?? '';
    final memBytes = tryDecodeDataUri(rawImg);
    final isHttp =
        rawImg.startsWith('http://') || rawImg.startsWith('https://');
    final initials = initialsFor(user?.name);
    final ring = borderColor ?? GrindColors.borderOf(context);
    final decodeSize = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    final placeholder =
        _InitialsAvatar(size: size, initials: initials, radius: radius);

    Widget avatarContent;
    if (memBytes != null) {
      avatarContent = Image.memory(
        memBytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: decodeSize,
        gaplessPlayback: true,
        frameBuilder: (_, image, frame, synchronous) =>
            synchronous || frame != null ? image : placeholder,
        errorBuilder: (_, __, ___) => placeholder,
      );
    } else if (isHttp) {
      avatarContent = Image.network(
        rawImg,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: decodeSize,
        gaplessPlayback: true,
        frameBuilder: (_, image, frame, synchronous) =>
            synchronous || frame != null ? image : placeholder,
        errorBuilder: (_, __, ___) => placeholder,
      );
    } else {
      avatarContent = placeholder;
    }

    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: borderWidth),
      ),
      child: ClipOval(
        child:
            ColorFiltered(colorFilter: grindMonochrome, child: avatarContent),
      ),
    );

    if (!showOnlineDot) return circle;

    final dotSize = (radius * 0.56).clamp(8.0, 15.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        circle,
        Positioned(
          bottom: 0,
          right: 0,
          child: Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              color: isOnlineDot
                  ? GrindColors.textOf(context)
                  : GrindColors.neutralMark,
              shape: BoxShape.circle,
              border: Border.all(
                color: Theme.of(context).scaffoldBackgroundColor,
                width: 1.8,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  final double size;
  final String initials;
  final double radius;

  const _InitialsAvatar({
    required this.size,
    required this.initials,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [GrindColors.red, GrindColors.redDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: (radius * 0.72).clamp(11.0, 28.0),
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// Centers content on tablets/foldables while preserving fluid mobile padding.
class GrindPageContainer extends StatelessWidget {
  final Widget child;
  final double? maxWidth;

  const GrindPageContainer({
    super.key,
    required this.child,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final limit = maxWidth ?? GrindLayout.maxContentWidth(context);
    if (!limit.isFinite) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: limit),
        child: child,
      ),
    );
  }
}

/// Keeps fields and metric tiles aligned while allowing them to wrap.
class GrindAdaptiveTiles extends StatelessWidget {
  const GrindAdaptiveTiles({
    super.key,
    required this.minTileWidth,
    required this.children,
  });

  final double minTileWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    const gap = GrindSpacing.sm;
    final scaledWidth =
        minTileWidth * MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + gap) / (scaledWidth + gap))
            .floor()
            .clamp(1, children.length);
        final tileWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }
}

class GrindTrainingHero extends StatelessWidget {
  final Widget child;
  final GrindPhoto photo;
  final double minimumHeight;
  final Alignment? imageAlignment;

  const GrindTrainingHero({
    super.key,
    required this.child,
    this.photo = GrindPhoto.floor,
    this.minimumHeight = 222,
    this.imageAlignment,
  });

  @override
  Widget build(BuildContext context) {
    // Own layer: the clipped photo and gradient are rasterised once and
    // reused while the page scrolls.
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(GrindRadii.hero),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minimumHeight),
          child: Stack(
            children: [
              Positioned.fill(
                child: GrindPhotoView(photo,
                    parallax: true, alignment: imageAlignment),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x73000000),
                        Color(0x2E000000),
                        Color(0xE6000000)
                      ],
                      stops: [0, 0.38, 1],
                    ),
                  ),
                ),
              ),
              Container(
                constraints: BoxConstraints(minHeight: minimumHeight),
                alignment: Alignment.bottomLeft,
                padding: const EdgeInsets.all(20),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared warm surface for cards in both themes.
class GrindSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? accentBorderColor;
  final Color? backgroundColor;
  final double radius;
  final bool elevated;
  final bool emberCorner;
  final bool glass;

  const GrindSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.accentBorderColor,
    this.backgroundColor,
    this.radius = GrindRadii.card,
    this.elevated = false,
    this.emberCorner = false,
    this.glass = false,
  });

  @override
  Widget build(BuildContext context) {
    if (glass) {
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: GlassSurface(
          radius: radius,
          ambient: true,
          floating: true,
          child: onTap == null
              ? Padding(padding: padding, child: child)
              : InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(radius),
                  child: Padding(padding: padding, child: child),
                ),
        ),
      );
    }
    final bg = backgroundColor ??
        (elevated
            ? GrindColors.cardElevatedOf(context)
            : GrindColors.cardOf(context));
    final dark = Theme.of(context).brightness == Brightness.dark;
    final showBorder = accentBorderColor != null && accentBorderColor!.a >= .6;
    final decoration = BoxDecoration(
      color: bg,
      gradient: dark && emberCorner
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [bg, GrindColors.darkEmberCorner],
              stops: const [.35, 1],
            )
          : null,
      borderRadius: BorderRadius.circular(radius),
      border: showBorder
          ? Border.all(color: accentBorderColor!)
          : dark
              ? Border.all(color: GrindColors.darkBorder)
              : null,
    );

    if (onTap == null) {
      return Container(
        margin: margin,
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: padding, child: child),
        ),
      );
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Ink(
            decoration: decoration,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Gives image-led and chart surfaces a consistent dark backdrop in either theme.
class GrindDarkPanel extends StatelessWidget {
  const GrindDarkPanel({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Builder(builder: builder)
          : Theme(
              data: AppTheme.darkTheme.copyWith(
                extensions: Theme.of(context).extensions.values,
              ),
              child: Builder(builder: builder),
            );
}

/// Theme-aware modal bottom sheet drag handle replacing ad-hoc grey bars.
class GrindSheetHandle extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const GrindSheetHandle({
    super.key,
    this.margin = const EdgeInsets.only(bottom: 14),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Container(
        margin: margin,
        width: 42,
        height: 4.5,
        decoration: BoxDecoration(
          color:
              isDark ? GrindColors.darkBorderBright : GrindColors.lightBorder,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

/// Unified section heading with crimson accent pill, title, subtitle, and optional CTA.
class GrindSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final Color? accentColor;

  const GrindSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.actionLabel,
    this.onActionTap,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: GrindText.sectionTitle(context)),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: GrindText.mono(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null)
          trailing!
        else if (actionLabel != null && onActionTap != null)
          TextButton(
            onPressed: onActionTap,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              foregroundColor: accentColor ?? GrindColors.textOf(context),
            ),
            child: Text(
              actionLabel!,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
      ],
    );
  }
}

/// Accessible icon+label status pill (color never sole indicator).
class GrindStatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool compact;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  const GrindStatusBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    this.compact = false,
    this.onTap,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isNeutral = color == GrindColors.neutralMark ||
        color == GrindColors.lightMuted ||
        color == GrindColors.darkMuted;
    final ink = isNeutral ? GrindColors.mutedOf(context) : color;
    final pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: isNeutral
            ? GrindColors.cardElevatedOf(context)
            : GrindColors.accentTintOf(context),
        borderRadius: BorderRadius.circular(GrindRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 11 : 12.5, color: ink),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GrindText.mono(
                context,
                size: compact ? 9.5 : 10.5,
                color: ink,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(
        label: semanticsLabel ?? label,
        child: ExcludeSemantics(child: pill),
      );
    }

    return Semantics(
      button: true,
      label: semanticsLabel ?? label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(GrindRadii.pill),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: ExcludeSemantics(child: pill),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bento stat tile with icon badge, uppercase eyebrow, tabular value, and unit/subtext.
class GrindMetricTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String? sublabel;
  final VoidCallback? onTap;

  const GrindMetricTile({
    super.key,
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    this.sublabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final semanticSummary = sublabel != null && sublabel!.isNotEmpty
        ? '$label: $value, $sublabel'
        : '$label: $value';
    return Semantics(
      button: onTap != null,
      label: semanticSummary,
      child: ExcludeSemantics(
        child: GrindSurfaceCard(
          onTap: onTap,
          emberCorner: true,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GrindText.caption(context),
                    ),
                  ),
                  Icon(icon, size: 15, color: GrindColors.mutedOf(context)),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: GrindText.metric(context, size: 26),
                ),
              ),
              if (sublabel != null && sublabel!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  sublabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GrindText.mono(context, size: 10.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Animated sweep-arc gauge ring used for Steps, Calories, Readiness, and Targets.
class GrindRadialGauge extends StatelessWidget {
  final double progress;
  final double size;
  final double strokeWidth;
  final Color accent;
  final Widget center;
  final String? semanticsLabel;
  final String? semanticsValue;

  const GrindRadialGauge({
    super.key,
    required this.progress,
    required this.center,
    this.size = 132,
    this.strokeWidth = 11,
    this.accent = GrindColors.neutralMark,
    this.semanticsLabel,
    this.semanticsValue,
  });

  @override
  Widget build(BuildContext context) {
    final safeProgress = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0);
    final trackColor = GrindColors.borderOf(context);
    final duration =
        GrindLayout.motionDuration(context, const Duration(milliseconds: 280));
    final gauge = SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: safeProgress),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (_, value, __) => CustomPaint(
          painter: _RadialArcPainter(
            progress: value,
            trackColor: trackColor,
            accentColor: accent,
            strokeWidth: strokeWidth,
          ),
          child: Center(child: center),
        ),
      ),
    );

    if (semanticsLabel == null && semanticsValue == null) {
      return gauge;
    }

    return Semantics(
      label: semanticsLabel,
      value: semanticsValue ?? '${(safeProgress * 100).round()}%',
      readOnly: true,
      child: ExcludeSemantics(child: gauge),
    );
  }
}

class _RadialArcPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color accentColor;
  final double strokeWidth;

  const _RadialArcPainter({
    required this.progress,
    required this.trackColor,
    required this.accentColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    const startAngle = -math.pi * 0.5;
    const sweepTotal = math.pi * 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0.002) {
      final arcRect = Rect.fromCircle(center: center, radius: radius);
      final sweep = sweepTotal * progress;

      final glowPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        arcRect,
        startAngle,
        sweep,
        false,
        glowPaint,
      );

      final fgPaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: sweepTotal,
          colors: [
            Color.lerp(accentColor, Colors.white, 0.22) ?? accentColor,
            accentColor,
          ],
          transform: const GradientRotation(startAngle),
        ).createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        arcRect,
        startAngle,
        sweep,
        false,
        fgPaint,
      );

      if (progress > 0.03 && progress < 0.995) {
        final endAngle = startAngle + sweep;
        final tip = Offset(
          center.dx + radius * math.cos(endAngle),
          center.dy + radius * math.sin(endAngle),
        );
        canvas.drawCircle(
          tip,
          strokeWidth * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RadialArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.accentColor != accentColor;
}

/// Consistent empty state panel with clear icon, title, explanation, and optional CTA.
class GrindEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Shown in place of the drawn illustration.
  final GrindPhoto? photo;

  /// Smaller version for use inside a card.
  final bool compact;

  const GrindEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.photo,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    final art = compact ? 96.0 : 132.0;
    return Padding(
      padding:
          EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 14 : 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (photo case final photo?)
            GrindPhotoThumb(photo, size: compact ? 88 : 112, radius: 56)
          else
            GrindEmptyArt(icon: icon, size: art),
          SizedBox(height: compact ? 10 : 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: compact
                ? GrindText.sectionTitle(context)
                : GrindText.pageTitle(context).copyWith(fontSize: 24),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: muted, height: 1.45),
          ),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: compact ? 14 : 22),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 36),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// The drawn picture used by every empty state.
class GrindEmptyArt extends StatelessWidget {
  const GrindEmptyArt({super.key, required this.icon, this.size = 120});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _EmptyArtPainter(
              ring: GrindColors.textOf(context),
              accent: GrindColors.red,
            ),
            child: Center(
              child: Container(
                width: size * .42,
                height: size * .42,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: GrindColors.ember,
                ),
                child: Icon(icon, size: size * .2, color: Colors.white),
              ),
            ),
          ),
        ),
      );
}

/// GRIND-X empty-state art: an ember glow, orbit rings and weight plates.
class _EmptyArtPainter extends CustomPainter {
  const _EmptyArtPainter({required this.ring, required this.accent});

  final Color ring;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [
          accent.withValues(alpha: .22),
          accent.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ring.withValues(alpha: .14);
    canvas.drawCircle(center, radius * .62, orbit);
    // Dashed outer ring.
    const dashes = 28;
    for (var i = 0; i < dashes; i += 2) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * .86),
        i * 2 * math.pi / dashes,
        math.pi / dashes,
        false,
        orbit,
      );
    }
    // Two plates riding the rings.
    for (final (angle, r, size, alpha) in [
      (-.75, .86, .085, .9),
      (2.3, .62, .06, .55),
      (.9, .86, .045, .35),
    ]) {
      final at = center + Offset(math.cos(angle), math.sin(angle)) * radius * r;
      canvas.drawCircle(
          at, radius * size, Paint()..color = accent.withValues(alpha: alpha));
    }
  }

  @override
  bool shouldRepaint(_EmptyArtPainter old) =>
      old.ring != ring || old.accent != accent;
}

/// Consistent actionable error banner with retry control.
class GrindErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  const GrindErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Retry',
  });

  @override
  Widget build(BuildContext context) {
    return GrindSurfaceCard(
      accentBorderColor: GrindColors.red.withValues(alpha: 0.35),
      backgroundColor: GrindColors.red.withValues(alpha: 0.08),
      radius: GrindRadii.md,
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: GrindColors.red,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: GrindColors.redTextOf(context),
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onRetry,
              child: Text(
                retryLabel,
                style: const TextStyle(
                    color: GrindColors.red, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum GrindSkeletonLayout {
  routine,
  reminders,
  readiness,
  history,
  conversations,
  messages,
  community,
  records,
  notifications,
  calendar,
  timeline,
  volume,
  photo,
  report,
  achievements,
  olderMessages,
  barcodeLookup,
  todayWorkout,
}

class GrindSkeletonState extends StatefulWidget {
  const GrindSkeletonState({
    super.key,
    required this.label,
    required this.layout,
  });

  final String label;
  final GrindSkeletonLayout layout;

  @override
  State<GrindSkeletonState> createState() => _GrindSkeletonState();
}

class _GrindSkeletonState extends State<GrindSkeletonState>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _shimmer = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1450));
  ScrollPosition? _position;
  bool _allowed = false;
  bool _visibilityCheckScheduled = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.isCurrentOf(context) ?? true;
    final ticking = TickerMode.of(context);
    _allowed = route &&
        ticking &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final position = Scrollable.maybeOf(context)?.position;
    if (_position != position) {
      _position?.removeListener(_checkAfterLayout);
      _position = position?..addListener(_checkAfterLayout);
    }
    if (!_allowed) {
      _shimmer.stop();
    } else {
      _checkAfterLayout();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _checkAfterLayout();
    } else {
      _shimmer.stop();
    }
  }

  void _checkAfterLayout() {
    if (_visibilityCheckScheduled) return;
    _visibilityCheckScheduled = true;
    WidgetsBinding.instance.ensureVisualUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityCheckScheduled = false;
      if (!mounted) return;
      final render = context.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(render);
      final visible = render == null ||
          viewport == null ||
          MatrixUtils.transformRect(
                  render.getTransformTo(viewport), render.paintBounds)
              .overlaps(viewport.paintBounds);
      if (_allowed && _foreground && visible) {
        if (!_shimmer.isAnimating) _shimmer.repeat();
      } else {
        _shimmer.stop();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _position?.removeListener(_checkAfterLayout);
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = GrindColors.cardElevatedOf(context);
    final shine = Color.lerp(base, GrindColors.textOf(context), .15)!;
    final bones = _SkeletonContent(layout: widget.layout);
    return Semantics(
      liveRegion: true,
      label: widget.label,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(widget.label, style: GrindText.caption(context)),
            ),
            Flexible(
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  fit: OverflowBoxFit.deferToChild,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _shimmer,
                      child: bones,
                      builder: (context, child) => ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          final x = -2.4 + _shimmer.value * 4.8;
                          return LinearGradient(
                            begin: Alignment(x - .7, -.25),
                            end: Alignment(x + .7, .25),
                            colors: _allowed
                                ? [base, shine, base]
                                : [base, base, base],
                          ).createShader(bounds);
                        },
                        child: child,
                      ),
                    ),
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

class _SkeletonContent extends StatelessWidget {
  const _SkeletonContent({required this.layout});
  final GrindSkeletonLayout layout;

  static Widget _block(double height, {double? width, double radius = 5}) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(radius)),
      );

  static Widget _line(double fraction, [double height = 9]) =>
      FractionallySizedBox(
        widthFactor: fraction,
        alignment: AlignmentDirectional.centerStart,
        child: _block(height),
      );

  static Widget _stack(List<Widget> children) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 9,
        children: children,
      );

  static Widget _row(List<Widget> children) =>
      Row(spacing: 8, children: children);

  static Widget _card(List<Widget> children) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: _stack(children),
      );

  static Widget _entry({double icon = 0, double title = .55}) => _card([
        _row([
          if (icon > 0) _block(icon, width: icon, radius: icon / 2),
          Expanded(child: _stack([_line(title, 12), _line(.83)])),
          _block(16, width: 16),
        ]),
      ]);

  static Widget _tiles(int number, double height, {double radius = 12}) =>
      _row(List.generate(
          number, (_) => Expanded(child: _block(height, radius: radius))));

  @override
  Widget build(BuildContext context) => _stack(switch (layout) {
        GrindSkeletonLayout.routine => [
            _block(46, radius: 12),
            _card([
              _line(.53, 16),
              _line(.29),
              for (var i = 0; i < 4; i++) _tiles(4, 36)
            ]),
            _block(44, radius: 22),
          ],
        GrindSkeletonLayout.todayWorkout => [
            _line(.56, 18),
            _line(.83),
            _line(.55, 48),
          ],
        GrindSkeletonLayout.achievements => [
            _card([_line(.57, 24), _line(.82), _block(6), _tiles(4, 24)]),
            _tiles(3, 42, radius: 22),
            for (var i = 0; i < 2; i++)
              _card([_entry(icon: 40), _line(.34), _block(6)]),
          ],
        GrindSkeletonLayout.olderMessages => [
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: .61,
              child: _block(38, radius: 16),
            ),
          ],
        GrindSkeletonLayout.barcodeLookup => [
            _card([_line(.68, 20), _line(.44), _block(48, radius: 12)]),
            _tiles(2, 56),
            _tiles(2, 56),
          ],
        GrindSkeletonLayout.reminders => [
            _entry(title: .72),
            _card([_line(.36, 13), _line(.22, 30), _tiles(7, 34)]),
            _block(44, radius: 22),
          ],
        GrindSkeletonLayout.readiness => [
            Center(child: _block(172, width: 172, radius: 86)),
            _card([_line(.55, 14), _line(.94), _line(.62)]),
            _card([_line(.37, 14), _line(.69), _line(.54)]),
          ],
        GrindSkeletonLayout.history => [
            _line(.26, 13),
            for (final width in [.63, .46, .72])
              _card([
                _row([
                  _block(52, width: 48, radius: 10),
                  Expanded(child: _stack([_line(width, 14), _line(.82)])),
                  _block(16, width: 12),
                ]),
              ]),
          ],
        GrindSkeletonLayout.conversations => [
            for (final width in [.48, .67, .39, .58])
              _entry(icon: 44, title: width),
          ],
        GrindSkeletonLayout.messages => [
            for (final (alignment, width) in [
              (AlignmentDirectional.centerStart, .67),
              (AlignmentDirectional.centerEnd, .41),
              (AlignmentDirectional.centerStart, .54),
              (AlignmentDirectional.centerEnd, .76),
            ])
              FractionallySizedBox(
                alignment: alignment,
                widthFactor: width,
                child: _block(38, radius: 16),
              ),
          ],
        GrindSkeletonLayout.community => [
            for (var i = 0; i < 2; i++)
              _card([
                _row([
                  _block(36, width: 36, radius: 18),
                  Expanded(child: _stack([_line(.44, 13), _line(.28)]))
                ]),
                _line(.95),
                _line(.73),
                _line(.56),
                _line(.31, 18),
              ]),
          ],
        GrindSkeletonLayout.records => [
            LayoutBuilder(builder: (context, constraints) {
              final columns = (constraints.maxWidth / 220).ceil().clamp(1, 6);
              return _stack([
                for (var row = 0; row < 2; row++)
                  _row([
                    for (var col = 0; col < columns; col++)
                      Expanded(
                        child: SizedBox(
                          height: 150,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _line(.24),
                                const SizedBox(height: 8),
                                _line(.83, 14),
                                const Spacer(),
                                _line(.42, 26),
                                const SizedBox(height: 6),
                                _line(.65),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ]),
              ]);
            }),
          ],
        GrindSkeletonLayout.notifications => [
            for (final width in [.64, .45, .71])
              _card([_line(.25), _line(width, 13), _line(.86)]),
          ],
        GrindSkeletonLayout.calendar => [
            _card([
              _line(.51, 15),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < 7; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _block(45, width: 42, radius: 23),
                    ),
                ],
              ),
            ]),
            _line(.49, 14),
            _line(.42, 44),
            _card([_line(.58, 17), _line(.79), _line(.43), _line(.56)]),
          ],
        GrindSkeletonLayout.timeline => [
            _line(.28, 14),
            for (final width in [.63, .48, .55]) _entry(icon: 34, title: width),
          ],
        GrindSkeletonLayout.volume => [
            _card([_line(.28), _line(.40, 25)]),
            _line(.56, 16),
            for (final width in [.8, .54, .68])
              _card([
                _row([
                  Expanded(child: _line(.7, 13)),
                  _block(10, width: 46),
                ]),
                _line(width, 5),
              ]),
          ],
        GrindSkeletonLayout.photo => [
            _line(.64),
            Center(child: _block(220, width: 220, radius: 110)),
            _block(6, radius: 3),
          ],
        GrindSkeletonLayout.report => [
            _card([_line(.62, 14), _tiles(3, 56)]),
            _card([_line(.72, 14), _tiles(2, 73), _tiles(2, 73)]),
          ],
      });
}

class GrindEntrance extends StatelessWidget {
  const GrindEntrance({super.key, required this.builder});
  final Widget Function(BuildContext, double) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
            ? Duration.zero
            : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => builder(context, value),
      );
}

class GrindOfflineState extends StatelessWidget {
  const GrindOfflineState({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: GrindSurfaceCard(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.cloud_off_outlined, size: 20),
              const SizedBox(width: 10),
              Expanded(
                  child: Text('Offline · Showing data from this device',
                      style: GrindText.caption(context))),
            ],
          ),
        ),
      );
}

class GrindDataNotice extends StatelessWidget {
  const GrindDataNotice({super.key});

  @override
  Widget build(BuildContext context) =>
      context.select<AppState?, bool>((state) => state?.isOnline == false)
          ? const GrindOfflineState()
          : const SizedBox.shrink();
}

/// Slide-out Sidebar Drawer matching GRIND-X navigation architecture with
/// Cardio & Steps, Workout Studio, Library, Plans, Nutrition, Analytics & Social.
class GrindSideMenuDrawer extends StatelessWidget {
  final int currentTabIndex;
  final void Function(int tabIndex) onNavigateTab;
  final VoidCallback? onOpenCardioSteps;
  final VoidCallback onOpenBodyFatGuide;
  final VoidCallback onOpenMyPlans;
  final VoidCallback onOpenPlanBuilder;
  final VoidCallback onOpenSplits;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenStreakLogs;
  final VoidCallback onOpenChamps;
  final VoidCallback onOpenOnboarding;
  final VoidCallback onOpenWorkoutsHistory;
  final VoidCallback onOpenAchievements;
  final VoidCallback onOpenProgressReport;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenActivityHistory;
  final VoidCallback onSignIn;

  const GrindSideMenuDrawer({
    super.key,
    required this.currentTabIndex,
    required this.onNavigateTab,
    this.onOpenCardioSteps,
    required this.onOpenBodyFatGuide,
    required this.onOpenMyPlans,
    required this.onOpenPlanBuilder,
    required this.onOpenSplits,
    required this.onOpenAnalytics,
    required this.onOpenStreakLogs,
    required this.onOpenChamps,
    required this.onOpenOnboarding,
    required this.onOpenWorkoutsHistory,
    required this.onOpenAchievements,
    required this.onOpenProgressReport,
    required this.onOpenSupport,
    required this.onOpenProfile,
    required this.onOpenSettings,
    this.onOpenActivityHistory,
    required this.onSignIn,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = state.isDark;
    final user = state.currentUser;
    final bg = isDark ? GrindColors.darkBg : GrindColors.lightSurface;
    final cardBg = isDark ? GrindColors.darkCard : GrindColors.lightCard;
    final border = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final textColor = isDark ? Colors.white : GrindColors.lightText;
    final isOnline = state.isCloudUser && state.isOnline;
    final statusColor = muted;
    final unread = state.totalUnreadChatCount;
    final pending = state.pendingSyncCount;

    void selectAndRun(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    _DrawerItem item(String label, IconData icon, VoidCallback onTap,
            {bool active = false, int badge = 0}) =>
        (
          label: label,
          icon: icon,
          active: active,
          badge: badge,
          onTap: () => selectAndRun(onTap),
        );

    final sections = <(String, List<_DrawerItem>)>[
      (
        'Train',
        [
          item(BodyFatGuideScreen.title, BodyFatGuideScreen.icon,
              onOpenBodyFatGuide),
          item('Home', Icons.home_outlined, () => onNavigateTab(0),
              active: currentTabIndex == 0),
          item('Workout session', Icons.timer_outlined, () => onNavigateTab(2),
              active: currentTabIndex == 2),
          if (onOpenCardioSteps != null)
            item('Cardio & steps', Icons.directions_run_rounded,
                onOpenCardioSteps!),
          item('Exercise library', Icons.fitness_center_rounded,
              () => onNavigateTab(1),
              active: currentTabIndex == 1),
        ],
      ),
      (
        'Plan',
        [
          item('My plans', Icons.event_note_outlined, onOpenMyPlans,
              active: currentTabIndex == 7),
          item('Plan builder', Icons.edit_calendar_outlined, onOpenPlanBuilder),
          item('Splits', Icons.view_week_outlined, onOpenSplits),
        ],
      ),
      (
        'Track',
        [
          item('Nutrition', Icons.restaurant_outlined, () => onNavigateTab(3),
              active: currentTabIndex == 3),
          item('Analytics', Icons.insights_outlined, onOpenAnalytics,
              active: currentTabIndex == 5),
          if (onOpenActivityHistory != null)
            item('Activity history', Icons.calendar_month_outlined,
                onOpenActivityHistory!),
          item('Workout history', Icons.history_rounded, onOpenWorkoutsHistory),
          item(
              'Weekly report', Icons.assessment_outlined, onOpenProgressReport),
        ],
      ),
      (
        'Community',
        [
          item(
              'Chats & community', Icons.forum_outlined, () => onNavigateTab(4),
              active: currentTabIndex == 4, badge: unread),
          item(
              'Achievements', Icons.military_tech_outlined, onOpenAchievements),
          item('Streak logs', Icons.local_fire_department_outlined,
              onOpenStreakLogs),
          item('Champs & legends', Icons.emoji_events_outlined, onOpenChamps),
        ],
      ),
      (
        'Account',
        [
          item(
              user?.onboardingCompleted == true
                  ? 'Fitness profile'
                  : 'Complete athlete setup',
              Icons.tune_rounded,
              onOpenOnboarding),
          item('My account', Icons.person_outline_rounded, onOpenProfile,
              active: currentTabIndex == 6),
          item('Settings', Icons.settings_outlined, onOpenSettings),
          item('Help & support', Icons.help_outline_rounded, onOpenSupport),
        ],
      ),
    ];

    Widget stat(String value, String label, IconData icon, Color accent) =>
        Expanded(
          child: Semantics(
            label: '$label $value',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 15, color: accent),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(value,
                        maxLines: 1,
                        style: GrindText.metric(context,
                            size: 17, color: textColor)),
                  ),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        );

    final width = math.min(328.0, MediaQuery.sizeOf(context).width * 0.88);

    return Drawer(
      width: width,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(
            start: Radius.circular(GrindRadii.hero)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 10, 6),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Go to Home dashboard',
                    child: InkWell(
                      onTap: () => selectAndRun(() => onNavigateTab(0)),
                      borderRadius: BorderRadius.circular(10),
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                        child: GrindBrandLogo(height: 24, maxWidth: 100),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Semantics(
                        label: isOnline
                            ? 'Online'
                            : 'Offline, changes are saved on this device',
                        child: ExcludeSemantics(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius:
                                  BorderRadius.circular(GrindRadii.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                    isOnline
                                        ? Icons.cloud_done_outlined
                                        : Icons.cloud_off_outlined,
                                    size: 12,
                                    color: statusColor),
                                const SizedBox(width: 5),
                                Text(
                                  isOnline ? 'Online' : 'Offline',
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, size: 20, color: textColor),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      backgroundColor: cardBg,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                children: [
                  // Athlete card: identity plus the three numbers people check.
                  Material(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(GrindRadii.panel),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(GrindRadii.panel),
                      onTap: () => selectAndRun(onOpenProfile),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                GrindUserAvatar(
                                  user: user,
                                  radius: 22,
                                  showOnlineDot: true,
                                  isOnlineDot: isOnline,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user?.name ?? 'Gym Athlete',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        user?.isOfflineGuest == true
                                            ? 'Offline athlete'
                                            : (user?.email ?? 'Athlete'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: muted, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    color: muted, size: 20),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 4),
                              child: Row(
                                children: [
                                  stat(
                                      '${state.currentStreakDays}d',
                                      'Streak',
                                      Icons.local_fire_department_rounded,
                                      GrindColors.neutralMark),
                                  stat(
                                      '${state.totalWorkouts}',
                                      'Workouts',
                                      Icons.fitness_center_rounded,
                                      GrindColors.red),
                                  stat(
                                      '${state.longestStreakDays}d',
                                      'Best',
                                      Icons.emoji_events_outlined,
                                      GrindColors.neutralMark),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (pending > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: GrindColors.neutralMark.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(GrindRadii.md),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.sync_rounded,
                              size: 16, color: GrindColors.mutedOf(context)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$pending change${pending == 1 ? '' : 's'} waiting to sync',
                              style: TextStyle(
                                color: GrindColors.mutedOf(context),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  for (final (title, items) in sections) ...[
                    Padding(
                      padding:
                          const EdgeInsetsDirectional.fromSTEB(6, 18, 6, 6),
                      child: Semantics(
                        header: true,
                        child: Text(
                          title.toUpperCase(),
                          style: GrindText.eyebrow(muted),
                        ),
                      ),
                    ),
                    for (final entry in items)
                      _DrawerRow(
                        item: entry,
                        textColor: textColor,
                        muted: muted,
                        activeBg: isDark
                            ? GrindColors.darkAccentTint
                            : GrindColors.red.withValues(alpha: 0.08),
                      ),
                  ],
                  if (user?.isOfflineGuest == true) ...[
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: () => selectAndRun(onSignIn),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: GrindColors.redTextOf(context),
                        side: BorderSide(color: border),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(GrindRadii.md),
                        ),
                      ),
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: const Text(
                        'Sign in',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _DrawerItem = ({
  String label,
  IconData icon,
  bool active,
  int badge,
  VoidCallback onTap,
});

class _DrawerRow extends StatelessWidget {
  const _DrawerRow({
    required this.item,
    required this.textColor,
    required this.muted,
    required this.activeBg,
  });

  final _DrawerItem item;
  final Color textColor;
  final Color muted;
  final Color activeBg;

  @override
  Widget build(BuildContext context) {
    final active = item.active;
    return Semantics(
      button: true,
      selected: active,
      label:
          item.badge > 0 ? '${item.label}, ${item.badge} unread' : item.label,
      child: ExcludeSemantics(
        child: Material(
          color: active ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(GrindRadii.md),
          child: InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(GrindRadii.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
                child: Row(
                  children: [
                    Icon(item.icon,
                        size: 20, color: active ? GrindColors.red : muted),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        item.label,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 14,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (item.badge > 0)
                      Container(
                        constraints: const BoxConstraints(minWidth: 22),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: GrindColors.red,
                          borderRadius: BorderRadius.circular(GrindRadii.pill),
                        ),
                        child: Text(
                          item.badge > 99 ? '99+' : '${item.badge}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    else if (active)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: GrindColors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ROOK-style loaded barbell: a thin bar with red plates stacked
/// symmetrically. Plates are derived from the working weight per side.
class GrindBarbell extends StatelessWidget {
  const GrindBarbell({
    super.key,
    required this.weight,
    this.isImperial = false,
    this.height = 44,
    this.barColor,
    this.plateColor = GrindColors.red,
  });

  final double weight;
  final bool isImperial;
  final double height;
  final Color? barColor;
  final Color plateColor;

  /// Greedy plate breakdown per side for the given total weight.
  static List<double> platesPerSide(double total, {bool isImperial = false}) {
    final bar = isImperial ? 45.0 : 20.0;
    final sizes = isImperial
        ? const [45.0, 35.0, 25.0, 10.0, 5.0, 2.5]
        : const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
    var side = ((total - bar) / 2).clamp(0.0, 400.0);
    final plates = <double>[];
    for (final p in sizes) {
      while (side + 1e-6 >= p && plates.length < 8) {
        plates.add(p);
        side -= p;
      }
    }
    return plates;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plates = platesPerSide(weight, isImperial: isImperial);
    final label = plates.isEmpty
        ? 'Empty bar'
        : '${plates.map((p) => p % 1 == 0 ? p.toStringAsFixed(0) : p.toString()).join(', ')} per side';
    return Semantics(
      label: 'Barbell loaded: $label',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _BarbellPainter(
            plates: plates,
            maxPlate: isImperial ? 45 : 25,
            barColor: barColor ??
                (isDark ? GrindColors.darkMuted : GrindColors.lightMuted),
            plateColor: plateColor,
          ),
        ),
      ),
    );
  }
}

/// Displays completed working sets with one plate per side per set.
class GrindLiveBarbell extends StatefulWidget {
  const GrindLiveBarbell({super.key, required this.sets, this.addedSet});

  final Map<String, double> sets;
  final String? addedSet;

  @override
  State<GrindLiveBarbell> createState() => _GrindLiveBarbellState();
}

class _GrindLiveBarbellState extends State<GrindLiveBarbell>
    with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 240), value: 1);

  @override
  void didUpdateWidget(covariant GrindLiveBarbell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.addedSet != null &&
        !oldWidget.sets.containsKey(widget.addedSet) &&
        widget.sets.containsKey(widget.addedSet) &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context)) {
      _slide.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.sets.entries.take(8).toList();
    final extra = widget.sets.length - visible.length;
    final maxWeight = widget.sets.values.fold<double>(
        0, (heaviest, weight) => weight > heaviest ? weight : heaviest);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final barColor = GrindColors.mutedOf(context);
    final plateColor = GrindColors.redTextOf(context);
    final barbell = AnimatedBuilder(
      animation: _slide,
      builder: (context, _) => CustomPaint(
        size: const Size(double.infinity, 56),
        painter: _BarbellPainter(
          plates: visible.map((set) => set.value).toList(),
          maxPlate: maxWeight > 0 ? maxWeight : 1,
          barColor: barColor,
          plateColor: plateColor,
          slideIndex: visible.indexWhere((set) => set.key == widget.addedSet),
          slideProgress:
              reduceMotion ? 1 : Curves.easeOutCubic.transform(_slide.value),
          compact: true,
        ),
      ),
    );
    return Semantics(
      label: '${widget.sets.length} completed working sets',
      excludeSemantics: true,
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 416),
          child: extra == 0
              ? barbell
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final label = '+$extra sets';
                    final style = GrindText.mono(context);
                    final measure = TextPainter(
                      text: TextSpan(text: label, style: style),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout();
                    final labelWidth = measure.width.ceilToDouble();
                    measure.dispose();
                    final count = Text(label, style: style);
                    if (constraints.maxWidth < 224 + labelWidth + 8) {
                      return Column(children: [barbell, count]);
                    }
                    return Row(children: [
                      Expanded(child: barbell),
                      const SizedBox(width: 8),
                      count,
                    ]);
                  },
                ),
        ),
      ),
    );
  }
}

class _BarbellPainter extends CustomPainter {
  _BarbellPainter({
    required this.plates,
    required this.maxPlate,
    required this.barColor,
    required this.plateColor,
    this.slideIndex = -1,
    this.slideProgress = 1,
    this.compact = false,
  });

  final List<double> plates;
  final double maxPlate;
  final int slideIndex;
  final double slideProgress;
  final bool compact;
  final Color barColor;
  final Color plateColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (compact) {
      _paintCompact(canvas, size);
      return;
    }
    final cy = size.height / 2;
    final bar = Paint()
      ..color = barColor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(4, cy), Offset(size.width - 4, cy), bar);
    // Collars.
    final collar = Paint()..color = barColor;
    final collarW = 4.0;
    final innerGap = size.width * 0.24;
    for (final x in [innerGap, size.width - innerGap - collarW]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
              x, cy - size.height * 0.18, collarW, size.height * 0.36),
          const Radius.circular(1.5),
        ),
        collar,
      );
    }
    final fill = Paint()..color = plateColor;
    const plateW = 7.0;
    const gap = 2.0;
    void drawSide(bool left) {
      var x = left ? innerGap - gap - plateW : size.width - innerGap + gap;
      for (final (index, p) in plates.indexed) {
        final shift = index == slideIndex
            ? (left ? -1 : 1) * (1 - slideProgress) * plateW * 2
            : 0.0;
        final h = size.height * (0.42 + 0.58 * (p / maxPlate).clamp(0.2, 1.0));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x + shift, cy - h / 2, plateW, h),
            const Radius.circular(2),
          ),
          fill,
        );
        x += left ? -(plateW + gap) : plateW + gap;
      }
    }

    drawSide(true);
    drawSide(false);
  }

  void _paintCompact(Canvas canvas, Size size) {
    final center = size.width / 2;
    final cy = size.height / 2;
    final plateWidth = ((center - 27) / 8 - 2).clamp(9.0, 13.0);
    const gap = 2.0;
    const sleeveTip = 16.0;
    const collarWidth = 5.0;
    final stack = plates.length * (plateWidth + gap);
    final collar = (center - stack - sleeveTip - collarWidth).clamp(14.0, 40.0);
    final end = math.min(center - 4, collar + collarWidth + stack + sleeveTip);
    final metal = Paint()..color = barColor;
    final plate = Paint()..color = plateColor;
    final bevel = Paint()..color = Colors.white.withValues(alpha: .32);

    void block(double x, double width, double height, Paint paint) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, cy - height / 2, width, height),
          const Radius.circular(2),
        ),
        paint,
      );
    }

    block(center - end, end * 2, 4, metal);
    for (final direction in [-1, 1]) {
      double x(double distance, double width) =>
          direction < 0 ? center - distance - width : center + distance;

      final sleeveLength = end - collar;
      block(x(collar, sleeveLength), sleeveLength, 9, metal);
      block(x(collar, collarWidth), collarWidth, 19, metal);
      block(x(end - 3, 3), 3, 12, metal);
      for (final (i, weight) in plates.indexed) {
        final travel = i == slideIndex ? 1 - slideProgress : 0.0;
        final distance = collar + collarWidth + gap + i * (plateWidth + gap);
        final shift = (end - distance - plateWidth - 2).clamp(0.0, sleeveTip);
        final edge = x(distance + travel * shift, plateWidth);
        final height = 17 + 34 * (weight / maxPlate).clamp(0.0, 1.0);
        block(edge, plateWidth, height, plate);
        canvas.drawLine(Offset(edge + 2, cy - height / 2 + 3),
            Offset(edge + 2, cy + height / 2 - 3), bevel);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarbellPainter old) =>
      old.slideIndex != slideIndex ||
      old.slideProgress != slideProgress ||
      old.maxPlate != maxPlate ||
      old.compact != compact ||
      old.plates.length != plates.length ||
      old.barColor != barColor ||
      old.plateColor != plateColor ||
      !_listEquals(old.plates, plates);

  static bool _listEquals(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// ROOK coach dial: a ring of fine ticks where the elapsed share is lit in
/// [activeColor]; the remaining ticks stay dim.
class GrindTickRing extends StatelessWidget {
  const GrindTickRing({
    super.key,
    required this.progress,
    required this.child,
    this.size = 240,
    this.activeColor = GrindColors.red,
    this.inactiveColor = const Color(0x40FFFFFF),
    this.ticks = 72,
    this.discColor,
  });

  final double progress;
  final Widget child;
  final double size;
  final Color activeColor;
  final Color inactiveColor;
  final int ticks;

  /// When set, the dial sits on a solid disc (ROOK rest timer).
  final Color? discColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TickRingPainter(
          progress: progress.clamp(0.0, 1.0),
          activeColor: activeColor,
          inactiveColor: inactiveColor,
          ticks: ticks,
          discColor: discColor,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _TickRingPainter extends CustomPainter {
  _TickRingPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.ticks,
    this.discColor,
  });

  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final int ticks;
  final Color? discColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (discColor != null) {
      canvas.drawCircle(c, size.width / 2, Paint()..color = discColor!);
    }
    final outer = size.width / 2 - (discColor != null ? 16 : 2);
    final lit = (ticks * progress).round();
    final paint = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < ticks; i++) {
      final a = -math.pi / 2 + (2 * math.pi * i / ticks);
      final major = i % 6 == 0;
      final inner = outer - (major ? 16 : 10);
      paint.color = i < lit ? activeColor : inactiveColor;
      canvas.drawLine(
        c + Offset(math.cos(a) * inner, math.sin(a) * inner),
        c + Offset(math.cos(a) * outer, math.sin(a) * outer),
        paint,
      );
    }
    // Inner disc.
    canvas.drawCircle(
      c,
      outer - 26,
      Paint()
        ..color = const Color(0x14FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _TickRingPainter old) =>
      old.progress != progress ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor;
}

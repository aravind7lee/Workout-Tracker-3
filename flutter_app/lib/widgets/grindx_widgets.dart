import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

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
      child: Image.asset(
        'assets/images/logo.png',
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
                    text: 'X', style: TextStyle(color: GrindColors.brandTeal)),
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

  static Uint8List? tryDecodeDataUri(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (!raw.startsWith('data:image')) return null;
    final comma = raw.indexOf(',');
    if (comma < 0 || comma + 1 >= raw.length) return null;
    try {
      return base64Decode(raw.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final rawImg = user?.profileImage?.trim() ?? '';
    final memBytes = tryDecodeDataUri(rawImg);
    final isHttp =
        rawImg.startsWith('http://') || rawImg.startsWith('https://');
    final initials = initialsFor(user?.name);
    final ring = borderColor ?? GrindColors.red.withValues(alpha: 0.6);

    Widget avatarContent;
    if (memBytes != null) {
      avatarContent = Image.memory(
        memBytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            _InitialsAvatar(size: size, initials: initials, radius: radius),
      );
    } else if (isHttp) {
      avatarContent = Image.network(
        rawImg,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            _InitialsAvatar(size: size, initials: initials, radius: radius),
      );
    } else {
      avatarContent =
          _InitialsAvatar(size: size, initials: initials, radius: radius);
    }

    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: borderWidth),
      ),
      child: ClipOval(child: avatarContent),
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
              color: isOnlineDot ? GrindColors.emerald : GrindColors.amber,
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

class GrindTrainingHero extends StatelessWidget {
  final Widget child;
  final String asset;
  final double minimumHeight;
  final Alignment imageAlignment;

  const GrindTrainingHero({
    super.key,
    required this.child,
    this.asset = 'assets/images/training-floor.jpg',
    this.minimumHeight = 222,
    this.imageAlignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(GrindRadii.hero),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minimumHeight),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: imageAlignment,
                excludeFromSemantics: true,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x33000000),
                      Color(0x8C000000),
                      Color(0xF5000000)
                    ],
                    stops: [0, 0.5, 1],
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
    );
  }
}

/// Unified bento surface card matching GRIND-X True Black obsidian / studio tokens.
class GrindSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? accentBorderColor;
  final Color? backgroundColor;
  final List<Color>? gradientColors;
  final double radius;
  final bool elevated;
  final Color? glowColor;

  const GrindSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.accentBorderColor,
    this.backgroundColor,
    this.gradientColors,
    this.radius = GrindRadii.card,
    this.elevated = false,
    this.glowColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ??
        (elevated
            ? GrindColors.cardElevatedOf(context)
            : GrindColors.cardOf(context));
    // Flat ROOK surfaces: tinted gradients/glows collapse to the base fill and
    // only strong (selection/state) accent borders are drawn.
    final resolvedGradient = gradientColors;
    final showBorder = accentBorderColor != null && accentBorderColor!.a >= 0.6;
    final flatTint = resolvedGradient != null && resolvedGradient.isNotEmpty
        ? Color.alphaBlend(
            resolvedGradient.first.withValues(
                alpha: (resolvedGradient.first.a * 0.6).clamp(0.0, 1.0)),
            bg)
        : bg;

    final decoration = BoxDecoration(
      color: flatTint,
      borderRadius: BorderRadius.circular(radius),
      border:
          showBorder ? Border.all(color: accentBorderColor!, width: 1.4) : null,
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
    final pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 11 : 12.5, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GrindText.mono(
                context,
                size: compact ? 9.5 : 10.5,
                color: color,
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
                  Icon(icon, size: 15, color: accent),
                ],
              ),
              const SizedBox(height: 14),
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
    this.accent = GrindColors.cyan,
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

  const GrindEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final muted = GrindColors.mutedOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: GrindColors.cardOf(context),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: GrindColors.textOf(context)),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GrindText.pageTitle(context).copyWith(fontSize: 24),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: muted, height: 1.45),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 22),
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

/// Consistent loading placeholder panel.
class GrindLoadingState extends StatelessWidget {
  final String message;

  const GrindLoadingState({super.key, this.message = 'Loading...'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                  strokeWidth: 2.8, color: GrindColors.red),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: GrindText.caption(context),
            ),
          ],
        ),
      ),
    );
  }
}

class GrindSkeletonState extends StatelessWidget {
  const GrindSkeletonState({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: label,
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: GrindText.caption(context)),
              const SizedBox(height: 12),
              for (final height in [72.0, 56.0, 56.0])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GrindSurfaceCard(child: SizedBox(height: height - 32)),
                ),
            ],
          ),
        ),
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
  final VoidCallback onLogout;

  const GrindSideMenuDrawer({
    super.key,
    required this.currentTabIndex,
    required this.onNavigateTab,
    this.onOpenCardioSteps,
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
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isDark = state.isDark;
    final user = state.currentUser;
    final bg = isDark ? GrindColors.darkDrawerBg : GrindColors.lightSurface;
    final cardBg = isDark ? GrindColors.darkDrawerCard : GrindColors.lightCard;
    final border =
        isDark ? GrindColors.darkDrawerBorder : GrindColors.lightBorder;
    final muted = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final textColor = isDark ? Colors.white : GrindColors.lightText;
    final isOnline = state.isCloudUser && state.isOnline;

    void selectAndRun(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    final navItems = <({
      String label,
      IconData icon,
      bool active,
      VoidCallback onTap,
    })>[
      (
        label: 'Home',
        icon: Icons.home_outlined,
        active: currentTabIndex == 0,
        onTap: () => selectAndRun(() => onNavigateTab(0)),
      ),
      (
        label: 'Workout Session',
        icon: Icons.bolt_rounded,
        active: currentTabIndex == 2,
        onTap: () => selectAndRun(() => onNavigateTab(2)),
      ),
      if (onOpenCardioSteps != null)
        (
          label: 'Cardio & Steps',
          icon: Icons.directions_run_rounded,
          active: false,
          onTap: () => selectAndRun(onOpenCardioSteps!),
        ),
      (
        label: 'Library',
        icon: Icons.fitness_center_rounded,
        active: currentTabIndex == 1,
        onTap: () => selectAndRun(() => onNavigateTab(1)),
      ),
      (
        label: 'My Plans',
        icon: Icons.calendar_today_outlined,
        active: false,
        onTap: () => selectAndRun(onOpenMyPlans),
      ),
      (
        label: 'Plan Builder',
        icon: Icons.track_changes_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenPlanBuilder),
      ),
      (
        label: 'Splits',
        icon: Icons.bar_chart_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenSplits),
      ),
      (
        label: 'Nutrition Tracker',
        icon: Icons.restaurant_outlined,
        active: currentTabIndex == 3,
        onTap: () => selectAndRun(() => onNavigateTab(3)),
      ),
      (
        label: 'Analytics',
        icon: Icons.trending_up_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenAnalytics),
      ),
      (
        label: 'Streak Logs',
        icon: Icons.local_fire_department_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenStreakLogs),
      ),
      (
        label: 'Champs',
        icon: Icons.emoji_events_outlined,
        active: false,
        onTap: () => selectAndRun(onOpenChamps),
      ),
      (
        label: 'Chats & Community',
        icon: Icons.forum_outlined,
        active: currentTabIndex == 4,
        onTap: () => selectAndRun(() => onNavigateTab(4)),
      ),
      (
        label: user?.onboardingCompleted == true
            ? 'Fitness Profile (8 Steps)'
            : 'Complete 8-Step Setup',
        icon: Icons.auto_awesome_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenOnboarding),
      ),
      (
        label: 'Workout History',
        icon: Icons.history_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenWorkoutsHistory),
      ),
      (
        label: 'Achievements',
        icon: Icons.military_tech_outlined,
        active: false,
        onTap: () => selectAndRun(onOpenAchievements),
      ),
      (
        label: 'Weekly Report',
        icon: Icons.assessment_outlined,
        active: false,
        onTap: () => selectAndRun(onOpenProgressReport),
      ),
      (
        label: 'Help & Support',
        icon: Icons.support_agent_rounded,
        active: false,
        onTap: () => selectAndRun(onOpenSupport),
      ),
    ];

    return Drawer(
      width: 312,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: border)),
              ),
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
                        child: GrindBrandLogo(height: 26, maxWidth: 110),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (isOnline
                                  ? GrindColors.emerald
                                  : GrindColors.amber)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: (isOnline
                                    ? GrindColors.emerald
                                    : GrindColors.amber)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isOnline
                                    ? GrindColors.emerald
                                    : GrindColors.amber,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isOnline ? 'ONLINE' : 'OFFLINE',
                              style: TextStyle(
                                color: isOnline
                                    ? GrindColors.emerald
                                    : GrindColors.amber,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, size: 20, color: muted),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      backgroundColor: cardBg,
                      side: BorderSide(color: border),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                children: [
                  ...navItems.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Semantics(
                        button: true,
                        selected: item.active,
                        label: item.label,
                        child: InkWell(
                          onTap: item.onTap,
                          borderRadius: BorderRadius.circular(14),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 10),
                              decoration: BoxDecoration(
                                color: item.active
                                    ? (isDark
                                        ? GrindColors.darkDrawerActive
                                        : GrindColors.red
                                            .withValues(alpha: 0.08))
                                    : cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: item.active
                                      ? GrindColors.red.withValues(alpha: 0.45)
                                      : border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: item.active
                                          ? GrindColors.red
                                              .withValues(alpha: 0.16)
                                          : (isDark
                                              ? GrindColors.darkDrawerIcon
                                              : GrindColors.lightBg),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      item.icon,
                                      size: 17,
                                      color:
                                          item.active ? GrindColors.red : muted,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: item.active
                                            ? textColor
                                            : (isDark
                                                ? GrindColors.darkTextSecondary
                                                : textColor),
                                      ),
                                    ),
                                  ),
                                  if (item.active)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: GrindColors.red,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: GrindColors.red
                                                .withValues(alpha: 0.7),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  Divider(height: 1, color: border),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            GrindUserAvatar(
                              user: user,
                              radius: 22,
                              showOnlineDot: true,
                              isOnlineDot: isOnline,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user?.name ?? 'Gym Athlete',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    user?.email ?? 'offline@grindx.local',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: GrindColors.red
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: GrindColors.red
                                            .withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Text(
                                      user?.isOfflineGuest == true
                                          ? 'OFFLINE ATHLETE'
                                          : 'PREMIUM ATHLETE',
                                      style: const TextStyle(
                                        color: GrindColors.red,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => selectAndRun(onOpenStreakLogs),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  GrindColors.amber.withValues(alpha: 0.16),
                                  GrindColors.blue.withValues(alpha: 0.1),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    GrindColors.amber.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: GrindColors.amber
                                        .withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.local_fire_department_rounded,
                                    color: GrindColors.amber,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Streak',
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${state.currentStreakDays}d Active',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    color: muted, size: 18),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Divider(height: 1, color: border),
                        const SizedBox(height: 6),
                        _DrawerActionTile(
                          icon: Icons.account_circle_outlined,
                          label: 'My Account',
                          textColor: textColor,
                          muted: muted,
                          onTap: () => selectAndRun(onOpenProfile),
                        ),
                        _DrawerActionTile(
                          icon: Icons.settings_outlined,
                          label: 'Settings',
                          textColor: textColor,
                          muted: muted,
                          onTap: () => selectAndRun(onOpenSettings),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          onPressed: () => selectAndRun(onLogout),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: GrindColors.red,
                            side: BorderSide(color: border),
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.logout_rounded, size: 17),
                          label: const Text(
                            'LOG OUT',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? GrindColors.darkDrawerQuote
                          : GrindColors.lightCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.bolt_rounded,
                                color: GrindColors.red, size: 14),
                            SizedBox(width: 5),
                            Text(
                              'DAILY GRIND',
                              style: TextStyle(
                                color: GrindColors.red,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '"The pain you feel today will be the strength you feel tomorrow. Grind harder."',
                          style: TextStyle(
                            color: muted,
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color textColor;
  final Color muted;
  final VoidCallback onTap;

  const _DrawerActionTile({
    required this.icon,
    required this.label,
    required this.textColor,
    required this.muted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 18, color: muted),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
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

class _BarbellPainter extends CustomPainter {
  _BarbellPainter({
    required this.plates,
    required this.maxPlate,
    required this.barColor,
    required this.plateColor,
  });

  final List<double> plates;
  final double maxPlate;
  final Color barColor;
  final Color plateColor;

  @override
  void paint(Canvas canvas, Size size) {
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
      for (final p in plates) {
        final h = size.height * (0.42 + 0.58 * (p / maxPlate).clamp(0.2, 1.0));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, cy - h / 2, plateW, h),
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

  @override
  bool shouldRepaint(covariant _BarbellPainter old) =>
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

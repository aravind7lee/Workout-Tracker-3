import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'auth_screen.dart';
import 'main_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished});

  final VoidCallback? onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) _scheduleRoute();
    });
  bool _hasRouted = false;
  bool _imagesWarmed = false;

  void _scheduleRoute() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasRouted || !_entrance.isCompleted) return;
      final state = context.read<AppState>();
      if (!state.initialized) return;
      _hasRouted = true;
      final finished = widget.onFinished;
      if (finished != null) {
        finished();
        return;
      }
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, __, ___) =>
              state.isLoggedIn ? const MainShell() : const AuthScreen(),
          transitionDuration: GrindLayout.motionDuration(
            context,
            const Duration(milliseconds: 260),
          ),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_imagesWarmed) {
      _imagesWarmed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        precacheImage(grindTrainingFloorImage, context, onError: (_, __) {});
        precacheImage(grindStrengthImage, context, onError: (_, __) {});
        precacheImage(grindLogoImage, context, onError: (_, __) {});
        // Thumbnails used in lists decode at small sizes; warm them too.
        precacheImage(
            const ResizeImage(
                AssetImage('assets/images/strength-equipment.jpg'),
                width: 160),
            context,
            onError: (_, __) {});
      });
    }
    if (GrindLayout.reduceMotion(context)) {
      _entrance.value = 1;
    } else if (_entrance.isDismissed) {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = context.select((AppState state) => state.initialized);
    if (ready && _entrance.isCompleted && !_hasRouted) _scheduleRoute();
    return Scaffold(
      backgroundColor: const Color(0xFF100D0C),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, .18),
            radius: .83,
            colors: [Color(0xFF462018), Color(0xFF18100E), Color(0xFF100D0C)],
            stops: [0, .62, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: AnimatedBuilder(
                  animation: _entrance,
                  child: RepaintBoundary(
                    child: Semantics(
                      header: true,
                      label: 'GrindX',
                      excludeSemantics: true,
                      child: const GrindBrandLogo(height: 85, maxWidth: 210),
                    ),
                  ),
                  builder: (context, child) {
                    final settled =
                        Curves.easeOutCubic.transform(_entrance.value);
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: settled,
                          child: Transform.scale(
                            scale: .92 + .08 * settled,
                            child: CustomPaint(
                              size: const Size.square(254),
                              painter: const _LaunchPlatePainter(),
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: settled,
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, .0013)
                              ..rotateX((1 - settled) * .30),
                            child: child,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (!ready)
                const Align(
                  alignment: Alignment(0, .79),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Opening GrindX',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LaunchPlatePainter extends CustomPainter {
  const _LaunchPlatePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 6;
    final plate = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4A3028), Color(0xFF1D1614), Color(0xFF2A1A16)],
          ).createShader(plate));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF6C4134);
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(
        center, radius - 7, ring..color = const Color(0xFF36241E));
    canvas.drawArc(
        plate.deflate(3),
        -2.65,
        .82,
        false,
        ring
          ..color = const Color(0xFFD85B40)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_LaunchPlatePainter oldDelegate) => false;
}

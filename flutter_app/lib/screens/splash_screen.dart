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
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ColorFiltered(
            colorFilter: grindMonochrome,
            child: Image(
              image: grindStrengthImage,
              fit: BoxFit.cover,
              alignment: Alignment(.22, 0),
              excludeFromSemantics: true,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x99100D0C),
                  Color(0xD9100D0C),
                  Color(0xFF100D0C)
                ],
                stops: [0, .47, .91],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AnimatedBuilder(
                    animation: _entrance,
                    child: const GrindBrandLogo(height: 72, maxWidth: 248),
                    builder: (context, child) {
                      final progress =
                          Curves.easeOutCubic.transform(_entrance.value);
                      return Opacity(
                        opacity: progress,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - progress)),
                          child: child,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: 48,
                    height: 3,
                    color: GrindColors.red,
                  ),
                  if (!ready) ...[
                    const SizedBox(height: 12),
                    const Text('Opening GrindX',
                        style: TextStyle(color: Colors.white70)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

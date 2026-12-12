import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'auth_screen.dart';
import 'main_shell.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback? onFinished;

  const SplashScreen({super.key, this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _progressAnimation;
  bool _hasRouted = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _progressAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _attemptRoute();
      }
    });

    _controller.forward();
  }

  void _attemptRoute() {
    if (!mounted || _hasRouted) return;
    final appState = context.read<AppState>();
    if (!appState.initialized || !_controller.isCompleted) return;

    _hasRouted = true;
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }

    final Widget destination =
        appState.isLoggedIn ? const MainShell() : const AuthScreen();
    final transitionDuration = GrindLayout.motionDuration(
      context,
      const Duration(milliseconds: 260),
    );
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => destination,
        transitionDuration: transitionDuration,
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GrindLayout.reduceMotion(context) && !_controller.isCompleted) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    if (appState.initialized && _controller.isCompleted && !_hasRouted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _attemptRoute());
    }
    return Scaffold(
      backgroundColor: GrindColors.darkBg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, 1.02),
            radius: 0.94,
            colors: [Color(0xFFD73523), Color(0xFF4E130D), Color(0xFF090807)],
            stops: [0, 0.36, 0.85],
          ),
        ),
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: ScaleTransition(
                    scale: _scaleAnimation,
                    child: Semantics(
                      header: true,
                      label: 'GrindX',
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 174,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 26,
                left: 0,
                right: 0,
                child: Center(
                  child: SizedBox(
                    width: 106,
                    child: AnimatedBuilder(
                      animation: _progressAnimation,
                      builder: (_, __) => LinearProgressIndicator(
                        semanticsLabel: 'Opening GrindX',
                        value: _progressAnimation.value,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(4),
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                    ),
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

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

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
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

    final Widget destination = appState.isLoggedIn ? const MainShell() : const AuthScreen();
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? GrindColors.darkText : GrindColors.lightText;
    final mutedColor = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final borderColor = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final cardColor = isDark ? GrindColors.darkCard : GrindColors.lightCard;

    if (appState.initialized && _controller.isCompleted && !_hasRouted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _attemptRoute());
    }

    return Scaffold(
      backgroundColor: isDark ? GrindColors.darkBg : GrindColors.lightBg,
      body: Container(
        decoration: isDark
            ? const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.25),
                  radius: 1.05,
                  colors: [
                    Color(0xFF1F060C),
                    GrindColors.darkBg,
                  ],
                ),
              )
            : null,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ScaleTransition(
                      scale: _scaleAnimation,
                      child: Container(
                        width: 248,
                        height: 114,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                        decoration: BoxDecoration(
                          gradient: isDark
                              ? const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    GrindColors.darkHeroCrimson,
                                    GrindColors.darkCard,
                                  ],
                                )
                              : null,
                          color: isDark ? null : cardColor,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: GrindColors.red.withValues(alpha: isDark ? 0.50 : 0.25),
                            width: 1.3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: GrindColors.red.withValues(alpha: isDark ? 0.34 : 0.14),
                              blurRadius: 42,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.fitness_center_rounded,
                            size: 54,
                            color: GrindColors.red,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'GRIND-X WORKOUT TRACKER',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'PERFORMANCE STRENGTH • CARDIO • NUTRITION',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 36),
                    SizedBox(
                      width: 220,
                      child: AnimatedBuilder(
                        animation: _progressAnimation,
                        builder: (context, _) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: _progressAnimation.value,
                              minHeight: 5,
                              backgroundColor: borderColor,
                              valueColor: const AlwaysStoppedAnimation<Color>(GrindColors.red),
                            ),
                          );
                        },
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

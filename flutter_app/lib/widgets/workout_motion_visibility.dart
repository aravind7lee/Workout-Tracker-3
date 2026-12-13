import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

/// Suspends workout effects while their route, app or scroll region is hidden.
mixin WorkoutMotionVisibility<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  ScrollPosition? _position;
  bool _queued = false;
  bool _visible = false;
  bool _routeVisible = false;
  bool _foreground = true;

  bool get workoutMotionVisible => _visible && _routeVisible && _foreground;

  void workoutMotionVisibilityChanged();

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    final lifecycle = binding.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeVisible = ModalRoute.isCurrentOf(context) ?? true;
    final next = TickerMode.of(context) && routeVisible;
    if (_routeVisible != next) {
      _routeVisible = next;
      workoutMotionVisibilityChanged();
    }
    final position = Scrollable.maybeOf(context)?.position;
    if (_position != position) {
      _position?.removeListener(checkWorkoutMotionViewport);
      _position = position?..addListener(checkWorkoutMotionViewport);
    }
    checkWorkoutMotionViewport();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    workoutMotionVisibilityChanged();
    if (_foreground) checkWorkoutMotionViewport();
  }

  void checkWorkoutMotionViewport() {
    if (_queued) return;
    _queued = true;
    final binding = WidgetsBinding.instance;
    binding.ensureVisualUpdate();
    binding.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted) return;
      final render = context.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(render);
      final next = render != null &&
          (viewport == null ||
              MatrixUtils.transformRect(
                      render.getTransformTo(viewport), render.paintBounds)
                  .overlaps(viewport.paintBounds));
      if (_visible == next) return;
      _visible = next;
      workoutMotionVisibilityChanged();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _position?.removeListener(checkWorkoutMotionViewport);
    super.dispose();
  }
}

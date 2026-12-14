import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Reports when a painter leaves the nearest scroll viewport. Checks after
/// layout so a scroll callback never starts or stops work during layout.
mixin VisualViewport<T extends StatefulWidget> on State<T> {
  ScrollPosition? _position;
  var _scheduled = false;
  var _inside = true;

  bool get insideVisualViewport => _inside;

  bool get tracksVisualViewport => true;

  void visualViewportChanged();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position =
        tracksVisualViewport ? Scrollable.maybeOf(context)?.position : null;
    if (position != _position) {
      _position?.removeListener(_scheduleViewportCheck);
      _position = position;
      _position?.addListener(_scheduleViewportCheck);
    }
    if (tracksVisualViewport) _scheduleViewportCheck();
  }

  void checkVisualViewport() {
    final render = context.findRenderObject();
    if (render is! RenderBox || !render.hasSize || !render.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(render);
    final inside = viewport == null ||
        viewport.paintBounds.overlaps(
          MatrixUtils.transformRect(
              render.getTransformTo(viewport), render.paintBounds),
        );
    if (_inside == inside) return;
    _inside = inside;
    visualViewportChanged();
  }

  void _scheduleViewportCheck() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) checkVisualViewport();
    });
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleViewportCheck);
    super.dispose();
  }
}

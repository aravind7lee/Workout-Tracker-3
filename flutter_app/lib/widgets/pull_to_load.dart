import 'package:flutter/semantics.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PullToLoad extends StatefulWidget {
  const PullToLoad(
      {super.key,
      required this.onRefresh,
      required this.child,
      this.refreshSucceeded});

  final RefreshCallback onRefresh;
  final Widget child;
  final bool Function()? refreshSucceeded;

  @override
  State<PullToLoad> createState() => _PullToLoadState();
}

class _PullToLoadState extends State<PullToLoad> {
  final _indicator = GlobalKey<RefreshIndicatorState>();
  final _pull = ValueNotifier(0.0);
  RefreshIndicatorStatus? _status;
  bool? _success;
  Timer? _dismiss;

  @override
  void dispose() {
    _dismiss?.cancel();
    _pull.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    _dismiss?.cancel();
    setState(() => _success = null);
    var success = false;
    try {
      await widget.onRefresh();
      success = widget.refreshSucceeded?.call() ?? true;
    } catch (_) {
      success = false;
    }
    if (!mounted) return;
    setState(() => _success = success);
    _dismiss = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _success = null);
    });
  }

  bool _scroll(ScrollNotification note) {
    if (note.depth == 0 && note.metrics.axis == Axis.vertical) {
      if (note is OverscrollNotification &&
          note.dragDetails != null &&
          note.metrics.extentBefore == 0) {
        _pull.value = (_pull.value - note.overscroll / 100).clamp(0.0, 1.0);
      }
      if (note is ScrollUpdateNotification &&
          note.dragDetails != null &&
          note.metrics.pixels < note.metrics.minScrollExtent) {
        _pull.value =
            ((note.metrics.minScrollExtent - note.metrics.pixels) / 100)
                .clamp(0.0, 1.0);
      }
      if (note is ScrollEndNotification) _pull.value = 0;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Refresh'): () =>
              _indicator.currentState?.show(),
        },
        child: Stack(children: [
          NotificationListener<ScrollNotification>(
            onNotification: _scroll,
            child: RefreshIndicator.noSpinner(
              key: _indicator,
              onRefresh: _refresh,
              onStatusChange: (status) {
                if (status == RefreshIndicatorStatus.drag) _dismiss?.cancel();
                setState(() {
                  _status = status;
                  if (status == RefreshIndicatorStatus.drag) _success = null;
                });
              },
              child: widget.child,
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 8 + MediaQuery.paddingOf(context).top,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _pull,
                builder: (context, pull, _) {
                  final loading = _status == RefreshIndicatorStatus.refresh ||
                      _status == RefreshIndicatorStatus.snap;
                  final dragging = _status == RefreshIndicatorStatus.drag ||
                      _status == RefreshIndicatorStatus.armed;
                  if (!loading && !dragging && _success == null) {
                    return const SizedBox.shrink();
                  }
                  final label = _success == true
                      ? 'Up to date'
                      : _success == false
                          ? 'Could not refresh'
                          : loading
                              ? 'Refreshing…'
                              : _status == RefreshIndicatorStatus.armed
                                  ? 'Release to refresh'
                                  : 'Pull to refresh';
                  final count =
                      loading || _success != null ? 4 : (pull * 4).ceil();
                  return Center(
                      child: Material(
                    color: GrindColors.cardOf(context),
                    elevation: 4,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                            width: 112,
                            height: 30,
                            child: CustomPaint(
                                painter: _RefreshBarbell(
                                    count,
                                    GrindColors.textOf(context),
                                    GrindColors.redTextOf(context)))),
                        Semantics(liveRegion: !dragging, child: Text(label)),
                      ]),
                    ),
                  ));
                },
              ),
            ),
          ),
        ]),
      );
}

class _RefreshBarbell extends CustomPainter {
  const _RefreshBarbell(this.count, this.ink, this.accent);
  final int count;
  final Color ink, accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawLine(
        Offset(2, center.dy),
        Offset(size.width - 2, center.dy),
        Paint()
          ..color = ink
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
    for (var i = 0; i < count; i++) {
      for (final side in [-1, 1]) {
        final rect = Rect.fromCenter(
            center: center + Offset(side * (19 + i * 7), 0),
            width: 5,
            height: 27 - i * 4);
        canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(2)),
            Paint()..color = accent);
      }
    }
  }

  @override
  bool shouldRepaint(_RefreshBarbell old) =>
      old.count != count || old.ink != ink || old.accent != accent;
}

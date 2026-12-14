import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Runs small pieces of work one at a time while nothing is moving on screen,
/// so building heavy content never lands on a tap or a scroll.
class GrindIdleWork {
  /// [step] does one piece and returns whether more is left.
  GrindIdleWork(this.step, {Duration delay = const Duration(milliseconds: 250)})
      : _gap = delay {
    _wait();
  }

  final bool Function() step;
  final Duration _gap;
  Timer? _timer;

  void _wait() => _timer = Timer(_gap, () {
        if (SchedulerBinding.instance.hasScheduledFrame || step()) _wait();
      });

  void cancel() => _timer?.cancel();
}

/// A page-long list that shows its first screen at once and prepares the
/// cards below it while the page is at rest.
class GrindWarmList extends StatefulWidget {
  const GrindWarmList({
    super.key,
    required this.children,
    this.padding,
    this.physics,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;

  @override
  State<GrindWarmList> createState() => _GrindWarmListState();
}

class _GrindWarmListState extends State<GrindWarmList> {
  double _ahead = RenderAbstractViewport.defaultCacheExtent;
  GrindIdleWork? _work;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden tabs prepare their first screen only.
    if (!TickerMode.valuesOf(context).enabled) {
      _work?.cancel();
      _work = null;
    } else {
      _work ??= GrindIdleWork(() {
        setState(() => _ahead += 450);
        return _ahead < 7000;
      });
    }
  }

  @override
  void dispose() {
    _work?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
        physics: widget.physics,
        padding: widget.padding,
        scrollCacheExtent: ScrollCacheExtent.pixels(_ahead),
        children: widget.children,
      );
}

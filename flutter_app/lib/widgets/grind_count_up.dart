import 'package:flutter/material.dart';

/// A number that counts from its old value to its new one when it changes.
///
/// It does not animate on first build or on rebuilds with the same value,
/// and jumps straight to the new value when reduced motion is on.
class GrindCountUp extends StatefulWidget {
  const GrindCountUp({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.semanticsLabel,
  });

  final num value;

  /// Turns the number shown at each frame into text, e.g. `'$v kcal'`.
  final String Function(num value) format;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// Read by screen readers instead of the moving number.
  final String? semanticsLabel;

  /// 12,345 style grouping for whole numbers.
  static String grouped(num value) {
    final digits = value.round().abs().toString();
    final out = StringBuffer(value < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  @override
  State<GrindCountUp> createState() => _GrindCountUpState();
}

class _GrindCountUpState extends State<GrindCountUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 650));
  late num _from;
  late num _to;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.value;
  }

  @override
  void didUpdateWidget(GrindCountUp old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _from = _current;
    _to = widget.value;
    if (MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
    } else {
      _run.forward(from: 0);
    }
  }

  num get _current {
    final t = Curves.easeOutCubic.transform(_run.value);
    final value = _from + (_to - _from) * t;
    return _to is int && _from is int ? value.round() : value;
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.semanticsLabel ?? widget.format(widget.value),
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, _) => Text(
            widget.format(_run.isAnimating ? _current : widget.value),
            style: (widget.style ?? DefaultTextStyle.of(context).style)
                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            textAlign: widget.textAlign,
            maxLines: widget.maxLines,
            overflow: widget.overflow,
          ),
        ),
      );
}

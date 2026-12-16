import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/grind_haptics.dart';
import '../theme/app_theme.dart';

typedef GrindChartPoint = ({DateTime date, double value, String display});

/// How the points in one day or month are combined when [GrindScrubChart]
/// shows Week, Month and Year.
enum GrindChartAggregate { sum, average, latest, max }

enum GrindChartRange {
  week('Week', 'this week'),
  month('Month', 'this month'),
  year('Year', 'this year');

  const GrindChartRange(this.label, this.phrase);
  final String label;
  final String phrase;
}

class GrindScrubChart extends StatefulWidget {
  const GrindScrubChart({
    super.key,
    required this.label,
    required this.points,
    required this.unit,
    this.bars = false,
    this.aggregate,
    this.format,
  });

  final String label;
  final List<GrindChartPoint> points;
  final String unit;
  final bool bars;

  /// Set to show the Week, Month and Year switch. [points] are then raw
  /// entries, grouped per day (Week, Month) or per month (Year).
  final GrindChartAggregate? aggregate;

  /// The touch area of the plot, for tests.
  static const plotKey = ValueKey('grind-chart-plot');

  /// Text for a grouped value, e.g. `'8,200 steps'`.
  final String Function(double value)? format;

  /// Groups raw points for [range], ending on [today]. Bars (sums) keep empty
  /// days as zero; lines only show days that have data.
  @visibleForTesting
  static List<GrindChartPoint> group(
    List<GrindChartPoint> raw,
    GrindChartRange range,
    GrindChartAggregate how,
    String Function(double) format, {
    required DateTime today,
  }) {
    final end = DateTime(today.year, today.month, today.day);
    final buckets = <DateTime>[
      if (range == GrindChartRange.year)
        for (var i = 11; i >= 0; i--) DateTime(end.year, end.month - i)
      else
        for (var i = (range == GrindChartRange.week ? 6 : 29); i >= 0; i--)
          DateTime(end.year, end.month, end.day - i),
    ];
    DateTime bucketOf(DateTime date) {
      final local = date.toLocal();
      return range == GrindChartRange.year
          ? DateTime(local.year, local.month)
          : DateTime(local.year, local.month, local.day);
    }

    final grouped = <DateTime, List<GrindChartPoint>>{};
    for (final point in raw) {
      grouped.putIfAbsent(bucketOf(point.date), () => []).add(point);
    }
    final out = <GrindChartPoint>[];
    for (final bucket in buckets) {
      final items = grouped[bucket];
      if (items == null || items.isEmpty) {
        if (how == GrindChartAggregate.sum) {
          out.add((date: bucket, value: 0, display: format(0)));
        }
        continue;
      }
      items.sort((a, b) => a.date.compareTo(b.date));
      final values = items.map((point) => point.value);
      final value = switch (how) {
        GrindChartAggregate.sum => values.fold(0.0, (a, b) => a + b),
        GrindChartAggregate.average =>
          values.fold(0.0, (a, b) => a + b) / items.length,
        GrindChartAggregate.latest => items.last.value,
        GrindChartAggregate.max => values.reduce(math.max),
      };
      out.add((date: bucket, value: value, display: format(value)));
    }
    return out;
  }

  @override
  State<GrindScrubChart> createState() => _GrindScrubChartState();
}

class _GrindScrubChartState extends State<GrindScrubChart> {
  int? _selected;
  late GrindChartRange _range = _firstRangeWithData();

  /// Opens on the shortest range that has something to show.
  GrindChartRange _firstRangeWithData() {
    final how = widget.aggregate;
    if (how == null) return GrindChartRange.week;
    for (final range in GrindChartRange.values) {
      final points = GrindScrubChart.group(widget.points, range, how, _format,
          today: DateTime.now());
      if (points.any((p) => p.value != 0)) return range;
    }
    return GrindChartRange.week;
  }

  String _format(double value) =>
      widget.format?.call(value) ??
      '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} ${widget.unit}';

  List<GrindChartPoint> get _points {
    final how = widget.aggregate;
    if (how == null) return widget.points;
    return GrindScrubChart.group(widget.points, _range, how, _format,
        today: DateTime.now());
  }

  /// "Steps this week, average 8,200" for screen readers.
  String _summary(List<GrindChartPoint> points) {
    final how = widget.aggregate!;
    if (points.isEmpty || points.every((p) => p.value == 0)) {
      return '${widget.label} ${_range.phrase}, no data';
    }
    final values = points.map((p) => p.value);
    return switch (how) {
      GrindChartAggregate.sum =>
        '${widget.label} ${_range.phrase}, total ${_format(values.fold(0.0, (a, b) => a + b))}, '
            'average ${_format(values.fold(0.0, (a, b) => a + b) / points.length)}',
      GrindChartAggregate.max =>
        '${widget.label} ${_range.phrase}, best ${_format(values.reduce(math.max))}',
      _ =>
        '${widget.label} ${_range.phrase}, latest ${_format(points.last.value)}',
    };
  }

  void _select(int index) {
    if ((_selected ?? _points.length - 1) == index) return;
    GrindHaptics.light();
    setState(() => _selected = index);
  }

  @override
  void didUpdateWidget(covariant GrindScrubChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = _selected;
    if (widget.aggregate != null) {
      // Indexes point into grouped data; start again when the data changes.
      if (!identical(oldWidget.points, widget.points)) _selected = null;
      return;
    }
    if (index != null &&
        (index >= widget.points.length ||
            oldWidget.points[index].date != widget.points[index].date)) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.aggregate == null) return _chart(context, widget.points);
    final points = _points;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<GrindChartRange>(
          showSelectedIcon: false,
          segments: [
            for (final range in GrindChartRange.values)
              ButtonSegment(value: range, label: Text(range.label)),
          ],
          selected: {_range},
          onSelectionChanged: (choice) {
            GrindHaptics.selection();
            setState(() {
              _range = choice.single;
              _selected = null;
            });
          },
        ),
        const SizedBox(height: 4),
        Semantics(
          label: _summary(points),
          container: true,
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                        begin: const Offset(0, .04), end: Offset.zero)
                    .animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(_range),
              child: points.isEmpty || points.every((p) => p.value == 0)
                  ? _EmptyRange(phrase: _range.phrase)
                  : _chart(context, points),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chart(BuildContext context, List<GrindChartPoint> points) {
    if (points.isEmpty) return const _EmptyRange(phrase: 'in this period');
    final index = (_selected ?? points.length - 1).clamp(0, points.length - 1);
    final localizations = MaterialLocalizations.of(context);
    String describe(int i) =>
        '${localizations.formatFullDate(points[i].date.toLocal())} · ${points[i].display}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          slider: true,
          label: widget.label,
          value: describe(index),
          increasedValue:
              index < points.length - 1 ? describe(index + 1) : null,
          decreasedValue: index > 0 ? describe(index - 1) : null,
          onIncrease:
              index < points.length - 1 ? () => _select(index + 1) : null,
          onDecrease: index > 0 ? () => _select(index - 1) : null,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: AlignmentDirectional.centerStart,
              child: Text(describe(index), style: GrindText.body(context)),
            ),
          ),
        ),
        _chartWithScale(context, points, index),
        if (points.length > 1)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(localizations.formatShortDate(points.first.date.toLocal()),
                  style: GrindText.caption(context)),
              Text(localizations.formatShortDate(points.last.date.toLocal()),
                  style: GrindText.caption(context)),
            ],
          ),
      ],
    );
  }

  Widget _chartWithScale(
      BuildContext context, List<GrindChartPoint> points, int index) {
    final ticks = _ticks(points, widget.bars);
    final labels = [
      for (final tick in ticks.reversed) '${_compactTick(tick)} ${widget.unit}',
    ];
    final style = DefaultTextStyle.of(context).style.merge(
          GrindText.caption(context),
        );
    final measuredStyle = MediaQuery.boldTextOf(context)
        ? style.copyWith(fontWeight: FontWeight.bold)
        : style;
    final direction = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    var labelWidth = 0.0;
    var labelHeight = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: measuredStyle),
        textDirection: direction,
        textScaler: textScaler,
      )..layout();
      labelWidth = math.max(labelWidth, painter.width.ceilToDouble());
      labelHeight = math.max(labelHeight, painter.height.ceilToDouble());
      painter.dispose();
    }
    final padding = math.max(10.0, labelHeight / 2);
    final height =
        math.max(120.0, (labels.length - 1) * (labelHeight + 5) + 2 * padding);
    return SizedBox(
      height: height,
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          Semantics(
            label: 'Scale: ${labels.last} to ${labels.first}',
            excludeSemantics: true,
            child: SizedBox(
              width: labelWidth,
              child: Stack(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Positioned(
                      top: padding -
                          labelHeight / 2 +
                          (height - 2 * padding) * i / (labels.length - 1),
                      right: 0,
                      child: Text(labels[i], style: style),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              void scrub(double x) {
                final width = math.max(1.0, constraints.maxWidth - 20);
                final fraction = ((x - 10) / width).clamp(0.0, 1.0);
                final next = widget.bars
                    ? (fraction * points.length).floor()
                    : (fraction * (points.length - 1)).round();
                _select(next.clamp(0, points.length - 1));
              }

              return GestureDetector(
                key: GrindScrubChart.plotKey,
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => scrub(details.localPosition.dx),
                onHorizontalDragStart: (details) =>
                    scrub(details.localPosition.dx),
                onHorizontalDragUpdate: (details) =>
                    scrub(details.localPosition.dx),
                child: RepaintBoundary(
                  child: SizedBox.expand(
                    child: CustomPaint(
                      painter: _Plot(
                        points: points,
                        index: index,
                        bars: widget.bars,
                        ticks: ticks,
                        padding: padding,
                        ink: GrindColors.redTextOf(context),
                        grid: GrindColors.borderOf(context),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _EmptyRange extends StatelessWidget {
  const _EmptyRange({required this.phrase});

  final String phrase;

  @override
  Widget build(BuildContext context) => Container(
        height: 140,
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.show_chart_rounded,
              size: 30, color: GrindColors.mutedOf(context)),
          const SizedBox(height: 6),
          Text('No data $phrase', style: GrindText.caption(context)),
        ]),
      );
}

// Round outward to gridlines, leaving breathing room around line data.
List<double> _ticks(List<GrindChartPoint> points, bool bars) {
  final values = points.map((p) => p.value);
  final minimum = values.reduce(math.min);
  final maximum = values.reduce(math.max);
  final reference = math.max(minimum.abs(), maximum.abs());
  final pad = math.max(reference * .05, (maximum - minimum) * .1);
  final lower = bars ? 0.0 : math.max(0.0, minimum - pad);
  final upper = maximum == 0 ? 1.0 : maximum + (bars ? 0 : pad);
  final roughStep = (upper - lower) / 4;
  final magnitude = math.pow(10.0, (math.log(roughStep) / math.ln10).floor());
  final normalized = roughStep / magnitude;
  final step = const [1.0, 1.25, 2.0, 2.5, 5.0, 10.0]
          .firstWhere((n) => n >= normalized, orElse: () => 10.0) *
      magnitude;
  final first = (lower / step).floor();
  final last = (upper / step).ceil();
  return [for (var i = first; i <= last; i++) i * step];
}

String _compactTick(double value) {
  if (value >= 1e15 || (value > 0 && value < .001)) {
    return value.toStringAsExponential(2).replaceFirst(RegExp(r'\.?0+e'), 'e');
  }
  const suffixes = ['', 'k', 'm', 'b', 't'];
  var scaled = value;
  var suffix = 0;
  while (scaled >= 1000 && suffix < suffixes.length - 1) {
    scaled /= 1000;
    suffix++;
  }
  final formatted =
      scaled.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  return '$formatted${suffixes[suffix]}';
}

class _Plot extends CustomPainter {
  _Plot({
    required this.points,
    required this.index,
    required this.bars,
    required this.ticks,
    required this.padding,
    required this.ink,
    required this.grid,
  });

  final List<GrindChartPoint> points;
  final int index;
  final bool bars;
  final List<double> ticks;
  final double padding;
  final Color ink;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final width = math.max(1.0, size.width - 20);
    final bottom = size.height - padding;
    final minimum = ticks.first;
    final span = ticks.last - minimum;
    final paint = Paint()..color = grid;
    for (var i = 0; i < ticks.length; i++) {
      final y = padding + (bottom - padding) * i / (ticks.length - 1);
      canvas.drawLine(Offset(10, y), Offset(10 + width, y), paint);
    }
    Offset position(int i) {
      final x = bars
          ? (i + .5) / points.length
          : points.length == 1
              ? .5
              : i / (points.length - 1);
      final y = (points[i].value - minimum) / span;
      return Offset(10 + width * x, bottom - (bottom - padding) * y);
    }

    if (bars) {
      final half = math.min(10.0, width / points.length * .32);
      for (var i = 0; i < points.length; i++) {
        final p = position(i);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(p.dx - half, p.dy, p.dx + half, bottom),
            const Radius.circular(4),
          ),
          paint..color = i == index ? ink : ink.withValues(alpha: .42),
        );
      }
    } else {
      final path = Path()..moveTo(position(0).dx, position(0).dy);
      for (var i = 1; i < points.length; i++) {
        final p = position(i);
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
          path,
          paint
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5);
      paint.style = PaintingStyle.fill;
    }

    final active = position(index);
    canvas.drawLine(
        Offset(active.dx, padding),
        Offset(active.dx, bottom),
        paint
          ..color = ink.withValues(alpha: .5)
          ..strokeWidth = 1);
    canvas.drawCircle(active, 5, paint..color = ink);
  }

  @override
  bool shouldRepaint(_Plot oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.index != index ||
      oldDelegate.ink != ink ||
      oldDelegate.grid != grid ||
      oldDelegate.bars != bars ||
      oldDelegate.padding != padding;
}

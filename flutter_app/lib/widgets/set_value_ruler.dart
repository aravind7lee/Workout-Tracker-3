import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

double setRulerStep(double value, double step, double max) =>
    ((value / step).round() * step).clamp(0.0, max);

class SetValueRuler extends StatefulWidget {
  const SetValueRuler({
    super.key,
    required this.value,
    required this.step,
    required this.max,
    this.min = 0,
    required this.unit,
    required this.onChanged,
  });

  final double value;
  final double step;
  final double max;
  final double min;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  State<SetValueRuler> createState() => _SetValueRulerState();
}

class _SetValueRulerState extends State<SetValueRuler> {
  late final _controller = FixedExtentScrollController(initialItem: _index);
  bool _userScrolling = false;
  bool _aligning = false;

  int get _last => ((widget.max - widget.min) / widget.step).ceil();
  int get _index =>
      ((widget.value - widget.min) / widget.step).round().clamp(0, _last);

  @override
  void didUpdateWidget(covariant SetValueRuler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value || _userScrolling) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients || _userScrolling) return;
      if (_controller.selectedItem == _index) return;
      _aligning = true;
      _controller.jumpToItem(_index);
      _aligning = false;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final increase = (widget.value + widget.step).clamp(widget.min, widget.max);
    final decrease = (widget.value - widget.step).clamp(widget.min, widget.max);
    final canIncrease = widget.value < widget.max;
    final canDecrease = widget.value > widget.min;
    return Semantics(
      slider: true,
      label: 'Drag ${widget.unit} ruler',
      value: '${widget.value} ${widget.unit}',
      increasedValue: canIncrease ? '$increase ${widget.unit}' : null,
      decreasedValue: canDecrease ? '$decrease ${widget.unit}' : null,
      onIncrease: canIncrease ? () => widget.onChanged(increase) : null,
      onDecrease: canDecrease ? () => widget.onChanged(decrease) : null,
      child: ExcludeSemantics(
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 66,
              width: double.infinity,
              child: RotatedBox(
                quarterTurns: 3,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollStartNotification &&
                        notification.dragDetails != null) {
                      _userScrolling = true;
                    } else if (notification is ScrollEndNotification) {
                      _userScrolling = false;
                    }
                    return false;
                  },
                  child: ListWheelScrollView.useDelegate(
                    controller: _controller,
                    physics: reduced
                        ? const _NoMomentumWheelPhysics()
                        : const FixedExtentScrollPhysics(),
                    diameterRatio: 8,
                    perspective: .001,
                    itemExtent: 26,
                    onSelectedItemChanged: (index) {
                      if (!_aligning) {
                        widget.onChanged(widget.min +
                            setRulerStep(index * widget.step, widget.step,
                                widget.max - widget.min));
                      }
                    },
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: _last + 1,
                      builder: (context, index) => RotatedBox(
                        quarterTurns: 1,
                        child: Center(
                          child: SizedBox(
                            width: index % 5 == 0 ? 3 : 1.5,
                            height: index % 5 == 0 ? 30 : 18,
                            child:
                                ColoredBox(color: GrindColors.mutedOf(context)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: SizedBox(
                height: 44,
                width: 3,
                child: ColoredBox(color: GrindColors.redTextOf(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoMomentumWheelPhysics extends FixedExtentScrollPhysics {
  const _NoMomentumWheelPhysics({super.parent});

  @override
  _NoMomentumWheelPhysics applyTo(ScrollPhysics? ancestor) =>
      _NoMomentumWheelPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
          ScrollMetrics position, double velocity) =>
      super.createBallisticSimulation(position, 0);
}

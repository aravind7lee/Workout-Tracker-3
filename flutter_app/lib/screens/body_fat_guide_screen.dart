import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';

class BodyFatGuideScreen extends StatefulWidget {
  static const title = 'Natural Body Fat Percentage Guide';
  static const icon = Icons.monitor_weight_outlined;

  const BodyFatGuideScreen({super.key});

  @override
  State<BodyFatGuideScreen> createState() => _BodyFatGuideScreenState();
}

class _BodyFatGuideScreenState extends State<BodyFatGuideScreen> {
  static const examples = [
    (45, 'A fuller waist and chest with little visible muscle separation.'),
    (40, 'A rounded waist and softer outlines across the chest and shoulders.'),
    (30, 'A softer midsection with some visible shape around the arms.'),
    (
      20,
      'Some definition in the shoulders and arms. The abdomen looks softer.'
    ),
    (15, 'More shoulder and chest definition, with some abdominal outlines.'),
    (
      12,
      'Clear abdominal outlines and visible separation around the shoulders.'
    ),
    (10, 'More pronounced abdominal and chest definition in this pose.'),
    (8, 'Pronounced muscle separation and more visible veins in this photo.'),
    (5, 'Very pronounced muscle separation in this posed photograph.'),
  ];

  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final gutter = GrindLayout.gutter(context);
    final (percentage, description) = examples[_index];
    return Scaffold(
      appBar: AppBar(title: const GrindBrandLogo(height: 22, maxWidth: 96)),
      body: GrindPageContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final fraction = width >= 600 ? .5 : (width - gutter - 30) / width;
            final height = (width * fraction * 1.12).clamp(220.0, 430.0);
            return SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.only(top: 12, bottom: 24),
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(BodyFatGuideScreen.title,
                              style: GrindText.pageTitle(context)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Swipe through nine examples of male body composition.',
                          style: GrindText.body(context,
                              color: GrindColors.mutedOf(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _GuideGallery(
                    fraction: fraction,
                    height: height,
                    initialIndex: _index,
                    percentages: [for (final (value, _) in examples) value],
                    onChanged: (index) => setState(() => _index = index),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 14),
                        Semantics(
                          liveRegion: true,
                          child: Text('$percentage% example',
                              style: GrindText.sectionTitle(context)),
                        ),
                        const SizedBox(height: 4),
                        Text(description, style: GrindText.body(context)),
                        const SizedBox(height: 18),
                        const Divider(height: 1),
                        const SizedBox(height: 14),
                        Text('How to use this guide',
                            style: GrindText.sectionTitle(context)),
                        const SizedBox(height: 6),
                        Text(
                          'The percentages are illustrative. Lighting, pose, '
                          'muscle mass and fat distribution change how a body looks. '
                          'A photo alone can’t measure body fat or determine health.',
                          style: GrindText.body(context,
                              color: GrindColors.mutedOf(context)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GuideGallery extends StatefulWidget {
  const _GuideGallery({
    required this.fraction,
    required this.height,
    required this.initialIndex,
    required this.percentages,
    required this.onChanged,
  });

  final double fraction;
  final double height;
  final int initialIndex;
  final List<int> percentages;
  final ValueChanged<int> onChanged;

  @override
  State<_GuideGallery> createState() => _GuideGalleryState();
}

class _GuideGalleryState extends State<_GuideGallery> {
  late PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = _newController();
  }

  PageController _newController() => PageController(
        initialPage: _index,
        keepPage: false,
        viewportFraction: widget.fraction,
      );

  @override
  void didUpdateWidget(covariant _GuideGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fraction != widget.fraction) {
      final previous = _controller;
      _controller = _newController();
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(int delta) {
    final next = (_index + delta).clamp(0, widget.percentages.length - 1);
    if (GrindLayout.reduceMotion(context)) {
      _controller.jumpToPage(next);
    } else {
      _controller.animateToPage(next,
          duration: const Duration(milliseconds: 270),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final length = widget.percentages.length;
    final gutter = GrindLayout.gutter(context);
    final decodeWidth =
        (widget.height * MediaQuery.devicePixelRatioOf(context)).round();
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            padEnds: true,
            allowImplicitScrolling: true,
            onPageChanged: (index) {
              setState(() => _index = index);
              widget.onChanged(index);
            },
            itemCount: length,
            itemBuilder: (context, index) {
              final percentage = widget.percentages[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(GrindRadii.panel),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: GrindColors.darkCard,
                        child: Image.asset(
                          'assets/images/body-fat/$percentage.jpg',
                          cacheWidth: decodeWidth.clamp(320, 775),
                          fit: BoxFit.contain,
                          semanticLabel: 'Male physique, $percentage% example',
                        ),
                      ),
                      PositionedDirectional(
                        start: 12,
                        top: 12,
                        child: ExcludeSemantics(
                          child: DecoratedBox(
                            decoration: const ShapeDecoration(
                              color: GrindColors.darkBg,
                              shape: StadiumBorder(),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              child: Text('$percentage%',
                                  style: GrindText.metric(context,
                                      size: 17, color: GrindColors.darkText)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous example',
                onPressed: _index == 0 ? null : () => _move(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < length; i++)
                      Flexible(
                        child: Container(
                          height: 3,
                          width: 19,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: i == _index
                                ? GrindColors.red
                                : GrindColors.borderOf(context),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text('${_index + 1} / $length', style: GrindText.mono(context)),
              IconButton(
                tooltip: 'Next example',
                onPressed: _index == length - 1 ? null : () => _move(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

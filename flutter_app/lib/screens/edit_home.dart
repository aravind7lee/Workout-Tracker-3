import 'package:flutter/material.dart';

import '../widgets/grind_warm_list.dart';
import '../services/grind_haptics.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';

enum HomeCard {
  today('Today'),
  athlete('Athlete'),
  week('This week'),
  routines('Quick start'),
  setup('Athlete setup'),
  activity('Cardio & steps'),
  focus('Training focus'),
  onThisDay('On this day'),
  energy('Energy battery'),
  overview('Overview'),
  explore('Explore'),
  nutrition('Nutrition'),
  history('Recent workouts');

  const HomeCard(this.label);
  final String label;
}

class HomeLayout {
  HomeLayout(Iterable<HomeCard> order, Iterable<HomeCard> hidden)
      : order = List.unmodifiable({...order, ...HomeCard.values}),
        hidden =
            Set.unmodifiable(hidden.where((card) => card != HomeCard.today));

  factory HomeLayout.decode(Object? raw) {
    List<HomeCard> cards(Object? names) => [
          if (names is List)
            for (final name in names)
              for (final card in HomeCard.values)
                if (name == card.name) card,
        ];
    return HomeLayout(cards(raw is Map ? raw['order'] : null),
        cards(raw is Map ? raw['hidden'] : null));
  }

  final List<HomeCard> order;
  final Set<HomeCard> hidden;
  Map<String, Object> toJson() => {
        'order': order.map((card) => card.name).toList(),
        'hidden': hidden.map((card) => card.name).toList()
      };
}

class HomeCardLayout extends StatefulWidget {
  const HomeCardLayout(
      {super.key,
      required this.state,
      required this.cards,
      required this.tablet,
      required this.padding});
  final AppState state;
  final Map<HomeCard, Widget> cards;
  final bool tablet;
  final EdgeInsets padding;

  @override
  State<HomeCardLayout> createState() => _HomeCardLayoutState();
}

class _HomeCardLayoutState extends State<HomeCardLayout> {
  static const _key = 'homeLayout';
  var _layout = HomeLayout.decode(null);
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await widget.state.loadFeatureData();
      if (mounted) {
        setState(() {
          _layout = HomeLayout.decode(raw[_key]);
          _loadError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    if (_loadError) {
      await _load();
      if (!mounted || _loadError) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(GrindMessage(
              content:
                  const Text('Could not load your Home layout. Try again.')));
        }
        return;
      }
    }
    final applied = await showGlassSheet<HomeLayout>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) =>
          _HomeEditor(state: widget.state, layout: _layout, storageKey: _key),
    );
    if (mounted && applied != null) setState(() => _layout = applied);
  }

  @override
  Widget build(BuildContext context) {
    final visible = _layout.order
        .where((card) =>
            !_layout.hidden.contains(card) && widget.cards.containsKey(card))
        .toList();
    final blocks = <Widget>[];
    for (var i = 0; i < visible.length; i++) {
      final card = visible[i];
      final next = visible.elementAtOrNull(i + 1);
      if (widget.tablet && card == HomeCard.today && next == HomeCard.athlete) {
        blocks.add(Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: widget.cards[card]!),
            const SizedBox(width: 12),
            Expanded(child: widget.cards[next]!),
          ],
        ));
        i++;
      } else {
        blocks
            .add(KeyedSubtree(key: ValueKey(card), child: widget.cards[card]!));
      }
    }
    return GrindWarmList(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: widget.padding,
      children: [
        for (final block in blocks)
          Padding(
              key: block.key,
              padding: EdgeInsets.only(
                bottom:
                    block.key == const ValueKey(HomeCard.onThisDay) ? 0 : 14,
              ),
              child: block),
        Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _loading ? null : _edit,
              icon: const Icon(Icons.dashboard_customize_outlined),
              label: const Text('Edit Home'),
            )),
      ],
    );
  }
}

class _HomeEditor extends StatefulWidget {
  const _HomeEditor(
      {required this.state, required this.layout, required this.storageKey});
  final AppState state;
  final HomeLayout layout;
  final String storageKey;

  @override
  State<_HomeEditor> createState() => _HomeEditorState();
}

class _HomeEditorState extends State<_HomeEditor> {
  late final _order = widget.layout.order.toList();
  late final _hidden = widget.layout.hidden.toSet();
  bool _saving = false;
  String? _error;

  void _move(int from, int to) {
    if (from == to || _saving) return;
    GrindHaptics.selection();
    setState(() => _order.insert(to, _order.removeAt(from)));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final layout = HomeLayout(_order, _hidden);
    try {
      await widget.state
          .updateFeatureData(widget.storageKey, (_) => layout.toJson());
      if (mounted) Navigator.pop(context, layout);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save your layout. Try again.';
        });
      }
    }
  }

  static IconData _icon(HomeCard card) => switch (card) {
        HomeCard.today => Icons.today_rounded,
        HomeCard.athlete => Icons.accessibility_new_rounded,
        HomeCard.week => Icons.calendar_view_week_rounded,
        HomeCard.routines => Icons.bolt_rounded,
        HomeCard.setup => Icons.tune_rounded,
        HomeCard.activity => Icons.directions_run_rounded,
        HomeCard.focus => Icons.center_focus_strong_rounded,
        HomeCard.onThisDay => Icons.history_rounded,
        HomeCard.energy => Icons.battery_charging_full_rounded,
        HomeCard.overview => Icons.insights_rounded,
        HomeCard.explore => Icons.explore_rounded,
        HomeCard.nutrition => Icons.restaurant_rounded,
        HomeCard.history => Icons.fitness_center_rounded,
      };

  void _toggle(HomeCard card) {
    GrindHaptics.selection();
    setState(() {
      if (!_hidden.remove(card)) _hidden.add(card);
    });
  }

  Widget _tile(BuildContext context, int i, HomeCard card) {
    final hidden = _hidden.contains(card);
    final locked = card == HomeCard.today;
    final text = GrindColors.textOf(context);
    final muted = GrindColors.mutedOf(context);
    return Padding(
      key: ValueKey(card),
      padding: const EdgeInsets.only(bottom: 8),
      child: ReorderableDelayedDragStartListener(
        index: i,
        enabled: !_saving,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: hidden ? .55 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 6, 6),
            decoration: BoxDecoration(
              color: GrindColors.cardOf(context),
              borderRadius: BorderRadius.circular(GrindRadii.card),
              border: Border.all(
                  color: hidden
                      ? GrindColors.borderOf(context)
                      : GrindColors.red.withValues(alpha: .28)),
            ),
            child: Row(children: [
              ReorderableDragStartListener(
                index: i,
                enabled: !_saving,
                child: Tooltip(
                  message: 'Drag ${card.label} to reorder',
                  child: SizedBox.square(
                    dimension: 44,
                    child: Icon(Icons.drag_indicator_rounded, color: muted),
                  ),
                ),
              ),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: hidden ? null : GrindColors.ember,
                  color: hidden ? GrindColors.cardElevatedOf(context) : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon(card),
                    size: 21, color: hidden ? muted : Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(card.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GrindText.body(context, size: 15, color: text)
                            .copyWith(
                                fontWeight: FontWeight.w700, height: 1.2)),
                    const SizedBox(height: 2),
                    Text(
                        locked
                            ? 'Always shown'
                            : hidden
                                ? 'Hidden'
                                : 'Position ${i + 1}',
                        style: GrindText.caption(context, color: muted)),
                  ],
                ),
              ),
              if (locked)
                Tooltip(
                  message: 'Today is always shown',
                  child: SizedBox.square(
                    dimension: 48,
                    child: Icon(Icons.push_pin_rounded, color: muted, size: 20),
                  ),
                )
              else
                IconButton(
                  tooltip: hidden ? 'Show ${card.label}' : 'Hide ${card.label}',
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  isSelected: !hidden,
                  icon: Icon(Icons.visibility_off_outlined, color: muted),
                  selectedIcon: Icon(Icons.visibility_rounded,
                      color: GrindColors.redTextOf(context)),
                  onPressed: _saving ? null : () => _toggle(card),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _order.where((card) => !_hidden.contains(card)).length;
    return FractionallySizedBox(
      heightFactor: .9,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('Edit Home', style: GrindText.pageTitle(context)),
                ),
              ),
              Tooltip(
                message: 'Reset to default',
                child: TextButton.icon(
                  onPressed: _saving
                      ? null
                      : () {
                          GrindHaptics.selection();
                          setState(() {
                            _order
                              ..clear()
                              ..addAll(HomeCard.values);
                            _hidden.clear();
                          });
                        },
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Reset'),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: Text(
              'Hold and drag a card to reorder. Tap the eye to show or hide it.',
              style: GrindText.caption(context),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: Row(children: [
              Text('$shown of ${_order.length} cards shown',
                  style: GrindText.caption(context,
                      color: GrindColors.textOf(context))),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: shown / _order.length,
                    minHeight: 4,
                    color: GrindColors.red,
                    backgroundColor: GrindColors.cardElevatedOf(context),
                  ),
                ),
              ),
            ]),
          ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Semantics(
                  liveRegion: true,
                  child: Text(error,
                      style: TextStyle(color: GrindColors.redTextOf(context)))),
            ),
          Expanded(
            child: ReorderableListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              buildDefaultDragHandles: false,
              onReorder: (from, to) => _move(from, to > from ? to - 1 : to),
              proxyDecorator: (child, index, animation) =>
                  GrindLayout.reduceMotion(context)
                      ? child
                      : AnimatedBuilder(
                          animation: animation,
                          child: child,
                          builder: (context, child) => Transform.scale(
                            scale: 1 + .03 * animation.value,
                            child: Material(
                              elevation: 12 * animation.value,
                              color: Colors.transparent,
                              shadowColor:
                                  GrindColors.red.withValues(alpha: .5),
                              borderRadius:
                                  BorderRadius.circular(GrindRadii.card),
                              child: child,
                            ),
                          ),
                        ),
              children: [
                for (final (i, card) in _order.indexed) _tile(context, i, card),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_rounded),
                label: const Text('Save layout'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

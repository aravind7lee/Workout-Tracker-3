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

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
        heightFactor: .86,
        child: SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Edit Home', style: GrindText.pageTitle(context)),
                  TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                                _order
                                  ..clear()
                                  ..addAll(HomeCard.values);
                                _hidden.clear();
                              }),
                      child: const Text('Reset to default')),
                ],
              )),
          if (_error case final error?)
            Semantics(liveRegion: true, child: Text(error)),
          Expanded(
              child: ReorderableListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            buildDefaultDragHandles: false,
            onReorder: (from, to) => _move(from, to > from ? to - 1 : to),
            proxyDecorator: (child, index, animation) =>
                GrindLayout.reduceMotion(context)
                    ? child
                    : AnimatedBuilder(
                        animation: animation,
                        child: child,
                        builder: (context, child) => Material(
                            elevation: 8 * animation.value,
                            color: GrindColors.cardOf(context),
                            borderRadius: BorderRadius.circular(12),
                            child: child)),
            children: [
              for (final (i, card) in _order.indexed)
                Column(
                    key: ValueKey(card),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(card.label, style: GrindText.body(context)),
                      Wrap(children: [
                        if (!_saving)
                          ReorderableDragStartListener(
                              index: i,
                              child: const SizedBox.square(
                                  dimension: 48,
                                  child: Icon(Icons.drag_indicator))),
                        IconButton(
                            tooltip: 'Move ${card.label} up',
                            constraints: const BoxConstraints.tightFor(
                                width: 48, height: 48),
                            onPressed: _saving || i == 0
                                ? null
                                : () => _move(i, i - 1),
                            icon: const Icon(Icons.arrow_upward)),
                        IconButton(
                            tooltip: 'Move ${card.label} down',
                            constraints: const BoxConstraints.tightFor(
                                width: 48, height: 48),
                            onPressed: _saving || i == _order.length - 1
                                ? null
                                : () => _move(i, i + 1),
                            icon: const Icon(Icons.arrow_downward)),
                        if (card != HomeCard.today)
                          IconButton(
                            tooltip: _hidden.contains(card)
                                ? 'Show ${card.label}'
                                : 'Hide ${card.label}',
                            constraints: const BoxConstraints.tightFor(
                                width: 48, height: 48),
                            icon: Icon(_hidden.contains(card)
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                            onPressed: _saving
                                ? null
                                : () {
                                    GrindHaptics.selection();
                                    setState(() {
                                      if (!_hidden.remove(card)) {
                                        _hidden.add(card);
                                      }
                                    });
                                  },
                          ),
                      ]),
                    ]),
            ],
          )),
          Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Save layout'))),
        ])),
      );
}

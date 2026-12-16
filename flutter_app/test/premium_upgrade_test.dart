import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/explore_extras_screens.dart';
import 'package:grindx_app/screens/meal_details_screen.dart';
import 'package:grindx_app/services/workout_platform.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/grind_count_up.dart';
import 'package:grindx_app/widgets/grind_scrub_chart.dart';
import 'package:grindx_app/widgets/grindx_widgets.dart';
import 'package:grindx_app/widgets/pull_to_load.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _State extends AppState {
  final values = <String, Object?>{};
  @override
  Future<Map<String, Object?>> loadFeatureData() async => Map.of(values);
  @override
  Future<Object?> updateFeatureData(
          String name, Object? Function(Object?) update) async =>
      values[name] = update(values[name]);
}

Widget _app(Widget child, {AppState? state, bool reduced = false}) =>
    ChangeNotifierProvider<AppState>.value(
      value: state ?? _State(),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: inner!,
        ),
        home: child,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Chart ranges', () {
    String fmt(double v) => '${v.round()}';
    final today = DateTime(2026, 12, 16);

    test('Week sums each day and keeps empty days as zero', () {
      final points = GrindScrubChart.group([
        (date: DateTime(2026, 12, 16, 8), value: 4000, display: ''),
        (date: DateTime(2026, 12, 16, 19), value: 3000, display: ''),
        (date: DateTime(2026, 12, 12), value: 9000, display: ''),
        (date: DateTime(2026, 11, 1), value: 5000, display: ''),
      ], GrindChartRange.week, GrindChartAggregate.sum, fmt, today: today);
      expect(points, hasLength(7));
      expect(points.last.value, 7000);
      expect(points.last.display, '7000');
      expect(points[2].value, 9000);
      expect(points.where((p) => p.value == 0), hasLength(5));
    });

    test('Year groups by month and lines skip empty months', () {
      final raw = [
        (date: DateTime(2026, 3, 2), value: 80.0, display: ''),
        (date: DateTime(2026, 3, 28), value: 79.0, display: ''),
        (date: DateTime(2026, 12, 1), value: 77.5, display: ''),
      ];
      final latest = GrindScrubChart.group(
          raw, GrindChartRange.year, GrindChartAggregate.latest, fmt,
          today: today);
      expect(latest.map((p) => p.value), [79.0, 77.5]);
      final best = GrindScrubChart.group(
          raw, GrindChartRange.year, GrindChartAggregate.max, fmt,
          today: today);
      expect(best.first.value, 80.0);
      final month = GrindScrubChart.group(
          raw, GrindChartRange.month, GrindChartAggregate.average, fmt,
          today: today);
      expect(month.single.value, 77.5);
    });

    testWidgets('Switching range changes the chart and its summary',
        (tester) async {
      final now = DateTime.now();
      await tester.pumpWidget(_app(Scaffold(
        body: GrindScrubChart(
          label: 'Steps',
          unit: 'steps',
          bars: true,
          aggregate: GrindChartAggregate.sum,
          points: [
            (date: now, value: 6000, display: ''),
            (
              date: DateTime(now.year, now.month - 3, 10),
              value: 9000,
              display: ''
            ),
          ],
        ),
      )));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp(r'^Steps this week, total 6000')),
          findsOneWidget);
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp(r'^Steps this year, total 15000')),
          findsOneWidget);
    });
  });

  group('Count-up numbers', () {
    testWidgets('only animate when the value changes', (tester) async {
      Widget number(int value, {bool reduced = false}) => _app(
          Scaffold(
              body: GrindCountUp(
                  value: value, format: GrindCountUp.grouped)),
          reduced: reduced);
      await tester.pumpWidget(number(1000));
      expect(find.text('1,000'), findsOneWidget);
      await tester.pumpWidget(number(2000));
      await tester.pump(const Duration(milliseconds: 120));
      final mid = int.parse(tester
          .widget<Text>(find.byType(Text).last)
          .data!
          .replaceAll(',', ''));
      expect(mid, inExclusiveRange(1000, 2000));
      await tester.pumpAndSettle();
      expect(find.text('2,000'), findsOneWidget);
      await tester.pumpWidget(number(3000, reduced: true));
      await tester.pump();
      expect(find.text('3,000'), findsOneWidget);
    });
  });

  test('Lock-screen actions wait for the workout, then arrive in order', () {
    final got = <String>[];
    WorkoutPlatform.setActionListener(null);
    WorkoutPlatform.deliverAction('skip');
    WorkoutPlatform.deliverAction('nonsense');
    WorkoutPlatform.deliverAction('done');
    expect(got, isEmpty);
    WorkoutPlatform.setActionListener(got.add);
    expect(got, ['skip', 'done']);
    WorkoutPlatform.deliverAction('skip');
    expect(got, ['skip', 'done', 'skip']);
    WorkoutPlatform.setActionListener(null);
  });

  test('Widgets get today’s steps, water and calories', () {
    final state = AppState();
    addTearDown(state.dispose);
    final data = state.homeWidgetData(DateTime(2026, 12, 16, 9));
    expect(data['date'], '2026-12-16');
    expect(data.keys,
        containsAll(['steps', 'stepGoal', 'water', 'waterGoal', 'calories']));
    expect(data['stepGoal'], state.dailyStepGoal);
  });

  testWidgets('Empty states draw their art and offer one action',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(_app(Scaffold(
      body: GrindEmptyState(
        icon: Icons.restaurant_rounded,
        title: 'No meals logged yet',
        subtitle: 'Scan a barcode or search foods.',
        actionLabel: 'Log your first meal',
        onAction: () => tapped = true,
      ),
    )));
    expect(find.byType(GrindEmptyArt), findsOneWidget);
    await tester.tap(find.text('Log your first meal'));
    expect(tapped, isTrue);
  });

  testWidgets('Meal details hand the chosen action back', (tester) async {
    MealDetailAction? result;
    final meal = MealLogRecord(
      localId: 'm1',
      name: 'Chicken rice',
      calories: 640,
      protein: 42,
      carbs: 70,
      fat: 18,
      mealType: 'lunch',
      consumedAt: DateTime(2026, 12, 16, 13),
    );
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MealDetailsScreen(
                    meal: meal,
                    mealTypeLabel: 'Lunch',
                    savedAsTemplate: false)));
          },
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('640 kcal'), findsOneWidget);
    expect(
        find.byWidgetPredicate((w) =>
            w is Semantics &&
            (w.properties.label ?? '').startsWith('Protein 42.0 grams')),
        findsOneWidget);
    await tester.tap(find.text('Log again'));
    await tester.pumpAndSettle();
    expect(result, MealDetailAction.logAgain);
  });

  testWidgets('A long pull opens search instead of refreshing',
      (tester) async {
    var refreshed = 0;
    var searched = 0;
    await tester.pumpWidget(_app(Scaffold(
      body: PullToLoad(
        onRefresh: () async => refreshed++,
        onLongPull: () => searched++,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [ListTile(title: Text('Home'))],
        ),
      ),
    )));
    Future<void> pull(double distance) async {
      await tester.drag(find.byType(ListView), Offset(0, distance));
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    await pull(200);
    expect((refreshed, searched), (1, 0));
    await tester.pump(const Duration(seconds: 2));
    await pull(480);
    expect((refreshed, searched), (1, 1));
  });

  testWidgets('Search remembers, highlights and forgets recent searches',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    await tester.pumpWidget(_app(const GlobalSearchScreen(), state: state));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'workout');
    await tester.pump(const Duration(milliseconds: 250));
    final highlighted = find.byWidgetPredicate((widget) {
      if (widget is! RichText) return false;
      var marked = false;
      widget.text.visitChildren((span) {
        if (span is TextSpan && span.style?.backgroundColor != null) {
          marked = true;
        }
        return true;
      });
      return marked;
    });
    expect(highlighted, findsWidgets);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(state.values['recentSearches'], ['workout']);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('RECENT SEARCHES'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove workout from recent searches'));
    await tester.pumpAndSettle();
    expect(find.text('RECENT SEARCHES'), findsNothing);
    expect(state.values['recentSearches'], isNull);
  });
}

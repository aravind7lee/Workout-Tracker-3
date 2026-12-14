import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/athlete_figure.dart';
import 'package:grindx_app/widgets/grind_photo.dart';
import 'package:grindx_app/widgets/grind_warm_list.dart';

void main() {
  test('every photo ships in both sizes and stays small', () {
    for (final photo in GrindPhoto.values) {
      final full = File('assets/photos/${photo.name}.webp');
      final small = File('assets/photos/s/${photo.name}.webp');
      expect(full.existsSync(), isTrue, reason: photo.name);
      expect(small.existsSync(), isTrue, reason: photo.name);
      expect(full.lengthSync(), lessThan(130 * 1024), reason: photo.name);
      expect(small.lengthSync(), lessThan(20 * 1024), reason: photo.name);
    }
  });

  test('photos follow the trained muscle, meal and champion', () {
    expect(GrindPhoto.forMuscles(['Chest', 'Chest', 'Arms']), GrindPhoto.press);
    expect(GrindPhoto.forMuscles(['Back']), GrindPhoto.pullup);
    expect(GrindPhoto.forMuscles(['Back'], gender: 'female'),
        GrindPhoto.cablePull);
    expect(GrindPhoto.forMuscles(['Legs']), GrindPhoto.deadlift);
    expect(GrindPhoto.forMuscles(const []), GrindPhoto.power);
    expect(GrindPhoto.forMeal('Breakfast'), GrindPhoto.breakfast);
    expect(GrindPhoto.forMeal('unknown'), GrindPhoto.bowl);
    for (final id in [
      'arnold',
      'ronnie',
      'mike',
      'jay',
      'chris',
      'david',
      'jeff',
      'sam'
    ]) {
      expect(GrindPhoto.forLegend(id), hasLength(3), reason: id);
    }
  });

  testWidgets('a photo banner drifts with the page without redrawing',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: ListView(controller: scroll, children: [
          const SizedBox(height: 300),
          const GrindPhotoBanner(photo: GrindPhoto.ember, title: 'Deadlift'),
          const SizedBox(height: 1200),
        ]),
      ),
    ));
    double y() => tester.getTopLeft(find.byType(Image)).dy;
    final before = y() - tester.getTopLeft(find.byType(GrindPhotoBanner)).dy;
    scroll.jumpTo(250);
    await tester.pump();
    final after = y() - tester.getTopLeft(find.byType(GrindPhotoBanner)).dy;
    expect(after, isNot(closeTo(before, .5)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long page prepares the cards below while idle',
      (tester) async {
    var built = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: GrindWarmList(children: [
          for (var i = 0; i < 20; i++)
            Builder(builder: (_) {
              built++;
              return const SizedBox(height: 400);
            }),
        ]),
      ),
    ));
    final first = built;
    expect(first, lessThan(6));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 260));
    }
    expect(built, greaterThan(first + 10));
    expect(built, lessThanOrEqualTo(20), reason: 'each card is built once');
  });

  testWidgets('tapping the 3D body moves between the face and whole body',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(
        body: AthleteFigure(
            gender: 'male', heightCm: 178, weightKg: 76, portrait: true),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tap(find.byType(AthleteFigure));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(AthleteFigure));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}

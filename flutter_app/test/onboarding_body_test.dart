import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/screens/onboarding_screen.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:grindx_app/widgets/athlete_3d.dart';
import 'package:grindx_app/widgets/athlete_figure.dart';
import 'package:provider/provider.dart';

final _captures = Platform.environment['ATHLETE_CAPTURES'];

class _State extends AppState {
  Map<String, Object?>? saved;
  @override
  UserProfile get currentUser => UserProfile(
      id: 'a', name: 'Alex Morgan', email: '', onboardingCompleted: false);
  @override
  Future<void> completeOnboarding({
    required String goal,
    required String activityLevel,
    required String experienceLevel,
    required int trainingFrequency,
    required int age,
    required String gender,
    required double heightCm,
    required double currentWeightKg,
    double? targetWeightKg,
    double? bodyFatPercentage,
  }) async {
    saved = {
      'gender': gender,
      'height': heightCm,
      'weight': currentWeightKg,
      'fat': bodyFatPercentage,
    };
  }
}

Future<void> _pump(WidgetTester tester, Widget child,
    {bool dark = true,
    Size size = const Size(390, 844),
    double text = 1}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(
    key: const ValueKey('shot'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: child,
    ),
  ));
  await _settle(tester);
}

/// Meshes load on the real event loop.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_captures == null) return;
  final box = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_captures/$name.png')
        .create(recursive: true)
        .then((file) => file.writeAsBytes(data!.buffer.asUint8List()));
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await font.load();
    final icons = File(
        '${Platform.environment['FLUTTER_ROOT'] ?? '/home/aravind/development/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')
            ..addFont(
                Future.value(ByteData.sublistView(icons.readAsBytesSync()))))
          .load();
    }
  });

  test('build follows weight, height and body fat within limits', () {
    AthleteShape of(double kg, {double cm = 178, double? fat}) =>
        AthleteShape.of(
            gender: 'male', heightCm: cm, weightKg: kg, bodyFat: fat);
    expect(of(52).lean, greaterThan(.8));
    expect(of(70).lean + of(70).heavy + of(70).muscular, lessThan(.05));
    expect(of(130).heavy, greaterThan(.8));
    expect(of(95, cm: 200).heavy, lessThan(of(95, cm: 165).heavy));
    expect(of(95, fat: 10).muscular, greaterThan(of(95, fat: 35).muscular));
    expect(of(95, fat: 35).heavy, greaterThan(of(95, fat: 10).heavy));
    for (final gender in ['male', 'female', 'other']) {
      for (final kg in [25.0, 60.0, 120.0, 350.0]) {
        for (final cm in [100.0, 175.0, 250.0]) {
          for (final fat in [null, 3.0, 65.0]) {
            final s = AthleteShape.of(
                gender: gender, heightCm: cm, weightKg: kg, bodyFat: fat);
            for (final value in [s.lean, s.heavy, s.muscular]) {
              expect(value, inInclusiveRange(0, 1));
            }
          }
        }
      }
    }
  });

  test('body fat and age change the build and the hair', () {
    AthleteShape of({double? fat, int? age, double kg = 64}) => AthleteShape.of(
        gender: 'male', heightCm: 175, weightKg: kg, bodyFat: fat, age: age);
    // 10% is ripped, 20% is softer, 30% is clearly carrying fat.
    expect(of(fat: 10).muscular, greaterThan(of(fat: 20).muscular + .3));
    expect(of(fat: 20).heavy, greaterThan(of(fat: 10).heavy));
    expect(of(fat: 30, kg: 80).heavy, greaterThan(.6));
    // From the late thirties the hair greys and the build softens.
    expect(of(age: 25).grey, 0);
    expect(of(age: 50).grey, inExclusiveRange(.3, .5));
    expect(of(age: 70).grey, 1);
    expect(
        of(fat: 12, age: 65).muscular, lessThan(of(fat: 12, age: 25).muscular));
    expect(of(fat: 12, age: 65).heavy, greaterThan(of(fat: 12, age: 25).heavy));
  });

  testWidgets('without a web view the 3D character falls back to the sculpt',
      (tester) async {
    await _pump(
        tester,
        const Scaffold(
          body:
              Athlete3D(gender: 'female', heightCm: 168, weightKg: 60, age: 30),
        ),
        size: const Size(300, 420));
    expect(find.byType(AthleteFigure), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('older bodies grey and the stage zooms with the button',
      (tester) async {
    await _pump(
        tester,
        const Scaffold(
          body: AthleteFigure(
              gender: 'male', heightCm: 175, weightKg: 72, age: 62),
        ),
        size: const Size(300, 420));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Zoom in on the face'));
    await _settle(tester);
    expect(find.byTooltip('Show the whole body'), findsOneWidget);
    await tester.tap(find.byTooltip('Show the whole body'));
    await _settle(tester);
    expect(find.byTooltip('Zoom in on the face'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every body renders from all sides and in each build',
      (tester) async {
    for (final gender in ['male', 'female', 'other']) {
      for (final (name, kg, fat) in [
        ('average', 72.0, null),
        ('lean', 52.0, null),
        ('heavy', 125.0, 40.0),
        ('muscular', 98.0, 9.0),
      ]) {
        await _pump(
            tester,
            Scaffold(
              body: AthleteFigure(
                  key: ValueKey('$gender$name'),
                  gender: gender,
                  heightCm: 178,
                  weightKg: kg,
                  bodyFat: fat,
                  heightLabel: '178 cm'),
            ),
            size: const Size(300, 420));
        expect(tester.takeException(), isNull);
        await _shot(tester, 'body-$gender-$name');
        if (_captures != null && name == 'average') {
          await _pump(
              tester,
              Scaffold(
                body: OverflowBox(
                  maxHeight: 1600,
                  maxWidth: 1100,
                  alignment: const Alignment(0, -.94),
                  child: AthleteFigure(
                      key: ValueKey('face$gender'),
                      gender: gender,
                      heightCm: 178,
                      weightKg: kg),
                ),
              ),
              size: const Size(300, 420));
          await _shot(tester, 'face-$gender');
          await _pump(
              tester,
              Scaffold(
                body: AthleteFigure(
                    key: ValueKey('$gender$name'),
                    gender: gender,
                    heightCm: 178,
                    weightKg: kg),
              ),
              size: const Size(300, 420));
        }
        if (name == 'average') {
          for (final side in ['side', 'back']) {
            await tester.timedDrag(find.byType(AthleteFigure),
                const Offset(112, 0), const Duration(seconds: 2));
            await _settle(tester);
            await _shot(tester, 'body-$gender-$side');
          }
        }
      }
    }
  });

  testWidgets('the original flow drives the body and saves the same answers',
      (tester) async {
    final state = _State();
    addTearDown(state.dispose);
    await _pump(
        tester,
        ChangeNotifierProvider<AppState>.value(
            value: state, child: const OnboardingScreen(forceWizard: true)));
    expect(find.text('Build your training log'), findsOneWidget);
    await _shot(tester, 'flow-1-welcome');
    await tester.tap(find.text('Get started'));
    await _settle(tester);
    AthleteFigure figure() => tester.widget(find.byType(AthleteFigure).last);
    expect(figure().gender, 'male');
    await _shot(tester, 'flow-2-male');
    await tester.ensureVisible(find.text('Female'));
    await tester.tap(find.text('Female'));
    await _settle(tester);
    expect(figure().gender, 'female');
    await _shot(tester, 'flow-2-female');
    await tester.tap(find.text('Continue'));
    await _settle(tester);
    expect(figure().heightLabel, '175 cm');
    Future<void> type(String label, String value) async {
      final field = find.widgetWithText(TextField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
      await _settle(tester);
    }

    await type('Height *', '164');
    await type('Current weight *', '92');
    expect(figure().heightCm, 164);
    expect(figure().weightKg, 92);
    await _shot(tester, 'flow-3-metrics');
    // A half-typed number must not distort the body.
    await type('Current weight *', '6');
    expect(figure().weightKg, 92);
    await type('Current weight *', '58');
    await type('Body fat % (optional)', '22');
    expect(figure().bodyFat, 22);
    await tester.tap(find.text('Continue'));
    await _settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Continue'));
      await _settle(tester);
    }
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester);
    await tester.tap(find.text('Accept & Start'));
    await _settle(tester);
    expect(state.saved,
        {'gender': 'female', 'height': 164, 'weight': 58, 'fat': 22});
  });

  testWidgets('body steps fit narrow, large-text, tablet and keyboard layouts',
      (tester) async {
    for (final (name, size, text, dark) in [
      ('320-light-200', const Size(320, 640), 2.0, false),
      ('390-light-100', const Size(390, 844), 1.0, false),
      ('320-dark-100', const Size(320, 640), 1.0, true),
      ('tablet-dark', const Size(840, 1100), 1.0, true),
    ]) {
      final state = _State();
      addTearDown(state.dispose);
      await _pump(
          tester,
          ChangeNotifierProvider<AppState>.value(
              key: ValueKey(name),
              value: state,
              child: const OnboardingScreen(forceWizard: true)),
          size: size,
          text: text,
          dark: dark);
      await tester.scrollUntilVisible(find.text('Get started'), 120,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Get started'));
      await _settle(tester);
      await _shot(tester, 'fit-$name-gender');
      await tester.tap(find.text('Continue'));
      await _settle(tester);
      await _shot(tester, 'fit-$name-metrics');
      tester.view.viewInsets = const FakeViewPadding(bottom: 560);
      await _settle(tester);
      await _shot(tester, 'fit-$name-keyboard');
      tester.view.resetViewInsets();
      expect(tester.takeException(), isNull, reason: name);
    }
  });
}

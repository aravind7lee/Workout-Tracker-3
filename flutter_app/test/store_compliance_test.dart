import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/screens/privacy_legal_screen.dart';
import 'package:grindx_app/screens/profile_settings_screen.dart';
import 'package:grindx_app/services/moderation_filter.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:grindx_app/theme/app_theme.dart';
import 'package:provider/provider.dart';

void main() {
  group('Store Compliance: UGC Moderation & Legal UI', () {
    test(
        'containsObjectionableUgc filters severe abuse without breaking gym terms',
        () {
      expect(
        containsObjectionableUgc(
            'Hit 180kg deadlift PR and Assault Bike finisher'),
        isFalse,
      );
      expect(
        containsObjectionableUgc('Clean & snatch accessory work felt strong'),
        isFalse,
      );
      expect(containsObjectionableUgc('kys dude'), isTrue);
    });

    testWidgets(
      'PrivacyLegalScreen renders Health Disclaimer, Privacy Inventory, and EULA across viewports',
      (tester) async {
        final state = AppState();
        for (final size in const [Size(360, 780), Size(1024, 768)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            ChangeNotifierProvider<AppState>.value(
              value: state,
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                home: const PrivacyLegalScreen(),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('HEALTH & FITNESS DISCLAIMER'), findsOneWidget);
          expect(find.text('PRIVACY & DATA INVENTORY'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('COMMUNITY GUIDELINES & MODERATION (EULA)'),
            250,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.text('COMMUNITY GUIDELINES & MODERATION (EULA)'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'AppSettingsScreen exposes Privacy Policy and Account/Guest Deletion actions',
      (tester) async {
        final state = AppState();
        tester.view.physicalSize = const Size(411, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: state,
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: const AppSettingsScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('Privacy & legal'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        final privacyLink = find.text('Privacy & legal');
        await tester.ensureVisible(privacyLink);
        await tester.pumpAndSettle();
        expect(privacyLink.hitTestable(), findsOneWidget);
        await tester.tap(find.text('Privacy & legal'));
        await tester.pumpAndSettle();
        expect(find.byType(PrivacyLegalScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        final settingsScroll =
            tester.state<ScrollableState>(find.byType(Scrollable).first);
        settingsScroll.position.jumpTo(settingsScroll.position.minScrollExtent);
        await tester.pumpAndSettle();
        final accountData = find.text('Sync and account data').hitTestable();
        expect(accountData, findsOneWidget);
        await tester.tap(accountData);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Privacy Policy, Safety & Health Notice'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('Privacy Policy, Safety & Health Notice'),
          findsOneWidget,
        );
        expect(find.text('Delete account'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Delete account'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete account'));
        await tester.pumpAndSettle();
        expect(find.text('Erase All Data'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}

// Smoke test for the real app entry point (lib/main.dart's CarwashCommunityApp).
//
// This intentionally does not initialize Firebase (widget tests can't talk to
// real Firebase), so it only exercises the initial frame: SplashScreen, which
// is the only screen that renders before anything touches Firebase.

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lifeliensclub/main.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('app boots into SplashScreen with the Arabic default locale', (tester) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('ar', 'SA'), Locale('en', 'US')],
        path: 'assets/translations',
        useOnlyLangCode: true,
        fallbackLocale: const Locale('ar', 'SA'),
        startLocale: const Locale('ar', 'SA'),
        child: const CarwashCommunityApp(),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));

    // main.dart's default locale is Arabic, so the splash brand renders as-is
    // (the brand keys are identical text in both locales) and the surrounding
    // Directionality should be RTL by default.
    expect(find.text('LIFELINES'), findsOneWidget);
    expect(find.text('CLUB'), findsOneWidget);

    final directionality = tester.widget<Directionality>(
      find.byType(Directionality).first,
    );
    expect(directionality.textDirection, TextDirection.rtl);

    // Dispose before the splash screen's 3.5s navigation timer fires (see
    // splash_screen.dart dispose()), since LoginScreen needs real Firebase.
    await tester.pumpWidget(const SizedBox());
  });
}

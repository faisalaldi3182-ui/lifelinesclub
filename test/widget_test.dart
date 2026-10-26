// Smoke test for the real app entry point (lib/main.dart's CarwashCommunityApp).
//
// Firebase runs against an in-memory fake (see firebase_test_helper.dart) —
// enough for SplashScreen's FirebaseAuth session check, but not for the real
// screens behind it, so this only exercises the initial frame.

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lifeliensclub/main.dart';

import 'firebase_test_helper.dart';

void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('app boots into SplashScreen with the Arabic default locale', (
    tester,
  ) async {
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
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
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

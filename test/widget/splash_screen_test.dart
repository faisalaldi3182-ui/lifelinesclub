import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/splash_screen.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  testWidgets('renders the brand name/subtitle and a progress indicator', (
    tester,
  ) async {
    // Deliberately avoid pumpAndSettle/waiting 3.5s here: SplashScreen navigates
    // to LoginScreen after a delay, and LoginScreen touches FirebaseAuth.instance
    // eagerly, which isn't initialized in this widget-test environment.
    await tester.pumpWidget(wrapWithLocalization(const SplashScreen()));
    // translations load through real async I/O (time depends on the JSON
    // size), which fake time doesn't advance — wait for it in real time.
    // (no pumpAndSettle: the spinner never settles)
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
    await tester.pump(
      const Duration(milliseconds: 1600),
    ); // let the entrance animation settle

    expect(find.text('LIFELINES'), findsOneWidget);
    expect(find.text('CLUB'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Dispose the tree now so SplashScreen's dispose() cancels its pending
    // navigation timer, instead of leaving it dangling past the 3.5s delay
    // (which would otherwise navigate into Firebase-dependent LoginScreen).
    await tester.pumpWidget(const SizedBox());
  });
}

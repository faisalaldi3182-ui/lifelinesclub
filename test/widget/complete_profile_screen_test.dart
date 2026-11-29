import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/complete_profile_screen.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  testWidgets('registration asks car wash owner or customer, no default', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      const CompleteProfileScreen(),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text('صاحب مركز خدمة'), findsOneWidget);
    expect(find.text('عميل — أرغب في غسيل سيارتي'), findsOneWidget);
    // No type picked yet → generic name label
    expect(find.text('الاسم'), findsOneWidget);

    await tester.tap(find.text('صاحب مركز خدمة'));
    await tester.pump();
    expect(find.text('اسم المركز أو المنشأة'), findsOneWidget);

    await tester.tap(find.text('عميل — أرغب في غسيل سيارتي'));
    await tester.pump();
    expect(find.text('الاسم بالكامل'), findsOneWidget);
  });
}

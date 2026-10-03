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

  testWidgets('registration has no account-type choice (business accounts only)', (tester) async {
    await pumpLocalized(
      tester,
      const CompleteProfileScreen(),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text('اسم المغسلة أو المنشأة'), findsOneWidget);
    expect(find.byType(RadioListTile<String>), findsNothing);
    expect(find.textContaining('عميل'), findsNothing);
  });
}

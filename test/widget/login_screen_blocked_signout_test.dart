import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/login_screen.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  testWidgets(
    'blocked customer choosing log out is signed out and nothing is deleted',
    (tester) async {
      var deleteCalls = 0;
      var signOutCalls = 0;

      await pumpLocalized(
        tester,
        LoginScreen(
          showBusinessOnlyNotice: true,
          deleteAccount: () async => deleteCalls++,
          signOutBlockedAccount: () async => signOutCalls++,
        ),
      );

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(signOutCalls, 1);
      expect(deleteCalls, 0);
      expect(find.textContaining('car wash owners only'), findsNothing);
    },
  );
}

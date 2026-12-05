import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/login_screen.dart';
import 'package:lifeliensclub/screens/static_info_screen.dart';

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
    'login shows the terms/privacy consent and its links open the pages',
    (tester) async {
      await pumpLocalized(tester, const LoginScreen());

      expect(
        find.textContaining('By continuing, you agree to the'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Privacy Policy'));
      await tester.tap(find.text('Privacy Policy'));
      await tester.pumpAndSettle();

      expect(find.byType(StaticInfoScreen), findsOneWidget);
      // The updated policy describes in-app deletion, not "contact us".
      expect(
        find.textContaining('Profile → Settings → Delete account'),
        findsOneWidget,
      );
    },
  );
}

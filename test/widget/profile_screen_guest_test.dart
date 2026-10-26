import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'guest sees a sign-in card instead of account data, and keeps settings/policies',
    (tester) async {
      var signInTapped = false;
      await pumpLocalized(
        tester,
        ProfileScreen(
          userName: 'Guest',
          userRole: 'guest',
          isGuest: true,
          onSignIn: () => signInTapped = true,
          onLogout: () {},
        ),
      );

      expect(find.text("You're browsing as a guest"), findsOneWidget);
      // No account data or account actions for a guest.
      expect(find.text('Loyalty Points'), findsNothing);
      expect(find.text('My wallet'), findsNothing);
      expect(find.text('Log Out'), findsNothing);
      expect(find.text('Delete account'), findsNothing);
      // Browsing settings and policies stay available.
      expect(find.text('App Language'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);

      await tester.tap(find.text('Sign In'));
      expect(signInTapped, isTrue);
    },
  );
}

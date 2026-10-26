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
    'blocked customer must choose: delete account (with retry) or log out',
    (tester) async {
      var deleteCalls = 0;
      var signOutCalls = 0;
      var failDelete = true;

      await pumpLocalized(
        tester,
        LoginScreen(
          showBusinessOnlyNotice: true,
          deleteAccount: () async {
            deleteCalls++;
            if (failDelete) throw Exception('server error');
          },
          signOutBlockedAccount: () async => signOutCalls++,
        ),
      );

      const blockMessage =
          'Sorry, the app is currently available to car wash owners only. '
          'Customer services are launching soon.';
      expect(find.text(blockMessage), findsOneWidget);

      // Tapping outside does not dismiss it — the user has to choose.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text(blockMessage), findsOneWidget);

      // Delete → cancel the warning: still signed in, block dialog returns.
      await tester.tap(find.text('Delete my account and data'));
      await tester.pumpAndSettle();
      expect(find.text('Delete your account permanently?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 0);
      expect(find.text(blockMessage), findsOneWidget);

      // Delete fails on the server: error shown, block dialog returns.
      await tester.tap(find.text('Delete my account and data'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete my account'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 1);
      expect(
        find.textContaining("Couldn't delete your account"),
        findsOneWidget,
      );
      expect(find.text(blockMessage), findsOneWidget);

      // Delete succeeds: dialog closes with a confirmation, no extra sign-out.
      failDelete = false;
      await tester.tap(find.text('Delete my account and data'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete my account'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 2);
      expect(find.text(blockMessage), findsNothing);
      expect(
        find.text('Your account and data have been permanently deleted.'),
        findsOneWidget,
      );
      expect(signOutCalls, 0);
    },
  );
}

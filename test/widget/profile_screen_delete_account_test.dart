import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'delete account asks for confirmation, deletes, and reports failures',
    (tester) async {
      var deleteCalls = 0;
      var deletedCallbacks = 0;
      var shouldFail = false;

      await pumpLocalized(
        tester,
        ProfileScreen(
          userName: 'Sara',
          userRole: 'customer',
          onLogout: () {},
          deleteAccount: () async {
            deleteCalls++;
            if (shouldFail) throw Exception('server error');
          },
          onAccountDeleted: () => deletedCallbacks++,
        ),
      );

      Future<void> openDeleteDialog() async {
        await tester.ensureVisible(find.text('Delete account'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete account'));
        await tester.pumpAndSettle();
        expect(find.text('Delete your account permanently?'), findsOneWidget);
      }

      // Cancel: nothing is deleted.
      await openDeleteDialog();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 0);

      // Server failure: user stays on the screen and sees an error.
      shouldFail = true;
      await openDeleteDialog();
      await tester.tap(find.text('Delete my account'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 1);
      expect(deletedCallbacks, 0);
      expect(
        find.textContaining("Couldn't delete your account"),
        findsOneWidget,
      );

      // Confirm: deletion runs and the app is told to leave the screen.
      shouldFail = false;
      await openDeleteDialog();
      await tester.tap(find.text('Delete my account'));
      await tester.pumpAndSettle();
      expect(deleteCalls, 2);
      expect(deletedCallbacks, 1);
    },
  );
}

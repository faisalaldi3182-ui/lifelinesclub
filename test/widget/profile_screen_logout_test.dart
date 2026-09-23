import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('tapping the logout tile invokes onLogout', (tester) async {
    var loggedOut = false;
    await pumpLocalized(
      tester,
      ProfileScreen(
        userName: 'Sara',
        userRole: 'customer',
        onLogout: () => loggedOut = true,
      ),
    );

    await tester.ensureVisible(find.text('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();

    expect(loggedOut, isTrue);
  });
}

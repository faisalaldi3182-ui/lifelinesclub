import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('switching language to Arabic re-renders the screen in Arabic', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      ProfileScreen(userName: 'Sara', userRole: 'customer', onLogout: () {}),
    );

    expect(find.text('My Account'), findsOneWidget);

    // The settings tile sits below the 800x600 test viewport — scroll to it first.
    await tester.ensureVisible(find.text('App Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('App Language'));
    await tester.pumpAndSettle();

    expect(find.text('Choose App Language'), findsOneWidget);

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    expect(find.text('حسابي'), findsOneWidget);
    expect(find.text('My Account'), findsNothing);
  });
}

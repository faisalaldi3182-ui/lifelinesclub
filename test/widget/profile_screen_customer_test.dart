import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';

import 'test_localization_helper.dart';

// Note: each localized-widget scenario lives in its own file. easy_localization's
// controller does not tear down cleanly when a second EasyLocalization widget is
// mounted within the same test process/isolate, so grouping multiple scenarios
// into one `testWidgets` file causes every test after the first to silently fail
// to load translations. `flutter test` runs each file in its own isolate, which
// sidesteps the issue.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('renders customer role without the car-wash management section', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      ProfileScreen(userName: 'Sara', userRole: 'customer', onLogout: () {}),
    );

    expect(find.text('My Account'), findsOneWidget);
    expect(find.text('Sara'), findsOneWidget);
    // بدون completedOrders (افتراضياً 0) يظهر لقب "عضو جديد"
    expect(find.text('New Member'), findsOneWidget);
    expect(find.text('Manage Car Wash'), findsNothing);
    // Wallet, wholesale order history and distributors are for car washes
    // only — a car wash customer (B2C) never sees them.
    expect(find.text('My wallet'), findsNothing);
    expect(find.text('Your balance and transactions'), findsNothing);
  });
}

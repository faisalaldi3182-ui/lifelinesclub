import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('renders car_wash role with the car-wash management section', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      ProfileScreen(
        userName: 'Carwash Co',
        userRole: 'car_wash',
        completedOrders: 25,
        onLogout: () {},
      ),
    );

    expect(find.text('Place Owner'), findsOneWidget);
    expect(find.text('Manage Car Wash'), findsOneWidget);
    expect(find.text('Car Wash Data & Documents'), findsOneWidget);
  });
}

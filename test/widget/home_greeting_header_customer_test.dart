import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/widgets/home_sections.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'customers get no QR scanner button (coupon redemption is car-wash only)',
    (tester) async {
      await pumpLocalized(
        tester,
        const Scaffold(
          body: HomeGreetingHeader(
            userName: 'Sara',
            completedOrders: 0,
            accentColor: Color(0xFFCFF700),
            mutedColor: Colors.grey,
            // No onScanTap: what HomeScreen passes for the customer role.
          ),
        ),
      );

      expect(find.text('Sara'), findsOneWidget);
      expect(find.byIcon(Icons.qr_code_scanner), findsNothing);
    },
  );
}

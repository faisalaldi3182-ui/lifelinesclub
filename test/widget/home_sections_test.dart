import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/widgets/home_sections.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'header, quick nav and support card fit a narrow phone in Arabic and respond to taps',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      var scanTaps = 0;
      var productTaps = 0;
      var supportTaps = 0;

      await pumpLocalized(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                HomeGreetingHeader(
                  userName: 'مغسلة النخبة لتلميع وحماية السيارات الفاخرة',
                  completedOrders: 12,
                  accentColor: const Color(0xFFCFF700),
                  mutedColor: Colors.grey,
                  onScanTap: () => scanTaps++,
                ),
                const SizedBox(height: 24),
                HomeQuickNavRow(
                  accentColor: const Color(0xFFCFF700),
                  mutedColor: Colors.grey,
                  items: [
                    HomeQuickNavItem(
                      icon: Icons.inventory_2_rounded,
                      label: 'اطلب لمغسلتك',
                      onTap: () => productTaps++,
                    ),
                    HomeQuickNavItem(
                      icon: Icons.local_offer_rounded,
                      label: 'أقوى العروض',
                      onTap: () {},
                    ),
                    HomeQuickNavItem(
                      icon: Icons.school_rounded,
                      label: 'الأكاديمية',
                      onTap: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                HomeSupportCard(
                  onContactTap: () => supportTaps++,
                  accentColor: const Color(0xFFCFF700),
                  mutedColor: Colors.grey,
                ),
              ],
            ),
          ),
        ),
        locale: const Locale('ar', 'SA'),
      );

      // Any RenderFlex overflow would already have failed the test above.
      expect(find.text('حياك الله، يا هلا بك 👋'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.qr_code_scanner));
      await tester.tap(find.text('اطلب لمغسلتك'));
      await tester.tap(find.text('واتساب'));
      expect(scanTaps, 1);
      expect(productTaps, 1);
      expect(supportTaps, 1);
      expect(find.text('تحتاج مساعدة؟'), findsOneWidget);
      expect(find.text('تواصل معنا واتساب لخدمتك'), findsOneWidget);
    },
  );
}

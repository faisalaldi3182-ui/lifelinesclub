import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/profile_screen.dart';
import 'package:lifeliensclub/screens/static_info_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'info section sits last before logout, and its pages open with links',
    (tester) async {
      // اعتراض قناة url_launcher: نسجّل الروابط المطلوبة ونُرجع false
      // (لا يوجد تطبيق بريد/واتساب في بيئة الاختبار) لاختبار رسالة الفشل.
      final List<String> launchedUrls = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          launchedUrls.add((call.arguments as Map)['url'] as String);
          return false;
        },
      );

      await pumpLocalized(
        tester,
        ProfileScreen(userName: 'Sara', userRole: 'car_wash', onLogout: () {}),
      );

      // الترتيب: لغة التطبيق → المعلومات والسياسات → شروط الاستخدام → تسجيل الخروج
      double topOf(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(topOf('App Language'), lessThan(topOf('Information & Policies')));
      expect(topOf('Information & Policies'), lessThan(topOf('Terms and Conditions')));
      expect(topOf('Terms and Conditions'), lessThan(topOf('Log Out')));

      // صفحة شروط الاستخدام تفتح بالمفاتيح الجديدة termsTitle / termsContent
      await tester.ensureVisible(find.text('Terms and Conditions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terms and Conditions'));
      await tester.pumpAndSettle();
      expect(find.byType(StaticInfoScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Terms and Conditions'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('By using the Lifelines Club app'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // صفحة الدعم الفني: البريد ورقم الواتساب قابلان للنقر
      await tester.ensureVisible(find.text('Technical Support & About'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Technical Support & About'));
      await tester.pumpAndSettle();

      await tester.tapOnText(
        find.textRange.ofSubstring('support@lifelines.sa'),
      );
      await tester.pumpAndSettle();
      await tester.tapOnText(find.textRange.ofSubstring('966532445349'));
      await tester.pumpAndSettle();

      expect(launchedUrls, [
        'mailto:support@lifelines.sa',
        'https://wa.me/966532445349',
      ]);
      // عند تعذر الفتح تظهر رسالة واضحة بدل الانهيار
      expect(
        find.text(
          "Couldn't open the link. Make sure the appropriate app is installed on your device.",
        ),
        findsWidgets,
      );
    },
  );
}

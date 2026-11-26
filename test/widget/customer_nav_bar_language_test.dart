import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/customer/customer_home_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('the bottom menu switches language right away', (tester) async {
    // زي التطبيق: الشاشة الرئيسية بتتفتح بـ Navigator.push، والصفحة المفتوحة
    // ما بتتعادش لما التطبيق يتعاد مع اللغة الجديدة — المنيو لازم يتغيّر لوحده.
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  const Scaffold(bottomNavigationBar: _FixedNavBar()),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);

    // اللغة بتتغيّر من مكان بره المنيو (في التطبيق: شيت اللغة في البروفايل).
    // context.setLocale من المنيو نفسه كان هيربطه باللغة ويخبّي المشكلة.
    final context = tester.element(find.byType(Navigator));
    // setLocale بيقرا ملف الترجمة (I/O حقيقي) — لازم يتنفّذ جوه runAsync
    await tester.runAsync(() async {
      await context.setLocale(const Locale('ar', 'SA'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(find.text('اكتشف'), findsOneWidget);
    expect(find.text('Discover'), findsNothing);
  });
}

class _FixedNavBar extends StatelessWidget {
  const _FixedNavBar();

  @override
  Widget build(BuildContext context) =>
      CustomerNavBar(index: 0, onSelected: (_) {});
}

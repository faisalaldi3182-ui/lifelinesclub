import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/widgets/load_error_view.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('full and compact error views show the retry message in Arabic', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      const Scaffold(
        body: Column(
          children: [
            Expanded(child: LoadErrorView(error: 'permission-denied')),
            SizedBox(height: 60, child: LoadErrorView(compact: true)),
          ],
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text('حدث خطأ، حاول مجدداً'), findsNWidgets(2));
    // Only the full view carries the connection hint.
    expect(
      find.text('تأكد من اتصالك بالإنترنت ثم حاول مرة أخرى.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.cloud_off_rounded), findsNWidgets(2));
  });
}

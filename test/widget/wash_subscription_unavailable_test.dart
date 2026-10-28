import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/my_wash/wash_customers_screen.dart';
import 'package:lifeliensclub/services/wash_card_service.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

// ملف لوحده: easy_localization ما بيحمّلش الترجمة لتاني اختبار في نفس الملف.
void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  testWidgets('a missing card says unavailable instead of spinning', (
    tester,
  ) async {
    await pumpLocalized(
      tester,
      WashSubscriptionScreen(
        cardId: 'nope',
        service: WashCardService(firestore: FakeFirebaseFirestore()),
      ),
      locale: const Locale('ar', 'SA'),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('غير متاح'), findsOneWidget);
  });
}

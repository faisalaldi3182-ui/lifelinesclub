import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/notification_route.dart';
import 'package:lifeliensclub/screens/my_wash/wash_customers_screen.dart';
import 'package:lifeliensclub/services/wash_card_service.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  test('purchase notification links to the subscription screen', () {
    // نفس الشكل اللي notifyUser بيكتبه في users/{uid}/notifications
    final route = PendingNotificationRoute.fromData({
      'route': '/wash-subscription',
      'arguments': {'id': 'card-1'},
    });
    expect(route?.route, PendingNotificationRoute.washSubscription);
    expect(route?.routeId, 'card-1');

    // ونفس الشكل لما يوصل في push (الوسائط JSON)
    final push = PendingNotificationRoute.fromData({
      'route': '/my-card',
      'arguments': '{"id":"card-1"}',
    });
    expect(push?.route, PendingNotificationRoute.myCard);
    expect(push?.routeId, 'card-1');
  });

  testWidgets('wash sees the customer, package, price and washes', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final card = db.collection('wash_cards').doc('card-1');
    await card.set({
      'wash_id': 'wash-1',
      'customer_name': 'أحمد علي',
      'customer_phone': '+966500000000',
      'package_name_ar': 'باقة 4 غسلات',
      'washes_total': 4,
      'washes_remaining': 3,
      'price': 120,
      'source': 'purchase',
      'short_code': 'K7QM3XPA',
      'purchased_at': Timestamp.fromDate(DateTime(2026, 10, 1)),
      'expires_at': Timestamp.fromDate(DateTime(2027, 1, 1)),
    });
    await card.collection('redemptions').add({
      'wash_id': 'wash-1',
      'branch_name': 'فرع النرجس',
      'remaining_after': 3,
      'at': Timestamp.fromDate(DateTime(2026, 10, 5)),
    });

    await pumpLocalized(
      tester,
      WashSubscriptionScreen(
        cardId: 'card-1',
        service: WashCardService(firestore: db),
      ),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text('أحمد علي'), findsWidgets);
    expect(find.text('K7QM-3XPA'), findsOneWidget);
    expect(find.textContaining('120'), findsOneWidget);
    expect(find.textContaining('فرع النرجس'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

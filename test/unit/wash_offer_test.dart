import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/notification_route.dart';
import 'package:lifeliensclub/models/wash_offer.dart';
import 'package:lifeliensclub/services/wash_offer_service.dart';

Future<WashOffer> _offer(Map<String, dynamic> data) async {
  final db = FakeFirebaseFirestore();
  final ref = db.collection('wash_offers').doc('o1');
  await ref.set({
    'wash_id': 'w1',
    'wash_name': 'مغسلة',
    'title': 'خصم',
    'body': 'نص',
    'type': 'discount',
    'status': 'sent',
    'expires_at': DateTime.now().add(const Duration(days: 3)),
    ...data,
  });
  return WashOffer.fromFirestore(await ref.get());
}

void main() {
  test('discounted price matches the server (rounded, min 1 SAR)', () async {
    final pct = await _offer({
      'discount_kind': 'percent',
      'discount_value': 15,
    });
    expect(pct.discountedPrice(199), 169.15);
    final amt = await _offer({'discount_kind': 'amount', 'discount_value': 50});
    expect(amt.discountedPrice(120), 70);
    expect(amt.discountedPrice(30), 1);
    final ad = await _offer({'type': 'announcement'});
    expect(ad.discountedPrice(30), 30);
  });

  test('an offer applies to its package (or all), only while live', () async {
    final one = await _offer({
      'discount_kind': 'percent',
      'discount_value': 10,
      'package_id': 'p1',
    });
    expect(one.appliesTo('p1'), isTrue);
    expect(one.appliesTo('p2'), isFalse);
    expect(one.isLive, isTrue);
    final all = await _offer({
      'discount_kind': 'percent',
      'discount_value': 10,
    });
    expect(all.appliesTo('p9'), isTrue);
    final stopped = await _offer({'status': 'stopped'});
    expect(stopped.isLive, isFalse);
    final ended = await _offer({
      'expires_at': DateTime.now().subtract(const Duration(minutes: 1)),
    });
    expect(ended.isLive, isFalse);
  });

  test('the offer notification opens the offer screen', () {
    final route = PendingNotificationRoute.fromData({
      'route': '/offer',
      'arguments': '{"id":"o1"}',
    });
    expect(route?.route, PendingNotificationRoute.washOffer);
    expect(route?.routeId, 'o1');
  });

  test('muting a wash adds and removes it from the customer list', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('users').doc('u1').set({'name': 'أحمد'});
    final service = WashOfferService(firestore: db);
    await service.setMuted('u1', 'w1', true);
    expect(await service.watchMuted('u1', 'w1').first, isTrue);
    await service.setMuted('u1', 'w1', false);
    expect(await service.watchMuted('u1', 'w1').first, isFalse);
  });
}

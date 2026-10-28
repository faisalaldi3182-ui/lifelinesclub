import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/notification_route.dart';
import 'package:lifeliensclub/models/wash_offer.dart';
import 'package:lifeliensclub/services/wash_offer_service.dart';
import 'package:lifeliensclub/widgets/offer_widgets.dart';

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

  test('gift washes, size, seats and the admin discount cap', () async {
    final bonus = await _offer({
      'type': 'bonus',
      'bonus_washes': 2,
      'size': 'suv',
      'max_uses': 3,
      'uses_count': 1,
    });
    expect(bonus.discountedPrice(199), 199);
    expect(bonus.appliesTo('p1', size: 'suv'), isTrue);
    expect(bonus.appliesTo('p1', size: 'sedan'), isFalse);
    expect(bonus.seatsLeft, 2);
    expect(offerHeadlineOf(bonus), '+2');
    final full = await _offer({
      'type': 'bonus',
      'max_uses': 1,
      'uses_count': 1,
    });
    expect(full.soldOut, isTrue);
    expect(full.isLive, isFalse);
    final capped = await _offer({
      'discount_kind': 'amount',
      'discount_value': 50,
      'max_discount_percent': 30,
    });
    expect(capped.discountedPrice(100), 70);
    final scheduled = await _offer({'status': 'scheduled'});
    expect(scheduled.isLive, isFalse);
    expect(scheduled.isScheduled, isTrue);
  });

  test('auto-apply picks the best live offer for a package', () async {
    final pct = await _offer({
      'wash_id': 'w1',
      'discount_kind': 'percent',
      'discount_value': 10,
    });
    final gift = await _offer({
      'wash_id': 'w1',
      'type': 'bonus',
      'bonus_washes': 1,
      'package_id': 'p1',
    });
    final other = await _offer({
      'wash_id': 'w2',
      'discount_kind': 'percent',
      'discount_value': 50,
    });
    OfferBook.live.value = [pct, gift, other];
    addTearDown(() => OfferBook.live.value = const []);
    // غسلات الهدية أولاً لو بتنطبق
    expect(OfferBook.bestFor(washId: 'w1', packageId: 'p1')?.isBonus, isTrue);
    expect(OfferBook.bestFor(washId: 'w1', packageId: 'p2')?.discountValue, 10);
    expect(OfferBook.bestFor(washId: 'w3', packageId: 'p1'), isNull);
  });
}

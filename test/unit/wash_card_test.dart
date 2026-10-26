import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/wash_card.dart';

Future<WashCard> _card(Map<String, dynamic> data) async {
  final db = FakeFirebaseFirestore();
  final ref = db.collection('wash_cards').doc('c1');
  await ref.set({
    'wash_id': 'w1',
    'wash_name': 'مغسلة',
    'package_name_ar': 'باقة',
    'size': 'suv',
    'washes_total': 10,
    'washes_remaining': 4,
    'qr_token': 'abcdefghijklmnopqrstuvwx',
    'short_code': 'K7QM3XPA',
    'status': 'active',
    ...data,
  });
  return WashCard.fromFirestore(await ref.get());
}

void main() {
  final now = DateTime(2026, 10, 25, 12);

  test('QR content and readable code', () async {
    final card = await _card({});
    // must match QR_PREFIX in functions/wash_cards.js
    expect(card.qrData, 'LLWC:abcdefghijklmnopqrstuvwx');
    expect(card.displayCode, 'K7QM-3XPA');
    expect(card.size, VehicleSize.suv);
  });

  test('status follows washes left and expiry, like the server', () async {
    expect(
      (await _card({'expires_at': DateTime(2026, 12, 1)})).statusAt(now),
      WashCardStatus.active,
    );
    expect(
      (await _card({'washes_remaining': 0})).statusAt(now),
      WashCardStatus.usedUp,
    );
    expect(
      (await _card({'expires_at': DateTime(2026, 10, 25, 11)})).statusAt(now),
      WashCardStatus.expired,
    );
    expect(
      (await _card({'status': 'cancelled'})).statusAt(now),
      WashCardStatus.cancelled,
    );
  });
}

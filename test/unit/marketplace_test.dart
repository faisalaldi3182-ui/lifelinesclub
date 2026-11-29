import '../support/fake_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/service_category.dart';
import 'package:lifeliensclub/models/wash_card.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:lifeliensclub/v2/app_v2.dart';

Future<WashPackage> _item(
  FakeFirebaseFirestore db,
  Map<String, dynamic> data,
) async {
  final ref = await db.collection('car_washes/w1/packages').add({
    'wash_id': 'w1',
    'name_ar': 'x',
    'prices': [
      {'size': 'any', 'price': 400, 'installment_price': 429},
    ],
    ...data,
  });
  return WashPackage.fromFirestore(await ref.get());
}

void main() {
  group('items', () {
    test('old packages keep working as wash packages', () async {
      final db = FakeFirebaseFirestore();
      final p = await _item(db, {'washes_count': 10});
      expect(p.kind, ItemKind.package);
      expect(p.serviceCategory, 'wash');
      expect(p.installmentEnabled, isTrue);
      expect(p.maxQuantity, 1);
      expect(p.isVoucher, isFalse);
    });

    test('a tire product with specs and no installments', () async {
      final db = FakeFirebaseFirestore();
      final p = await _item(db, {
        'kind': 'product',
        'service_category': 'tires',
        'brand': 'Michelin',
        'specs': {'tire_size': '205/55R16', 'year': ''},
        'installment_enabled': false,
        'max_quantity': 4,
      });
      expect(p.kind, ItemKind.product);
      expect(p.isVoucher, isTrue);
      expect(p.specs, {'tire_size': '205/55R16'});
      expect(p.installmentEnabled, isFalse);
      expect(p.maxQuantity, 4);
    });

    test('an offer is only available inside its dates', () async {
      final db = FakeFirebaseFirestore();
      final now = DateTime(2026, 11, 9);
      final p = await _item(db, {
        'kind': 'offer',
        'starts_at': DateTime(2026, 11, 1),
        'ends_at': DateTime(2026, 11, 30),
      });
      expect(p.isAvailableAt(now), isTrue);
      expect(p.isAvailableAt(DateTime(2026, 12, 1)), isFalse);
      expect(p.isAvailableAt(DateTime(2026, 10, 1)), isFalse);
    });
  });

  test('a center splits wash packages from other items', () async {
    final db = FakeFirebaseFirestore();
    final wash = await _item(db, {'washes_count': 5});
    final oil = await _item(db, {
      'kind': 'product',
      'service_category': 'oil',
    });
    final center = NearbyWash(
      wash: const CarWashProfile(
        id: 'w1',
        name: 'Center',
        description: '',
        phone: '',
        logoUrl: '',
        coverUrl: '',
        status: WashStatus.approved,
        isOpen: true,
      ),
      branches: const [],
      packages: [wash, oil],
      nearestBranch: null,
      distanceKm: null,
      position: null,
    );
    expect(center.packages, [wash]);
    expect(center.otherItems, [oil]);
    expect(center.offers('oil'), isTrue);
    final catalog = WashCatalog(washes: [center], position: null);
    expect(catalog.itemsIn('oil').single.package, oil);
    expect(catalog.washCenters, [center]);
  });

  test('installment price matches the server formula', () {
    expect(InstallmentFees.defaults.installmentPriceFor(400), 429);
    expect(
      const InstallmentFees(vatOnFees: true).installmentPriceFor(400),
      434,
    );
    expect(
      InstallmentFees.fromMap({
        'tabby': {'percent': 5, 'fixed': 0},
        'tamara': {'percent': 10, 'fixed': 0},
      }).installmentPriceFor(100),
      112,
    );
  });

  test('voucher cards', () async {
    final db = FakeFirebaseFirestore();
    final ref = db.collection('wash_cards').doc('c1');
    await ref.set({
      'item_kind': 'product',
      'quantity': 4,
      'washes_total': 1,
      'washes_remaining': 1,
    });
    final card = WashCard.fromFirestore(await ref.get());
    expect(card.isVoucher, isTrue);
    expect(card.quantity, 4);
  });

  test('who may try the new version', () {
    // مفيش إعداد على السيرفر = الشكل الجديد للكل
    expect(AppV2.isAllowed(null, 'u1'), isTrue);
    expect(AppV2.isAllowed({'mode': 'off'}, 'u1'), isFalse);
    expect(AppV2.isAllowed({'mode': 'all'}, null), isTrue);
    expect(
      AppV2.isAllowed({
        'mode': 'testers',
        'tester_uids': ['u1'],
      }, 'u1'),
      isTrue,
    );
    expect(
      AppV2.isAllowed({
        'mode': 'testers',
        'tester_uids': ['u1'],
      }, 'u2'),
      isFalse,
    );
  });
}

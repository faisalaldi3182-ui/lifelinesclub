import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';

void main() {
  test('package keeps per-size prices, validity and usage options', () async {
    final db = FakeFirebaseFirestore();
    final ref = db
        .collection('car_washes')
        .doc('w1')
        .collection('packages')
        .doc('p1');
    await ref.set({
      'wash_id': 'w1',
      'name_ar': 'باقة 10 غسلات',
      'name_en': '10 washes',
      'washes_count': 10,
      'validity_value': 2,
      'validity_unit': 'months',
      'prices': [
        {'size': 'sedan', 'price': 300},
        {'size': 'suv', 'price': 380.5},
        {'size': 'unknown', 'price': 10}, // ignored
      ],
      'branch_scope': 'single',
      'requires_plate': true,
    });

    final p = WashPackage.fromFirestore(await ref.get());

    expect(p.washesCount, 10);
    expect(p.validityValue, 2);
    expect(p.validityUnit, ValidityUnit.months);
    expect(p.prices.map((e) => e.size), [VehicleSize.sedan, VehicleSize.suv]);
    expect(p.minPrice, 300);
    expect(p.branchScope, BranchScope.single);
    expect(p.requiresPlate, isTrue);
    expect(p.isActive, isTrue); // default when missing
    expect(p.name('en'), '10 washes');
    expect(p.name('ar'), 'باقة 10 غسلات');
  });

  test('wash status defaults to pending', () async {
    final db = FakeFirebaseFirestore();
    final ref = db.collection('car_washes').doc('w1');
    await ref.set({'name': 'X'});
    expect(
      CarWashProfile.fromFirestore(await ref.get()).status,
      WashStatus.pending,
    );
  });
}

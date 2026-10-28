import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/services/vehicle_service.dart';

void main() {
  test('a card fits its size or smaller, never bigger', () {
    expect(VehicleSize.sedan.fits(VehicleSize.small), isTrue);
    expect(VehicleSize.sedan.fits(VehicleSize.sedan), isTrue);
    expect(VehicleSize.sedan.fits(VehicleSize.suv), isFalse);
    expect(VehicleSize.small.fits(VehicleSize.large), isFalse);
    // سعر موحد ← أي حجم
    for (final size in VehicleSizeX.carSizes) {
      expect(VehicleSize.any.fits(size), isTrue);
    }
    expect(VehicleSizeX.carSizes, isNot(contains(VehicleSize.any)));
    expect(VehicleSizeX.fromKey('any'), VehicleSize.any);
  });

  test('a package with one "any" price is a unified-price package', () async {
    final db = FakeFirebaseFirestore();
    final unified = db.collection('p').doc('u');
    await unified.set({
      'wash_id': 'w',
      'name_ar': 'باقة',
      'washes_count': 4,
      'prices': [
        {'size': 'any', 'price': 100},
      ],
    });
    final perSize = db.collection('p').doc('s');
    await perSize.set({
      'wash_id': 'w',
      'name_ar': 'باقة',
      'washes_count': 4,
      'prices': [
        {'size': 'sedan', 'price': 100},
        {'size': 'suv', 'price': 140},
      ],
    });
    expect(WashPackage.fromFirestore(await unified.get()).anySize, isTrue);
    final p = WashPackage.fromFirestore(await perSize.get());
    expect(p.anySize, isFalse);
    expect(p.minPrice, 100);
  });

  test('my cars: saved with a normalized plate, listed in order', () async {
    final db = FakeFirebaseFirestore();
    final service = VehicleService(firestore: db);
    await service.add('u1', plate: '  abc   1234 ', size: VehicleSize.sedan);
    await service.add(
      'u1',
      plate: 'XYZ 9',
      size: VehicleSize.suv,
      label: 'العائلة',
    );
    final cars = await service.watch('u1').first;
    expect(cars.map((c) => c.plate), ['ABC 1234', 'XYZ 9']);
    expect(cars.last.title, 'العائلة • XYZ 9');
    expect(cars.first.size, VehicleSize.sedan);
  });
}

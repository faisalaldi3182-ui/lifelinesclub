import '../support/fake_firestore.dart';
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
    final service = VehicleService();
    await service.add(
      'u1',
      const VehicleDraft(plate: '  abc   1234 ', size: VehicleSize.sedan),
    );
    await service.add(
      'u1',
      const VehicleDraft(plate: 'XYZ 9', size: VehicleSize.suv, label: 'العائلة'),
    );
    final cars = await service.watch('u1').first;
    expect(cars.map((c) => c.plate), ['ABC 1234', 'XYZ 9']);
    expect(cars.last.title, 'العائلة • XYZ 9');
    expect(cars.first.size, VehicleSize.sedan);
  });

  test('my cars: the first car is primary, and primary moves on request', () async {
    final db = FakeFirebaseFirestore();
    final service = VehicleService();
    final first = await service.add(
      'u1',
      const VehicleDraft(plate: 'ABJ 1', size: VehicleSize.sedan),
    );
    final second = await service.add(
      'u1',
      const VehicleDraft(
        plate: 'ABJ 2',
        size: VehicleSize.suv,
        make: 'toyota',
        makeAr: 'تويوتا',
        makeEn: 'Toyota',
        model: 'Land Cruiser',
        year: 2024,
        color: 'white',
      ),
    );
    var cars = await service.watch('u1').first;
    expect(cars.first.id, first);
    expect(cars.where((c) => c.isDefault).map((c) => c.id), [first]);

    await service.setDefault('u1', second);
    cars = await service.watch('u1').first;
    // الأساسية بتظهر الأول، وواحدة بس
    expect(cars.first.id, second);
    expect(cars.where((c) => c.isDefault).length, 1);
    expect(cars.first.carName('en'), 'Toyota Land Cruiser 2024');
  });

  test('my cars: editing keeps the car and its primary flag', () async {
    final db = FakeFirebaseFirestore();
    final service = VehicleService();
    final id = await service.add(
      'u1',
      const VehicleDraft(plate: 'ABJ 1', size: VehicleSize.sedan),
    );
    await service.update(
      'u1',
      id,
      const VehicleDraft(plate: 'ABJ 1', size: VehicleSize.suv, model: 'X5'),
    );
    final car = (await service.watch('u1').first).single;
    expect(car.size, VehicleSize.suv);
    expect(car.model, 'X5');
    expect(car.isDefault, isTrue);
  });
}

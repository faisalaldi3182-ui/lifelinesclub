import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_catalog.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/vehicle.dart';
import 'package:lifeliensclub/services/customer_profile_service.dart';
import 'package:lifeliensclub/services/vehicle_service.dart';

void main() {
  group('SaudiPlate', () {
    test('حروف عربي وأرقام عربي ← لوحة بالصيغتين', () {
      final p = SaudiPlate.parse('أ ب ح', '١٢٣٤')!;
      expect(p.latin, 'ABJ 1234');
      expect(p.arabic, 'أ ب ح ١٢٣٤');
    });

    test('حروف إنجليزي صغيرة تتقبل', () {
      expect(SaudiPlate.parse('abj', '12')!.latin, 'ABJ 12');
      expect(SaudiPlate.parse('هـ', '5')!.latin, 'H 5');
    });

    test('حروف مش موجودة في اللوح السعودية أو أرقام كتير ← مرفوضة', () {
      expect(SaudiPlate.parse('ABC', '1234'), isNull); // C مش حرف لوحة
      expect(SaudiPlate.parse('ABJD', '1'), isNull); // 4 حروف
      expect(SaudiPlate.parse('ABJ', '12345'), isNull);
      expect(SaudiPlate.parse('', '12'), isNull);
    });

    test('لوحة محفوظة بترجع للتعديل', () {
      final p = SaudiPlate.fromLatin('ABJ 1234')!;
      expect(p.letters, 'ABJ');
      expect(p.digits, '1234');
      expect(SaudiPlate.fromLatin('DUBAI 55'), isNull);
    });
  });

  group('كتالوج السيارات', () {
    test('الحجم بيتقترح من الموديل', () {
      expect(suggestedSize('toyota', 'Land Cruiser'), VehicleSize.suv);
      expect(suggestedSize('toyota', 'camry'), VehicleSize.sedan);
      expect(suggestedSize('toyota', 'Hilux'), VehicleSize.large);
      expect(suggestedSize('toyota', 'موديل غريب'), isNull);
      expect(suggestedSize('ferrari', 'Roma'), isNull);
    });

    test('مفاتيح الماركات مش مكررة، وكل ماركة ليها موديلات موجودة في اللستة', () {
      final keys = kCarMakes.map((m) => m.key).toList();
      expect(keys.toSet().length, keys.length);
      for (final k in kCarModels.keys) {
        expect(carMakeByKey(k), isNotNull, reason: k);
      }
      expect(kCarModels.length, greaterThanOrEqualTo(25));
    });

    test('البحث بالعربي أو الإنجليزي', () {
      final toyota = carMakeByKey('toyota')!;
      expect(toyota.matches('تويو'), isTrue);
      expect(toyota.matches('TOY'), isTrue);
      expect(toyota.matches('kia'), isFalse);
    });
  });

  group('Vehicle', () {
    test('اسم السيارة من الماركة والموديل والسنة', () {
      const v = Vehicle(
        id: '1',
        plate: 'ABJ 1234',
        size: VehicleSize.sedan,
        make: 'toyota',
        model: 'Camry',
        year: 2022,
      );
      expect(v.carName('ar'), 'تويوتا Camry 2022');
      expect(v.displayName('en'), 'Toyota Camry 2022');
    });

    test('سيارة قديمة (لوحة وحجم بس) بتعرض اللوحة', () {
      const v = Vehicle(id: '1', plate: 'ABC 1', size: VehicleSize.suv);
      expect(v.displayName('ar'), 'ABC 1');
    });

    test('ماركة "أخرى" بتعرض الاسم اللي العميل كتبه', () {
      const v = Vehicle(
        id: '1',
        plate: 'X 1',
        size: VehicleSize.sedan,
        make: kOtherMakeKey,
        makeAr: 'شيري جديدة',
        makeEn: 'شيري جديدة',
        model: 'Z',
      );
      expect(v.carName('en'), 'شيري جديدة Z');
    });

    test('الحقول اللي بتتحفظ هي اللي القواعد بتسمح بيها', () {
      const draft = VehicleDraft(plate: ' abj  1234 ', size: VehicleSize.suv);
      expect(draft.toMap().keys.toSet(), {
        'plate', 'plate_ar', 'size', 'label', 'make', 'make_ar', 'make_en',
        'model', 'year', 'color',
      });
      expect(draft.toMap()['plate'], 'ABJ 1234');
    });
  });

  group('ملف العميل', () {
    test('نسبة الاكتمال 25% لكل خطوة', () {
      const half = ProfileCompletion(
        hasName: true,
        hasEmail: false,
        hasPhoto: false,
        hasVehicle: true,
      );
      expect(half.percent, 50);
      expect(half.isComplete, isFalse);
    });

    test('الإيميل اختياري، ولو اتكتب لازم يكون صحيح', () {
      expect(isValidEmail(''), isTrue);
      expect(isValidEmail('ali@example.com'), isTrue);
      expect(isValidEmail('ali@'), isFalse);
      expect(isValidEmail('ali example.com'), isFalse);
    });
  });

  test('كل ماركة في اللستة ليها لوجو (ما عدا اللي مالهاش لوجو متاح)', () {
    // ماركات مش موجودة في مجموعة اللوجوهات — بيظهر مكانها أول حرف
    const noLogo = {kOtherMakeKey, 'tank', 'jaecoo', 'kaiyi'};
    final missing = [
      for (final m in kCarMakes)
        if (!noLogo.contains(m.key) &&
            !File('assets/car_logos/${m.key}.png').existsSync())
          m.key,
    ];
    expect(missing, isEmpty);
  });
}

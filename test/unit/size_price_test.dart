import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';

void main() {
  group('SizePrice — سعر الكاش وسعر التقسيط', () {
    const both = SizePrice(VehicleSize.sedan, 300, installmentPrice: 345);
    const cashOnly = SizePrice(VehicleSize.sedan, 300);

    test('تابي وتمارا بسعر التقسيط، والباقي بسعر الكاش', () {
      expect(both.priceFor('card'), 300);
      expect(both.priceFor('apple_pay'), 300);
      expect(both.priceFor('tabby'), 345);
      expect(both.priceFor('tamara'), 345);
    });

    test('من غير سعر تقسيط ← التقسيط بسعر الكاش', () {
      expect(cashOnly.priceFor('tabby'), 300);
      expect(cashOnly.hasDistinctInstallment, isFalse);
      expect(both.hasDistinctInstallment, isTrue);
    });

    test('سعر التقسيط بيتحفظ بس لو موجود', () {
      expect(both.toMap(), {
        'size': 'sedan',
        'price': 300.0,
        'installment_price': 345.0,
      });
      expect(cashOnly.toMap().containsKey('installment_price'), isFalse);
    });
  });
}

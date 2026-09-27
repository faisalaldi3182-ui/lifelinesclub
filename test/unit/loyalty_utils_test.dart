import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/loyalty_utils.dart';

void main() {
  group('loyaltyTierFor', () {
    test('less than 10 completed orders is New Member', () {
      expect(loyaltyTierFor(0), LoyaltyTier.newMember);
      expect(loyaltyTierFor(9), LoyaltyTier.newMember);
    });

    test('10 to 19 completed orders is Special Client', () {
      expect(loyaltyTierFor(10), LoyaltyTier.specialClient);
      expect(loyaltyTierFor(19), LoyaltyTier.specialClient);
    });

    test('20 or more completed orders is Place Owner', () {
      expect(loyaltyTierFor(20), LoyaltyTier.placeOwner);
      expect(loyaltyTierFor(150), LoyaltyTier.placeOwner);
    });
  });

  test('isOrderCompleted matches both completed statuses only', () {
    expect(isOrderCompleted('مكتمل'), isTrue);
    expect(isOrderCompleted('تم التسليم'), isTrue);
    expect(isOrderCompleted('قيد المعالجة'), isFalse);
    expect(isOrderCompleted('ملغي'), isFalse);
    expect(isOrderCompleted(null), isFalse);
  });

  test('readCount tolerates missing and non-integer values', () {
    expect(readCount(null), 0);
    expect(readCount(12), 12);
    expect(readCount(12.0), 12);
    expect(readCount('12'), 0);
  });
}

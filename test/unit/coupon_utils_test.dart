import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/coupon_utils.dart';

void main() {
  group('sanitizeCouponCode', () {
    test('uppercases lowercase codes', () {
      expect(sanitizeCouponCode('lfc-x9k2'), 'LFC-X9K2');
    });

    test('strips internal whitespace produced by camera scans', () {
      expect(sanitizeCouponCode('LFC- X9K2 '), 'LFC-X9K2');
    });

    test('strips tabs and newlines, not just spaces', () {
      expect(sanitizeCouponCode('LFC\t-\nX9K2'), 'LFC-X9K2');
    });

    test('returns empty string unchanged', () {
      expect(sanitizeCouponCode(''), '');
    });

    test('returns empty string for whitespace-only input', () {
      expect(sanitizeCouponCode('   '), '');
    });

    test('is idempotent on an already-clean code', () {
      const clean = 'LFC-X9K2';
      expect(sanitizeCouponCode(clean), clean);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/access_policy.dart';

void main() {
  test('only car wash owners and admins can use the app (B2B)', () {
    expect(AccessPolicy.canUseApp('car_wash'), isTrue);
    expect(AccessPolicy.canUseApp('admin'), isTrue);
    expect(AccessPolicy.canUseApp('customer'), isFalse);
    // Missing or unexpected roles are blocked too, never let through.
    expect(AccessPolicy.canUseApp(null), isFalse);
    expect(AccessPolicy.canUseApp(''), isFalse);
  });

  test('every new account registers as a car wash', () {
    expect(AccessPolicy.registrationRole, 'car_wash');
    expect(AccessPolicy.canUseApp(AccessPolicy.registrationRole), isTrue);
  });
}

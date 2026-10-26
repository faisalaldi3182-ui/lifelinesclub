import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/access_policy.dart';

void main() {
  test('car wash owners, customers and admins can use the app', () {
    expect(AccessPolicy.canUseApp('car_wash'), isTrue);
    expect(AccessPolicy.canUseApp('customer'), isTrue);
    expect(AccessPolicy.canUseApp('admin'), isTrue);
    // Missing or unexpected roles are blocked, never let through.
    expect(AccessPolicy.canUseApp(null), isFalse);
    expect(AccessPolicy.canUseApp(''), isFalse);
    expect(AccessPolicy.canUseApp('guest'), isFalse);
  });

  test('a new account is either a car wash or a customer — never admin', () {
    expect(AccessPolicy.registrationRoles, ['car_wash', 'customer']);
    expect(AccessPolicy.registrationRoles, isNot(contains('admin')));
    for (final role in AccessPolicy.registrationRoles) {
      expect(AccessPolicy.canUseApp(role), isTrue);
    }
  });
}

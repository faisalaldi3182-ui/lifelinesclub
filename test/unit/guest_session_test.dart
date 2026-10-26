import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/guest_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => GuestSession.active.value = false);

  test('choosing "Browse as Guest" survives an app restart', () async {
    SharedPreferences.setMockInitialValues({});
    await GuestSession.enter();
    expect(GuestSession.active.value, isTrue);

    // Simulated relaunch: memory is fresh, the saved choice is restored.
    GuestSession.active.value = false;
    await GuestSession.restore();
    expect(GuestSession.active.value, isTrue);
  });

  test('signing in clears the saved guest choice', () async {
    SharedPreferences.setMockInitialValues({'guest_mode': true});
    await GuestSession.restore();
    expect(GuestSession.active.value, isTrue);

    await GuestSession.exit();
    GuestSession.active.value = true; // stale memory must not matter
    await GuestSession.restore();
    expect(GuestSession.active.value, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getBool('guest_mode'),
      isNull,
    );
  });

  test('a fresh install starts on the login screen', () async {
    SharedPreferences.setMockInitialValues({});
    await GuestSession.restore();
    expect(GuestSession.active.value, isFalse);
  });
}

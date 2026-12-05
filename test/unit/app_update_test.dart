import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/app_update.dart';

void main() {
  test('forced below min build, optional below latest, none otherwise', () {
    final c = AppUpdateConfig.fromJson({
      'min_build': 31,
      'latest_build': 33,
      'android_url': 'https://play.google.com/store/apps/details?id=com.lifelinesclub.app',
      'ios_url': 'https://apps.apple.com/app/id1',
    });
    expect(c.needFor(30), UpdateNeed.forced);
    expect(c.needFor(31), UpdateNeed.optional);
    expect(c.needFor(32), UpdateNeed.optional);
    expect(c.needFor(33), UpdateNeed.none);
    expect(c.needFor(40), UpdateNeed.none);
    expect(c.storeUrl(ios: true), 'https://apps.apple.com/app/id1');
  });

  test('unknown build or empty config never locks the app', () {
    const empty = AppUpdateConfig();
    expect(empty.needFor(1), UpdateNeed.none);
    expect(AppUpdateConfig.fromJson({'min_build': 50}).needFor(0), UpdateNeed.none);
    expect(AppUpdateConfig.fromJson({'min_build': 'x', 'latest_build': -3}).needFor(1), UpdateNeed.none);
  });

  test('custom message follows the app language', () {
    final c = AppUpdateConfig.fromJson({'message_ar': 'حدّث', 'message_en': 'Update'});
    expect(c.message('ar'), 'حدّث');
    expect(c.message('en'), 'Update');
  });
}

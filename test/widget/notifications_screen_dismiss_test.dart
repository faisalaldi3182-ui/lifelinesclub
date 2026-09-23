import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/notifications_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('swiping a notification away hides it locally without deleting the Firestore doc', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final dismissedDoc = await firestore.collection('notifications').add({
      'title': 'Flash sale is live now! ⚡',
      'body': 'Get 50% off washing and polishing supplies for 24 hours only.',
      'audience': 'all',
      'status': 'sent',
      'is_read': false,
      'sent_at': Timestamp.now(),
    });
    await firestore.collection('notifications').add({
      'title': 'Your order is confirmed 📦',
      'body': 'Order #10294 is being prepared and will ship soon.',
      'audience': 'all',
      'status': 'sent',
      'is_read': true,
      'sent_at': Timestamp.now(),
    });

    await pumpLocalized(tester, NotificationsScreen(firestore: firestore));

    expect(find.text('Flash sale is live now! ⚡'), findsOneWidget);

    await tester.drag(find.text('Flash sale is live now! ⚡'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Flash sale is live now! ⚡'), findsNothing);
    // The other notification remains untouched.
    expect(find.text('Your order is confirmed 📦'), findsOneWidget);

    // Soft delete: the swipe must NOT delete the underlying Firestore
    // document — it should still be there for other users/devices.
    final remaining = await firestore.collection('notifications').get();
    expect(remaining.docs.length, 2);

    // The dismissed notification's ID should now be stored locally so it
    // stays hidden on this device even after the stream re-emits.
    final prefs = await SharedPreferences.getInstance();
    final hiddenIds = prefs.getStringList('notifications_hidden_ids') ?? [];
    expect(hiddenIds, contains(dismissedDoc.id));
  });
}

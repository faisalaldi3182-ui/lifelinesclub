import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/notifications_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('swiping a notification deletes it for this user only', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final dismissedDoc = await firestore.collection('notifications').add({
      'title': 'Flash sale is live now! ⚡',
      'body': 'Get 50% off washing and polishing supplies for 24 hours only.',
      'audience': 'all',
      'status': 'sent',
      'sent_at': Timestamp.now(),
    });
    await firestore.collection('notifications').add({
      'title': 'Your order is confirmed 📦',
      'body': 'Order #10294 is being prepared and will ship soon.',
      'audience': 'all',
      'status': 'sent',
      'sent_at': Timestamp.now(),
    });

    await pumpLocalized(
      tester,
      NotificationsScreen(userId: 'user-1', firestore: firestore),
    );

    expect(find.text('Flash sale is live now! ⚡'), findsOneWidget);

    await tester.drag(
      find.text('Flash sale is live now! ⚡'),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Flash sale is live now! ⚡'), findsNothing);
    // The other notification remains untouched.
    expect(find.text('Your order is confirmed 📦'), findsOneWidget);

    // The shared broadcast document must survive for every other recipient.
    final remaining = await firestore.collection('notifications').get();
    expect(remaining.docs.length, 2);

    // The deletion is recorded in this user's own notification state.
    final state = await firestore
        .doc('users/user-1/notification_states/${dismissedDoc.id}')
        .get();
    expect(state.data()?['is_deleted'], true);
  });
}

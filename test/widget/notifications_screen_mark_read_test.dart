import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/notifications_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('renders live notifications and marks all as read', (tester) async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('notifications').add({
      'title': 'Flash sale is live now! ⚡',
      'body': 'Get 50% off washing and polishing supplies for 24 hours only.',
      'audience': 'all',
      'is_read': false,
      'sent_at': Timestamp.now(),
    });
    final orderDoc = await firestore.collection('notifications').add({
      'title': 'Your order is confirmed 📦',
      'body': 'Order #10294 is being prepared and will ship soon.',
      'audience': 'all',
      'is_read': false,
      'sent_at': Timestamp.now(),
    });

    await pumpLocalized(tester, NotificationsScreen(firestore: firestore));

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Flash sale is live now! ⚡'), findsOneWidget);
    expect(find.text('Your order is confirmed 📦'), findsOneWidget);

    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();

    // Marking all as read should not remove or rename any notification.
    expect(find.text('Flash sale is live now! ⚡'), findsOneWidget);

    // The underlying Firestore documents should now be flagged as read.
    final updated = await orderDoc.get();
    expect(updated.data()?['is_read'], true);
  });
}

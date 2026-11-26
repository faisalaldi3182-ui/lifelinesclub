import '../support/fake_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/notifications_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'hides notifications sent before the user joined and marks all as read',
    (tester) async {
      final firestore = FakeFirebaseFirestore(uid: 'user-1');
      final DateTime joinedAt = DateTime.now().subtract(
        const Duration(days: 3),
      );

      // السيرفر بيفلتر بتاريخ إنشاء الحساب نفسه
      await firestore.collection('users').doc('user-1').set({
        'role': 'customer',
        'created_at': Timestamp.fromDate(joinedAt),
      });
      await firestore.collection('notifications').add({
        'title': 'Sent before you joined',
        'body': 'This must never reach a newer account.',
        'audience': 'all',
        'status': 'sent',
        'sent_at': Timestamp.fromDate(
          joinedAt.subtract(const Duration(days: 1)),
        ),
      });
      await firestore.collection('notifications').add({
        'title': 'Flash sale is live now! ⚡',
        'body': 'Get 50% off washing and polishing supplies for 24 hours only.',
        'audience': 'all',
        'status': 'sent',
        'sent_at': Timestamp.now(),
      });
      final orderDoc = await firestore.collection('notifications').add({
        'title': 'Your order is confirmed 📦',
        'body': 'Order #10294 is being prepared and will ship soon.',
        'audience': 'all',
        'status': 'sent',
        'sent_at': Timestamp.fromDate(joinedAt.add(const Duration(hours: 1))),
      });

      await pumpLocalized(
        tester,
        NotificationsScreen(
          userId: 'user-1',
          joinedAt: joinedAt,
        ),
      );

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Sent before you joined'), findsNothing);
      expect(find.text('Flash sale is live now! ⚡'), findsOneWidget);
      expect(find.text('Your order is confirmed 📦'), findsOneWidget);
      // Grouped by day.
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Older'), findsOneWidget);
      expect(find.text('2 unread'), findsOneWidget);

      await tester.tap(find.text('Mark all as read'));
      await tester.pumpAndSettle();

      // Marking all as read should not remove or rename any notification.
      expect(find.text('Flash sale is live now! ⚡'), findsOneWidget);
      expect(find.text('Mark all as read'), findsNothing);

      // Read state is per user — the shared document is left untouched.
      final state = await firestore
          .doc('users/user-1/notification_states/${orderDoc.id}')
          .get();
      expect(state.data()?['is_read'], true);
      expect((await orderDoc.get()).data()?.containsKey('is_read'), false);
    },
  );
}

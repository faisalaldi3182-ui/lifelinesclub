import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/push_notification_service.dart';
import 'package:lifeliensclub/screens/notifications_screen.dart';

import 'test_localization_helper.dart';

// See profile_screen_customer_test.dart for why each localized scenario gets its own file.
void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets(
    'personal welcome notification shows in the feed and tapping it marks it read and routes',
    (tester) async {
      final firestore = FakeFirebaseFirestore();
      // Written by the sendWelcomeNotification Cloud Function.
      await firestore.doc('users/user-1/notifications/welcome').set({
        'title': 'Welcome to Lifelines Club! 👋',
        'body': 'Use code LLc20 on your first order.',
        'route': '/offers',
        'arguments': {'id': 'welcome-offer'},
        'type': 'offer',
        'status': 'sent',
        // Earlier than joinedAt below: personal notifications skip the join-date
        // filter, which only guards the shared broadcast feed.
        'sent_at': Timestamp.fromDate(
          DateTime.now().subtract(const Duration(hours: 2)),
        ),
      });
      await firestore.collection('notifications').add({
        'title': 'Broadcast for everyone',
        'body': 'Shared with all users.',
        'audience': 'all',
        'status': 'sent',
        'sent_at': Timestamp.now(),
      });

      // Push the screen on top of a home route so tapping can pop back to it.
      await pumpLocalized(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => NotificationsScreen(
                  userId: 'user-1',
                  joinedAt: DateTime.now().subtract(const Duration(hours: 1)),
                  firestore: firestore,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome to Lifelines Club! 👋'), findsOneWidget);
      expect(find.text('Broadcast for everyone'), findsOneWidget);

      await tester.tap(find.text('Welcome to Lifelines Club! 👋'));
      await tester.pumpAndSettle();

      final pending = PushNotificationService.pendingRoute.value;
      expect(pending?.route, '/offers');
      expect(pending?.routeId, 'welcome-offer');
      expect(
        find.text('open'),
        findsOneWidget,
      ); // popped back to the home route

      final state = await firestore
          .doc('users/user-1/notification_states/welcome')
          .get();
      expect(state.data()?['is_read'], true);
    },
  );
}

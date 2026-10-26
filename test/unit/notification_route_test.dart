import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/notification_route.dart';

void main() {
  group('PendingNotificationRoute.fromData', () {
    test('reads route and JSON-encoded arguments from an FCM data payload', () {
      final route = PendingNotificationRoute.fromData({
        'route': '/product',
        'arguments': '{"id":"p-42","source":"push"}',
      });

      expect(route?.route, '/product');
      expect(route?.routeId, 'p-42');
      expect(route?.arguments['source'], 'push');
    });

    test('reads map arguments from a Firestore document', () {
      final route = PendingNotificationRoute.fromData({
        'route': '/offers',
        'arguments': {'id': 'summer'},
      });

      expect(route?.route, '/offers');
      expect(route?.routeId, 'summer');
    });

    test('falls back to action_type/action_id for older messages', () {
      final route = PendingNotificationRoute.fromData({
        'action_type': 'product',
        'action_id': 'p-7',
      });

      expect(route?.route, '/product');
      expect(route?.routeId, 'p-7');
    });

    test('keeps the legacy route_id field working', () {
      final route = PendingNotificationRoute.fromData({
        'route': '/product',
        'route_id': 'p-legacy',
      });

      expect(route?.routeId, 'p-legacy');
    });

    test('ignores malformed arguments but still routes', () {
      final route = PendingNotificationRoute.fromData({
        'route': '/academy',
        'arguments': 'not json',
      });

      expect(route?.route, '/academy');
      expect(route?.arguments, isEmpty);
    });

    test('returns null for a notification without a destination', () {
      expect(
        PendingNotificationRoute.fromData({'action_type': 'none'}),
        isNull,
      );
      expect(PendingNotificationRoute.fromData({}), isNull);
    });
  });
}

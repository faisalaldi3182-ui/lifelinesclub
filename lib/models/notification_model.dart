import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/notification_route.dart';

/// Where tapping the notification should take the user inside the app.
class NotificationActionType {
  static const String none = 'none';
  static const String product = 'product';
  static const String offer = 'offer';
  static const String academy = 'academy';
}

/// What the notification is about — drives the icon/colour in the feed.
/// Read from an optional `type` field; documents without one (everything
/// the admin panel sends today) fall back to their [NotificationActionType],
/// and a plain announcement (`action_type: 'none'`) counts as [admin].
class NotificationCategory {
  static const String admin = 'admin';
  static const String order = 'order';
  static const String offer = 'offer';
  static const String product = 'product';
  static const String academy = 'academy';

  static const Set<String> values = {admin, order, offer, product, academy};
}

/// One entry in the client's notification feed. This only ever
/// represents an actual delivered/deliverable message — never a
/// recurring campaign's "template" document (those stay `status:
/// 'active'` in Firestore and are filtered out before reaching this
/// model, same as a still-`pending` one-time send).
class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.actionType,
    required this.actionId,
    required this.category,
    required this.route,
    required this.arguments,
    required this.isRead,
    required this.sentAt,
  });

  final String id;
  final String title;
  final String body;
  final String? imageUrl;
  final String actionType;
  final String? actionId;
  final String category;

  /// مسار التوجيه داخل التطبيق عند الضغط (null = إشعار للقراءة فقط).
  final String? route;
  final Map<String, dynamic> arguments;

  /// Per-user state from `users/{uid}/notification_states` — never the
  /// shared notification document, which every recipient reads.
  final bool isRead;
  final DateTime? sentAt;

  factory NotificationModel.fromFirestore(
    QueryDocumentSnapshot<Object?> doc, {
    bool isRead = false,
  }) {
    final data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};

    String? stringOrNull(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    // Legacy documents (pre marketing-engine restructuring) carried
    // `route`/`route_id` instead of `action_type`/`action_id` — mapped
    // here so old notifications keep working exactly like new ones.
    String actionType;
    if (data['action_type'] != null) {
      actionType =
          stringOrNull(data['action_type']) ?? NotificationActionType.none;
    } else {
      switch (data['route']) {
        case '/offers':
          actionType = NotificationActionType.offer;
          break;
        case '/product':
          actionType = NotificationActionType.product;
          break;
        default:
          actionType = NotificationActionType.none;
      }
    }

    final PendingNotificationRoute? destination =
        PendingNotificationRoute.fromData(data);

    final String? type = stringOrNull(data['type']);
    final String category = NotificationCategory.values.contains(type)
        ? type!
        : switch (actionType) {
            NotificationActionType.offer => NotificationCategory.offer,
            NotificationActionType.product => NotificationCategory.product,
            NotificationActionType.academy => NotificationCategory.academy,
            _ => NotificationCategory.admin,
          };

    return NotificationModel(
      id: doc.id,
      title: (data['title'] ?? '').toString(),
      body: (data['body'] ?? data['message'] ?? '').toString(),
      imageUrl: stringOrNull(data['image_url']),
      actionType: actionType,
      actionId:
          stringOrNull(data['action_id']) ?? stringOrNull(data['route_id']),
      category: category,
      route: destination?.route,
      arguments: destination?.arguments ?? const {},
      isRead: isRead,
      sentAt: data['sent_at'] is Timestamp
          ? (data['sent_at'] as Timestamp).toDate()
          : null,
    );
  }
}

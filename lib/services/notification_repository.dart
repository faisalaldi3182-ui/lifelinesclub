import 'dart:async';

import '../core/api/api_client.dart';
import '../models/notification_model.dart';

/// مصدر موحّد لخلاصة إشعارات المستخدم (شاشة الإشعارات + شارة الجرس).
///
/// السيرفر بيدمج الإشعارات الجماعية (للكل / لدور المستخدم، اللي اتبعتت
/// بعد إنشاء حسابه) مع الإشعارات الشخصية (الترحيب، الكروت، العروض...)،
/// وحالة القراءة والحذف لكل مستخدم على حدة.
class NotificationRepository {
  NotificationRepository({
    required this.userId,
    required this.userRole,
    this.joinedAt,
  });

  final String userId;
  final String userRole;

  /// تاريخ إنشاء الحساب — السيرفر بيفلتر بيه بنفسه.
  final DateTime? joinedAt;

  Future<List<NotificationModel>> _load() async {
    final json = await Api.get('/v1/notifications');
    return [
      for (final n in listOf(json, 'notifications'))
        NotificationModel.fromFirestore(ApiDoc.fromJson(n), isRead: n['is_read'] == true),
    ];
  }

  /// الإشعارات المرسلة فعلاً لهذا المستخدم، بعد دمج حالة القراءة واستبعاد
  /// ما حذفه، مرتبة من الأحدث.
  Stream<List<NotificationModel>> watchFeed() =>
      liveQuery(_load, every: const Duration(minutes: 1));

  Stream<int> watchUnreadCount() => watchFeed().map(
    (notifications) => notifications.where((n) => !n.isRead).length,
  );

  Future<void> markAsRead(String notificationId) =>
      Api.post('/v1/notifications/read', {'ids': [notificationId]});

  Future<void> markAllAsRead(Iterable<String> notificationIds) async {
    final ids = notificationIds.toList();
    if (ids.isEmpty) return;
    await Api.post('/v1/notifications/read', {'ids': ids});
  }

  /// حذف الإشعار من خلاصة هذا المستخدم فقط (على كل أجهزته).
  Future<void> delete(String notificationId) =>
      Api.post('/v1/notifications/${Uri.encodeComponent(notificationId)}/delete');

  Future<void> restore(String notificationId) =>
      Api.post('/v1/notifications/${Uri.encodeComponent(notificationId)}/restore');
}

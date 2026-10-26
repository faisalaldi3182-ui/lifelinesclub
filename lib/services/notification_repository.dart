import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/notification_model.dart';

/// مصدر موحّد لخلاصة إشعارات المستخدم (شاشة الإشعارات + شارة الجرس).
///
/// مستندات `notifications` رسائل جماعية مشتركة (audience: all / الدور)، لذلك
/// حالة القراءة والحذف تُحفظ لكل مستخدم على حدة في
/// `users/{uid}/notification_states/{notificationId}` — تعديل المستند المشترك
/// نفسه (is_read أو حذفه) كان سيؤثر على كل المستخدمين.
///
/// الخلاصة تدمج أيضاً الإشعارات الشخصية في `users/{uid}/notifications`
/// (مثل الترحيب الذي تنشئه Cloud Function `sendWelcomeNotification`).
class NotificationRepository {
  NotificationRepository({
    required this.userId,
    required this.userRole,
    this.joinedAt,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final String userId;
  final String userRole;

  /// تاريخ إنشاء حساب المستخدم — لا يُجلب أي إشعار أُرسل قبله.
  final DateTime? joinedAt;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      _firestore.collection('users').doc(userId);

  CollectionReference<Map<String, dynamic>> get _states =>
      _userDoc.collection('notification_states');

  Query<Map<String, dynamic>> _personalQuery() =>
      _userDoc.collection('notifications').orderBy('sent_at', descending: true);

  // الفلترة على sent_at تتم في الاستعلام نفسه (لا في الذاكرة)، ونفس الفهرس
  // المركّب (audience + sent_at) يغطيها لأن المقارنة والترتيب على نفس الحقل.
  // الإشعارات التي لم تُرسَل بعد ليس لها sent_at فتُستبعد تلقائياً.
  Query<Map<String, dynamic>> _feedQuery() {
    Query<Map<String, dynamic>> query = _firestore
        .collection('notifications')
        .where('audience', whereIn: ['all', userRole]);
    if (joinedAt != null) {
      query = query.where(
        'sent_at',
        isGreaterThanOrEqualTo: Timestamp.fromDate(joinedAt!),
      );
    }
    return query.orderBy('sent_at', descending: true);
  }

  /// الإشعارات المرسلة فعلاً لهذا المستخدم، بعد دمج حالة القراءة واستبعاد
  /// ما حذفه، مرتبة من الأحدث.
  Stream<List<NotificationModel>> watchFeed() {
    late final StreamController<List<NotificationModel>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? feedSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? personalSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? statesSub;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? docs;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? personalDocs;
    Map<String, Map<String, dynamic>>? states;

    void emit() {
      if (docs == null || personalDocs == null || states == null) return;
      final List<NotificationModel> notifications = [
        for (final doc in [...docs!, ...personalDocs!])
          if (_isDelivered(doc.data()) &&
              states![doc.id]?['is_deleted'] != true)
            NotificationModel.fromFirestore(
              doc,
              isRead: states![doc.id]?['is_read'] == true,
            ),
      ];
      // دمج قائمتين مرتبتين — الأحدث أولاً، وما بلا تاريخ في الآخر.
      notifications.sort((a, b) {
        if (a.sentAt == null || b.sentAt == null) {
          return a.sentAt == null ? (b.sentAt == null ? 0 : 1) : -1;
        }
        return b.sentAt!.compareTo(a.sentAt!);
      });
      controller.add(notifications);
    }

    controller = StreamController<List<NotificationModel>>(
      onListen: () {
        feedSub = _feedQuery().snapshots().listen((snapshot) {
          docs = snapshot.docs;
          emit();
        }, onError: controller.addError);
        personalSub = _personalQuery().snapshots().listen(
          (snapshot) {
            personalDocs = snapshot.docs;
            emit();
          },
          // الإشعارات الشخصية إضافة — فشلها لا يُخفي الخلاصة الجماعية.
          onError: (Object error) {
            debugPrint(
              '❌ [NotificationRepository] Personal stream error: $error',
            );
            personalDocs ??= const [];
            emit();
          },
        );
        statesSub = _states.snapshots().listen(
          (snapshot) {
            states = {for (final doc in snapshot.docs) doc.id: doc.data()};
            emit();
          },
          // تعذّر قراءة الحالة لا يجب أن يُخفي الإشعارات نفسها — تُعرض كغير مقروءة.
          onError: (Object error) {
            debugPrint(
              '❌ [NotificationRepository] States stream error: $error',
            );
            states ??= const {};
            emit();
          },
        );
      },
      onCancel: () async {
        await feedSub?.cancel();
        await personalSub?.cancel();
        await statesSub?.cancel();
      },
    );
    return controller.stream;
  }

  Stream<int> watchUnreadCount() => watchFeed().map(
    (notifications) => notifications.where((n) => !n.isRead).length,
  );

  Future<void> markAsRead(String notificationId) =>
      _setState(notificationId, {'is_read': true});

  Future<void> markAllAsRead(Iterable<String> notificationIds) async {
    final WriteBatch batch = _firestore.batch();
    for (final id in notificationIds) {
      batch.set(
        _states.doc(id),
        _withTimestamp({'is_read': true}),
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  /// حذف الإشعار من خلاصة هذا المستخدم فقط (على كل أجهزته).
  Future<void> delete(String notificationId) =>
      _setState(notificationId, {'is_deleted': true, 'is_read': true});

  Future<void> restore(String notificationId) =>
      _setState(notificationId, {'is_deleted': false});

  Future<void> _setState(String notificationId, Map<String, Object> fields) =>
      _states
          .doc(notificationId)
          .set(_withTimestamp(fields), SetOptions(merge: true));

  Map<String, Object> _withTimestamp(Map<String, Object> fields) => {
    ...fields,
    'updated_at': FieldValue.serverTimestamp(),
  };

  // 'pending' لم يُرسَل بعد، و'active' مجرد قالب حملة متكررة —
  // كلاهما ليس رسالة فعلية وصلت لهذا المستخدم.
  static bool _isDelivered(Map<String, dynamic> data) =>
      data['status'] != 'pending' && data['status'] != 'active';
}

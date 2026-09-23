import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../core/notification_local_store.dart';
import '../core/push_notification_service.dart';
import '../models/notification_model.dart';

class NotificationsScreen extends StatefulWidget {
  NotificationsScreen({
    super.key,
    this.userRole = 'customer',
    FirebaseFirestore? firestore,
  }) : firestore = firestore ?? FirebaseFirestore.instance;

  final String userRole;
  final FirebaseFirestore firestore;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // إشعارات "الكل" + إشعارات مخصصة لدور المستخدم الحالي فقط
  late final Stream<QuerySnapshot> _notificationsStream = widget.firestore
      .collection('notifications')
      .where('audience', whereIn: ['all', widget.userRole])
      .orderBy('sent_at', descending: true)
      .snapshots();

  // معرفات "محذوفة" محلياً فقط (Soft Delete) — مُحمّلة من SharedPreferences،
  // لا تُحذف من Firestore أبداً حتى لا يفقد بقية المستخدمين هذا السجل.
  Set<String> _hiddenIds = {};

  // ==========================================
  // ألوان التصميم الفخم (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    // فتح الشاشة يُحدّث "آخر وقت قراءة" فوراً — يُستخدم لاحقاً في الشارة
    // الحمراء على أيقونة الجرس في الشاشة الرئيسية.
    NotificationLocalStore.markReadNow();
    _loadHiddenIds();
  }

  Future<void> _loadHiddenIds() async {
    final ids = await NotificationLocalStore.getHiddenIds();
    if (!mounted) return;
    setState(() => _hiddenIds = ids);
  }

  String _formatTimeAgo(DateTime? date) {
    if (date == null) return '';

    final Duration diff = DateTime.now().difference(date);

    if (diff.inMinutes < 1) return 'notifications.justNow'.tr();
    if (diff.inMinutes < 60) {
      return 'notifications.minutesAgo'.tr(
        namedArgs: {'count': '${diff.inMinutes}'},
      );
    }
    if (diff.inHours < 24) {
      return 'notifications.hoursAgo'.tr(
        namedArgs: {'count': '${diff.inHours}'},
      );
    }
    return 'notifications.daysAgo'.tr(namedArgs: {'count': '${diff.inDays}'});
  }

  Future<void> _markAsRead(String id, bool isRead) async {
    if (isRead) return;
    try {
      await widget.firestore
          .collection('notifications')
          .doc(id)
          .update({'is_read': true});
    } catch (e) {
      debugPrint('❌ Failed to mark notification as read: $e');
    }
  }

  Future<void> _markAllAsRead(List<NotificationModel> notifications) async {
    try {
      final WriteBatch batch = widget.firestore.batch();
      for (final notification in notifications) {
        if (!notification.isRead) {
          batch.update(
            widget.firestore.collection('notifications').doc(notification.id),
            {'is_read': true},
          );
        }
      }
      await batch.commit();
    } catch (e) {
      debugPrint('❌ Failed to mark all notifications as read: $e');
    }
  }

  // حذف محلي فقط (Soft Delete) — لا يمس مستند Firestore إطلاقاً، فقط يُخفي
  // الإشعار عن هذا الجهاز عبر تخزين الـ ID في SharedPreferences.
  Future<void> _hideNotificationLocally(String id) async {
    setState(() => _hiddenIds = {..._hiddenIds, id});
    await NotificationLocalStore.hideNotification(id);
  }

  /// نفس مسارات التنقّل الداخلية التي يفهمها `_navigateForRoute` في
  /// الشاشة الرئيسية — إعادة استخدام مباشرة لمعمارية
  /// `PendingNotificationRoute` الحالية بدل بناء مسار تنقّل موازٍ هنا.
  static const Map<String, String> _actionTypeToRoute = {
    NotificationActionType.product: '/product',
    NotificationActionType.offer: '/offers',
    NotificationActionType.academy: '/academy',
  };

  void _openNotification(NotificationModel notification) {
    _markAsRead(notification.id, notification.isRead);

    final String? route = _actionTypeToRoute[notification.actionType];
    if (route == null) return; // action_type: 'none' — تعليمي فقط، بلا وجهة.

    // نفس القناة التي يستهلكها الضغط على إشعار نظام حقيقي — الشاشة
    // الرئيسية تتولى التنقّل الفعلي بمجرد ظهورها.
    PushNotificationService.pendingRoute.value = PendingNotificationRoute(
      route: route,
      routeId: notification.actionId,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: _notificationsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('❌ [NotificationsScreen] Stream error: ${snapshot.error}');
        }
        debugPrint(
          '📥 [NotificationsScreen] Raw docs from stream: '
          '${snapshot.data?.docs.length ?? 0} (role: ${widget.userRole})',
        );

        final bool isLoading =
            snapshot.connectionState == ConnectionState.waiting;

        final List<NotificationModel> notifications = (snapshot.data?.docs ?? [])
            .where((doc) => !_hiddenIds.contains(doc.id))
            .where((doc) {
              // 'pending' لم يُرسَل بعد، و'active' مجرد قالب حملة متكررة —
              // كلاهما ليس رسالة فعلية وصلت لهذا المستخدم بعد.
              final data = doc.data() as Map<String, dynamic>;
              return data['status'] != 'pending' && data['status'] != 'active';
            })
            .map((doc) => NotificationModel.fromFirestore(doc))
            .toList();

        return Scaffold(
          backgroundColor: bgDark,
          appBar: AppBar(
            title: Text(
              'notifications.title'.tr(),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
            backgroundColor: bgDark,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            actions: [
              if (notifications.isNotEmpty)
                TextButton(
                  onPressed: () => _markAllAsRead(notifications),
                  child: Text(
                    'notifications.markAllRead'.tr(),
                    style: TextStyle(
                      color: neonYellow,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          body: isLoading
              ? Center(child: CircularProgressIndicator(color: neonYellow))
              : snapshot.hasError
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 60,
                          color: Colors.redAccent.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'notifications.loadError'.tr(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: textDim, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                )
              : notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: cardDark,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.05),
                          ),
                        ),
                        child: Icon(
                          Icons.notifications_off_outlined,
                          size: 60,
                          color: textDim.withValues(alpha: 0.5),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'notifications.emptyTitle'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'notifications.emptySubtitle'.tr(),
                        style: TextStyle(color: textDim, fontSize: 13),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  physics: const BouncingScrollPhysics(),
                  itemCount: notifications.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final notification = notifications[index];
                    final bool isRead = notification.isRead;
                    final String time = _formatTimeAgo(notification.sentAt);

                    IconData iconData;
                    Color iconBgColor;
                    Color iconColor;

                    switch (notification.actionType) {
                      case NotificationActionType.offer:
                        iconData = Icons.local_offer_rounded;
                        iconBgColor = Colors.amber.withValues(alpha: 0.1);
                        iconColor = Colors.amberAccent;
                        break;
                      case NotificationActionType.product:
                        iconData = Icons.inventory_2_rounded;
                        iconBgColor = Colors.blue.withValues(alpha: 0.1);
                        iconColor = Colors.blueAccent;
                        break;
                      case NotificationActionType.academy:
                        iconData = Icons.school_rounded;
                        iconBgColor = Colors.purple.withValues(alpha: 0.1);
                        iconColor = Colors.purpleAccent;
                        break;
                      default:
                        iconData = Icons.info_rounded;
                        iconBgColor = Colors.grey.withValues(alpha: 0.1);
                        iconColor = textDim;
                    }

                    return Dismissible(
                      key: Key(notification.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        padding: const EdgeInsets.only(right: 20),
                        alignment: Alignment.centerRight,
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                        ),
                      ),
                      onDismissed: (direction) {
                        _hideNotificationLocally(notification.id);
                      },
                      child: GestureDetector(
                        onTap: () => _openNotification(notification),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: cardDark,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isRead
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : neonYellow.withValues(alpha: 0.3),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (notification.imageUrl != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    notification.imageUrl!,
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) =>
                                        _buildIconAvatar(iconData, iconBgColor, iconColor),
                                  ),
                                )
                              else
                                _buildIconAvatar(iconData, iconBgColor, iconColor),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            notification.title,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: isRead
                                                  ? FontWeight.bold
                                                  : FontWeight.w900,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                        if (!isRead)
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: neonYellow,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      notification.body,
                                      style: TextStyle(
                                        color: textDim,
                                        fontSize: 11.5,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      time,
                                      style: TextStyle(
                                        color: textDim.withValues(alpha: 0.6),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Widget _buildIconAvatar(IconData iconData, Color bgColor, Color iconColor) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
      child: Icon(iconData, color: iconColor, size: 20),
    );
  }
}

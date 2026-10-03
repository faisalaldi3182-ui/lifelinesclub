import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../core/push_notification_service.dart';
import '../models/notification_model.dart';
import '../services/notification_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.userId,
    this.userRole = 'customer',
    this.joinedAt,
    this.firestore,
  });

  final String userId;
  final String userRole;

  /// تاريخ انضمام المستخدم — الإشعارات الأقدم منه لا تُجلب.
  final DateTime? joinedAt;
  final FirebaseFirestore? firestore;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

enum _FeedSection { today, yesterday, older }

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationRepository _repository = NotificationRepository(
    userId: widget.userId,
    userRole: widget.userRole,
    joinedAt: widget.joinedAt,
    firestore: widget.firestore,
  );
  late final Stream<List<NotificationModel>> _feed = _repository.watchFeed();

  // Dismissible يتطلب إزالة العنصر من الشجرة فوراً، قبل أن يعكس الـ stream
  // كتابة Firestore — هذه المعرفات تُستبعد مؤقتاً من العرض.
  final Set<String> _dismissedIds = {};

  // ==========================================
  // ألوان التصميم الفخم (Dark Neon)
  // ==========================================
  static const Color bgDark = Color(0xFF101015);
  static const Color cardDark = Color(0xFF1A1A24);
  static const Color neonYellow = Color(0xFFD8FA00);
  static const Color textDim = Color(0xFF8E8E93);

  static const Map<String, (IconData, Color)> _categoryStyles = {
    NotificationCategory.admin: (Icons.campaign_rounded, Color(0xFF64D2FF)),
    NotificationCategory.order: (Icons.local_shipping_rounded, Color(0xFF30D158)),
    NotificationCategory.offer: (Icons.local_offer_rounded, Colors.amberAccent),
    NotificationCategory.product: (Icons.inventory_2_rounded, Colors.blueAccent),
    NotificationCategory.academy: (Icons.school_rounded, Colors.purpleAccent),
  };

  /// نفس مسارات التنقّل الداخلية التي يفهمها `_navigateForRoute` في
  /// الشاشة الرئيسية — إعادة استخدام مباشرة لمعمارية
  /// `PendingNotificationRoute` الحالية بدل بناء مسار تنقّل موازٍ هنا.
  static const Map<String, String> _actionTypeToRoute = {
    NotificationActionType.product: '/product',
    NotificationActionType.offer: '/offers',
    NotificationActionType.academy: '/academy',
  };

  void _openNotification(NotificationModel notification) {
    if (!notification.isRead) {
      _repository.markAsRead(notification.id).catchError(
        (Object e) => debugPrint('❌ Failed to mark notification as read: $e'),
      );
    }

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

  Future<void> _markAllAsRead(List<NotificationModel> unread) async {
    try {
      await _repository.markAllAsRead(unread.map((n) => n.id));
    } catch (e) {
      debugPrint('❌ Failed to mark all notifications as read: $e');
    }
  }

  void _deleteNotification(NotificationModel notification) {
    setState(() => _dismissedIds.add(notification.id));
    _repository.delete(notification.id).catchError((Object e) {
      debugPrint('❌ Failed to delete notification: $e');
      if (mounted) setState(() => _dismissedIds.remove(notification.id));
    });

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('notifications.deleted'.tr()),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'notifications.undo'.tr(),
          textColor: neonYellow,
          onPressed: () async {
            await _repository.restore(notification.id);
            if (mounted) setState(() => _dismissedIds.remove(notification.id));
          },
        ),
      ),
    );
  }

  static _FeedSection _sectionFor(DateTime? sentAt) {
    if (sentAt == null) return _FeedSection.older;
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime day = DateTime(sentAt.year, sentAt.month, sentAt.day);
    final int daysAgo = today.difference(day).inDays;
    if (daysAgo <= 0) return _FeedSection.today;
    if (daysAgo == 1) return _FeedSection.yesterday;
    return _FeedSection.older;
  }

  String _sectionLabel(_FeedSection section) => switch (section) {
    _FeedSection.today => 'notifications.today'.tr(),
    _FeedSection.yesterday => 'notifications.yesterday'.tr(),
    _FeedSection.older => 'notifications.older'.tr(),
  };

  String _formatTime(DateTime? date) {
    if (date == null) return '';
    switch (_sectionFor(date)) {
      case _FeedSection.today:
        final Duration diff = DateTime.now().difference(date);
        if (diff.inMinutes < 1) return 'notifications.justNow'.tr();
        if (diff.inMinutes < 60) {
          return 'notifications.minutesAgo'.tr(
            namedArgs: {'count': '${diff.inMinutes}'},
          );
        }
        return 'notifications.hoursAgo'.tr(
          namedArgs: {'count': '${diff.inHours}'},
        );
      case _FeedSection.yesterday:
        return DateFormat('HH:mm').format(date);
      case _FeedSection.older:
        return DateFormat('yyyy/MM/dd').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<NotificationModel>>(
      stream: _feed,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('❌ [NotificationsScreen] Stream error: ${snapshot.error}');
        }

        final List<NotificationModel> notifications = (snapshot.data ?? [])
            .where((n) => !_dismissedIds.contains(n.id))
            .toList();
        final List<NotificationModel> unread =
            notifications.where((n) => !n.isRead).toList();

        return Scaffold(
          backgroundColor: bgDark,
          appBar: AppBar(
            title: Column(
              children: [
                Text(
                  'notifications.title'.tr(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: Colors.white,
                  ),
                ),
                if (unread.isNotEmpty)
                  Text(
                    'notifications.unreadCount'.tr(
                      namedArgs: {'count': '${unread.length}'},
                    ),
                    style: const TextStyle(
                      color: neonYellow,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            backgroundColor: bgDark,
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
            actions: [
              if (unread.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _markAllAsRead(unread),
                  icon: const Icon(
                    Icons.done_all_rounded,
                    color: neonYellow,
                    size: 18,
                  ),
                  label: Text(
                    'notifications.markAllRead'.tr(),
                    style: const TextStyle(
                      color: neonYellow,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          body: snapshot.hasError
              ? _buildErrorState(snapshot.error)
              : !snapshot.hasData
              ? const Center(child: CircularProgressIndicator(color: neonYellow))
              : notifications.isEmpty
              ? _buildEmptyState()
              : _buildGroupedList(notifications),
        );
      },
    );
  }

  Widget _buildGroupedList(List<NotificationModel> notifications) {
    // قائمة مسطّحة من عناوين الأقسام والإشعارات — الترتيب من الأحدث يضمن
    // أن كل قسم يأتي متصلاً.
    final List<Object> entries = [];
    _FeedSection? currentSection;
    for (final notification in notifications) {
      final _FeedSection section = _sectionFor(notification.sentAt);
      if (section != currentSection) {
        currentSection = section;
        entries.add(section);
      }
      entries.add(notification);
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      physics: const BouncingScrollPhysics(),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final Object entry = entries[index];
        if (entry is _FeedSection) return _buildSectionHeader(entry);

        final notification = entry as NotificationModel;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Dismissible(
            key: ValueKey(notification.id),
            direction: DismissDirection.endToStart,
            background: Container(
              padding: const EdgeInsetsDirectional.only(end: 20),
              alignment: AlignmentDirectional.centerEnd,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
              ),
            ),
            onDismissed: (_) => _deleteNotification(notification),
            child: _buildNotificationTile(notification),
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(_FeedSection section) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, top: 14, bottom: 10),
      child: Text(
        _sectionLabel(section),
        style: const TextStyle(
          color: textDim,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildNotificationTile(NotificationModel notification) {
    final bool isRead = notification.isRead;
    final (IconData icon, Color color) =
        _categoryStyles[notification.category] ??
        _categoryStyles[NotificationCategory.admin]!;

    return Material(
      color: isRead ? cardDark : Color.alphaBlend(
        neonYellow.withValues(alpha: 0.06),
        cardDark,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isRead
              ? Colors.white.withValues(alpha: 0.05)
              : neonYellow.withValues(alpha: 0.3),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openNotification(notification),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLeading(notification, icon, color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isRead
                                  ? Colors.white.withValues(alpha: 0.85)
                                  : Colors.white,
                              fontWeight:
                                  isRead ? FontWeight.w600 : FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatTime(notification.sentAt),
                          style: TextStyle(
                            color: textDim.withValues(alpha: 0.8),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    if (notification.body.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        notification.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: textDim,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// صورة الإشعار إن وُجدت، وإلا أيقونة نوعه — مع نقطة "غير مقروء" فوقها.
  Widget _buildLeading(NotificationModel notification, IconData icon, Color color) {
    final Widget iconAvatar = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 20),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (notification.imageUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              notification.imageUrl!,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => iconAvatar,
            ),
          )
        else
          iconAvatar,
        if (!notification.isRead)
          PositionedDirectional(
            top: -2,
            end: -2,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: neonYellow,
                shape: BoxShape.circle,
                border: Border.all(color: cardDark, width: 2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildErrorState(Object? error) {
    return Center(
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
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: textDim, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardDark,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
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
            style: const TextStyle(color: textDim, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

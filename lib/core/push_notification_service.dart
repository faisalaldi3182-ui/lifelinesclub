import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';

/// وجهة تنقّل مؤجّلة استُخرجت من ضغطة المستخدم على إشعار (foreground أو
/// background أو حتى من حالة إغلاق كامل). الشاشة الرئيسية هي من يستهلكها
/// فعلياً عبر [PushNotificationService.pendingRoute] لأنها الوحيدة التي
/// تملك الـ `userRole`/`context` اللازمين للتنقّل.
class PendingNotificationRoute {
  const PendingNotificationRoute({required this.route, this.routeId});

  final String route;
  final String? routeId;
}

/// يهيّئ الإشعارات المحلية ويعرضها يدوياً عند وصول رسالة FCM والتطبيق
/// مفتوح (foreground) — بدون هذا، رسائل FCM ذات نوع "notification" لا تظهر
/// إطلاقاً للمستخدم أثناء استخدامه للتطبيق (تصل بصمت فقط عبر onMessage).
///
/// كما يعترض ضغطة المستخدم على أي إشعار (foreground/background/terminated)
/// ويحفظ وجهة الـ deep link في [pendingRoute] لتنفيذها من الشاشة الرئيسية،
/// ويزامن توكن FCM الخاص بالمستخدم الحالي مع مستنده في Firestore حتى
/// تستطيع وظائف الاستهداف الذكي (غير نشط منذ 30 يوماً، لديه رصيد...) في
/// السيرفر الوصول إليه.
class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// خريطة تحويل `action_type` (القادم من الإشعار) إلى مسار التنقّل
  /// الداخلي الذي تفهمه [PendingNotificationRoute]/`_navigateForRoute`
  /// في الشاشة الرئيسية.
  static const Map<String, String> _actionTypeToRoute = {
    'product': '/product',
    'offer': '/offers',
    'academy': '/academy',
  };

  /// آخر وجهة deep-link لم تُنفَّذ بعد. الشاشة الرئيسية تستمع لهذا الـ
  /// ValueNotifier وتستهلكه (تُصفّره بعد التنقّل).
  static final ValueNotifier<PendingNotificationRoute?> pendingRoute =
      ValueNotifier(null);

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        'lifelines_channel_max',
        'الإشعارات الهامة',
        description: 'قناة الإشعارات الرئيسية لتطبيق LIFE LIENS CLUB',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

  static bool _initialized = false;

  /// آخر دور اشتركنا في Topics الخاصة به — يُعاد الاشتراك عند تجدد التوكن.
  static String? _subscribedRole;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    const InitializationSettings settings = InitializationSettings(
      // أيقونة شريط الحالة (status bar) يجب أن تكون Silhouette أبيض على
      // خلفية شفافة — @mipmap/ic_launcher (لوجو ملون) يظهر كمربع أبيض
      // مصمت لأن أندرويد يرفض عرض ألوان في هذه الأيقونة تحديداً.
      android: AndroidInitializationSettings('@drawable/ic_notification'),
      iOS: DarwinInitializationSettings(),
    );
    await _localNotifications.initialize(
      settings: settings,
      // ضغطة المستخدم على إشعار محلي (foreground) ظهر عبر _showForegroundNotification
      onDidReceiveNotificationResponse: _onLocalNotificationTapped,
    );

    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_androidChannel);
    }

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    // ضغطة المستخدم على إشعار نظام (system tray) والتطبيق كان بالخلفية.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('👆 [Tap] onMessageOpenedApp: ${message.data}');
      _handleIncomingData(message.data);
    });

    // التطبيق كان مغلقاً تماماً (Terminated) وفُتح بالضغط على الإشعار —
    // يجب فحص هذا مرة واحدة عند بدء التشغيل.
    final RemoteMessage? initialMessage = await FirebaseMessaging.instance
        .getInitialMessage();
    if (initialMessage != null) {
      debugPrint('👆 [Tap] getInitialMessage: ${initialMessage.data}');
      _handleIncomingData(initialMessage.data);
    }

    // توكن الجهاز يتغيّر أحياناً (إعادة تثبيت، مسح بيانات التطبيق...) —
    // إن كان هناك مستخدم مسجّل دخوله حالياً حين يحدث ذلك، أعد المزامنة
    // فوراً حتى لا يبقى مستهدَفاً بتوكن قديم غير صالح.
    // على iOS هذا يحدث أيضاً عندما يصل APNs token متأخراً بعد فشل أول
    // محاولة، فنعيد الاشتراك في الـ Topics هنا كذلك.
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      final String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) _writeToken(uid, token);
      final String? role = _subscribedRole;
      if (role != null) subscribeToRoleTopics(role);
    });
  }

  /// iOS: فايربيز لا يستطيع إصدار توكن FCM ولا الاشتراك في Topics قبل أن
  /// يصل APNs token من أبل — ويصل أحياناً بعد لحظات من تشغيل التطبيق.
  /// بدون هذا الانتظار يفشل getToken/subscribeToTopic بصمت، فلا يصل للجهاز
  /// أي إشعار مرسل لـ Topic أو لتوكنه.
  static Future<bool> _ensureApnsToken() async {
    if (!Platform.isIOS) return true;
    return await waitForApnsToken() != null;
  }

  /// iOS فقط: ينتظر وصول APNs token من أبل (حتى ~5 ثوانٍ) ويعيده، أو
  /// `null` إذا لم يصل — أي أن أبل لم تسجّل الجهاز للإشعارات. يُستخدم أيضاً
  /// قبل verifyPhoneNumber لأن التحقق الصامت في iOS يحتاج هذا التوكن، وبدونه
  /// يلجأ Firebase إلى reCAPTCHA.
  static Future<String?> waitForApnsToken() async {
    if (!Platform.isIOS) return null;

    const int maxAttempts = 10;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      final String? apnsToken = await FirebaseMessaging.instance.getAPNSToken();
      if (apnsToken != null) {
        debugPrint('🍏 APNs token ready (attempt $attempt)');
        return apnsToken;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    debugPrint(
      '⚠️ APNs token not available — check Push Notifications capability '
      '(aps-environment) and that notification permission was granted.',
    );
    return null;
  }

  /// نتيجة آخر محاولة اشتراك في الـ Topics — تعرضها أداة التشخيص.
  static String lastTopicSubscriptionResult = 'not attempted yet';

  /// الاشتراك في Topics الإشعارات حسب دور المستخدم (all + الدور).
  static Future<void> subscribeToRoleTopics(String role) async {
    _subscribedRole = role;
    if (!await _ensureApnsToken()) {
      lastTopicSubscriptionResult =
          'skipped: APNs token missing (will retry on token refresh)';
      return; // سيُعاد عبر onTokenRefresh
    }

    try {
      final FirebaseMessaging messaging = FirebaseMessaging.instance;
      await messaging.subscribeToTopic('all');
      if (role == 'car_wash') {
        await messaging.subscribeToTopic('car_wash');
        await messaging.unsubscribeFromTopic('customer');
      } else {
        await messaging.subscribeToTopic('customer');
        await messaging.unsubscribeFromTopic('car_wash');
      }
      debugPrint('✅ Subscribed to topics: all + $role');
      lastTopicSubscriptionResult = 'OK: all + $role';
    } catch (e) {
      debugPrint('❌ Failed to subscribe to notification topics: $e');
      lastTopicSubscriptionResult = 'FAILED: $e';
    }
  }

  /// يحفظ توكن FCM الحالي + وقت آخر نشاط في `users/{uid}` — هذا ما يجعل
  /// الاستهداف الذكي (`inactive_30_days`, `has_balance`) في Cloud
  /// Functions ممكناً أصلاً، إذ لا معنى لحلّ فئة جمهور إلى مستخدمين
  /// محددين بدون توكن مخزَّن لكل واحد منهم. يُستدعى من الشاشة الرئيسية
  /// بمجرد التأكد من هوية المستخدم بعد تسجيل الدخول.
  static Future<void> syncTokenForUser(String uid) async {
    if (!await _ensureApnsToken()) return; // سيُعاد عبر onTokenRefresh
    try {
      final String? token = await FirebaseMessaging.instance.getToken();
      debugPrint('🔑 FCM token: $token');
      await _writeToken(uid, token);
    } catch (e) {
      debugPrint('❌ Failed to sync FCM token for $uid: $e');
    }
  }

  static Future<void> _writeToken(String uid, String? token) async {
    if (token == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'fcm_token': token,
        'last_active_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('❌ Failed to write FCM token for $uid: $e');
    }
  }

  /// للرسائل data-only في الخلفية/الإغلاق. رسائل `notification` يعرضها
  /// النظام تلقائياً، فنتجنب تكرارها هنا.
  static Future<void> showBackgroundNotification(RemoteMessage message) async {
    if (message.notification != null) return;

    final String? title = message.data['title'] as String?;
    final String? body = message.data['body'] as String?;
    if (title == null && body == null) return;

    // الـ isolate جديد: أنشئ القناة وهيّئ البلجن قبل العرض
    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      payload: message.data.isEmpty ? null : jsonEncode(message.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  static void _onLocalNotificationTapped(NotificationResponse response) {
    final String? payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final Map<String, dynamic> data =
          jsonDecode(payload) as Map<String, dynamic>;
      debugPrint('👆 [Tap] Local notification (foreground): $data');
      _handleIncomingData(data);
    } catch (e) {
      debugPrint('❌ Failed to parse notification tap payload: $e');
    }
  }

  static void _handleIncomingData(Map<String, dynamic> data) {
    // `action_type`/`action_id` هما الحقلان الحاليان؛ `route`/`route_id`
    // يبقيان كاحتياط لإشعارات أُرسلت قبل هذه الترقية.
    final String? actionType = data['action_type'] as String?;
    final String? legacyRoute = data['route'] as String?;

    final String? route = actionType != null
        ? _actionTypeToRoute[actionType]
        : legacyRoute;
    if (route == null) return;

    pendingRoute.value = PendingNotificationRoute(
      route: route,
      routeId: (data['action_id'] ?? data['route_id']) as String?,
    );
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final RemoteNotification? notification = message.notification;
    if (notification == null) return;

    final String? imageUrl =
        notification.android?.imageUrl ?? notification.apple?.imageUrl;
    final String? imagePath = imageUrl == null
        ? null
        : await _downloadToTempFile(imageUrl);

    await _localNotifications.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      // نمرر بيانات التوجيه كـ payload نصي حتى نقرأها لاحقاً إذا ضغط
      // المستخدم على هذا الإشعار المحلي بالذات.
      payload: message.data.isEmpty ? null : jsonEncode(message.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          icon: '@drawable/ic_notification',
          styleInformation: imagePath == null
              ? null
              : BigPictureStyleInformation(
                  FilePathAndroidBitmap(imagePath),
                  largeIcon: FilePathAndroidBitmap(imagePath),
                ),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          attachments: imagePath == null
              ? null
              : [DarwinNotificationAttachment(imagePath)],
        ),
      ),
    );
  }

  /// يحمّل صورة الإشعار الغني (Rich Push) إلى ملف مؤقت — كل من
  /// `BigPictureStyleInformation` (أندرويد) و`DarwinNotificationAttachment`
  /// (iOS) يحتاجان مساراً محلياً، وليس رابطاً مباشراً. الفشل هنا (شبكة،
  /// رابط معطوب...) يُترجم فقط إلى إشعار بلا صورة، وليس إشعاراً مفقوداً.
  static Future<String?> _downloadToTempFile(String imageUrl) async {
    try {
      final HttpClient client = HttpClient();
      final HttpClientRequest request = await client.getUrl(
        Uri.parse(imageUrl),
      );
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) return null;

      final List<int> bytes = await consolidateHttpClientResponseBytes(
        response,
      );
      final Directory tempDir = await getTemporaryDirectory();
      final String extension = imageUrl.split('.').last.split('?').first;
      final File file = File(
        '${tempDir.path}/push_image_${DateTime.now().millisecondsSinceEpoch}.$extension',
      );
      await file.writeAsBytes(bytes);
      return file.path;
    } catch (e) {
      debugPrint('❌ Failed to download push notification image: $e');
      return null;
    }
  }
}

/// يجمّع كامل الاستجابة إلى بايتات واحدة — نسخة مصغّرة من الدالة المكافئة
/// في `package:http` حتى لا نضيف اعتمادية جديدة لتنزيل صورة واحدة فقط.
Future<List<int>> consolidateHttpClientResponseBytes(
  HttpClientResponse response,
) {
  final Completer<List<int>> completer = Completer<List<int>>();
  final List<int> bytes = [];
  response.listen(
    bytes.addAll,
    onDone: () => completer.complete(bytes),
    onError: completer.completeError,
    cancelOnError: true,
  );
  return completer.future;
}

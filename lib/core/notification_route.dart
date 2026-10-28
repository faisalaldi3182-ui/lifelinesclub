import 'dart:convert';

/// وجهة تنقّل استُخرجت من إشعار — من مستند Firestore (شاشة الإشعارات) أو من
/// الـ data payload لرسالة FCM (foreground أو background أو إغلاق كامل).
/// الشاشة الرئيسية هي من ينفّذها فعلياً عبر `PushNotificationService.pendingRoute`
/// لأنها الوحيدة التي تملك الـ `userRole`/`context` اللازمين للتنقّل.
class PendingNotificationRoute {
  const PendingNotificationRoute({
    required this.route,
    this.arguments = const {},
  });

  /// المسارات التي يفهمها `_navigateForRoute` في الشاشة الرئيسية.
  static const String offers = '/offers';
  static const String product = '/product';
  static const String products = '/products';
  static const String academy = '/academy';

  /// إشعارات الكروت الشخصية (من السيرفر):
  /// كارت العميل نفسه (الـ QR والمتبقي) — `id` = رقم الكارت.
  static const String myCard = '/my-card';

  /// تفاصيل اشتراك عميل عند المغسلة — `id` = رقم الكارت.
  static const String washSubscription = '/wash-subscription';

  /// "عملائي والحركات" (غسلات عروض لايف لاينز اللي الكارت مش تبع المغسلة).
  static const String washCustomers = '/wash-customers';

  /// محفظة المغسلة.
  static const String wallet = '/wallet';

  /// فاتورة (بيع أو عمولة) — `id` = رقم الفاتورة.
  static const String invoice = '/invoice';

  /// عرض من مغسلة لعميلها — `id` = رقم العرض.
  static const String washOffer = '/offer';

  /// اشتقاق المسار من `action_type` — ما تكتبه لوحة الأدمن، وما ترسله نسخ
  /// الدوال القديمة التي لم تكن ترسل `route`.
  static const Map<String, String> _actionTypeRoutes = {
    'offer': offers,
    'product': product,
    'academy': academy,
  };

  final String route;
  final Map<String, dynamic> arguments;

  /// معرّف العنصر المستهدف (مثل المنتج) إن وُجد.
  String? get routeId => arguments['id']?.toString();

  /// يقرأ الوجهة من مستند إشعار أو payload رسالة FCM:
  /// `route` + `arguments` أولاً، ثم `action_type`/`action_id`، ثم الحقل
  /// القديم `route_id`. يعيد `null` إن لم يكن للإشعار وجهة.
  static PendingNotificationRoute? fromData(Map<String, dynamic> data) {
    final String? route =
        _nonEmptyString(data['route']) ??
        _actionTypeRoutes[_nonEmptyString(data['action_type'])];
    if (route == null) return null;

    final Map<String, dynamic> arguments = _parseArguments(data['arguments']);
    final String? legacyId =
        _nonEmptyString(data['action_id']) ?? _nonEmptyString(data['route_id']);
    if (legacyId != null) arguments.putIfAbsent('id', () => legacyId);

    return PendingNotificationRoute(route: route, arguments: arguments);
  }

  // في Firestore الوسائط Map، وفي FCM نص JSON (قيم data يجب أن تكون نصوصاً).
  static Map<String, dynamic> _parseArguments(Object? raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } on FormatException {
        // وسائط تالفة لا تمنع التوجيه للمسار نفسه.
      }
    }
    return {};
  }

  static String? _nonEmptyString(Object? value) {
    if (value is! String) return null;
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

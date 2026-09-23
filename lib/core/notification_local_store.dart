import 'package:shared_preferences/shared_preferences.dart';

/// حالة محلية بحتة لتجربة الإشعارات على هذا الجهاز فقط:
/// - الإشعارات التي "حذفها" المستخدم محلياً (Soft Delete) — لا تُحذف من
///   Firestore أبداً، فقط تُستبعد من العرض على هذا الجهاز.
/// - وقت آخر فتح لشاشة الإشعارات، المستخدم لحساب عدد الإشعارات غير المقروءة.
class NotificationLocalStore {
  NotificationLocalStore._();

  static const String _hiddenIdsKey = 'notifications_hidden_ids';
  static const String _lastReadAtKey = 'notifications_last_read_at';

  static Future<Set<String>> getHiddenIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_hiddenIdsKey) ?? const <String>[]).toSet();
  }

  static Future<void> hideNotification(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final Set<String> current =
        (prefs.getStringList(_hiddenIdsKey) ?? const <String>[]).toSet();
    current.add(id);
    await prefs.setStringList(_hiddenIdsKey, current.toList());
  }

  static Future<DateTime?> getLastReadAt() async {
    final prefs = await SharedPreferences.getInstance();
    final int? millis = prefs.getInt(_lastReadAtKey);
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  static Future<void> markReadNow() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastReadAtKey, DateTime.now().millisecondsSinceEpoch);
  }
}

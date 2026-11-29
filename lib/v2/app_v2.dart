import '../core/api/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الشكل الجديد لواجهة العميل (lib/club) مقابل الشكل القديم (الكلاسيكي).
///
/// الشكل الجديد هو الأساسي. الإدارة تتحكم فيه من `settings/app_v2`:
/// - `mode = all` (الافتراضي): الشكل الجديد للكل.
/// - `mode = testers` + `tester_uids`: الجديد لأرقام التجربة بس.
/// - `mode = off`: يرجع الشكل القديم للكل — من غير تحديث للتطبيق.
///
/// الشكل القديم (والنسخة التجريبية V2 في lib/v2) لسه موجودين في الكود،
/// مخفيين بس. آخر قرار من السيرفر بيتحفظ على الجهاز عشان التطبيق يفتح
/// على طول بالشكل الصح من غير ما يستنى الشبكة.
abstract final class AppV2 {
  /// `true` = العميل نفسه يختار بين الشكلين (بانر "جرّب الشكل الجديد" وزرار
  /// "الرجوع للشكل القديم"). مقفول: الشكل بيتحدد من السيرفر بس.
  static const userChoice = false;

  static final ValueNotifier<bool> available = ValueNotifier(true);
  static final ValueNotifier<bool> enabled = ValueNotifier(true);

  static const _prefKey = 'app_v2_enabled';
  static const _serverKey = 'app_v2_server_allowed';

  /// [uid] = المستخدم الحالي (الزائر ما يشوفهاش إلا لو mode = all).
  static Future<void> init({required String? uid}) async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final cached = prefs.getBool(_serverKey) ?? true;
      _apply(cached, prefs);
    } catch (_) {}

    try {
      final json = await Api.get('/v1/settings/app_v2');
      final data = json['data'];
      final allowed = isAllowed(
        data is Map ? Map<String, dynamic>.from(data) : null,
        uid,
      );
      await prefs?.setBool(_serverKey, allowed);
      _apply(allowed, prefs);
    } catch (e) {
      // من غير شبكة: نكمّل بآخر قرار محفوظ
      debugPrint('⚠️ [AppV2] $e');
    }
  }

  static void _apply(bool allowed, SharedPreferences? prefs) {
    available.value = allowed;
    if (!allowed) {
      enabled.value = false;
    } else if (userChoice) {
      enabled.value = prefs?.getBool(_prefKey) ?? false;
    } else {
      enabled.value = true;
    }
  }

  /// لو الإعداد مش موجود على السيرفر خالص = الشكل الجديد للكل.
  @visibleForTesting
  static bool isAllowed(Map<String, dynamic>? data, String? uid) {
    final mode = '${data?['mode'] ?? 'all'}';
    if (mode == 'all') return true;
    if (mode != 'testers' || uid == null) return false;
    final testers = data?['tester_uids'];
    return testers is List && testers.contains(uid);
  }

  static Future<void> setEnabled(bool value) async {
    if (!userChoice) return;
    enabled.value = value && available.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled.value);
    } catch (_) {}
  }
}

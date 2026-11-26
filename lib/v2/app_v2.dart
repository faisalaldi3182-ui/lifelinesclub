import '../core/api/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// النسخة الجديدة من التطبيق (V2): جوه نفس التطبيق، بنفس الحساب والبيانات.
///
/// - [available]: الإدارة سامحة للمستخدم ده يجربها (`settings/app_v2`:
///   mode = off | testers | all، و tester_uids لأرقام التجربة).
/// - [enabled]: المستخدم اختار يفتحها (بيتحفظ على الجهاز).
abstract final class AppV2 {
  static final ValueNotifier<bool> available = ValueNotifier(false);
  static final ValueNotifier<bool> enabled = ValueNotifier(false);

  static const _prefKey = 'app_v2_enabled';

  /// [uid] = المستخدم الحالي (الزائر ما يشوفهاش إلا لو mode = all).
  static Future<void> init({required String? uid}) async {
    var allowed = false;
    try {
      final json = await Api.get('/v1/settings/app_v2');
      final data = json['data'];
      allowed = isAllowed(data is Map ? Map<String, dynamic>.from(data) : null, uid);
    } catch (e) {
      debugPrint('⚠️ [AppV2] $e');
    }
    available.value = allowed;
    if (!allowed) {
      enabled.value = false;
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_prefKey) ?? false;
    } catch (_) {}
  }

  @visibleForTesting
  static bool isAllowed(Map<String, dynamic>? data, String? uid) {
    final mode = '${data?['mode'] ?? 'off'}';
    if (mode == 'all') return true;
    if (mode != 'testers' || uid == null) return false;
    final testers = data?['tester_uids'];
    return testers is List && testers.contains(uid);
  }

  static Future<void> setEnabled(bool value) async {
    enabled.value = value && available.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled.value);
    } catch (_) {}
  }
}

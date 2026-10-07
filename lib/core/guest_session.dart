import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// وضع الزائر (Guest Mode) — شرط أبل 5.1.1(v): يتصفّح الزائر الكتالوج
/// والعروض والأكاديمية والموزعين بلا حساب، والإجراءات المرتبطة بحساب (السلة،
/// الطلبات، أسعار الجملة، الإشعارات، المحفظة) تطلب تسجيل الدخول أولاً — انظر
/// ensureSignedIn في widgets/guest_gate.dart.
///
/// الزائر = داخل التطبيق بلا مستخدم Firebase. لا يُنشأ له حساب (ولا Anonymous
/// Auth): محتوى الكتالوج مقروء للعموم في firestore.rules و storage.rules.
class GuestSession {
  GuestSession._();

  /// الدور الذي تراه الشاشات للزائر (يُمرَّر مكان userRole) — يطابق في
  /// العروض والبانرات ما استهدف 'all' فقط.
  static const String role = 'guest';

  /// اختيار "تصفح كزائر" محفوظ على الجهاز: في المرات القادمة تفتح
  /// SplashScreen الرئيسية مباشرة دون شاشة الدخول، حتى يسجّل دخوله.
  static const String _prefsKey = 'guest_mode';

  /// الزائر اختار "تصفح كزائر" — AuthWrapper يفتح له الرئيسية بدل شاشة
  /// الدخول. يُلغى عند تسجيل الدخول.
  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  /// قابلة للاستبدال في الاختبارات.
  @visibleForTesting
  static bool Function() isSignedInOverride = _firebaseSignedIn;

  static bool _firebaseSignedIn() => FirebaseAuth.instance.currentUser != null;

  static bool get isGuest => !isSignedInOverride();

  /// يقرأ الاختيار المحفوظ — يُستدعى مرة عند الإقلاع قبل AuthWrapper.
  static Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      active.value = prefs.getBool(_prefsKey) ?? false;
    } catch (e) {
      debugPrint('⚠️ [GuestSession] restore failed: $e');
    }
  }

  static Future<void> enter() => _set(true);

  static Future<void> exit() => _set(false);

  // الحالة في الذاكرة تتغيّر فوراً (التنقّل لا ينتظر القرص)، ثم تُحفظ.
  static Future<void> _set(bool value) async {
    active.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value) {
        await prefs.setBool(_prefsKey, true);
      } else {
        await prefs.remove(_prefsKey);
      }
    } catch (e) {
      debugPrint('⚠️ [GuestSession] save failed: $e');
    }
  }
}

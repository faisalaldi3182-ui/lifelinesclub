import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';

/// نتيجة إنشاء/ربط حساب العميل في Odoo الخاص بالشريك.
class OdooSignupResult {
  const OdooSignupResult({required this.alreadyLinked, this.redirectUrl});

  /// `true` لو العميل كان مربوطاً من قبل (لم يُنشأ حساب جديد).
  final bool alreadyLinked;

  /// الرابط الذي حدده الأدمن في البانر لفتحه بعد إنشاء الحساب.
  final String? redirectUrl;
}

/// بانرات الربط مع Odoo الخاص بالشريك. السيرفر هو اللي بيحمل مفتاح Odoo؛
/// التطبيق ما يعرفش المفتاح ولا عنوان Odoo.
class OdooSignupService {
  OdooSignupService._();

  /// يسجّل خطوة العميل على بانر الربط (ضغط / وافق / رفض) — منها تُحسب
  /// عمولة الشريك في لوحة الأدمن. السيرفر ما بيرجّعش سطر محسوم (اتعمل
  /// حساب) لحالة أقدم.
  ///
  /// تتبّع فقط: أي فشل هنا لا يوقف إنشاء الحساب نفسه.
  static Future<void> recordStep({
    required String bannerId,
    required String status,
  }) async {
    if (FirebaseAuth.instance.currentUser == null) return;
    try {
      await Api.put('/v1/banners/${Uri.encodeComponent(bannerId)}/referral', {'status': status});
    } catch (e) {
      debugPrint('⚠️ Failed to record banner referral ($status): $e');
    }
  }

  /// الربط مع Odoo متوقف حالياً على السيرفر (الخطة اتغيّرت لفورم
  /// الاشتراك). يرمي [ApiException].
  static Future<OdooSignupResult> createAccount({
    required String bannerId,
  }) async {
    throw const ApiException('unavailable', 'هذه الخدمة غير متاحة حالياً.');
  }
}

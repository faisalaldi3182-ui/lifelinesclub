import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// نتيجة إنشاء/ربط حساب العميل في Odoo الخاص بالشريك.
class OdooSignupResult {
  const OdooSignupResult({required this.alreadyLinked, this.redirectUrl});

  /// `true` لو العميل كان مربوطاً من قبل (لم يُنشأ حساب جديد).
  final bool alreadyLinked;

  /// الرابط الذي حدده الأدمن في البانر لفتحه بعد إنشاء الحساب.
  final String? redirectUrl;
}

/// يستدعي Cloud Function `createOdooAccount` — هي التي تحمل مفتاح Odoo
/// وتكلّم سيرفر الشريك؛ التطبيق لا يعرف المفتاح ولا عنوان Odoo إطلاقاً.
class OdooSignupService {
  OdooSignupService._();

  /// يسجّل خطوة العميل على بانر الربط (ضغط / وافق / رفض) في
  /// `banners/{bannerId}/referrals/{uid}` — منها تُحسب عمولة الشريك في لوحة
  /// الأدمن. النتيجة النهائية (اتعمل حساب...) تكتبها الـ Cloud Function فقط.
  ///
  /// تتبّع فقط: أي فشل هنا لا يوقف إنشاء الحساب نفسه.
  static Future<void> recordStep({
    required String bannerId,
    required String status,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final firestore = FirebaseFirestore.instance;
      final ref = firestore
          .collection('banners')
          .doc(bannerId)
          .collection('referrals')
          .doc(user.uid);
      final existing = await ref.get();
      final currentStatus = existing.data()?['status'];
      // حساب اتعمل بالفعل — لا نرجّعه لحالة ضغط لو ضغط تاني
      if (currentStatus == 'created' || currentStatus == 'already_linked') {
        return;
      }

      final profile = (await firestore.collection('users').doc(user.uid).get())
          .data();
      await ref.set({
        if (!existing.exists) 'user_id': user.uid,
        'user_name': (profile?['name'] ?? '').toString(),
        'user_phone': (profile?['phone'] ?? user.phoneNumber ?? '').toString(),
        'status': status,
        if (!existing.exists) 'clicked_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('⚠️ Failed to record banner referral ($status): $e');
    }
  }

  /// يرمي [FirebaseFunctionsException] إن فشل الإنشاء على السيرفر.
  static Future<OdooSignupResult> createAccount({
    required String bannerId,
  }) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable(
          'createOdooAccount',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 40)),
        )
        .call<Map<String, dynamic>>({'bannerId': bannerId});

    final data = result.data;
    final redirect = data['redirectUrl'];
    return OdooSignupResult(
      alreadyLinked: data['alreadyLinked'] == true,
      redirectUrl: redirect is String && redirect.isNotEmpty ? redirect : null,
    );
  }
}

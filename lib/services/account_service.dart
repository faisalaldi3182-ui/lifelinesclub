import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'wash_offer_service.dart';

/// عمليات الحساب التي تتجاوز تسجيل الخروج العادي.
class AccountService {
  AccountService._();

  /// يحذف حساب المستخدم الحالي نهائياً عبر Cloud Function `deleteUserAccount`
  /// (Auth + مستنده ومجموعاته الفرعية + مستنداته التجارية في Storage)، ثم
  /// ينظّف الجهاز. يرمي [FirebaseFunctionsException] إن فشل الحذف على السيرفر.
  static Future<void> deleteCurrentAccount() async {
    await FirebaseFunctions.instance
        .httpsCallable('deleteUserAccount')
        .call<void>();
    await _signOutAndForgetDevice();
  }

  /// تسجيل خروج حساب غير مسموح له باستخدام التطبيق (عميل قديم — انظر
  /// AccessPolicy)، مع إيقاف إشعاراته على هذا الجهاز.
  static Future<void> signOutBlockedAccount() => _signOutAndForgetDevice();

  /// تسجيل الخروج العادي (زر الخروج، انتهاء الجلسة اليومية...). لازم يمر
  /// من هنا وليس `FirebaseAuth.signOut` مباشرة: الحساب يفك ارتباطه بالجهاز،
  /// وإلا تفضل إشعاراته (مثلاً إشعارات المغسلة) توصل لأي حساب يدخل بعده
  /// على نفس الجهاز.
  static Future<void> signOut() => _signOutAndForgetDevice();

  static Future<void> _signOutAndForgetDevice() async {
    // 1) شيل التوكن من مستند الحساب (والمستخدم لسه مسجّل، فالقواعد تسمح).
    // مهلة قصيرة: من غير نت الكتابة تتأجل، والسيرفر برضه بيفك التوكن من
    // الحساب القديم أول ما حساب جديد يسجّله.
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .update({'fcm_token': FieldValue.delete()})
            .timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('⚠️ Failed to clear FCM token on sign-out: $e');
      }
    }

    // 2) حذف توكن FCM يلغي اشتراكات الـ Topics على هذا الجهاز، فلا تصله
    // إشعارات جماعية بعد خروج الحساب.
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('⚠️ Failed to delete FCM token on sign-out: $e');
    }

    // عروض الحساب القديم ما تفضلش ظاهرة للي يدخل بعده
    await OfferBook.stop();
    WashOfferService.resetAccess();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_login_time');
    await FirebaseAuth.instance.signOut();
  }
}

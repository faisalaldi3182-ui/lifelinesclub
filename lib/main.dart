import 'package:flutter/foundation.dart' show kDebugMode, PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'club/club_theme.dart';
import 'core/app_theme.dart';
import 'core/image_limits.dart';
import 'core/push_notification_service.dart';
import 'screens/splash_screen.dart';

/// إصلاح لمرة واحدة فقط: easy_localization يحفظ اللغة المختارة في
/// SharedPreferences تحت المفتاح 'locale'، وهذا المفتاح — إن وُجد — يتجاوز
/// startLocale/fallbackLocale في كل تشغيل لاحق مهما كانت قيمتهما. لو كان
/// الجهاز يحمل قيمة إنجليزية محفوظة من قبل (اختبار سابق، أو استعادة
/// Android Auto Backup لبيانات SharedPreferences بعد إعادة تثبيت)، تبقى
/// عالقة على الإنجليزية للأبد رغم أن الكود يطلب العربية بوضوح.
/// نمسح هذا المفتاح مرة واحدة فقط (محمي بعلم منفصل) بحيث يبدأ التطبيق
/// بالعربية دائماً، دون التأثير على اختيار المستخدم اللاحق عبر شاشة
/// البروفايل — الذي يستمر يُحفظ ويُحترم بشكل طبيعي بعد ذلك.
Future<void> _forceArabicDefaultOnce() async {
  const String migrationFlagKey = 'forced_arabic_default_v1';
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(migrationFlagKey) == true) return;

  await prefs.remove('locale');
  await prefs.setBool(migrationFlagKey, true);
}

/// معالج رسائل الخلفية/الإغلاق. top-level ومعلَّم كـ entry-point لأنه
/// يعمل في isolate منفصل ولا يشارك حالة التطبيق.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // الـ isolate منفصل: يجب تهيئة Firebase من جديد قبل أي استخدام له.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await PushNotificationService.showBackgroundNotification(message);
}

/// App Check: كل طلب لـ Firestore و Storage و Functions بيتبعت معاه إثبات
/// إن التطبيق أصلي (Play Integrity / DeviceCheck). السيرفر لسه في وضع
/// المراقبة — ما بيرفضش اللي من غير إثبات — فلو التحقق فشل (نسخة مش من
/// المتجر مثلاً) التطبيق بيكمّل عادي.
Future<void> _activateAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleDeviceCheckProvider(),
    );
  } catch (e) {
    debugPrint('⚠️ App Check activation failed: $e');
  }
}

/// Crashlytics: أي كراش أو خطأ مش متوقع عند العملاء بيوصل لكونسول Firebase
/// (Crashlytics) بدل ما يضيع. في الـ debug مقفول عشان ما يزحمش التقارير.
void _initCrashReporting() {
  FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
}

void main() async {
  // بدل WidgetsFlutterBinding: نفس الشيء + حد أقصى تلقائي لحجم فك كل الصور.
  AppBinding.ensureInitialized();
  await _forceArabicDefaultOnce();
  await EasyLocalization.ensureInitialized();
  // المظهر اللي اختاره العميل (فاتح / داكن / حسب الجهاز)
  await Club.loadMode();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  _initCrashReporting();
  await _activateAppCheck();

  // معالج رسائل FCM في الخلفية — يجب تسجيله قبل runApp مباشرة
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  final FirebaseMessaging messaging = FirebaseMessaging.instance;
  // طلب الإذن فور فتح التطبيق (أندرويد 13+ و iOS)
  await messaging.requestPermission(alert: true, badge: true, sound: true);
  // iOS: إظهار الإشعار (Alert/Badge/Sound) حتى والتطبيق مفتوح
  await messaging.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );

  // إشعارات محلية تظهر الرسالة أثناء فتح التطبيق (foreground)
  await PushNotificationService.initialize();

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('ar', 'SA'), Locale('en', 'US')],
      path: 'assets/translations',
      useOnlyLangCode:
          true, // ملفاتنا ar.json/en.json وليس ar-SA.json/en-US.json
      fallbackLocale: const Locale('ar', 'SA'),
      startLocale: const Locale('ar', 'SA'), // اللغة الافتراضية: عربي
      child: const CarwashCommunityApp(),
    ),
  );
}

class CarwashCommunityApp extends StatelessWidget {
  const CarwashCommunityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lifelines Club',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,

      // إعدادات اللغات واتجاه الشاشة (RTL) عبر easy_localization
      locale: context.locale,
      supportedLocales: context.supportedLocales,
      localizationsDelegates: context.localizationDelegates,

      home: const SplashScreen(),
    );
  }
}

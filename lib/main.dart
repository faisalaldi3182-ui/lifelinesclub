import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'core/app_theme.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _forceArabicDefaultOnce();
  await EasyLocalization.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // معالج رسائل FCM في الخلفية — يجب تسجيله قبل runApp مباشرة
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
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
      title: 'Prochem Auto',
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

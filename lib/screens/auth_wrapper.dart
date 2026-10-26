import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/guest_session.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // تعذّر تحديد حالة الدخول: شاشة الدخول هي الوجهة الآمنة — منها يعيد
        // المستخدم المحاولة (أو يتصفّح كزائر) بدل شاشة خطأ بلا مخرج.
        if (snapshot.hasError) {
          debugPrint(
            '❌ [AuthWrapper] authStateChanges error: ${snapshot.error}',
          );
          return const LoginScreen();
        }

        // أثناء فحص حالة تسجيل الدخول (شاشة تحميل بسيطة بثيم التطبيق)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF0A0710),
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFFCFF700)),
            ),
          );
        }

        // إذا كان المستخدم مسجلاً للدخول بالفعل (صالح Token لديه)
        if (snapshot.hasData && snapshot.data != null) {
          return const HomeScreen();
        }

        // غير مسجّل: الزائر الذي اختار "تصفح كزائر" يدخل الرئيسية، وغيره
        // يرى شاشة الدخول (وفيها زر التصفح كزائر).
        return ValueListenableBuilder<bool>(
          valueListenable: GuestSession.active,
          builder: (context, isGuest, _) =>
              isGuest ? const HomeScreen() : const LoginScreen(),
        );
      },
    );
  }
}

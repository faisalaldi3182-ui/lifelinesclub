import 'dart:async';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart'; // إضافة
import 'package:firebase_auth/firebase_auth.dart'; // إضافة
import '../services/account_service.dart';
import '../core/app_update.dart';
import '../core/guest_session.dart';
import 'auth_wrapper.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  Timer? _navigationTimer;

  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );

    _animationController.forward();

    // تشغيل الفحص الذكي بدلاً من الانتقال المباشر
    _checkDailySession();
  }

  void _checkDailySession() async {
    // 1. فحص الجلسة وإغلاقها إذا مر 24 ساعة
    if (FirebaseAuth.instance.currentUser != null) {
      final prefs = await SharedPreferences.getInstance();
      final lastLoginStr = prefs.getString('last_login_time');

      if (lastLoginStr != null) {
        final lastLoginDate = DateTime.parse(lastLoginStr);
        if (DateTime.now().difference(lastLoginDate).inHours >= 24) {
          await AccountService.signOut();
          await prefs.remove('last_login_time');
        }
      } else {
        await AccountService.signOut();
      }
    }

    // 2. زائر سابق ("تصفح كزائر" محفوظ): AuthWrapper يفتح له الرئيسية مباشرة
    await GuestSession.restore();

    // 3. فحص النسخة (بالتوازي مع الانتظار): أقدم من المسموح ← شاشة التحديث
    final started = DateTime.now();
    final (need, config) = await AppUpdate.check();
    if (!mounted) return;
    if (need == UpdateNeed.forced) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          settings: const RouteSettings(name: '/update'),
          builder: (_) => ForceUpdateScreen(config: config),
        ),
      );
      return;
    }

    // 4. الانتظار ثم الانتقال للموجه
    final wait = const Duration(milliseconds: 3500) - DateTime.now().difference(started);
    _navigationTimer = Timer(wait.isNegative ? Duration.zero : wait, () async {
      if (!mounted) return;
      if (need == UpdateNeed.optional) await AppUpdate.showOptional(context, config);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(settings: const RouteSettings(name: '/auth'), builder: (context) => const AuthWrapper()),
      );
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ... (باقي كود واجهة الـ build كما هو بالضبط بدون تغيير)
    return Scaffold(
      backgroundColor: bgDark,
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [cardDark, bgDark],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: neonYellow.withValues(alpha: 0.3),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: neonYellow.withValues(alpha: 0.15),
                            blurRadius: 50,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/a.jpg',
                          width: MediaQuery.of(context).size.width * 0.50,
                          height: MediaQuery.of(context).size.width * 0.50,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      'splash.brandName'.tr(),
                      style: TextStyle(
                        color: neonYellow,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'Serif',
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'splash.brandSubtitle'.tr(),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  CircularProgressIndicator(color: neonYellow, strokeWidth: 3),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

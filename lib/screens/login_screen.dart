import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart'; // إضافة الحزمة
import '../core/push_notification_service.dart';
import 'home_screen.dart';
import 'complete_profile_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _otpSent = false;
  bool _isLoading = false;
  String _verificationId = '';

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==========================================
  // ألوان التصميم الفخم (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  // الدخول السريع المباشر (لتخطي الحظر وتسليم الشغل فوراً)
  Future<void> _quickBypassLogin() async {
    setState(() => _isLoading = true);
    try {
      // محاولة تسجيل دخول مجهول أو توثيق افتراضي للتخطي السريع
      User? user = _auth.currentUser;
      if (user == null) {
        UserCredential creds = await _auth.signInAnonymously();
        user = creds.user;
      }

      if (user != null && mounted) {
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(user.uid)
            .get();

        if (!mounted) return;
        setState(() => _isLoading = false);

        if (userDoc.exists) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const HomeScreen()),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const CompleteProfileScreen(),
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showError(
        'login.quickLoginFailed'.tr(namedArgs: {'error': e.toString()}),
      );
    }
  }

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    String phoneNumber = '+966${_phoneController.text.trim()}';

    // iOS: التحقق الصامت يحتاج APNs token. في أول تشغيل قد يصل بعد ثوانٍ،
    // وإن استُدعي verifyPhoneNumber قبله يلجأ Firebase فوراً إلى reCAPTCHA.
    if (Platform.isIOS) {
      await PushNotificationService.waitForApnsToken();
    }

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        // هذه المهلة خاصة بالتقاط رسالة SMS تلقائياً على أندرويد فقط، ولا
        // علاقة لها بقرار استخدام reCAPTCHA. 60 ثانية تعطي الالتقاط التلقائي
        // وقتاً كافياً (الحد الأقصى 120).
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          await _signInWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          debugPrint('❌ verifyPhoneNumber failed: [${e.code}] ${e.message}');
          if (Platform.isIOS && e.code == 'internal-error') {
            _showNativePhoneAuthDiagnostics(phoneNumber);
          }
          if (mounted) {
            setState(() => _isLoading = false);
            // رمز الخطأ يظهر للمستخدم لتسهيل الدعم الفني
            _showError(
              'login.otpSendFailed'.tr(
                namedArgs: {'error': '[${e.code}] ${e.message}'},
              ),
            );
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _otpSent = true;
              _verificationId = verificationId;
            });
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('❌ verifyPhoneNumber threw: [${e.code}] ${e.message}');
      if (mounted) {
        setState(() => _isLoading = false);
        _showError(
          'login.otpSendFailed'.tr(
            namedArgs: {'error': '[${e.code}] ${e.message}'},
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ verifyPhoneNumber unexpected error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('login.unexpectedError'.tr());
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (_otpController.text.length != 6) {
      _showError('login.otpInvalidLength'.tr());
      return;
    }

    setState(() => _isLoading = true);

    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId,
        smsCode: _otpController.text.trim(),
      );
      await _signInWithCredential(credential);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('login.otpInvalidOrExpired'.tr());
      }
    }
  }

  Future<void> _signInWithCredential(PhoneAuthCredential credential) async {
    try {
      UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      User? user = userCredential.user;

      if (user != null) {
        // --- الكود الجديد لتسجيل وقت الدخول لجلسة 24 ساعة ---
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'last_login_time',
          DateTime.now().toIso8601String(),
        );

        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(user.uid)
            .get();

        if (mounted) {
          setState(() => _isLoading = false);

          if (userDoc.exists) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomeScreen()),
            );
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => const CompleteProfileScreen(),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);

        // --- التعديل السحري لمنع الخطأ الوهمي للتعارض ---
        if (_auth.currentUser == null) {
          _showError('login.signInFailed'.tr());
        }
      }
    }
  }

  // تشخيص مؤقت (iOS): يعرض تفاصيل الخطأ الأصلي التي تُسقطها إضافة firebase_auth.
  // انظر registerPhoneAuthDiagnostics في AppDelegate.swift. يُحذف بعد حل المشكلة.
  Future<void> _showNativePhoneAuthDiagnostics(String phoneNumber) async {
    String report;
    try {
      report = await const MethodChannel('lifelines/phone_auth_diagnostics')
              .invokeMethod<String>('verifyPhoneNumber', phoneNumber) ??
          'null';
    } catch (e) {
      report = 'Diagnostics failed: $e';
    }
    debugPrint('🔎 Phone auth diagnostics:\n$report');
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Phone auth diagnostics'),
        content: SingleChildScrollView(child: SelectableText(report)),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: report)),
            child: const Text('Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        backgroundColor: neonYellow,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 16.0,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // اللوجو أو الصورة الشخصية بتوهج نيون
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: neonYellow.withValues(alpha: 0.3),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: neonYellow.withValues(alpha: 0.15),
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/a.jpg',
                          width: 110,
                          height: 110,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // النصوص الترحيبية
                  Text(
                    _otpSent
                        ? 'login.enterOtpTitle'.tr()
                        : 'login.welcomeTitle'.tr(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _otpSent
                        ? 'login.otpSentSubtitle'.tr()
                        : 'login.welcomeSubtitle'.tr(),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textDim, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 36),

                  // كارت الإدخال الأساسي
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: cardDark,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_otpSent) ...[
                          Text(
                            'login.phoneLabel'.tr(),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: textDim,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            decoration: InputDecoration(
                              hintText: '5xxxxxxxx',
                              hintStyle: TextStyle(
                                color: textDim.withValues(alpha: 0.5),
                              ),
                              prefixText: '+966 ',
                              prefixStyle: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: neonYellow,
                                fontSize: 16,
                              ),
                              prefixIcon: Icon(
                                Icons.phone_iphone_rounded,
                                color: neonYellow,
                              ),
                              filled: true,
                              fillColor: bgDark,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 16,
                                horizontal: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? 'login.phoneRequired'.tr()
                                : null,
                          ),
                          const SizedBox(height: 24),

                          // زر إرسال الرمز
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _sendOtp,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: neonYellow,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.black,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Text(
                                      'login.sendOtpButton'.tr(),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                          // إخفاء زر الدخول السريع
                          Visibility(
                            visible: false,
                            child: Column(
                              children: [
                                const SizedBox(height: 16),
                                SizedBox(
                                  height: 48,
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _isLoading
                                        ? null
                                        : _quickBypassLogin,
                                    icon: Icon(
                                      Icons.flash_on_rounded,
                                      color: neonYellow,
                                      size: 18,
                                    ),
                                    label: Text(
                                      'login.quickLoginButton'.tr(),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.1,
                                        ),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // ==========================================
                        // حالة إدخال الـ OTP
                        // ==========================================
                        if (_otpSent) ...[
                          Text(
                            'login.otpLabel'.tr(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: textDim,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 6,
                            style: TextStyle(
                              color: neonYellow,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 12,
                            ),
                            decoration: InputDecoration(
                              hintText: '••••••',
                              hintStyle: TextStyle(
                                color: textDim.withValues(alpha: 0.3),
                              ),
                              counterText: '',
                              filled: true,
                              fillColor: bgDark,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),

                          // زر تأكيد الدخول
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _verifyOtp,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: neonYellow,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.black,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Text(
                                      'login.confirmButton'.tr(),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // زر تعديل الرقم
                          if (!_isLoading)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _otpSent = false;
                                  _otpController.clear();
                                });
                              },
                              child: Text(
                                'login.editPhoneButton'.tr(),
                                style: TextStyle(
                                  color: textDim,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';

import '../services/me_service.dart';
import 'package:shared_preferences/shared_preferences.dart'; // إضافة الحزمة
import '../core/access_policy.dart';
import '../core/guest_session.dart';
import '../core/push_notification_service.dart';
import '../services/account_service.dart';
import '../widgets/delete_account_flow.dart';
import 'home_screen.dart';
import 'complete_profile_screen.dart';
import 'static_info_screen.dart';

enum _BlockedAccountChoice { signOut, deleteAccount }

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.showBusinessOnlyNotice = false,
    this.deleteAccount = AccountService.deleteCurrentAccount,
    this.signOutBlockedAccount = AccountService.signOutBlockedAccount,
  });

  /// تُفتح الشاشة لحساب عميل قديم ما زال مسجّلاً (من جلسة محفوظة —
  /// HomeScreen) — تعرض له نافذة المنع فوراً.
  final bool showBusinessOnlyNotice;

  /// قابلة للاستبدال في الاختبارات.
  final Future<void> Function() deleteAccount;
  final Future<void> Function() signOutBlockedAccount;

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

  // ==========================================
  // ألوان التصميم الفخم (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    if (widget.showBusinessOnlyNotice) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _handleBlockedAccount(),
      );
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  /// تشخيص أخطاء الدخول بالجوال: يطبع في Debug Console الرمز والرسالة
  /// الأصليين من Firebase (لا الرسالة العامة) مع الـ stack trace كاملاً.
  /// يظهر أيضاً في سجل الجهاز (Xcode Console / adb logcat) لنسخ الإصدار.
  static void _logAuthError(String stage, Object error, [StackTrace? stack]) {
    final StackTrace trace =
        (error is FirebaseException ? error.stackTrace : null) ??
        stack ??
        StackTrace.current;
    final buffer = StringBuffer()
      ..writeln('================ PHONE AUTH ERROR ================')
      ..writeln('stage    : $stage')
      ..writeln('platform : ${Platform.operatingSystem}')
      ..writeln('type     : ${error.runtimeType}');
    if (error is FirebaseAuthException) {
      buffer
        ..writeln('code     : ${error.code}')
        ..writeln('message  : ${error.message}')
        ..writeln('plugin   : ${error.plugin}')
        ..writeln('email    : ${error.email}')
        ..writeln('phone    : ${error.phoneNumber}')
        ..writeln('tenantId : ${error.tenantId}')
        ..writeln('credential: ${error.credential}');
    } else if (error is FirebaseException) {
      buffer
        ..writeln('code     : ${error.code}')
        ..writeln('message  : ${error.message}')
        ..writeln('plugin   : ${error.plugin}');
    }
    buffer
      ..writeln('toString : $error')
      ..writeln('--------------------- stack ----------------------')
      ..writeln(trace)
      ..writeln('==================================================');
    // debugPrint يقسّم الأسطر الطويلة فلا يقصّها نظام السجل؛ developer.log
    // يرسل نفس النص كاملاً مع الخطأ والـ stack إلى DevTools.
    debugPrint(buffer.toString(), wrapWidth: 1024);
    developer.log(
      'Phone auth failed at $stage',
      name: 'PhoneAuth',
      error: error,
      stackTrace: trace,
    );
  }

  /// الرمز والرسالة الأصليان للمستخدم (لتصويرهما للدعم الفني).
  static String _describeAuthError(Object error) {
    if (error is FirebaseException) {
      return '[${error.code}] ${error.message ?? ''}'.trim();
    }
    return error.toString();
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
          _logAuthError('verifyPhoneNumber.verificationFailed', e);
          if (mounted) {
            setState(() => _isLoading = false);
            // رمز الخطأ يظهر للمستخدم لتسهيل الدعم الفني
            _showError(
              'login.otpSendFailed'.tr(
                namedArgs: {'error': _describeAuthError(e)},
              ),
            );
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          debugPrint(
            '✅ [PhoneAuth] codeSent (resendToken: ${resendToken != null})',
          );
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
    } on FirebaseAuthException catch (e, stack) {
      _logAuthError('verifyPhoneNumber.threw', e, stack);
      if (mounted) {
        setState(() => _isLoading = false);
        _showError(
          'login.otpSendFailed'.tr(namedArgs: {'error': _describeAuthError(e)}),
        );
      }
    } catch (e, stack) {
      _logAuthError('verifyPhoneNumber.unexpected', e, stack);
      if (mounted) {
        setState(() => _isLoading = false);
        _showError(
          'login.otpSendFailed'.tr(namedArgs: {'error': _describeAuthError(e)}),
        );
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
    } catch (e, stack) {
      _logAuthError('verifyOtp.credential', e, stack);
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
        await GuestSession.exit();

        // --- الكود الجديد لتسجيل وقت الدخول لجلسة 24 ساعة ---
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'last_login_time',
          DateTime.now().toIso8601String(),
        );

        final Map<String, dynamic>? userDoc = await MeService.load();

        // B2B: حسابات العملاء القديمة تُمنع من الدخول (انظر AccessPolicy).
        // الحساب الجديد (بلا مستند) يكمل التسجيل كمغسلة تلقائياً.
        if (userDoc != null) {
          final data = userDoc;
          if (!AccessPolicy.canUseApp(data['role'] as String?)) {
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _otpSent = false;
              _otpController.clear();
            });
            // يبقى مسجّلاً حتى يختار: حذف الحساب يحتاج جلسة صالحة على السيرفر
            await _handleBlockedAccount();
            return;
          }
        }

        if (mounted) {
          setState(() => _isLoading = false);

          if (userDoc != null) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(settings: const RouteSettings(name: '/home'), builder: (context) => const HomeScreen()),
            );
          } else {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                settings: const RouteSettings(name: '/complete_profile'),
                builder: (context) => const CompleteProfileScreen(),
              ),
            );
          }
        }
      }
    } catch (e, stack) {
      _logAuthError('signInWithCredential', e, stack);
      if (mounted) {
        setState(() => _isLoading = false);

        // --- التعديل السحري لمنع الخطأ الوهمي للتعارض ---
        if (_auth.currentUser == null) {
          final bool wrongCode =
              e is FirebaseAuthException &&
              (e.code == 'invalid-verification-code' ||
                  e.code == 'session-expired');
          _showError(
            wrongCode
                ? 'login.otpInvalidOrExpired'.tr()
                : 'login.signInFailed'.tr(
                    namedArgs: {'error': _describeAuthError(e)},
                  ),
          );
        }
      }
    }
  }

  /// "بالمتابعة، أنت توافق على شروط الاستخدام وسياسة الخصوصية" — الرابطان
  /// يفتحان نفس الصفحات الموجودة في شاشة الحساب.
  Widget _buildLegalConsent() {
    final TextStyle baseStyle = TextStyle(
      color: textDim,
      fontSize: 11.5,
      height: 1.6,
    );

    InlineSpan link(String titleKey, String contentKey) => WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/static_info'),
            builder: (_) =>
                StaticInfoScreen(title: titleKey.tr(), contentKey: contentKey),
          ),
        ),
        child: Text(
          titleKey.tr(),
          style: baseStyle.copyWith(
            color: neonYellow,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: 'login.consentPrefix'.tr()),
          link('staticInfo.termsTitle', 'staticInfo.termsContent'),
          TextSpan(text: 'login.consentAnd'.tr()),
          link('staticInfo.privacyTitle', 'staticInfo.privacyContent'),
          TextSpan(text: 'login.consentSuffix'.tr()),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }

  /// نافذة منع حساب العميل (B2B). المستخدم ما زال مسجّلاً، والنافذة لا تُغلق
  /// إلا باختيار: تسجيل الخروج، أو حذف الحساب نهائياً (شرط أبل — كل صاحب
  /// حساب يجب أن يستطيع حذفه، حتى لو لم يعد يصل لشاشة الحساب).
  Future<void> _handleBlockedAccount() async {
    while (true) {
      if (!mounted) return;
      final _BlockedAccountChoice?
      choice = await showDialog<_BlockedAccountChoice>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: cardDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            icon: Icon(Icons.storefront_rounded, color: neonYellow, size: 40),
            content: Text(
              'login.businessOnlyMessage'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, height: 1.6),
            ),
            actionsAlignment: MainAxisAlignment.spaceBetween,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(
                  dialogContext,
                  _BlockedAccountChoice.deleteAccount,
                ),
                child: Text(
                  'login.businessOnlyDeleteButton'.tr(),
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, _BlockedAccountChoice.signOut),
                child: Text(
                  'login.businessOnlySignOutButton'.tr(),
                  style: TextStyle(
                    color: neonYellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;

      if (choice == _BlockedAccountChoice.deleteAccount) {
        final bool deleted = await runDeleteAccountFlow(
          context,
          deleteAccount: widget.deleteAccount,
        );
        if (!mounted) return;
        if (deleted) {
          // يستبدل رسالة فشل سابقة (إن وُجدت) بدل أن ينتظر خلفها في الطابور
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text('login.accountDeletedMessage'.tr())),
            );
          return;
        }
        // أُلغي التأكيد أو فشل الحذف: ما زال مسجّلاً — تعود نافذة المنع.
        continue;
      }

      await widget.signOutBlockedAccount();
      return;
    }
  }

  /// "تصفح كزائر" (شرط أبل 5.1.1(v)): الكتالوج والعروض والأكاديمية بلا
  /// حساب. الإجراءات المرتبطة بحساب تطلب الدخول لاحقاً (انظر guest_gate).
  Future<void> _browseAsGuest() async {
    // محفوظ على الجهاز: المرات القادمة تفتح الرئيسية مباشرة (انظر SplashScreen)
    await GuestSession.enter();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(settings: const RouteSettings(name: '/home'), builder: (context) => const HomeScreen()),
      (route) => false,
    );
  }

  Widget _buildGuestButton() {
    return TextButton.icon(
      onPressed: _browseAsGuest,
      icon: Icon(Icons.storefront_outlined, color: neonYellow, size: 20),
      label: Text(
        'login.browseAsGuest'.tr(),
        style: TextStyle(
          color: neonYellow,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: neonYellow.withValues(alpha: 0.35)),
        ),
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
                          const SizedBox(height: 16),
                          _buildLegalConsent(),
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
                  if (!_otpSent) ...[
                    const SizedBox(height: 20),
                    _buildGuestButton(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

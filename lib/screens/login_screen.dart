import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../club/club_theme.dart';
import '../club/club_widgets.dart';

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
      color: Club.muted,
      fontSize: 12,
      height: 1.7,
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
            color: Club.strong,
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
            backgroundColor: Club.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            icon: Icon(Icons.storefront_rounded, color: Club.strong, size: 40),
            content: Text(
              'login.businessOnlyMessage'.tr(),
              textAlign: TextAlign.center,
              style: TextStyle(color: Club.text, height: 1.6),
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
                  style: TextStyle(
                    color: Club.danger,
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
                    color: Club.strong,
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
    return TextButton(
      onPressed: _browseAsGuest,
      style: TextButton.styleFrom(
        foregroundColor: Club.muted,
        minimumSize: const Size.fromHeight(44),
        textStyle: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
      child: Text('login.browseAsGuest'.tr()),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Club.ink,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  InputDecoration _fieldDecoration({String? hint, Widget? prefix}) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: Club.faint),
    prefixIcon: prefix,
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    counterText: '',
    filled: true,
    fillColor: Club.surface,
    contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: Club.line, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: Club.strong, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: Club.danger, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: Club.danger, width: 2),
    ),
  );

  void _editPhone() => setState(() {
    _otpSent = false;
    _otpController.clear();
  });

  @override
  Widget build(BuildContext context) {
    Club.resolve(context);
    final inset = MediaQuery.paddingOf(context);
    return Theme(
      data: Club.theme(Theme.of(context)),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Club.overlay,
        child: Scaffold(
          backgroundColor: Club.header,
          body: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // الرأس الأسود: الشعار + العنوان
                Padding(
                  padding: EdgeInsets.fromLTRB(24, inset.top + 20, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (_otpSent)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 12),
                              child: ClubCircleButton(
                                icon: Icons.arrow_back_rounded,
                                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                                onTap: _isLoading ? null : _editPhone,
                              ),
                            ),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Club.lime,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.local_car_wash_rounded, color: Club.ink),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'LIFELINES CLUB',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.5,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Text(
                        _otpSent
                            ? 'login.enterOtpTitle'.tr()
                            : 'login.welcomeTitle'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _otpSent
                            ? 'login.otpSentSubtitle'.tr()
                            : 'login.welcomeSubtitle'.tr(),
                        style: const TextStyle(color: Club.onInkDim, fontSize: 14, height: 1.5),
                      ),
                    ],
                  ),
                ),
                // الورقة المنحنية: الإدخال
                Expanded(
                  child: ClubSheet(
                    padding: EdgeInsets.zero,
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(24, 44, 24, 20 + inset.bottom),
                      children: [
                        if (!_otpSent) ...[
                          Text(
                            'login.phoneLabel'.tr(),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Club.text,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              color: Club.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              letterSpacing: 1,
                            ),
                            decoration: _fieldDecoration(
                              hint: '5XXXXXXXX',
                              prefix: Padding(
                                padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
                                child: Text(
                                  '+966',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Club.text,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? 'login.phoneRequired'.tr()
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _buildLegalConsent(),
                          const SizedBox(height: 22),
                          ClubPrimaryButton(
                            label: 'login.sendOtpButton'.tr(),
                            loading: _isLoading,
                            onPressed: _sendOtp,
                          ),
                          const SizedBox(height: 8),
                          _buildGuestButton(),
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
                              fontWeight: FontWeight.w700,
                              color: Club.muted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.ltr,
                            maxLength: 6,
                            autofocus: true,
                            style: TextStyle(
                              color: Club.text,
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 14,
                            ),
                            decoration: _fieldDecoration(hint: '••••••'),
                          ),
                          const SizedBox(height: 24),
                          ClubPrimaryButton(
                            label: 'login.confirmButton'.tr(),
                            loading: _isLoading,
                            onPressed: _verifyOtp,
                          ),
                          const SizedBox(height: 8),
                          if (!_isLoading)
                            TextButton(
                              onPressed: _editPhone,
                              style: TextButton.styleFrom(foregroundColor: Club.muted),
                              child: Text(
                                'login.editPhoneButton'.tr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

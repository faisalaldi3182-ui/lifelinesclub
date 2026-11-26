import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../core/guest_session.dart';
import '../screens/login_screen.dart';

/// يعترض إجراءً مرتبطاً بحساب: يُرجع true للمستخدم المسجّل فيكمل الإجراء،
/// وللزائر يعرض نافذة "سجّل دخولك" ويُرجع false فيتوقف الإجراء.
///
/// الاستخدام: `if (!ensureSignedIn(context)) return;`
bool ensureSignedIn(
  BuildContext context, {
  String messageKey = 'guest.signInRequiredMessage',
}) {
  if (!GuestSession.isGuest) return true;
  showSignInRequiredDialog(context, messageKey: messageKey);
  return false;
}

Future<void> showSignInRequiredDialog(
  BuildContext context, {
  String messageKey = 'guest.signInRequiredMessage',
}) async {
  const Color cardDark = Color(0xFF1A1A24);
  const Color neonYellow = Color(0xFFD8FA00);
  const Color textDim = Color(0xFF8E8E93);

  final bool? signIn = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: cardDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      icon: const Icon(Icons.lock_person_rounded, color: neonYellow, size: 40),
      title: Text(
        'guest.signInRequiredTitle'.tr(),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      content: Text(
        messageKey.tr(),
        textAlign: TextAlign.center,
        style: const TextStyle(color: textDim, height: 1.6),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(
            'guest.notNowButton'.tr(),
            style: const TextStyle(color: textDim),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: neonYellow,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'guest.signInButton'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  if (signIn == true && context.mounted) openLoginFromGuest(context);
}

/// يفتح شاشة الدخول بدل كل ما في المكدس — بعد الدخول تفتح LoginScreen
/// الرئيسية كمستخدم مسجّل. وضع الزائر المحفوظ لا يُلغى هنا بل عند نجاح الدخول
/// فقط: من يتراجع ويغلق التطبيق يعود في المرة القادمة زائراً كما كان.
void openLoginFromGuest(BuildContext context) {
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute(settings: const RouteSettings(name: '/login'), builder: (_) => const LoginScreen()),
    (route) => false,
  );
}

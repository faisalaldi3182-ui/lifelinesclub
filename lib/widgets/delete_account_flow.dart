import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// مسار حذف الحساب المشترك (شرط أبل 5.1.1(v)) — من شاشة الحساب ومن نافذة
/// منع حسابات العملاء في شاشة الدخول:
/// تأكيد تحذيري ← مؤشر انتظار لا يُغلق ← [deleteAccount].
///
/// يعيد `true` إذا تم الحذف. عند الفشل يعرض رسالة ويعيد `false`، ويبقى
/// المستخدم مسجّلاً ليعيد المحاولة.
Future<bool> runDeleteAccountFlow(
  BuildContext context, {
  required Future<void> Function() deleteAccount,
}) async {
  const Color cardDark = Color(0xFF1A1A24);
  const Color textDim = Color(0xFF8E8E93);
  const Color neonYellow = Color(0xFFD8FA00);

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: cardDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.3)),
      ),
      icon: const Icon(
        Icons.warning_amber_rounded,
        color: Colors.redAccent,
        size: 40,
      ),
      title: Text(
        'profile.deleteAccountTitle'.tr(),
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      content: Text(
        'profile.deleteAccountWarning'.tr(),
        style: const TextStyle(color: textDim, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(
            'profile.deleteAccountCancel'.tr(),
            style: const TextStyle(color: textDim),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'profile.deleteAccountConfirm'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  final NavigatorState rootNavigator = Navigator.of(
    context,
    rootNavigator: true,
  );
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);

  // مؤشر انتظار لا يمكن إغلاقه حتى ينتهي الحذف
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator(color: neonYellow)),
    ),
  );

  try {
    await deleteAccount();
    rootNavigator.pop();
    return true;
  } catch (e) {
    debugPrint('❌ Account deletion failed: $e');
    rootNavigator.pop();
    messenger?.showSnackBar(
      SnackBar(content: Text('profile.deleteAccountFailed'.tr())),
    );
    return false;
  }
}

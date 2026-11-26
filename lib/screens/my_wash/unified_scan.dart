import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/coupon_utils.dart';
import '../../models/wash_card.dart';
import '../wallet_screen.dart' show QRScannerScreen, WalletScreen;
import 'scan_card_screen.dart';

/// وين يروح الكود اللي اتمسح؟
enum ScanTarget { washCard, discountCoupon }

/// الـ QR بتاع كارت الغسيل دايماً بيبدأ بـ [washCardQrPrefix]، فده كارت
/// أكيد. غير كده: لو فيه كوبون خصم بالكود ده فهو كوبون، وإلا نجرّبه ككود
/// كارت قصير (الموظف بيكتبه أو QR قديم).
Future<ScanTarget> resolveScanTarget(String raw) async {
  final code = raw.trim();
  if (code.startsWith(washCardQrPrefix)) return ScanTarget.washCard;
  final coupon = sanitizeCouponCode(code);
  if (coupon.isEmpty) return ScanTarget.washCard;
  try {
    final json = await Api.get('/v1/wash/discount-coupons/${Uri.encodeComponent(coupon)}');
    if (json['exists'] == true) return ScanTarget.discountCoupon;
  } catch (_) {
    // مش قادر يتأكد (نت/صلاحية) — نكمّل كارت، والبحث بيرد برسالة واضحة
  }
  return ScanTarget.washCard;
}

/// شاشة مسح واحدة للمغسلة: كارت غسيل العميل ← شاشة الكارت والخصم، وكوبون
/// الخصم ← إضافته لرصيد المحفظة. المغسلة تمسح وبس، والتطبيق يوديها صح.
Future<void> openUnifiedScan(BuildContext context) async {
  final navigator = Navigator.of(context);
  final code = await navigator.push<String>(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/qr_scanner'),
      builder: (_) => QRScannerScreen(title: 'unifiedScan.title'.tr()),
    ),
  );
  if (code == null || code.trim().isEmpty) return;
  final target = await resolveScanTarget(code);
  switch (target) {
    case ScanTarget.washCard:
      await navigator.push(
        MaterialPageRoute(settings: const RouteSettings(name: '/scan_card'), builder: (_) => ScanCardScreen(initialCode: code)),
      );
    case ScanTarget.discountCoupon:
      await navigator.push(
        MaterialPageRoute(
          settings: const RouteSettings(name: '/wallet'),
          builder: (_) => WalletScreen(initialCouponCode: code),
        ),
      );
  }
}

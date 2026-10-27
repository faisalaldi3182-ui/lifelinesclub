import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/coupon_utils.dart';
import '../../models/wash_card.dart';
import '../wallet_screen.dart' show QRScannerScreen, WalletScreen;
import 'scan_card_screen.dart';

/// وين يروح الكود اللي اتمسح؟
enum ScanTarget { washCard, discountCoupon }

/// الـ QR بتاع كارت الغسيل دايماً بيبدأ بـ [washCardQrPrefix]، فده كارت
/// أكيد. غير كده: لو فيه كوبون خصم بالكود ده فهو كوبون، وإلا نجرّبه ككود
/// كارت قصير (الموظف بيكتبه أو QR قديم).
Future<ScanTarget> resolveScanTarget(
  String raw, {
  FirebaseFirestore? firestore,
}) async {
  final code = raw.trim();
  if (code.startsWith(washCardQrPrefix)) return ScanTarget.washCard;
  final coupon = sanitizeCouponCode(code);
  if (coupon.isEmpty) return ScanTarget.washCard;
  try {
    final doc = await (firestore ?? FirebaseFirestore.instance)
        .collection('single_use_coupons')
        .doc(coupon)
        .get();
    if (doc.exists) return ScanTarget.discountCoupon;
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
      builder: (_) => QRScannerScreen(title: 'unifiedScan.title'.tr()),
    ),
  );
  if (code == null || code.trim().isEmpty) return;
  final target = await resolveScanTarget(code);
  switch (target) {
    case ScanTarget.washCard:
      await navigator.push(
        MaterialPageRoute(builder: (_) => ScanCardScreen(initialCode: code)),
      );
    case ScanTarget.discountCoupon:
      await navigator.push(
        MaterialPageRoute(
          builder: (_) => WalletScreen(initialCouponCode: code),
        ),
      );
  }
}

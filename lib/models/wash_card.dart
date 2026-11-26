import 'package:lifeliensclub/core/api/api_doc.dart';

import 'car_wash_models.dart';
import 'service_category.dart';

/// حالة الكارت الفعلية (الانتهاء بيتحسب من التاريخ، نفس منطق السيرفر).
enum WashCardStatus { active, usedUp, expired, cancelled }

/// بادئة محتوى الـ QR — نفس `QR_PREFIX` في functions/wash_cards.js.
const String washCardQrPrefix = 'LLWC:';

/// كارت غسيل عند العميل — `wash_cards/{id}`. بيتعمل على السيرفر بس (منح
/// الأدمن الآن، والشراء لاحقاً)، والخصم بيتم على السيرفر بس.
class WashCard {
  const WashCard({
    required this.id,
    required this.washId,
    required this.washName,
    required this.washLogoUrl,
    required this.packageNameAr,
    required this.packageNameEn,
    required this.size,
    required this.plate,
    required this.washesTotal,
    required this.washesRemaining,
    required this.branchScope,
    required this.branchName,
    required this.purchasedAt,
    required this.expiresAt,
    required this.rawStatus,
    required this.qrToken,
    required this.shortCode,
    this.isTest = false,
    this.source = 'purchase',
    this.isPlatform = false,
    this.maxPerWash = 0,
    this.customerName = '',
    this.customerPhone = '',
    this.price = 0,
    this.itemKind = ItemKind.package,
    this.serviceCategory = 'wash',
    this.quantity = 1,
    this.imageUrl,
  });

  /// باقة (كارت بعدد مرات) أو قسيمة (منتج / عرض — مرة واحدة).
  final ItemKind itemKind;
  final String serviceCategory;
  final int quantity;
  final String? imageUrl;

  bool get isVoucher => itemKind != ItemKind.package;

  final String id;
  final String washId;
  final String washName;
  final String washLogoUrl;
  final String packageNameAr;
  final String packageNameEn;
  final VehicleSize? size;
  final String? plate;
  final int washesTotal;
  final int washesRemaining;
  final BranchScope branchScope;
  final String? branchName;
  final DateTime? purchasedAt;
  final DateTime? expiresAt;
  final String rawStatus;
  final String qrToken;
  final String shortCode;

  /// من البوابة التجريبية — مش مدفوع فعلاً.
  final bool isTest;

  /// purchase | admin_grant | coupon
  final String source;

  /// كارت "لايف لاينز" من كوبون حملة — يشتغل في أي مغسلة في التطبيق.
  final bool isPlatform;

  /// أقصى عدد غسلات في نفس المغسلة (كروت لايف لاينز) — 0 = من غير حد.
  final int maxPerWash;

  /// صاحب الكارت — بيظهر للمغسلة في "عملائي".
  final String customerName;
  final String customerPhone;

  /// المبلغ اللي اتدفع في الباقة (0 لكروت الهدايا والكوبونات).
  final double price;

  String packageName(String languageCode) =>
      languageCode == 'en' && packageNameEn.trim().isNotEmpty
      ? packageNameEn
      : packageNameAr;

  /// محتوى الـ QR اللي المغسلة بتمسحه.
  String get qrData => '$washCardQrPrefix$qrToken';

  /// "K7QM-3XPA" — أسهل في القراية والكتابة بالإيد.
  String get displayCode => shortCode.length == 8
      ? '${shortCode.substring(0, 4)}-${shortCode.substring(4)}'
      : shortCode;

  WashCardStatus statusAt(DateTime now) {
    if (rawStatus == 'cancelled') return WashCardStatus.cancelled;
    if (washesRemaining <= 0) return WashCardStatus.usedUp;
    final expires = expiresAt;
    if (expires != null && !expires.isAfter(now)) return WashCardStatus.expired;
    return WashCardStatus.active;
  }

  factory WashCard.fromFirestore(ApiDoc doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    DateTime? date(Object? v) => apiDate(v);
    int count(Object? v) => v is num ? v.toInt() : 0;
    return WashCard(
      id: doc.id,
      washId: (d['wash_id'] ?? '').toString(),
      washName: (d['wash_name'] ?? '').toString(),
      washLogoUrl: (d['wash_logo_url'] ?? '').toString(),
      packageNameAr: (d['package_name_ar'] ?? '').toString(),
      packageNameEn: (d['package_name_en'] ?? '').toString(),
      size: VehicleSizeX.fromKey(d['size']),
      plate: d['plate']?.toString(),
      washesTotal: count(d['washes_total']),
      washesRemaining: count(d['washes_remaining']),
      branchScope: d['branch_scope'] == 'single'
          ? BranchScope.single
          : BranchScope.all,
      branchName: d['branch_name']?.toString(),
      purchasedAt: date(d['purchased_at']),
      expiresAt: date(d['expires_at']),
      rawStatus: (d['status'] ?? 'active').toString(),
      qrToken: (d['qr_token'] ?? '').toString(),
      shortCode: (d['short_code'] ?? '').toString(),
      isTest: d['is_test'] == true,
      source: (d['source'] ?? 'purchase').toString(),
      isPlatform: d['scope'] == 'platform',
      maxPerWash: count(d['max_per_wash']),
      customerName: (d['customer_name'] ?? '').toString(),
      customerPhone: (d['customer_phone'] ?? '').toString(),
      price: d['price'] is num ? (d['price'] as num).toDouble() : 0,
      itemKind: parseItemKind(d['item_kind']),
      serviceCategory: (d['service_category'] ?? 'wash').toString(),
      quantity: d['quantity'] is num ? (d['quantity'] as num).toInt() : 1,
      imageUrl: d['image_url']?.toString(),
    );
  }
}

/// غسلة اتسجّلت على كارت.
class WashRedemption {
  const WashRedemption({
    required this.at,
    required this.branchName,
    required this.remainingAfter,
    this.simulated = false,
    this.washName = '',
    this.cardId = '',
    this.isCoupon = false,
    this.washValue = 0,
    this.couponCode,
    this.isTest = false,
  });

  final DateTime? at;
  final String branchName;

  /// المغسلة اللي غسلت (بيتسجّل لكروت لايف لاينز اللي بتشتغل في كل المغاسل).
  final String washName;

  /// الكارت اللي اتخصم منه (مستند الأب).
  final String cardId;

  /// غسلة من كارت عرض لايف لاينز — المغسلة اتضاف لها [washValue] في محفظتها.
  final bool isCoupon;
  final double washValue;
  final String? couponCode;
  final bool isTest;
  final int remainingAfter;

  /// اتسجّلت بزرار "محاكاة غسلة" على كارت تجريبي.
  final bool simulated;

  factory WashRedemption.fromFirestore(
    ApiDoc doc,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    final at = d['at'];
    return WashRedemption(
      at: apiDate(at),
      branchName: (d['branch_name'] ?? '').toString(),
      remainingAfter: d['remaining_after'] is num
          ? (d['remaining_after'] as num).toInt()
          : 0,
      simulated: d['simulated'] == true,
      washName: (d['wash_name'] ?? '').toString(),
      cardId: '${doc.data()?['card_id'] ?? ''}',
      isCoupon: d['source'] == 'coupon',
      washValue: d['wash_value'] is num
          ? (d['wash_value'] as num).toDouble()
          : 0,
      couponCode: d['coupon_code']?.toString(),
      isTest: d['is_test'] == true,
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore string values for `offer_type`.
class OfferType {
  static const String flashSale = 'flash_sale';
  static const String promoCode = 'promo_code';
  static const String bundle = 'bundle';
}

/// A marketing offer/promotion shown on the client's offers screen —
/// bilingual (Arabic + English), same `_ar`/`_en` field pattern as
/// [BannerModel]. Arabic is the guaranteed/primary language; English
/// simply falls back to Arabic wherever it's blank.
///
/// [offerType] decides which card widget renders it
/// (`_buildFlashSaleCard` / `_buildPromoCodeCard` /
/// `_buildDiscountedProductCard`) and which of the type-specific fields
/// ([promoCode], [oldPrice]/[newPrice]) are meaningful.
class OfferModel {
  const OfferModel({
    required this.id,
    required this.offerType,
    required this.titleAr,
    required this.titleEn,
    required this.descAr,
    required this.descEn,
    required this.imageUrl,
    required this.endDate,
    required this.promoCode,
    required this.discountAmount,
    required this.oldPrice,
    required this.newPrice,
    required this.targetAudience,
  });

  final String id;
  final String offerType;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;
  final String? imageUrl;
  final DateTime endDate;
  final String? promoCode;
  final String? discountAmount;
  final String? oldPrice;
  final String? newPrice;
  final String targetAudience;

  bool get isExpired => endDate.isBefore(DateTime.now());

  factory OfferModel.fromFirestore(QueryDocumentSnapshot<Object?> doc) {
    final data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};

    String? stringOrNull(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    DateTime? dateTimeOrNull(Object? value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    return OfferModel(
      id: doc.id,
      offerType: stringOrNull(data['offer_type']) ?? OfferType.flashSale,
      titleAr: (data['title_ar'] ?? '').toString(),
      titleEn: (data['title_en'] ?? '').toString(),
      descAr: (data['desc_ar'] ?? '').toString(),
      descEn: (data['desc_en'] ?? '').toString(),
      imageUrl: stringOrNull(data['image_url']),
      // Falls back to legacy field names so offers created before this
      // restructuring still render instead of disappearing.
      endDate:
          dateTimeOrNull(data['end_date']) ??
          dateTimeOrNull(data['expiry_date']) ??
          dateTimeOrNull(data['valid_until']) ??
          DateTime.now().add(const Duration(hours: 12)),
      promoCode: stringOrNull(data['promo_code']),
      discountAmount: stringOrNull(data['discount_amount']),
      oldPrice: stringOrNull(data['old_price']),
      newPrice: stringOrNull(data['new_price']),
      targetAudience: stringOrNull(data['target_audience']) ?? 'all',
    );
  }

  String title(String languageCode) =>
      _pick(languageCode, ar: titleAr, en: titleEn);

  String desc(String languageCode) =>
      _pick(languageCode, ar: descAr, en: descEn);

  static String _pick(
    String languageCode, {
    required String ar,
    required String en,
  }) {
    if (languageCode == 'en' && en.trim().isNotEmpty) return en;
    return ar;
  }
}

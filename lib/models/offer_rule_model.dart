import 'package:cloud_firestore/cloud_firestore.dart';

/// A "Buy X, Get Y" wholesale incentive rule (Smart Offers / B2B) — e.g.
/// "buy 10 car shampoo, get 1 tire polish free". Drives two things on
/// the client app: the neon badge on a matching product card, and the
/// cart's gift-calculation engine.
class OfferRuleModel {
  const OfferRuleModel({
    required this.id,
    required this.targetProductId,
    required this.requiredQuantity,
    required this.rewardProductId,
    required this.rewardQuantity,
    required this.titleAr,
    required this.titleEn,
  });

  final String id;
  final String targetProductId;
  final int requiredQuantity;
  final String rewardProductId;
  final int rewardQuantity;
  final String titleAr;
  final String titleEn;

  factory OfferRuleModel.fromFirestore(QueryDocumentSnapshot<Object?> doc) {
    final data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};

    int asInt(Object? value, {int fallback = 1}) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? fallback;
      return fallback;
    }

    return OfferRuleModel(
      id: doc.id,
      targetProductId: (data['target_product_id'] ?? '').toString(),
      requiredQuantity: asInt(data['required_quantity']),
      rewardProductId: (data['reward_product_id'] ?? '').toString(),
      rewardQuantity: asInt(data['reward_quantity']),
      titleAr: (data['title_ar'] ?? '').toString(),
      titleEn: (data['title_en'] ?? '').toString(),
    );
  }

  String title(String languageCode) {
    if (languageCode == 'en' && titleEn.trim().isNotEmpty) return titleEn;
    return titleAr;
  }

  /// How many complete "bundles" of [requiredQuantity] are present in
  /// [cartQty] — i.e. how many times the reward has been earned.
  int timesEarned(int cartQty) => cartQty ~/ requiredQuantity;

  /// Total free reward units earned for a given quantity of the target
  /// product already in the cart.
  int rewardEarnedFor(int cartQty) => timesEarned(cartQty) * rewardQuantity;
}

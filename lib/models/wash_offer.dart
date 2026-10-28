import 'package:cloud_firestore/cloud_firestore.dart';

/// عرض من مغسلة لعملائها (`wash_offers/{id}`) — بيتعمل من السيرفر بس
/// (`sendWashOffer`)، والخصم بيتطبّق برضه في السيرفر وقت الشراء.
class WashOffer {
  const WashOffer({
    required this.id,
    required this.washId,
    required this.washName,
    required this.washLogoUrl,
    required this.title,
    required this.body,
    required this.type,
    required this.discountKind,
    required this.discountValue,
    required this.packageId,
    required this.packageName,
    required this.segment,
    required this.recipientsCount,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String washId;
  final String washName;
  final String washLogoUrl;
  final String title;
  final String body;

  /// announcement | discount
  final String type;

  /// percent | amount (للخصم بس)
  final String? discountKind;
  final double? discountValue;

  /// الباقة اللي عليها الخصم — `null` = كل باقات المغسلة.
  final String? packageId;
  final String? packageName;
  final String segment;
  final int recipientsCount;

  /// sent | stopped
  final String status;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  bool get isDiscount => type == 'discount';
  bool get isStopped => status == 'stopped';
  bool get isExpired =>
      expiresAt != null && !expiresAt!.isAfter(DateTime.now());
  bool get isLive => !isStopped && !isExpired;

  bool appliesTo(String packageId) =>
      isDiscount && (this.packageId == null || this.packageId == packageId);

  /// نفس حساب السيرفر (`applyDiscount`): لأقرب هللة، وما ينزلش تحت 1 ر.س.
  double discountedPrice(double price) {
    final base = (price * 100).round();
    if (!isDiscount || base <= 0) return price;
    var cut = discountKind == 'percent'
        ? (base * (discountValue ?? 0) / 100).round()
        : ((discountValue ?? 0) * 100).round();
    cut = cut.clamp(0, base - 100 < 0 ? 0 : base - 100);
    return (base - cut) / 100;
  }

  factory WashOffer.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    DateTime? date(Object? v) => v is Timestamp ? v.toDate() : null;
    return WashOffer(
      id: doc.id,
      washId: d['wash_id'] as String? ?? '',
      washName: d['wash_name'] as String? ?? '',
      washLogoUrl: d['wash_logo_url'] as String? ?? '',
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      type: d['type'] as String? ?? 'announcement',
      discountKind: d['discount_kind'] as String?,
      discountValue: (d['discount_value'] as num?)?.toDouble(),
      packageId: d['package_id'] as String?,
      packageName: d['package_name_ar'] as String?,
      segment: d['segment'] as String? ?? 'all',
      recipientsCount: (d['recipients_count'] as num?)?.toInt() ?? 0,
      status: d['status'] as String? ?? 'sent',
      createdAt: date(d['created_at']),
      expiresAt: date(d['expires_at']),
    );
  }
}

/// حصة المغسلة من الإدارة: N عرض كل أسبوع/شهر.
class OfferQuota {
  const OfferQuota({
    required this.enabled,
    required this.limit,
    required this.period,
    required this.used,
    required this.left,
  });

  final bool enabled;
  final int limit;

  /// week | month
  final String period;
  final int used;
  final int left;

  factory OfferQuota.fromMap(Map<String, dynamic> m) => OfferQuota(
    enabled: m['enabled'] == true,
    limit: (m['limit'] as num?)?.toInt() ?? 0,
    period: m['period'] == 'month' ? 'month' : 'week',
    used: (m['used'] as num?)?.toInt() ?? 0,
    left: (m['left'] as num?)?.toInt() ?? 0,
  );
}

/// عميل من عملاء المغسلة (للاختيار اليدوي).
class OfferCustomer {
  const OfferCustomer({
    required this.id,
    required this.name,
    required this.active,
    required this.remaining,
  });

  final String id;
  final String name;
  final bool active;
  final int? remaining;
}

/// بيانات شاشة "عرض جديد" من السيرفر.
class OfferSetup {
  const OfferSetup({
    required this.quota,
    required this.counts,
    required this.customers,
  });

  final OfferQuota quota;

  /// عدد العملاء في كل شريحة: all, active, low, ended, inactive
  final Map<String, int> counts;
  final List<OfferCustomer> customers;
}

/// إحصائيات العرض عند المغسلة.
class OfferStats {
  const OfferStats({required this.opens, required this.purchases});
  final int opens;
  final int purchases;
}

import 'package:cloud_firestore/cloud_firestore.dart';

/// عرض من مغسلة لعملائها (`wash_offers/{id}`) — بيتعمل من السيرفر بس
/// (`sendWashOffer` أو الحملات التلقائية)، والخصم أو الغسلات الهدية
/// بتتطبّق برضه في السيرفر وقت الشراء.
class WashOffer {
  const WashOffer({
    required this.id,
    required this.washId,
    required this.washName,
    required this.washLogoUrl,
    required this.source,
    required this.title,
    required this.body,
    required this.type,
    required this.template,
    required this.imageUrl,
    required this.discountKind,
    required this.discountValue,
    required this.bonusWashes,
    required this.maxDiscountPercent,
    required this.packageId,
    required this.packageName,
    required this.size,
    required this.maxUses,
    required this.segment,
    required this.validityDays,
    required this.status,
    required this.audienceCount,
    required this.recipientsCount,
    required this.skippedCount,
    required this.opensCount,
    required this.usesCount,
    required this.revenue,
    required this.discountTotal,
    required this.bonusTotal,
    required this.createdAt,
    required this.sendAt,
    required this.expiresAt,
  });

  final String id;
  final String washId;
  final String washName;
  final String washLogoUrl;

  /// manual | auto_renewal | auto_winback | auto_inactive
  final String source;
  final String title;
  final String body;

  /// bonus | discount | announcement
  final String type;

  /// شكل الكارت: renewal | weekend | winback | limited | size | announcement
  final String template;
  final String? imageUrl;
  final String? discountKind;
  final double? discountValue;
  final int? bonusWashes;
  final int? maxDiscountPercent;

  /// الباقة المشمولة — `null` = كل باقات المغسلة.
  final String? packageId;
  final String? packageName;

  /// حجم السيارة المشمول — `null` = كل الأحجام.
  final String? size;

  /// عدد الأماكن — `null` = غير محدود.
  final int? maxUses;
  final String segment;
  final int validityDays;

  /// scheduled | sending | sent | empty | stopped
  final String status;
  final int audienceCount;
  final int recipientsCount;
  final int skippedCount;
  final int opensCount;
  final int usesCount;
  final double revenue;
  final double discountTotal;
  final int bonusTotal;
  final DateTime? createdAt;
  final DateTime? sendAt;
  final DateTime? expiresAt;

  bool get isBonus => type == 'bonus';
  bool get isDiscount => type == 'discount';
  bool get hasBenefit => isBonus || isDiscount;
  bool get isAuto => source.startsWith('auto_');
  bool get isScheduled => status == 'scheduled' || status == 'sending';
  bool get isStopped => status == 'stopped';
  bool get isExpired =>
      expiresAt != null && !expiresAt!.isAfter(DateTime.now());
  bool get soldOut => maxUses != null && usesCount >= maxUses!;
  bool get isLive => status == 'sent' && !isExpired && !soldOut;

  int? get seatsLeft => maxUses == null ? null : (maxUses! - usesCount);

  bool appliesTo(String packageId, {String? size}) =>
      hasBenefit &&
      (this.packageId == null || this.packageId == packageId) &&
      (this.size == null || size == null || this.size == size);

  /// نفس حساب السيرفر (`applyOffer`): لأقرب هللة، بحد أقصى نسبة الإدارة،
  /// وما ينزلش تحت 1 ر.س.
  double discountedPrice(double price) {
    final base = (price * 100).round();
    if (!isDiscount || base <= 0) return price;
    var cut = discountKind == 'percent'
        ? (base * (discountValue ?? 0) / 100).round()
        : ((discountValue ?? 0) * 100).round();
    final maxPct = maxDiscountPercent;
    if (maxPct != null && maxPct > 0) {
      final cap = (base * maxPct / 100).round();
      if (cut > cap) cut = cap;
    }
    final maxCut = base - 100 < 0 ? 0 : base - 100;
    if (cut > maxCut) cut = maxCut;
    if (cut < 0) cut = 0;
    return (base - cut) / 100;
  }

  factory WashOffer.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    DateTime? date(Object? v) => v is Timestamp ? v.toDate() : null;
    int? intOrNull(Object? v) => (v as num?)?.toInt();
    return WashOffer(
      id: doc.id,
      washId: d['wash_id'] as String? ?? '',
      washName: d['wash_name'] as String? ?? '',
      washLogoUrl: d['wash_logo_url'] as String? ?? '',
      source: d['source'] as String? ?? 'manual',
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      type: d['type'] as String? ?? 'announcement',
      template: d['template'] as String? ?? 'announcement',
      imageUrl: d['image_url'] as String?,
      discountKind: d['discount_kind'] as String?,
      discountValue: (d['discount_value'] as num?)?.toDouble(),
      bonusWashes: intOrNull(d['bonus_washes']),
      maxDiscountPercent: intOrNull(d['max_discount_percent']),
      packageId: d['package_id'] as String?,
      packageName: d['package_name_ar'] as String?,
      size: d['size'] as String?,
      maxUses: intOrNull(d['max_uses']),
      segment: d['segment'] as String? ?? 'all',
      validityDays: intOrNull(d['validity_days']) ?? 7,
      status: d['status'] as String? ?? 'sent',
      audienceCount: intOrNull(d['audience_count']) ?? 0,
      recipientsCount: intOrNull(d['recipients_count']) ?? 0,
      skippedCount: intOrNull(d['skipped_count']) ?? 0,
      opensCount: intOrNull(d['opens_count']) ?? 0,
      usesCount: intOrNull(d['uses_count']) ?? 0,
      revenue: (d['revenue'] as num?)?.toDouble() ?? 0,
      discountTotal: (d['discount_total'] as num?)?.toDouble() ?? 0,
      bonusTotal: intOrNull(d['bonus_total']) ?? 0,
      createdAt: date(d['created_at']),
      sendAt: date(d['send_at']),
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

/// صلاحيات المغسلة اللي حددتها الإدارة.
class OfferPermissions {
  const OfferPermissions({
    required this.maxDiscountPercent,
    required this.automationsAllowed,
    required this.customImageAllowed,
  });

  final int maxDiscountPercent;
  final bool automationsAllowed;
  final bool customImageAllowed;

  factory OfferPermissions.fromMap(Map<String, dynamic> m) => OfferPermissions(
    maxDiscountPercent: (m['maxDiscountPercent'] as num?)?.toInt() ?? 30,
    automationsAllowed: m['automationsAllowed'] == true,
    customImageAllowed: m['customImageAllowed'] == true,
  );
}

/// حملة تلقائية (تذكير التجديد / وحشتنا / غياب طويل).
class OfferAutomation {
  const OfferAutomation({
    required this.enabled,
    required this.type,
    required this.bonusWashes,
    required this.discountKind,
    required this.discountValue,
    required this.validityDays,
  });

  final bool enabled;

  /// bonus | discount
  final String type;
  final int bonusWashes;
  final String discountKind;
  final double discountValue;
  final int validityDays;

  static const kinds = ['renewal', 'winback', 'inactive'];

  static OfferAutomation defaults(String kind) => OfferAutomation(
    enabled: false,
    type: kind == 'renewal' ? 'bonus' : 'discount',
    bonusWashes: 2,
    discountKind: 'percent',
    discountValue: 15,
    validityDays: 7,
  );

  factory OfferAutomation.fromMap(String kind, Map<String, dynamic>? m) {
    if (m == null) return defaults(kind);
    final d = defaults(kind);
    return OfferAutomation(
      enabled: m['enabled'] == true,
      type: m['type'] == 'discount' ? 'discount' : 'bonus',
      bonusWashes: (m['bonus_washes'] as num?)?.toInt() ?? d.bonusWashes,
      discountKind: m['discount_kind'] == 'amount' ? 'amount' : 'percent',
      discountValue:
          (m['discount_value'] as num?)?.toDouble() ?? d.discountValue,
      validityDays: (m['validity_days'] as num?)?.toInt() ?? d.validityDays,
    );
  }

  OfferAutomation copyWith({
    bool? enabled,
    String? type,
    int? bonusWashes,
    String? discountKind,
    double? discountValue,
    int? validityDays,
  }) => OfferAutomation(
    enabled: enabled ?? this.enabled,
    type: type ?? this.type,
    bonusWashes: bonusWashes ?? this.bonusWashes,
    discountKind: discountKind ?? this.discountKind,
    discountValue: discountValue ?? this.discountValue,
    validityDays: validityDays ?? this.validityDays,
  );

  Map<String, dynamic> toCallable() => {
    'enabled': enabled,
    'type': type,
    'bonusWashes': bonusWashes,
    'discountKind': discountKind,
    'discountValue': discountValue,
    'validityDays': validityDays,
  };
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
    required this.permissions,
    required this.automations,
    required this.counts,
    required this.customers,
  });

  final OfferQuota quota;
  final OfferPermissions permissions;
  final Map<String, OfferAutomation> automations;

  /// عدد العملاء في كل شريحة: all, active, low, ended, inactive
  final Map<String, int> counts;
  final List<OfferCustomer> customers;
}

/// الموديول ظاهر للمستخدم ده؟ (الإدارة: مقفول / للتجربة / للكل)
class OffersAccess {
  const OffersAccess({required this.customer, required this.wash});
  final bool customer;
  final bool wash;

  static const none = OffersAccess(customer: false, wash: false);
}

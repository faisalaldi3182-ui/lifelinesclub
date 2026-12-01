import 'package:lifeliensclub/core/api/api_doc.dart';

import 'service_category.dart';

export 'service_category.dart' show ItemKind;

/// بيانات مغاسل العملاء (B2C): بروفايل المغسلة العام، فروعها، وباقاتها.
///
/// البروفايل العام منفصل عن `users/{uid}` (فيه محفظة ونقاط ومستندات خاصة):
///   car_washes/{ownerUid}                    ← البروفايل (يظهر للعملاء بعد اعتماد الأدمن)
///   car_washes/{ownerUid}/branches/{id}      ← الفروع، كل فرع بموقعه
///   car_washes/{ownerUid}/packages/{id}      ← الباقات (عدد غسلات + صلاحية + سعر لكل حجم)
///
/// الفروع والباقات تحمل `wash_approved` (تحدّثه Cloud Function عند اعتماد/إيقاف
/// المغسلة) حتى يقدر العميل يجيب كل الفروع/الباقات المعتمدة بـ collectionGroup.

/// حالة المغسلة عند الأدمن.
enum WashStatus { pending, approved, suspended }

WashStatus parseWashStatus(Object? value) => switch (value) {
  'approved' => WashStatus.approved,
  'suspended' => WashStatus.suspended,
  _ => WashStatus.pending,
};

/// أحجام السيارات الثابتة — الباقة تحدد سعراً لما تقدمه منها.
/// [any] = سعر موحد: الباقة (والكارت) تنفع لأي حجم.
enum VehicleSize { small, sedan, suv, large, any }

extension VehicleSizeX on VehicleSize {
  /// الأحجام الحقيقية للسيارة (من غير "كل الأحجام").
  static const List<VehicleSize> carSizes = [
    VehicleSize.small,
    VehicleSize.sedan,
    VehicleSize.suv,
    VehicleSize.large,
  ];

  String get key => name;

  /// كارت بالحجم ده ينفع لسيارة بالحجم [car]؟ (نفس الحجم أو أصغر، أو موحد)
  bool fits(VehicleSize car) =>
      this == VehicleSize.any ||
      carSizes.indexOf(car) <= carSizes.indexOf(this);

  /// مفتاح الترجمة: `carWash.size.small` ...
  String get labelKey => 'carWash.size.$name';

  static VehicleSize? fromKey(Object? key) {
    for (final size in VehicleSize.values) {
      if (size.name == key) return size;
    }
    return null;
  }
}

enum ValidityUnit { days, months }

enum BranchScope {
  /// الكارت يشتغل في كل فروع المغسلة.
  all,

  /// الكارت مربوط بفرع واحد يختاره العميل وقت الشراء.
  single,
}

enum PackageCategory { exterior, interior, full, polish, other }

PackageCategory parsePackageCategory(Object? value) {
  for (final c in PackageCategory.values) {
    if (c.name == value) return c;
  }
  return PackageCategory.other;
}

String _str(Object? v) => (v ?? '').toString();

double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse(_str(v));

class CarWashProfile {
  const CarWashProfile({
    required this.id,
    required this.name,
    required this.description,
    required this.phone,
    required this.logoUrl,
    required this.coverUrl,
    required this.status,
    required this.isOpen,
    this.serviceCategories = const ['wash'],
    this.requestedCategories = const [],
    this.ratingAvg,
    this.ratingCount = 0,
    this.bookingEnabled = false,
  });

  /// المركز فاتح الحجز من التطبيق.
  final bool bookingEnabled;

  /// متوسط تقييم العملاء (`null` لو ما فيه تقييمات).
  final double? ratingAvg;
  final int ratingCount;

  /// الفئات المعتمدة من الإدارة (اللي المركز يقدر يبيع فيها).
  final List<String> serviceCategories;

  /// الفئات اللي المركز طلبها من التطبيق (لسه بانتظار الإدارة).
  final List<String> requestedCategories;

  /// = uid صاحب المغسلة
  final String id;
  final String name;
  final String description;
  final String phone;
  final String logoUrl;
  final String coverUrl;
  final WashStatus status;

  /// مفتاح "مفتوح الآن / مقفول مؤقتاً" يتحكم فيه صاحب المغسلة.
  final bool isOpen;

  factory CarWashProfile.fromFirestore(
    ApiDoc doc,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    return CarWashProfile(
      id: doc.id,
      name: _str(d['name']),
      description: _str(d['description']),
      phone: _str(d['phone']),
      logoUrl: _str(d['logo_url']),
      coverUrl: _str(d['cover_url']),
      status: parseWashStatus(d['status']),
      isOpen: d['is_open'] != false,
      serviceCategories: _strings(d['service_categories'], const ['wash']),
      requestedCategories: _strings(d['requested_categories'], const []),
      ratingAvg: double.tryParse('${d['rating_avg'] ?? ''}'),
      bookingEnabled: d['booking_enabled'] == true,
      ratingCount: d['rating_count'] is num ? (d['rating_count'] as num).toInt() : 0,
    );
  }
}

List<String> _strings(Object? raw, List<String> fallback) => raw is List
    ? [
        for (final v in raw)
          if ('$v'.isNotEmpty) '$v',
      ]
    : fallback;

class WashBranch {
  const WashBranch({
    required this.id,
    required this.washId,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.phone,
    required this.workingHours,
    required this.isActive,
    this.openNow,
    this.hasHours = false,
  });

  /// مفتوح الحين حسب مواعيده (`null` = المواعيد مش محددة).
  final bool? openNow;

  /// مواعيد العمل محددة (لازمة للحجز).
  final bool hasHours;

  final String id;
  final String washId;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final String phone;

  /// نص حر، مثال: "يومياً 8 ص – 12 م".
  final String workingHours;
  final bool isActive;

  factory WashBranch.fromFirestore(ApiDoc doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return WashBranch(
      id: doc.id,
      washId: _str(d['wash_id']),
      name: _str(d['name']),
      address: _str(d['address']),
      latitude: _num(d['latitude']) ?? 0,
      longitude: _num(d['longitude']) ?? 0,
      phone: _str(d['phone']),
      workingHours: _str(d['working_hours']),
      openNow: d['open_now'] is bool ? d['open_now'] as bool : null,
      hasHours: d['hours'] is Map,
      isActive: d['is_active'] != false,
    );
  }
}

/// طرق الدفع اللي بتتحسب بسعر التقسيط (لازم تطابق INSTALLMENT_METHODS في
/// functions/payments.js — السيرفر هو اللي بيحدد السعر النهائي).
const kInstallmentMethods = {'tabby', 'tamara'};

class SizePrice {
  const SizePrice(this.size, this.price, {this.installmentPrice});

  final VehicleSize size;

  /// سعر الكاش (بطاقة / مدى / Apple Pay).
  final double price;

  /// سعر التقسيط (تابي / تمارا) — اختياري، لو مش محدد بيتحسب بسعر الكاش.
  final double? installmentPrice;

  /// السعر حسب طريقة الدفع.
  double priceFor(String method) => kInstallmentMethods.contains(method)
      ? installmentPrice ?? price
      : price;

  /// سعر التقسيط محدد ومختلف عن الكاش.
  bool get hasDistinctInstallment =>
      installmentPrice != null && installmentPrice != price;

  Map<String, dynamic> toMap() => {
    'size': size.key,
    'price': price,
    'installment_price': ?installmentPrice,
  };
}

/// أي حاجة المركز بيبيعها: باقة (كارت بعدد مرات)، منتج (بكمية)، أو عرض
/// (مجموعة / سعر خاص لفترة). المنتج والعرض = قسيمة بتتستخدم مرة واحدة.
class WashPackage {
  const WashPackage({
    this.kind = ItemKind.package,
    this.serviceCategory = 'wash',
    this.brand = '',
    this.specs = const {},
    this.imageUrls = const [],
    this.installmentEnabled = true,
    this.maxQuantity = 1,
    this.originalPrice,
    this.startsAt,
    this.endsAt,
    this.includes = const [],
    this.soldOut = false,
    this.stockLeft,
    required this.id,
    required this.washId,
    required this.nameAr,
    required this.nameEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.category,
    required this.washesCount,
    required this.validityValue,
    required this.validityUnit,
    required this.prices,
    required this.branchScope,
    required this.requiresPlate,
    required this.isActive,
  });

  final ItemKind kind;

  /// فئة الخدمة (wash / oil / tires / ...).
  final String serviceCategory;
  final String brand;

  /// مواصفات حسب الفئة (اللزوجة، المقاس ...).
  final Map<String, String> specs;
  final List<String> imageUrls;

  /// تابي / تمارا متاحين على العنصر ده.
  final bool installmentEnabled;

  /// أقصى كمية في الطلب (منتج / عرض).
  final int maxQuantity;

  /// العرض: السعر قبل (بيظهر مشطوب).
  final double? originalPrice;
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// العرض بيشمل إيه (سطر لكل حاجة).
  final List<String> includes;

  /// نفدت الكمية.
  final bool soldOut;

  /// باقي كمية قليلة (`null` = متوفر أو من غير حد).
  final int? stockLeft;

  bool get isPackage => kind == ItemKind.package;

  /// قسيمة بتتستخدم مرة واحدة (منتج أو عرض).
  bool get isVoucher => !isPackage;

  /// العرض متاح للشراء دلوقتي (المنتج والباقة دايماً).
  bool isAvailableAt(DateTime now) {
    if (kind != ItemKind.offer) return true;
    if (startsAt != null && now.isBefore(startsAt!)) return false;
    if (endsAt != null && !now.isBefore(endsAt!)) return false;
    return true;
  }

  final String id;
  final String washId;
  final String nameAr;
  final String nameEn;
  final String descriptionAr;
  final String descriptionEn;
  final PackageCategory category;

  /// عدد الغسلات في الكارت.
  final int washesCount;

  /// مدة صلاحية الكارت من يوم الشراء (إجبارية).
  final int validityValue;
  final ValidityUnit validityUnit;

  /// سعر لكل حجم سيارة تقدمه الباقة (حجم غير موجود = غير متاح).
  final List<SizePrice> prices;
  final BranchScope branchScope;

  /// الكارت مربوط بسيارة واحدة (العميل يكتب اللوحة وقت الشراء).
  final bool requiresPlate;
  final bool isActive;

  String name(String languageCode) =>
      languageCode == 'en' && nameEn.trim().isNotEmpty ? nameEn : nameAr;

  String description(String languageCode) =>
      languageCode == 'en' && descriptionEn.trim().isNotEmpty
      ? descriptionEn
      : descriptionAr;

  /// سعر موحد لكل الأحجام (من غير اختيار حجم وقت الشراء).
  bool get anySize =>
      prices.length == 1 && prices.first.size == VehicleSize.any;

  double? get minPrice => prices.isEmpty
      ? null
      : prices.map((p) => p.price).reduce((a, b) => a < b ? a : b);

  factory WashPackage.fromFirestore(
    ApiDoc doc,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    final rawPrices = d['prices'];
    final prices = <SizePrice>[
      if (rawPrices is List)
        for (final p in rawPrices)
          if (p is Map)
            if (VehicleSizeX.fromKey(p['size']) case final size?)
              if (_num(p['price']) case final price?)
                SizePrice(
                  size,
                  price,
                  installmentPrice: switch (_num(p['installment_price'])) {
                    final v? when v > 0 => v,
                    _ => null,
                  },
                ),
    ];
    DateTime? date(Object? v) => apiDate(v);
    final rawSpecs = d['specs'];
    return WashPackage(
      kind: parseItemKind(d['kind']),
      serviceCategory: _str(d['service_category']).isEmpty
          ? 'wash'
          : _str(d['service_category']),
      brand: _str(d['brand']),
      specs: {
        if (rawSpecs is Map)
          for (final e in rawSpecs.entries)
            if (_str(e.value).trim().isNotEmpty) '${e.key}': _str(e.value),
      },
      imageUrls: _strings(d['image_urls'], const []),
      installmentEnabled: d['installment_enabled'] != false,
      maxQuantity: switch (_num(d['max_quantity'])) {
        final v? when v >= 1 => v.toInt().clamp(1, 50),
        _ => parseItemKind(d['kind']) == ItemKind.package ? 1 : 10,
      },
      originalPrice: _num(d['original_price']),
      startsAt: date(d['starts_at']),
      endsAt: date(d['ends_at']),
      includes: _strings(d['includes'], const []),
      soldOut: d['sold_out'] == true,
      stockLeft: _num(d['stock_left'])?.toInt(),
      id: doc.id,
      washId: _str(d['wash_id']),
      nameAr: _str(d['name_ar']),
      nameEn: _str(d['name_en']),
      descriptionAr: _str(d['description_ar']),
      descriptionEn: _str(d['description_en']),
      category: parsePackageCategory(d['category']),
      washesCount: (_num(d['washes_count']) ?? 1).toInt(),
      validityValue: (_num(d['validity_value']) ?? 30).toInt(),
      validityUnit: d['validity_unit'] == 'months'
          ? ValidityUnit.months
          : ValidityUnit.days,
      prices: prices,
      branchScope: d['branch_scope'] == 'single'
          ? BranchScope.single
          : BranchScope.all,
      requiresPlate: d['requires_plate'] == true,
      isActive: d['is_active'] != false,
    );
  }
}

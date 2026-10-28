import 'package:cloud_firestore/cloud_firestore.dart';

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
  });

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
    DocumentSnapshot<Map<String, dynamic>> doc,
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
    );
  }
}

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
  });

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

  factory WashBranch.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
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
      isActive: d['is_active'] != false,
    );
  }
}

class SizePrice {
  const SizePrice(this.size, this.price);

  final VehicleSize size;
  final double price;

  Map<String, dynamic> toMap() => {'size': size.key, 'price': price};
}

class WashPackage {
  const WashPackage({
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
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    final rawPrices = d['prices'];
    final prices = <SizePrice>[
      if (rawPrices is List)
        for (final p in rawPrices)
          if (p is Map)
            if (VehicleSizeX.fromKey(p['size']) case final size?)
              if (_num(p['price']) case final price?) SizePrice(size, price),
    ];
    return WashPackage(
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

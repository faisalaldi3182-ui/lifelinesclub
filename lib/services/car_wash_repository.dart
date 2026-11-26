import 'dart:io';

import '../core/api/api_client.dart';
import '../models/car_wash_models.dart';

/// إدارة صاحب المغسلة لبروفايلها العام وفروعها وباقاتها.
///
/// صاحب المغسلة لا يقدر يغيّر حالة الاعتماد (قرار الأدمن) ولا الفئات
/// المعتمدة — السيرفر بيفرض الاتنين.
class CarWashRepository {
  CarWashRepository();

  /// ملف المغسلة + فروعها + عناصرها في طلب واحد.
  Stream<Map<String, dynamic>> _bundle() =>
      liveQuery(() => Api.get('/v1/wash/profile'));

  Stream<CarWashProfile?> watchProfile(String washId) => _bundle().map((json) {
    final wash = json['wash'];
    return wash is Map
        ? CarWashProfile.fromFirestore(ApiDoc.fromJson(Map<String, dynamic>.from(wash)))
        : null;
  });

  Stream<List<WashBranch>> watchBranches(String washId) => _bundle()
      .map((json) => apiDocs(json['branches']).map(WashBranch.fromFirestore).toList());

  Stream<List<WashPackage>> watchPackages(String washId) => _bundle()
      .map((json) => apiDocs(json['packages']).map(WashPackage.fromFirestore).toList());

  /// أول حفظ يُنشئ البروفايل بحالة "قيد المراجعة"؛ بعدها تحديث البيانات فقط.
  Future<void> saveProfile(
    String washId, {
    required String name,
    required String description,
    required String phone,
    required String logoUrl,
    required String coverUrl,
    required bool isOpen,
  }) => Api.put('/v1/wash/profile', {
    'name': name,
    'description': description,
    'phone': phone,
    'logo_url': logoUrl,
    'cover_url': coverUrl,
    'is_open': isOpen,
  });

  /// المركز بيطلب فئات (زيوت / كفرات ...) — الإدارة بتعتمدها.
  Future<void> requestCategories(String washId, List<String> categories) =>
      Api.put('/v1/wash/profile/categories', {'categories': categories});

  Future<void> setOpen(String washId, {required bool isOpen}) =>
      Api.patch('/v1/wash/profile/open', {'is_open': isOpen});

  /// رفع لوجو/غلاف/صورة عنصر للمغسلة — مسار عام القراءة، والكتابة لصاحبها.
  /// [kind]: logo | cover | item | offer.
  Future<String> uploadImage(String washId, File file, String kind) async {
    final serverKind = switch (kind) {
      'logo' => 'wash_logo',
      'cover' => 'wash_cover',
      'offer' => 'wash_offer',
      _ => 'wash_item',
    };
    final res = await Api.uploadFile(serverKind, file);
    return '${res['url']}';
  }

  Future<void> saveBranch(
    String washId, {
    String? branchId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required String phone,
    required String workingHours,
    required bool isActive,
  }) {
    final data = {
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'phone': phone,
      'working_hours': workingHours,
      'is_active': isActive,
    };
    if (branchId == null) return Api.post('/v1/wash/branches', data);
    return Api.put('/v1/wash/branches/${Uri.encodeComponent(branchId)}', data);
  }

  Future<void> deleteBranch(String washId, String branchId) =>
      Api.delete('/v1/wash/branches/${Uri.encodeComponent(branchId)}');

  Future<void> savePackage(
    String washId, {
    String? packageId,
    required String nameAr,
    required String nameEn,
    required String descriptionAr,
    required String descriptionEn,
    required PackageCategory category,
    required int washesCount,
    required int validityValue,
    required ValidityUnit validityUnit,
    required List<SizePrice> prices,
    required BranchScope branchScope,
    required bool requiresPlate,
    required bool isActive,
    ItemKind kind = ItemKind.package,
    String serviceCategory = 'wash',
    String brand = '',
    Map<String, String> specs = const {},
    List<String> imageUrls = const [],
    bool installmentEnabled = true,
    int? maxQuantity,
    double? originalPrice,
    DateTime? startsAt,
    DateTime? endsAt,
    List<String> includes = const [],
  }) {
    final data = {
      'kind': kind.name,
      'service_category': serviceCategory,
      'brand': brand,
      'specs': specs,
      'image_urls': imageUrls,
      'installment_enabled': installmentEnabled,
      'max_quantity': maxQuantity,
      'original_price': originalPrice,
      'starts_at': startsAt?.toUtc().toIso8601String(),
      'ends_at': endsAt?.toUtc().toIso8601String(),
      'includes': includes,
      'name_ar': nameAr,
      'name_en': nameEn,
      'description_ar': descriptionAr,
      'description_en': descriptionEn,
      'category': category.name,
      'washes_count': washesCount,
      'validity_value': validityValue,
      'validity_unit': validityUnit.name,
      'prices': prices.map((p) => p.toMap()).toList(),
      'branch_scope': branchScope.name,
      'requires_plate': requiresPlate,
      'is_active': isActive,
    };
    if (packageId == null) return Api.post('/v1/wash/items', data);
    return Api.put('/v1/wash/items/${Uri.encodeComponent(packageId)}', data);
  }

  /// الباقة لا تُحذف لو اتباعت (الكروت بتشير لها) — الإيقاف يخفيها بس.
  Future<void> setPackageActive(
    String washId,
    String packageId, {
    required bool isActive,
  }) => Api.patch('/v1/wash/items/${Uri.encodeComponent(packageId)}/active', {
    'is_active': isActive,
  });
}

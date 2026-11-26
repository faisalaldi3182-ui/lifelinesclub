import 'package:lifeliensclub/core/api/api_doc.dart';
import 'package:flutter/material.dart';

/// اللي المركز بيبيعه: باقة (كارت بعدد مرات)، منتج (بكمية — قسيمة مرة
/// واحدة)، أو عرض (مجموعة أو سعر خاص لفترة — قسيمة مرة واحدة).
enum ItemKind { package, product, offer }

ItemKind parseItemKind(Object? value) => switch (value) {
  'product' => ItemKind.product,
  'offer' => ItemKind.offer,
  _ => ItemKind.package,
};

/// المواصفات الإضافية لكل فئة.
abstract final class SpecTemplate {
  static const none = 'none';
  static const oil = 'oil';
  static const tires = 'tires';

  static List<String> fields(String template) => switch (template) {
    oil => const ['viscosity', 'volume', 'oil_type'],
    tires => const ['tire_size', 'year', 'origin'],
    _ => const [],
  };
}

/// نفس أيقونات لوحة التحكم (بتتخزن بالمفتاح).
const Map<String, IconData> kCategoryIcons = {
  'wash': Icons.local_car_wash_rounded,
  'oil': Icons.oil_barrel_rounded,
  'tires': Icons.tire_repair_rounded,
  'polish': Icons.auto_awesome_rounded,
  'battery': Icons.battery_charging_full_rounded,
  'tint': Icons.dark_mode_rounded,
  'repair': Icons.build_rounded,
  'inspection': Icons.fact_check_rounded,
  'ac': Icons.ac_unit_rounded,
  'towing': Icons.local_shipping_rounded,
  'protection': Icons.shield_rounded,
  'accessories': Icons.diamond_rounded,
  'other': Icons.category_rounded,
};

IconData categoryIcon(String key) =>
    kCategoryIcons[key] ?? Icons.category_rounded;

/// رسمة ثلاثية الأبعاد لكل مفتاح (assets/categories) — بتظهر لو الإدارة
/// ما رفعتش صورة للفئة.
String categoryArtAsset(String key) =>
    'assets/categories/${kCategoryIcons.containsKey(key) ? key : 'other'}.png';

/// صورة الفئة: المرفوعة من اللوحة، وإلا الرسمة المدمجة في التطبيق.
/// بتملا المساحة اللي حواليها (الصور فيها هامش جاهز).
class CategoryArt extends StatelessWidget {
  const CategoryArt({super.key, required this.icon, this.imageUrl = ''});

  final String icon;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final asset = Image.asset(
      categoryArtAsset(icon),
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
    );
    if (imageUrl.isEmpty) return asset;
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => asset,
    );
  }
}

/// فئة خدمة (`service_categories/{id}`) — بتتدار من لوحة التحكم.
class ServiceCategory {
  const ServiceCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.icon,
    this.imageUrl = '',
    required this.order,
    this.isActive = true,
    required this.allowedKinds,
    this.specTemplate = SpecTemplate.none,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String icon;
  final String imageUrl;
  final int order;
  final bool isActive;
  final List<ItemKind> allowedKinds;
  final String specTemplate;

  bool get isWash => id == 'wash';

  String name(String languageCode) =>
      languageCode == 'en' && nameEn.trim().isNotEmpty ? nameEn : nameAr;

  factory ServiceCategory.fromFirestore(
    ApiDoc doc,
  ) {
    final d = doc.data() ?? const <String, dynamic>{};
    final kinds = [
      for (final k in (d['allowed_kinds'] is List ? d['allowed_kinds'] : []))
        if (const ['package', 'product', 'offer'].contains('$k'))
          parseItemKind('$k'),
    ];
    return ServiceCategory(
      id: doc.id,
      nameAr: '${d['name_ar'] ?? ''}',
      nameEn: '${d['name_en'] ?? ''}',
      icon: '${d['icon'] ?? 'other'}',
      imageUrl: '${d['image_url'] ?? ''}',
      order: (d['sort_order'] ?? d['order']) is num ? ((d['sort_order'] ?? d['order']) as num).toInt() : 0,
      isActive: d['is_active'] != false,
      allowedKinds: kinds.isEmpty ? const [ItemKind.product] : kinds,
      specTemplate: '${d['spec_template'] ?? SpecTemplate.none}',
    );
  }
}

/// قبل ما الإدارة تفتح شاشة الفئات أول مرة.
const List<ServiceCategory> kDefaultServiceCategories = [
  ServiceCategory(
    id: 'wash',
    nameAr: 'غسيل',
    nameEn: 'Car wash',
    icon: 'wash',
    order: 0,
    allowedKinds: [ItemKind.package, ItemKind.offer],
  ),
  ServiceCategory(
    id: 'oil',
    nameAr: 'زيوت',
    nameEn: 'Oil change',
    icon: 'oil',
    order: 1,
    allowedKinds: [ItemKind.product, ItemKind.package, ItemKind.offer],
    specTemplate: SpecTemplate.oil,
  ),
  ServiceCategory(
    id: 'tires',
    nameAr: 'كفرات',
    nameEn: 'Tires',
    icon: 'tires',
    order: 2,
    allowedKinds: [ItemKind.product, ItemKind.offer],
    specTemplate: SpecTemplate.tires,
  ),
];

/// عمولات تابي وتمارا (`settings/payment_fees`) — منها سعر التقسيط التلقائي.
/// نفس معادلة السيرفر (functions/catalog.js) ولوحة التحكم.
class InstallmentFees {
  const InstallmentFees({
    this.tabbyPercent = 6.5,
    this.tabbyFixed = 1,
    this.tamaraPercent = 6.5,
    this.tamaraFixed = 1,
    this.vatOnFees = false,
  });

  final double tabbyPercent;
  final double tabbyFixed;
  final double tamaraPercent;
  final double tamaraFixed;
  final bool vatOnFees;

  static const defaults = InstallmentFees();

  factory InstallmentFees.fromMap(Map<String, dynamic>? d) {
    if (d == null) return defaults;
    double n(Object? m, String key, double fallback) =>
        m is Map && m[key] is num ? (m[key] as num).toDouble() : fallback;
    return InstallmentFees(
      tabbyPercent: n(d['tabby'], 'percent', 6.5),
      tabbyFixed: n(d['tabby'], 'fixed', 1),
      tamaraPercent: n(d['tamara'], 'percent', 6.5),
      tamaraFixed: n(d['tamara'], 'fixed', 1),
      vatOnFees: d['vat_on_fees'] == true,
    );
  }

  double installmentPriceFor(double cash) {
    if (cash <= 0) return 0;
    final vat = vatOnFees ? 1.15 : 1.0;
    var rate = tabbyPercent.clamp(0, 50) / 100;
    var fixed = tabbyFixed;
    final r2 = tamaraPercent.clamp(0, 50) / 100;
    if (r2 > rate || (r2 == rate && tamaraFixed > fixed)) {
      rate = r2;
      fixed = tamaraFixed;
    }
    rate *= vat;
    fixed = (fixed < 0 ? 0 : fixed) * vat;
    if (rate >= 1) return cash;
    final raw = (cash + fixed) / (1 - rate);
    return ((raw * 1000).floorToDouble() / 1000).ceilToDouble();
  }
}

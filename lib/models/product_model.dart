/// نموذج المنتج — يدعم اسماً/تصنيفاً/وصفاً بلغتين (عربي/إنجليزي).
///
/// المستندات الحالية في Firestore تحتوي فقط على الحقول القديمة أحادية
/// اللغة (`name`, `category`, `description`/`desc`) بالعربية. لضمان عدم
/// اختفاء أي منتج قديم، هذا النموذج يقرأ الحقول الجديدة (`name_ar`/`name_en`
/// ...إلخ) إن وُجدت، ويستخدم الحقل القديم كمصدر عربي احتياطي إن لم توجد.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.categoryAr,
    required this.categoryEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.price,
    required this.imageUrl,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String categoryAr;
  final String categoryEn;
  final String descriptionAr;
  final String descriptionEn;
  final num price;
  final String imageUrl;

  factory ProductModel.fromFirestore(String id, Map<String, dynamic> data) {
    return ProductModel(
      id: id,
      nameAr: (data['name_ar'] ?? data['name'] ?? '').toString(),
      nameEn: (data['name_en'] ?? '').toString(),
      categoryAr: (data['category_ar'] ?? data['category'] ?? '').toString(),
      categoryEn: (data['category_en'] ?? '').toString(),
      descriptionAr:
          (data['description_ar'] ?? data['description'] ?? data['desc'] ?? '')
              .toString(),
      descriptionEn: (data['description_en'] ?? '').toString(),
      price: _parsePrice(data['price']),
      imageUrl: (data['image_url'] ?? data['image'] ?? '').toString(),
    );
  }

  /// قراءة آمنة للسعر — بعض المستندات القديمة/المُدخلة يدوياً قد تخزّنه
  /// كنص (`"50"`) بدل رقم. الكاست المباشر `as num?` يرمي استثناءً في هذه
  /// الحالة بدل إرجاع null، وهو ما كان يُسقط قائمة المنتجات بالكامل.
  static num _parsePrice(Object? value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value.trim()) ?? 0;
    return 0;
  }

  /// الاسم بلغة التطبيق الحالية — يرجع تلقائياً للعربية إن كان الحقل
  /// الإنجليزي فارغاً (لم تتم ترجمته بعد في قاعدة البيانات).
  String name(String languageCode) =>
      _pick(languageCode, ar: nameAr, en: nameEn);

  String category(String languageCode) =>
      _pick(languageCode, ar: categoryAr, en: categoryEn);

  String description(String languageCode) =>
      _pick(languageCode, ar: descriptionAr, en: descriptionEn);

  static String _pick(
    String languageCode, {
    required String ar,
    required String en,
  }) {
    if (languageCode == 'en' && en.trim().isNotEmpty) return en;
    return ar;
  }
}

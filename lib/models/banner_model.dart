/// أنواع الإجراء الممكنة عند الضغط على بانر — أي قيمة أخرى/غير معروفة تُعامل
/// كـ [BannerActionType.marketing] (الافتراضي الآمن).
///
/// [odooSignup]: ينشئ للعميل حساباً في Odoo الخاص بالشريك (بعد موافقته) ثم
/// يفتح [BannerModel.externalLink].
///
/// [leadForm]: يفتح فورم اشتراك (الاسم/الجوال/الإيميل) يتابعه صاحب الإعلان.
/// [none]: صورة بس — الضغط عليها ما بيعملش حاجة.
enum BannerActionType {
  product,
  external,
  leadForm,
  odooSignup,
  marketing,
  none,
}

BannerActionType _parseActionType(Object? value) {
  switch (value?.toString()) {
    case 'product':
      return BannerActionType.product;
    case 'external':
      return BannerActionType.external;
    case 'lead_form':
      return BannerActionType.leadForm;
    case 'odoo_signup':
      return BannerActionType.odooSignup;
    case 'none':
      return BannerActionType.none;
    default:
      return BannerActionType.marketing;
  }
}

/// نموذج بانر العروض المعروض في سلايدر الصفحة الرئيسية — يدعم عنواناً/وصفاً
/// فرعياً بلغتين (عربي/إنجليزي)، ويمكن ربطه اختيارياً بمنتج معيّن عبر
/// [targetProductId] لفتح تفاصيله مباشرة عند الضغط على البانر.
///
/// [actionType] يحدد ما يحدث عند الضغط على البانر: فتح منتج، فتح رابط
/// خارجي، أو (الافتراضي) التوجه لشاشة العروض العامة. [promoCode] و
/// [discountTextAr]/[discountTextEn] عناصر تسويقية اختيارية بحتة — لا علاقة
/// لها بالتوجيه، فقط تُعرض داخل الكارت إن وُجدت.
/// أماكن العرض الممكنة لبانر — كل بانر يظهر في مكان واحد بالضبط (لا يوجد
/// خيار "الكل" بعد الآن): كاروسيل الصفحة الرئيسية، الكاروسيل أعلى شاشة
/// المنتجات، أو المربع الإعلاني أسفلها.
class BannerPlacement {
  static const String home = 'home';
  static const String productsTop = 'products_top';
  static const String productsBottom = 'products_bottom';

  /// الرئيسية بتاعة العملاء (اكتشاف المغاسل).
  static const String customerHome = 'customer_home';
}

/// يطابق حقل `placement` الخام القادم من Firestore مقابل مخطط القيم
/// الثلاث الحالي — يتكفّل بحالتي الحقل المفقود تماماً (بانرات أُنشئت قبل
/// وجود هذا الحقل أصلاً) والقيم القديمة ('products', 'academy', 'all')
/// التي أُلغيت في هذه الترقية، وكلتاهما تؤول إلى 'home' كخيار آمن ظاهر
/// افتراضياً.
String _normalizePlacement(String raw) {
  switch (raw) {
    case BannerPlacement.productsTop:
    case BannerPlacement.productsBottom:
    case BannerPlacement.customerHome:
      return raw;
    case 'products':
      return BannerPlacement.productsTop;
    default:
      return BannerPlacement.home;
  }
}

class BannerModel {
  const BannerModel({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.imageUrl,
    required this.isActive,
    required this.targetProductId,
    required this.actionType,
    required this.externalLink,
    required this.promoCode,
    required this.discountTextAr,
    required this.discountTextEn,
    required this.placement,
    this.leadPartnerName = '',
    this.imageOnly = false,
  });

  final String id;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final String imageUrl;
  final bool isActive;

  /// مكان عرض البانر — 'home' / 'products' / 'academy' / 'all'.
  final String placement;

  /// معرّف المنتج المرتبط بالبانر — ذو معنى فقط عندما
  /// `actionType == BannerActionType.product`.
  final String? targetProductId;

  final BannerActionType actionType;

  /// الرابط الخارجي — يُفتح مباشرة لـ [BannerActionType.external]، أو بعد
  /// إنشاء الحساب لـ [BannerActionType.odooSignup].
  final String? externalLink;

  /// صاحب الإعلان في بانر [BannerActionType.leadForm] — يظهر للعميل في
  /// الفورم (بياناتك هتوصل لـ ...).
  final String leadPartnerName;

  final String? promoCode;
  final String? discountTextAr;
  final String? discountTextEn;

  /// بانر صورة بس: الكتابة جوه التصميم نفسه، فما يتحطش فوقه عنوان ولا
  /// شارة ولا زرار — الصورة كاملة، والضغط عليها بيعمل نفس الإجراء.
  final bool imageOnly;

  factory BannerModel.fromFirestore(String id, Map<String, dynamic> data) {
    final String? rawTargetProductId = data['target_product_id']?.toString();
    final String? rawExternalLink = data['external_link']?.toString();
    final String? rawPromoCode = data['promo_code']?.toString();
    final String? rawDiscountAr = data['discount_text_ar']?.toString();
    final String? rawDiscountEn = data['discount_text_en']?.toString();
    final String rawPlacement = _normalizePlacement(
      (data['placement'] ?? '').toString(),
    );

    return BannerModel(
      id: id,
      titleAr: (data['title_ar'] ?? '').toString(),
      titleEn: (data['title_en'] ?? '').toString(),
      subtitleAr: (data['subtitle_ar'] ?? '').toString(),
      subtitleEn: (data['subtitle_en'] ?? '').toString(),
      imageUrl: (data['image_url'] ?? '').toString(),
      imageOnly: data['image_only'] == true,
      isActive: data['is_active'] == true,
      targetProductId:
          (rawTargetProductId == null || rawTargetProductId.isEmpty)
          ? null
          : rawTargetProductId,
      actionType: _parseActionType(data['action_type']),
      externalLink: (rawExternalLink == null || rawExternalLink.isEmpty)
          ? null
          : rawExternalLink,
      promoCode: (rawPromoCode == null || rawPromoCode.isEmpty)
          ? null
          : rawPromoCode,
      discountTextAr: (rawDiscountAr == null || rawDiscountAr.isEmpty)
          ? null
          : rawDiscountAr,
      discountTextEn: (rawDiscountEn == null || rawDiscountEn.isEmpty)
          ? null
          : rawDiscountEn,
      placement: rawPlacement,
      leadPartnerName: (data['lead_partner_name'] ?? '').toString(),
    );
  }

  /// هل يجب عرض هذا البانر في مكان معيّن؟
  bool showsIn(String targetPlacement) => placement == targetPlacement;

  String title(String languageCode) =>
      _pick(languageCode, ar: titleAr, en: titleEn);

  String subtitle(String languageCode) =>
      _pick(languageCode, ar: subtitleAr, en: subtitleEn);

  /// نص الخصم البارز بلغة التطبيق الحالية — `null` إن لم يُعرَّف أي نص
  /// خصم لهذا البانر (لا يوجد نص عربي احتياطي بالضرورة هنا لأن الحقل
  /// بالكامل اختياري، خلافاً للعنوان).
  String? discountText(String languageCode) {
    final String ar = discountTextAr ?? '';
    final String en = discountTextEn ?? '';
    if (ar.isEmpty && en.isEmpty) return null;
    final String picked = _pick(languageCode, ar: ar, en: en);
    return picked.isEmpty ? null : picked;
  }

  static String _pick(
    String languageCode, {
    required String ar,
    required String en,
  }) {
    if (languageCode == 'en' && en.trim().isNotEmpty) return en;
    return ar;
  }
}

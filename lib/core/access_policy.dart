/// التطبيق حالياً لأصحاب الأعمال فقط (B2B): التسجيل الجديد دائماً كمغسلة،
/// والدخول مسموح للمغاسل والأدمن فقط. حسابات العملاء القديمة (customer)
/// تُمنع حتى إطلاق خدمات العملاء. القيد نفسه مطبّق في firestore.rules
/// (إنشاء مستند المستخدم بدور car_wash فقط).
class AccessPolicy {
  AccessPolicy._();

  /// الدور الوحيد الذي يُنشأ به أي حساب جديد من التطبيق.
  static const String registrationRole = 'car_wash';

  static const Set<String> _allowedRoles = {'car_wash', 'admin'};

  static bool canUseApp(String? role) => _allowedRoles.contains(role);
}

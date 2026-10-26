/// أنواع الحسابات المسموح لها باستخدام التطبيق:
/// - `car_wash`: صاحب مغسلة (B2B: منتجات الجملة + بروفايل مغسلته للعملاء).
/// - `customer`: عميل مغاسل (B2C: يكتشف المغاسل القريبة ويشتري باقات غسيل).
/// - `admin`.
/// نفس القائمة مطبّقة في firestore.rules (إنشاء مستند المستخدم).
class AccessPolicy {
  AccessPolicy._();

  static const String carWashRole = 'car_wash';
  static const String customerRole = 'customer';

  /// الأدوار اللي يقدر يختارها المستخدم الجديد وقت التسجيل.
  static const List<String> registrationRoles = [carWashRole, customerRole];

  static const Set<String> _allowedRoles = {carWashRole, customerRole, 'admin'};

  static bool canUseApp(String? role) => _allowedRoles.contains(role);
}

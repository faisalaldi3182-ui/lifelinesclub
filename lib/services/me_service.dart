import '../core/api/api_client.dart';

/// حساب المستخدم الحالي من السيرفر (بديل users/{uid} في Firestore).
/// الحقول بنفس أسمائها القديمة (snake_case): name, phone, role,
/// wallet_balance, loyalty_points, business_details, muted_offer_washes...
class MeService {
  MeService._();

  /// الحساب، أو `null` لو لسه ما استكملش بياناته (أول دخول).
  static Future<Map<String, dynamic>?> load() async {
    try {
      final json = await Api.get('/v1/me');
      final user = json['user'];
      return user is Map ? Map<String, dynamic>.from(user) : null;
    } on ApiException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  /// الحساب مباشرة (بيتحدّث دورياً وبعد أي تعديل من التطبيق).
  static Stream<Map<String, dynamic>?> watch({
    Duration every = const Duration(seconds: 30),
  }) => liveQuery(load, every: every);

  /// إنشاء الحساب (شاشة استكمال البيانات).
  static Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final json = await Api.post('/v1/me', body);
    return Map<String, dynamic>.from(json['user'] as Map);
  }

  /// تعديل الحقول المسموحة: name, email, photo_url, business_details,
  /// fcm_token, muted_offer_washes.
  static Future<Map<String, dynamic>> update(Map<String, dynamic> fields) async {
    final json = await Api.patch('/v1/me', fields);
    return Map<String, dynamic>.from(json['user'] as Map);
  }
}

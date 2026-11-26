import 'dart:io';

import '../core/api/api_client.dart';
import 'me_service.dart';

/// بيانات العميل الشخصية (الاسم، الإيميل، الصورة).
class CustomerProfile {
  const CustomerProfile({
    required this.name,
    required this.email,
    required this.phone,
    required this.photoUrl,
  });

  final String name;
  final String email;
  final String phone;
  final String photoUrl;

  static CustomerProfile fromMap(Map<String, dynamic>? d) => CustomerProfile(
    name: '${d?['name'] ?? ''}',
    email: '${d?['email'] ?? ''}',
    phone: '${d?['phone'] ?? ''}',
    photoUrl: '${d?['photo_url'] ?? ''}',
  );
}

/// نسبة اكتمال ملف العميل: الاسم + الإيميل + الصورة + سيارة واحدة على الأقل.
class ProfileCompletion {
  const ProfileCompletion({
    required this.hasName,
    required this.hasEmail,
    required this.hasPhoto,
    required this.hasVehicle,
  });

  final bool hasName;
  final bool hasEmail;
  final bool hasPhoto;
  final bool hasVehicle;

  int get percent =>
      ([hasName, hasEmail, hasPhoto, hasVehicle].where((b) => b).length * 25);
  bool get isComplete => percent == 100;
}

class CustomerProfileService {
  CustomerProfileService();

  static const _filesBase = 'https://files.lifelinesclub.com/';

  Stream<CustomerProfile> watch(String uid) =>
      MeService.watch().map(CustomerProfile.fromMap);

  /// الإيميل بيتبعت لبوابة الدفع وبيظهر في الفواتير.
  Future<void> updateDetails(
    String uid, {
    required String name,
    required String email,
  }) => MeService.update({
    'name': name.trim(),
    'email': email.trim().toLowerCase(),
  });

  /// الصورة بتتصغّر قبل الرفع (pickImageForUpload). الصورة الشخصية ملف
  /// خاص: بيتحفظ مكانها، والعرض برابط موقّع ([signedPhotoUrl]).
  Future<void> uploadPhoto(String uid, File file) async {
    final res = await Api.uploadFile('avatar', file);
    final old = await MeService.load();
    await MeService.update({'photo_url': '$_filesBase${res['key']}'});
    await _deleteOld(old?['photo_url']);
  }

  Future<void> removePhoto(String uid) async {
    final old = await MeService.load();
    await MeService.update({'photo_url': null});
    await _deleteOld(old?['photo_url']);
  }

  /// رابط مؤقت (10 دقايق) لعرض صورة خاصة. الروابط العامة بترجع زي ما هي.
  static Future<String> signedPhotoUrl(String url) async {
    if (!url.startsWith('${_filesBase}avatars/')) return url;
    final json = await Api.post('/v1/files/sign', {'key': url});
    return '${json['url'] ?? url}';
  }

  Future<void> _deleteOld(Object? url) async {
    if (url is! String || !url.startsWith(_filesBase)) return;
    final key = url.substring(_filesBase.length).split('?').first;
    try {
      await Api.delete('/v1/files', query: {'key': key});
    } catch (_) {
      // القديمة مش موجودة — مش مشكلة
    }
  }
}

/// إيميل شكله صحيح (فاضي مسموح — الإيميل اختياري).
bool isValidEmail(String email) {
  final e = email.trim();
  return e.isEmpty || RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(e);
}

import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore string values for `type`.
class AgentType {
  static const String agent = 'agent';
  static const String distributor = 'distributor';
  static const String pos = 'pos';
}

/// A physical distributor/agent/point-of-sale location shown on the
/// client app's map — bilingual name/address (Arabic + English), same
/// `_ar`/`_en` field pattern as [BannerModel]. Arabic is the
/// guaranteed/primary language; English falls back to Arabic wherever
/// it's blank.
class AgentModel {
  const AgentModel({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.addressAr,
    required this.addressEn,
    required this.phone,
    required this.type,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.logoUrl,
    required this.workingHoursAr,
    required this.workingHoursEn,
    required this.mapsLink,
    required this.servicesTagsAr,
    required this.servicesTagsEn,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String addressAr;
  final String addressEn;
  final String phone;
  final String type;
  final String city;
  final double latitude;
  final double longitude;

  /// Added after the agents feature already shipped — older documents
  /// simply won't have these, so all four are nullable.
  final String? logoUrl;
  final String? workingHoursAr;
  final String? workingHoursEn;

  /// A ready-made Google Maps link — when present, preferred over
  /// building one from [latitude]/[longitude] for the "Directions" action.
  final String? mapsLink;

  /// Free-text service keywords shown as chips. Older/missing documents
  /// default to an empty list.
  final List<String> servicesTagsAr;
  final List<String> servicesTagsEn;

  factory AgentModel.fromFirestore(QueryDocumentSnapshot<Object?> doc) {
    final data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};

    double asDouble(Object? value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0;
      return 0;
    }

    String? stringOrNull(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    List<String> stringList(Object? value) {
      if (value is! List) return const [];
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return AgentModel(
      id: doc.id,
      nameAr: (data['name_ar'] ?? '').toString(),
      nameEn: (data['name_en'] ?? '').toString(),
      addressAr: (data['address_ar'] ?? '').toString(),
      addressEn: (data['address_en'] ?? '').toString(),
      phone: (data['phone'] ?? '').toString(),
      type: (data['type'] ?? AgentType.agent).toString(),
      city: (data['city'] ?? '').toString(),
      latitude: asDouble(data['latitude']),
      longitude: asDouble(data['longitude']),
      logoUrl: stringOrNull(data['logo_url']),
      workingHoursAr: stringOrNull(data['working_hours_ar']),
      workingHoursEn: stringOrNull(data['working_hours_en']),
      mapsLink: stringOrNull(data['maps_link']),
      servicesTagsAr: stringList(data['services_tags_ar']),
      servicesTagsEn: stringList(data['services_tags_en']),
    );
  }

  String name(String languageCode) =>
      _pick(languageCode, ar: nameAr, en: nameEn);

  String address(String languageCode) =>
      _pick(languageCode, ar: addressAr, en: addressEn);

  /// `null` when neither language has working hours set for this agent.
  String? workingHours(String languageCode) {
    final String ar = workingHoursAr ?? '';
    final String en = workingHoursEn ?? '';
    if (ar.isEmpty && en.isEmpty) return null;
    final String picked = _pick(languageCode, ar: ar, en: en);
    return picked.isEmpty ? null : picked;
  }

  /// English tags if the app is in English and any were actually
  /// entered, otherwise the Arabic ones — same fallback rule as every
  /// other bilingual field, just applied to a list instead of a string.
  List<String> servicesTags(String languageCode) {
    if (languageCode == 'en' && servicesTagsEn.isNotEmpty)
      return servicesTagsEn;
    return servicesTagsAr;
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

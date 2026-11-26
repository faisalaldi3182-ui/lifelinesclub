import 'package:lifeliensclub/core/api/api_doc.dart';

import 'car_catalog.dart';
import 'car_wash_models.dart';

/// سيارة من "سياراتي" — العميل بيسجّلها مرة، ووقت الشراء بيختارها فالحجم
/// واللوحة (وتفاصيل السيارة اللي المغسلة بتشوفها وهي بتمسح) بيتحددوا لوحدهم.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.plate,
    required this.size,
    this.label = '',
    this.plateAr = '',
    this.make = '',
    this.makeAr = '',
    this.makeEn = '',
    this.model = '',
    this.year,
    this.color = '',
    this.isDefault = false,
  });

  final String id;

  /// اللوحة بالحروف اللاتينية ("ABJ 1234") — اللي بتتبعت مع الطلب.
  final String plate;
  final VehicleSize size;

  /// اسم اختياري ("سيارة العائلة").
  final String label;

  /// اللوحة بالعربي ("أ ب ح ١٢٣٤") — للوحة السعودية بس.
  final String plateAr;

  /// مفتاح الماركة من [kCarMakes] (فاضي في السيارات القديمة).
  final String make;

  /// اسم الماركة وقت الحفظ (للماركات اللي بيكتبها العميل بنفسه، والسيرفر
  /// بيستخدمه لما يعرض السيارة للمغسلة).
  final String makeAr;
  final String makeEn;
  final String model;
  final int? year;

  /// مفتاح اللون من [kCarColors].
  final String color;

  /// السيارة الأساسية — بتتختار تلقائياً وقت الشراء.
  final bool isDefault;

  String makeName(String languageCode) {
    final known = carMakeByKey(make);
    if (known != null && make != kOtherMakeKey) return known.name(languageCode);
    return languageCode == 'ar'
        ? (makeAr.isNotEmpty ? makeAr : makeEn)
        : (makeEn.isNotEmpty ? makeEn : makeAr);
  }

  /// "تويوتا كامري 2022" (فاضي للسيارات القديمة من غير ماركة).
  String carName(String languageCode) => [
    makeName(languageCode),
    model,
    if (year != null) '$year',
  ].where((s) => s.isNotEmpty).join(' ');

  String get title => label.isEmpty ? plate : '$label • $plate';

  /// اسم السيارة للعرض: الاسم اللي العميل اختاره، وإلا الماركة والموديل،
  /// وإلا اللوحة.
  String displayName(String languageCode) {
    if (label.isNotEmpty) return label;
    final car = carName(languageCode);
    return car.isNotEmpty ? car : plate;
  }

  static Vehicle? fromFirestore(ApiDoc doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final size = VehicleSizeX.fromKey(d['size']);
    if (size == null || size == VehicleSize.any) return null;
    final year = d['year'];
    return Vehicle(
      id: doc.id,
      plate: (d['plate'] ?? '').toString(),
      size: size,
      label: (d['label'] ?? '').toString(),
      plateAr: (d['plate_ar'] ?? '').toString(),
      make: (d['make'] ?? '').toString(),
      makeAr: (d['make_ar'] ?? '').toString(),
      makeEn: (d['make_en'] ?? '').toString(),
      model: (d['model'] ?? '').toString(),
      year: year is num ? year.toInt() : null,
      color: (d['color'] ?? '').toString(),
      isDefault: d['is_default'] == true,
    );
  }
}

/// تنسيق رقم اللوحة: حروف كبيرة ومسافة واحدة.
String normalizePlate(String raw) =>
    raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

/// اللوحة السعودية: 1-3 حروف من الحروف المعتمدة + 1-4 أرقام. كل حرف عربي
/// له حرف لاتيني ثابت على اللوحة نفسها.
class SaudiPlate {
  const SaudiPlate(this.letters, this.digits);

  /// الحروف اللاتينية ("ABJ").
  final String letters;

  /// الأرقام بالإنجليزي ("1234").
  final String digits;

  static const Map<String, String> _arToLatin = {
    'ا': 'A',
    'أ': 'A',
    'إ': 'A',
    'آ': 'A',
    'ب': 'B',
    'ح': 'J',
    'د': 'D',
    'ر': 'R',
    'س': 'S',
    'ص': 'X',
    'ط': 'T',
    'ع': 'E',
    'ق': 'G',
    'ك': 'K',
    'ل': 'L',
    'م': 'Z',
    'ن': 'N',
    'ه': 'H',
    'ة': 'H',
    'و': 'U',
    'ى': 'V',
    'ي': 'V',
  };
  static const Map<String, String> _latinToAr = {
    'A': 'أ',
    'B': 'ب',
    'J': 'ح',
    'D': 'د',
    'R': 'ر',
    'S': 'س',
    'X': 'ص',
    'T': 'ط',
    'E': 'ع',
    'G': 'ق',
    'K': 'ك',
    'L': 'ل',
    'Z': 'م',
    'N': 'ن',
    'H': 'هـ',
    'U': 'و',
    'V': 'ى',
  };

  /// الحروف (عربي أو إنجليزي) والأرقام (عربي أو إنجليزي) ← لوحة، أو null لو
  /// فيها حرف مش من حروف اللوح السعودية.
  static SaudiPlate? parse(String lettersRaw, String digitsRaw) {
    final letters = StringBuffer();
    for (final ch in lettersRaw.replaceAll(RegExp(r'[\sـ]'), '').split('')) {
      final upper = ch.toUpperCase();
      final latin = _latinToAr.containsKey(upper) ? upper : _arToLatin[ch];
      if (latin == null) return null;
      letters.write(latin);
    }
    final digits = toLatinDigits(digitsRaw).replaceAll(RegExp(r'\s'), '');
    if (letters.isEmpty || letters.length > 3) return null;
    if (!RegExp(r'^[0-9]{1,4}$').hasMatch(digits)) return null;
    return SaudiPlate(letters.toString(), digits);
  }

  /// "ABJ 1234" — نفس صيغة [normalizePlate].
  String get latin => '$letters $digits';

  /// "أ ب ح ١٢٣٤".
  String get arabic =>
      '${letters.split('').map((l) => _latinToAr[l]).join(' ')} '
      '${toArabicDigits(digits)}';

  /// العكس: لوحة محفوظة "ABJ 1234" ← حروف وأرقام (للتعديل).
  static SaudiPlate? fromLatin(String plate) {
    final m = RegExp(r'^([A-Z]{1,3}) ([0-9]{1,4})$').firstMatch(plate.trim());
    if (m == null) return null;
    if (m.group(1)!.split('').any((l) => !_latinToAr.containsKey(l))) {
      return null;
    }
    return SaudiPlate(m.group(1)!, m.group(2)!);
  }
}

String toLatinDigits(String s) => s.replaceAllMapped(
  RegExp('[٠-٩]'),
  (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}',
);

String toArabicDigits(String s) => s.replaceAllMapped(
  RegExp('[0-9]'),
  (m) => String.fromCharCode(0x0660 + int.parse(m.group(0)!)),
);

import 'package:cloud_firestore/cloud_firestore.dart';

import 'car_wash_models.dart';

/// سيارة من "سياراتي" — العميل بيسجّلها مرة، ووقت الشراء بيختارها فالحجم
/// واللوحة بيتحددوا لوحدهم.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.plate,
    required this.size,
    this.label = '',
  });

  final String id;
  final String plate;
  final VehicleSize size;

  /// اسم اختياري ("سيارة العائلة").
  final String label;

  String get title => label.isEmpty ? plate : '$label • $plate';

  static Vehicle? fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final size = VehicleSizeX.fromKey(d['size']);
    if (size == null || size == VehicleSize.any) return null;
    return Vehicle(
      id: doc.id,
      plate: (d['plate'] ?? '').toString(),
      size: size,
      label: (d['label'] ?? '').toString(),
    );
  }
}

/// تنسيق رقم اللوحة: حروف كبيرة ومسافة واحدة.
String normalizePlate(String raw) =>
    raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

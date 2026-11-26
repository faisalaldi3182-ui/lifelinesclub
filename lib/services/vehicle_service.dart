import '../core/api/api_client.dart';
import '../models/car_wash_models.dart';
import '../models/vehicle.dart';

/// بيانات السيارة اللي العميل بيدخلها (إضافة أو تعديل).
class VehicleDraft {
  const VehicleDraft({
    required this.plate,
    required this.size,
    this.plateAr = '',
    this.label = '',
    this.make = '',
    this.makeAr = '',
    this.makeEn = '',
    this.model = '',
    this.year,
    this.color = '',
  });

  /// نفس السيارة كمسودة (للتعديل من غير ما نغيّر حاجة).
  factory VehicleDraft.of(Vehicle v) => VehicleDraft(
    plate: v.plate,
    size: v.size,
    plateAr: v.plateAr,
    label: v.label,
    make: v.make,
    makeAr: v.makeAr,
    makeEn: v.makeEn,
    model: v.model,
    year: v.year,
    color: v.color,
  );

  final String plate;
  final String plateAr;
  final VehicleSize size;
  final String label;
  final String make;
  final String makeAr;
  final String makeEn;
  final String model;
  final int? year;
  final String color;

  /// نفس حقول السيرفر (/v1/me/vehicles).
  Map<String, dynamic> toMap() => {
    'plate': normalizePlate(plate),
    'plate_ar': plateAr.trim(),
    'size': size.key,
    'label': label.trim(),
    'make': make,
    'make_ar': makeAr.trim(),
    'make_en': makeEn.trim(),
    'model': model.trim(),
    'year': year,
    'color': color,
  };
}

/// "سياراتي": العميل بس بيقرا ويكتب سياراته.
class VehicleService {
  VehicleService();

  static const _path = '/v1/me/vehicles';

  Future<List<Vehicle>> _load() async {
    final json = await Api.get(_path);
    return [for (final d in apiDocs(json['vehicles'])) ?Vehicle.fromFirestore(d)];
  }

  /// السيارة الأساسية الأول، وبعدها بترتيب الإضافة.
  Stream<List<Vehicle>> watch(String uid) => liveQuery(() async {
    final list = await _load();
    return [
      ...list.where((v) => v.isDefault),
      ...list.where((v) => !v.isDefault),
    ];
  });

  /// أول سيارة بتبقى الأساسية تلقائياً.
  Future<String> add(String uid, VehicleDraft draft) async {
    final existing = await _load();
    final json = await Api.post(_path, {
      ...draft.toMap(),
      'is_default': existing.isEmpty,
    });
    return '${(json['vehicle'] as Map?)?['id'] ?? ''}';
  }

  Future<void> update(String uid, String id, VehicleDraft draft) async {
    final current = (await _load()).where((v) => v.id == id).firstOrNull;
    await Api.put('$_path/${Uri.encodeComponent(id)}', {
      ...draft.toMap(),
      'is_default': current?.isDefault ?? false,
    });
  }

  /// سيارة واحدة بس هي الأساسية (السيرفر بيشيل العلامة من الباقي).
  Future<void> setDefault(String uid, String id) async {
    final v = (await _load()).where((v) => v.id == id).firstOrNull;
    if (v == null) return;
    await Api.put('$_path/${Uri.encodeComponent(id)}', {
      ...VehicleDraft.of(v).toMap(),
      'is_default': true,
    });
  }

  Future<void> delete(String uid, String id) =>
      Api.delete('$_path/${Uri.encodeComponent(id)}');
}

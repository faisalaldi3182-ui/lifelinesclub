import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/car_wash_models.dart';
import '../models/vehicle.dart';

/// "سياراتي": users/{uid}/vehicles — العميل بس بيقرا ويكتب سياراته.
class VehicleService {
  VehicleService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('vehicles');

  Stream<List<Vehicle>> watch(String uid) => _col(uid)
      .orderBy('created_at')
      .snapshots()
      .map((s) => [for (final d in s.docs) ?Vehicle.fromFirestore(d)]);

  Future<String> add(
    String uid, {
    required String plate,
    required VehicleSize size,
    String label = '',
  }) async {
    final ref = await _col(uid).add({
      'plate': normalizePlate(plate),
      'size': size.key,
      'label': label.trim(),
      'created_at': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> delete(String uid, String id) => _col(uid).doc(id).delete();
}

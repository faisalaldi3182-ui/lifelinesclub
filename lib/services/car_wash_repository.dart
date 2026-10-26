import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/car_wash_models.dart';

/// إدارة صاحب المغسلة لبروفايلها العام وفروعها وباقاتها.
///
/// صاحب المغسلة لا يقدر يغيّر `status` (الاعتماد قرار الأدمن)، ولا يقدر
/// يكتب `wash_approved` على فرع/باقة بقيمة مختلفة عن حالة مغسلته — قواعد
/// Firestore تفرض الاتنين، وهنا بنحسبها صح من البداية.
class CarWashRepository {
  CarWashRepository({FirebaseFirestore? firestore, FirebaseStorage? storage})
    : _db = firestore ?? FirebaseFirestore.instance,
      _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _wash(String washId) =>
      _db.collection('car_washes').doc(washId);

  Stream<CarWashProfile?> watchProfile(String washId) => _wash(washId)
      .snapshots()
      .map((doc) => doc.exists ? CarWashProfile.fromFirestore(doc) : null);

  Stream<List<WashBranch>> watchBranches(String washId) => _wash(washId)
      .collection('branches')
      .orderBy('created_at')
      .snapshots()
      .map((s) => s.docs.map(WashBranch.fromFirestore).toList());

  Stream<List<WashPackage>> watchPackages(String washId) => _wash(washId)
      .collection('packages')
      .orderBy('created_at')
      .snapshots()
      .map((s) => s.docs.map(WashPackage.fromFirestore).toList());

  /// أول حفظ يُنشئ البروفايل بحالة "قيد المراجعة"؛ بعدها تحديث البيانات فقط.
  Future<void> saveProfile(
    String washId, {
    required String name,
    required String description,
    required String phone,
    required String logoUrl,
    required String coverUrl,
    required bool isOpen,
  }) async {
    final ref = _wash(washId);
    final data = {
      'name': name,
      'description': description,
      'phone': phone,
      'logo_url': logoUrl,
      'cover_url': coverUrl,
      'is_open': isOpen,
      'updated_at': FieldValue.serverTimestamp(),
    };
    final exists = (await ref.get()).exists;
    if (exists) {
      await ref.update(data);
    } else {
      await ref.set({
        ...data,
        'owner_uid': washId,
        'status': 'pending',
        'created_at': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> setOpen(String washId, {required bool isOpen}) => _wash(
    washId,
  ).update({'is_open': isOpen, 'updated_at': FieldValue.serverTimestamp()});

  /// رفع لوجو/غلاف المغسلة — مسار عام القراءة، والكتابة لصاحبها فقط.
  Future<String> uploadImage(String washId, File file, String kind) async {
    final ext = file.path.split('.').last.toLowerCase();
    final ref = _storage.ref(
      'car_wash_media/$washId/${kind}_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await ref.putFile(
      file,
      SettableMetadata(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  Future<bool> _isApproved(String washId) async =>
      (await _wash(washId).get()).data()?['status'] == 'approved';

  Future<void> saveBranch(
    String washId, {
    String? branchId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required String phone,
    required String workingHours,
    required bool isActive,
  }) async {
    final branches = _wash(washId).collection('branches');
    final data = {
      'wash_id': washId,
      'wash_approved': await _isApproved(washId),
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'phone': phone,
      'working_hours': workingHours,
      'is_active': isActive,
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (branchId == null) {
      await branches.add({...data, 'created_at': FieldValue.serverTimestamp()});
    } else {
      await branches.doc(branchId).update(data);
    }
  }

  Future<void> deleteBranch(String washId, String branchId) =>
      _wash(washId).collection('branches').doc(branchId).delete();

  Future<void> savePackage(
    String washId, {
    String? packageId,
    required String nameAr,
    required String nameEn,
    required String descriptionAr,
    required String descriptionEn,
    required PackageCategory category,
    required int washesCount,
    required int validityValue,
    required ValidityUnit validityUnit,
    required List<SizePrice> prices,
    required BranchScope branchScope,
    required bool requiresPlate,
    required bool isActive,
  }) async {
    final packages = _wash(washId).collection('packages');
    final data = {
      'wash_id': washId,
      'wash_approved': await _isApproved(washId),
      'name_ar': nameAr,
      'name_en': nameEn,
      'description_ar': descriptionAr,
      'description_en': descriptionEn,
      'category': category.name,
      'washes_count': washesCount,
      'validity_value': validityValue,
      'validity_unit': validityUnit.name,
      'prices': prices.map((p) => p.toMap()).toList(),
      'branch_scope': branchScope.name,
      'requires_plate': requiresPlate,
      'is_active': isActive,
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (packageId == null) {
      await packages.add({...data, 'created_at': FieldValue.serverTimestamp()});
    } else {
      await packages.doc(packageId).update(data);
    }
  }

  /// الباقة لا تُحذف لو اتباعت (الكروت بتشير لها) — الإيقاف يخفيها بس.
  Future<void> setPackageActive(
    String washId,
    String packageId, {
    required bool isActive,
  }) => _wash(washId).collection('packages').doc(packageId).update({
    'is_active': isActive,
    'updated_at': FieldValue.serverTimestamp(),
  });
}

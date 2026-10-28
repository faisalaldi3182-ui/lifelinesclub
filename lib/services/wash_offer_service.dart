import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/wash_offer.dart';

/// عروض المغسلة: الإرسال والحصة من السيرفر، والقراءة من Firestore.
class WashOfferService {
  WashOfferService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
    : _db = firestore ?? FirebaseFirestore.instance,
      _functionsOverride = functions;

  final FirebaseFirestore _db;
  final FirebaseFunctions? _functionsOverride;
  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  CollectionReference<Map<String, dynamic>> get _offers =>
      _db.collection('wash_offers');

  // ------------------------- المغسلة -------------------------

  /// الميزة مفعّلة للمغسلة دي؟ (قرار الإدارة)
  Stream<bool> watchEnabled(String washId) => _db
      .collection('wash_marketing')
      .doc(washId)
      .snapshots()
      .map((doc) => doc.data()?['enabled'] == true)
      .handleError((_) {});

  Stream<List<WashOffer>> watchWashOffers(String washId) => _offers
      .where('wash_id', isEqualTo: washId)
      .orderBy('created_at', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(WashOffer.fromFirestore).toList());

  Future<OfferSetup> loadSetup() async {
    final result = await _functions
        .httpsCallable('getWashOfferSetup')
        .call<Object?>();
    final data = Map<String, dynamic>.from(result.data as Map);
    final counts = Map<String, dynamic>.from(data['counts'] as Map? ?? {});
    return OfferSetup(
      quota: OfferQuota.fromMap(
        Map<String, dynamic>.from(data['quota'] as Map? ?? {}),
      ),
      counts: counts.map((k, v) => MapEntry(k, (v as num).toInt())),
      customers: [
        for (final raw in (data['customers'] as List? ?? const []))
          OfferCustomer(
            id: '${(raw as Map)['id']}',
            name: '${raw['name'] ?? ''}',
            active: raw['active'] == true,
            remaining: (raw['remaining'] as num?)?.toInt(),
          ),
      ],
    );
  }

  /// يرجّع عدد المستلمين.
  Future<int> send({
    required String title,
    required String body,
    required bool discount,
    String? discountKind,
    double? discountValue,
    String? packageId,
    required int validityDays,
    required String segment,
    List<String> customerIds = const [],
  }) async {
    final result = await _functions
        .httpsCallable('sendWashOffer')
        .call<Object?>({
          'title': title,
          'body': body,
          'type': discount ? 'discount' : 'announcement',
          if (discount) 'discountKind': discountKind,
          if (discount) 'discountValue': discountValue,
          if (discount) 'packageId': ?packageId,
          'validityDays': validityDays,
          'segment': segment,
          if (segment == 'manual') 'customerIds': customerIds,
        });
    return ((result.data as Map)['recipients'] as num).toInt();
  }

  Future<void> stop(String offerId) => _offers.doc(offerId).update({
    'status': 'stopped',
    'stopped_at': FieldValue.serverTimestamp(),
  });

  Future<OfferStats> stats(String offerId) async {
    final ref = _offers.doc(offerId);
    final results = await Future.wait([
      ref.collection('opens').count().get(),
      ref.collection('uses').count().get(),
    ]);
    return OfferStats(
      opens: results[0].count ?? 0,
      purchases: results[1].count ?? 0,
    );
  }

  // ------------------------- العميل -------------------------

  Stream<List<WashOffer>> watchMyOffers(String uid) => _offers
      .where('recipient_ids', arrayContains: uid)
      .orderBy('created_at', descending: true)
      .limit(30)
      .snapshots()
      .map((s) => s.docs.map(WashOffer.fromFirestore).toList());

  Stream<WashOffer?> watchOffer(String offerId) => _offers
      .doc(offerId)
      .snapshots()
      .map((doc) => doc.exists ? WashOffer.fromFirestore(doc) : null);

  /// العميل فتح العرض (مرة واحدة — للإحصائيات عند المغسلة).
  Future<void> markOpened(String offerId, String uid) async {
    try {
      await _offers.doc(offerId).collection('opens').doc(uid).set({
        'opened_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // متسجّل قبل كده (القواعد بتمنع التعديل) — مش مشكلة
    }
  }

  Future<bool> usedByMe(String offerId, String uid) async {
    try {
      final doc = await _offers.doc(offerId).collection('uses').doc(uid).get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  Stream<bool> watchMuted(String uid, String washId) => _db
      .collection('users')
      .doc(uid)
      .snapshots()
      .map(
        (doc) => (doc.data()?['muted_offer_washes'] as List? ?? const [])
            .contains(washId),
      );

  /// إيقاف/تشغيل عروض مغسلة معيّنة للعميل.
  Future<void> setMuted(String uid, String washId, bool muted) =>
      _db.collection('users').doc(uid).update({
        'muted_offer_washes': muted
            ? FieldValue.arrayUnion([washId])
            : FieldValue.arrayRemove([washId]),
      });
}

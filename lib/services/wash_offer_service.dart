import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../models/wash_offer.dart';

/// عروض المغسلة: الإرسال والحصة والحملات من السيرفر، والقراءة من Firestore.
class WashOfferService {
  WashOfferService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
    : _firestoreOverride = firestore,
      _functionsOverride = functions;

  final FirebaseFirestore? _firestoreOverride;
  late final FirebaseFirestore _db =
      _firestoreOverride ?? FirebaseFirestore.instance;
  final FirebaseFunctions? _functionsOverride;
  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  CollectionReference<Map<String, dynamic>> get _offers =>
      _db.collection('wash_offers');

  // ------------------------- الظهور -------------------------

  static Future<OffersAccess>? _access;
  static String? _accessUid;

  /// الموديول ظاهر للمستخدم الحالي؟ (الإدارة: مقفول / للتجربة / للكل).
  /// بيتسأل مرة لكل جلسة.
  Future<OffersAccess> access() {
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return Future.value(OffersAccess.none); // Firebase مش متهيّأ (اختبارات)
    }
    if (uid == null) return Future.value(OffersAccess.none);
    if (_access != null && _accessUid == uid) return _access!;
    _accessUid = uid;
    return _access = _functions
        .httpsCallable('getOffersAccess')
        .call<Object?>()
        .then((r) {
          final d = Map<String, dynamic>.from(r.data as Map? ?? {});
          return OffersAccess(
            customer: d['customer'] == true,
            wash: d['wash'] == true,
          );
        })
        .catchError((Object _) {
          _access = null;
          return OffersAccess.none;
        });
  }

  /// تسجيل الخروج: الحساب الجاي يتسأل من جديد.
  static void resetAccess() => _access = null;

  // ------------------------- المغسلة -------------------------

  Stream<List<WashOffer>> watchWashOffers(String washId) => _offers
      .where('wash_id', isEqualTo: washId)
      .orderBy('created_at', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(WashOffer.fromFirestore).toList());

  Stream<WashOffer?> watchOffer(String offerId) => _offers
      .doc(offerId)
      .snapshots()
      .map((doc) => doc.exists ? WashOffer.fromFirestore(doc) : null);

  Future<OfferSetup> loadSetup() async {
    final result = await _functions
        .httpsCallable('getWashOfferSetup')
        .call<Object?>();
    final data = Map<String, dynamic>.from(result.data as Map);
    final counts = Map<String, dynamic>.from(data['counts'] as Map? ?? {});
    final autos = Map<String, dynamic>.from(data['automations'] as Map? ?? {});
    return OfferSetup(
      quota: OfferQuota.fromMap(
        Map<String, dynamic>.from(data['quota'] as Map? ?? {}),
      ),
      permissions: OfferPermissions.fromMap(
        Map<String, dynamic>.from(data['permissions'] as Map? ?? {}),
      ),
      automations: {
        for (final kind in OfferAutomation.kinds)
          kind: OfferAutomation.fromMap(
            kind,
            autos[kind] == null
                ? null
                : Map<String, dynamic>.from(autos[kind] as Map),
          ),
      },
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

  /// يرجّع (عدد اللي وصلهم دلوقتي، أو null لو اتجدول) + موعد الجدولة.
  Future<({int audience, int? recipients, DateTime? scheduledAt})> send({
    required String template,
    required String type,
    required String title,
    required String body,
    String? discountKind,
    double? discountValue,
    int? bonusWashes,
    String? packageId,
    String? size,
    int? maxUses,
    String? imageUrl,
    required int validityDays,
    required String segment,
    List<String> customerIds = const [],
    DateTime? sendAt,
  }) async {
    final result = await _functions
        .httpsCallable('sendWashOffer')
        .call<Object?>({
          'template': template,
          'type': type,
          'title': title,
          'body': body,
          if (type == 'discount') 'discountKind': discountKind,
          if (type == 'discount') 'discountValue': discountValue,
          if (type == 'bonus') 'bonusWashes': bonusWashes,
          if (type != 'announcement') 'packageId': ?packageId,
          if (type != 'announcement') 'size': ?size,
          if (type != 'announcement') 'maxUses': ?maxUses,
          'imageUrl': ?imageUrl,
          'validityDays': validityDays,
          'segment': segment,
          if (segment == 'manual') 'customerIds': customerIds,
          if (sendAt != null) 'sendAt': sendAt.millisecondsSinceEpoch,
        });
    final d = Map<String, dynamic>.from(result.data as Map);
    final scheduled = (d['scheduledAt'] as num?)?.toInt();
    return (
      audience: (d['audience'] as num?)?.toInt() ?? 0,
      recipients: (d['recipients'] as num?)?.toInt(),
      scheduledAt: scheduled == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(scheduled),
    );
  }

  Future<void> saveAutomations(Map<String, OfferAutomation> automations) =>
      _functions.httpsCallable('saveWashAutomations').call<Object?>({
        'automations': automations.map((k, v) => MapEntry(k, v.toCallable())),
      });

  /// صورة عرض خاصة (لو الإدارة سامحة) — في مساحة المغسلة نفسها.
  Future<String> uploadImage(String washId, File file) async {
    final ext = file.path.split('.').last.toLowerCase();
    final ref = FirebaseStorage.instance.ref(
      'car_wash_media/$washId/offer_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await ref.putFile(
      file,
      SettableMetadata(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  Future<void> stop(String offerId) => _offers.doc(offerId).update({
    'status': 'stopped',
    'stopped_at': FieldValue.serverTimestamp(),
  });

  // ------------------------- العميل -------------------------

  Stream<List<WashOffer>> watchMyOffers(String uid) => _offers
      .where('recipient_ids', arrayContains: uid)
      .orderBy('created_at', descending: true)
      .limit(30)
      .snapshots()
      .map((s) => s.docs.map(WashOffer.fromFirestore).toList());

  /// العميل فتح العرض (مرة واحدة — "فتحوه" عند المغسلة).
  Future<void> markOpened(String offerId, String uid) async {
    try {
      await _offers.doc(offerId).collection('opens').doc(uid).set({
        'opened_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // متسجّل قبل كده (القواعد بتمنع التعديل) — مش مشكلة
    }
  }

  Future<void> report(String offerId, String uid, String reason) =>
      _offers.doc(offerId).collection('reports').doc(uid).set({
        'reason': reason.trim().length > 200
            ? reason.trim().substring(0, 200)
            : reason.trim(),
        'reported_at': FieldValue.serverTimestamp(),
      });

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

/// عروض العميل السارية — مصدر واحد للتطبيق كله: بانر الرئيسية، شارة
/// "مع عرضك" على الباقات، وتطبيق العرض تلقائياً وقت الشراء.
class OfferBook {
  OfferBook._();

  static final ValueNotifier<List<WashOffer>> live = ValueNotifier(const []);
  static StreamSubscription<List<WashOffer>>? _sub;
  static String? _uid;

  /// يبدأ المتابعة لو الموديول ظاهر للعميل (بيتنادى من الرئيسية).
  static Future<void> start({WashOfferService? service}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid == _uid) return;
    final s = service ?? WashOfferService();
    final access = await s.access();
    if (!access.customer) return;
    _uid = uid;
    await _sub?.cancel();
    _sub = s
        .watchMyOffers(uid)
        .listen(
          (all) => live.value = all
              .where((o) => o.isLive && o.hasBenefit)
              .toList(growable: false),
          onError: (Object _) {},
        );
  }

  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _uid = null;
    live.value = const [];
  }

  /// أحسن عرض ساري للباقة دي (غسلات هدية أولاً، ثم أكبر خصم).
  static WashOffer? bestFor({
    required String washId,
    required String packageId,
    String? size,
    double? price,
  }) {
    final matches = live.value
        .where((o) => o.washId == washId && o.appliesTo(packageId, size: size))
        .toList();
    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      if (a.isBonus != b.isBonus) return a.isBonus ? -1 : 1;
      if (a.isBonus) return (b.bonusWashes ?? 0).compareTo(a.bonusWashes ?? 0);
      final p = price ?? 100;
      return a.discountedPrice(p).compareTo(b.discountedPrice(p));
    });
    return matches.first;
  }
}

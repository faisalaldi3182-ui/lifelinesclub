import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../models/wash_offer.dart';
import 'me_service.dart';

/// عروض المغسلة: الإرسال والحصة والحملات والقراءة — كله من السيرفر.
class WashOfferService {
  WashOfferService();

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
    return _access = Api.get('/v1/offers/access')
        .then((d) => OffersAccess(
              customer: d['customer'] == true,
              wash: d['wash'] == true,
            ))
        .catchError((Object _) {
          _access = null;
          return OffersAccess.none;
        });
  }

  /// تسجيل الخروج: الحساب الجاي يتسأل من جديد.
  static void resetAccess() => _access = null;

  static List<WashOffer> _offers(Map<String, dynamic> json) =>
      apiDocs(json['offers']).map(WashOffer.fromFirestore).toList();

  // ------------------------- المغسلة -------------------------

  Stream<List<WashOffer>> watchWashOffers(String washId) =>
      liveQuery(() async => _offers(await Api.get('/v1/wash/offers')));

  Future<WashOffer?> _offer(String offerId) async {
    try {
      final json = await Api.get('/v1/offers/${Uri.encodeComponent(offerId)}');
      final o = json['offer'];
      return o is Map ? WashOffer.fromFirestore(ApiDoc.fromJson(Map<String, dynamic>.from(o))) : null;
    } on ApiException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  Stream<WashOffer?> watchOffer(String offerId) => liveQuery(() => _offer(offerId));

  Future<OfferSetup> loadSetup() async {
    final data = await Api.get('/v1/wash/offers/setup');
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
    final d = await Api.post('/v1/wash/offers', {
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
      Api.put('/v1/wash/offers/automations', {
        'automations': automations.map((k, v) => MapEntry(k, v.toCallable())),
      });

  /// صورة عرض خاصة (لو الإدارة سامحة) — في مساحة المغسلة نفسها.
  Future<String> uploadImage(String washId, File file) async {
    final res = await Api.uploadFile('wash_offer', file);
    return '${res['url']}';
  }

  Future<void> stop(String offerId) =>
      Api.post('/v1/wash/offers/${Uri.encodeComponent(offerId)}/stop');

  // ------------------------- العميل -------------------------

  Stream<List<WashOffer>> watchMyOffers(String uid) =>
      liveQuery(() async => _offers(await Api.get('/v1/offers')), every: const Duration(minutes: 2));

  /// العميل فتح العرض (مرة واحدة — "فتحوه" عند المغسلة).
  Future<void> markOpened(String offerId, String uid) async {
    try {
      await Api.post('/v1/offers/${Uri.encodeComponent(offerId)}/open');
    } catch (_) {
      // مش مهم لو فشل — ده عدّاد بس
    }
  }

  Future<void> report(String offerId, String uid, String reason) =>
      Api.post('/v1/offers/${Uri.encodeComponent(offerId)}/report', {
        'reason': reason.trim().length > 200
            ? reason.trim().substring(0, 200)
            : reason.trim(),
      });

  Future<bool> usedByMe(String offerId, String uid) async {
    try {
      final json = await Api.get('/v1/offers/${Uri.encodeComponent(offerId)}');
      return (json['offer'] as Map?)?['used_by_me'] == true;
    } catch (_) {
      return false;
    }
  }

  Stream<bool> watchMuted(String uid, String washId) => MeService.watch().map(
    (user) => (user?['muted_offer_washes'] as List? ?? const []).contains(washId),
  );

  /// إيقاف/تشغيل عروض مغسلة معيّنة للعميل.
  Future<void> setMuted(String uid, String washId, bool muted) =>
      Api.put('/v1/offers/muted/${Uri.encodeComponent(washId)}', {'muted': muted});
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

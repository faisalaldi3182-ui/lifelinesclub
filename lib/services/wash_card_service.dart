import 'dart:math';

import 'package:easy_localization/easy_localization.dart';

import '../core/api/api_client.dart';
import '../models/wash_card.dart';

/// سيارة العميل على الكارت (من "سياراتي" وقت الشراء).
class CardVehicle {
  const CardVehicle({
    required this.makeAr,
    required this.makeEn,
    required this.model,
    required this.year,
    required this.color,
  });

  final String makeAr;
  final String makeEn;
  final String model;
  final int? year;

  /// مفتاح اللون (vehicles.color_KEY).
  final String color;

  /// "تويوتا كامري 2022 • أبيض".
  String describe(String languageCode) {
    final make = languageCode == 'ar'
        ? (makeAr.isNotEmpty ? makeAr : makeEn)
        : (makeEn.isNotEmpty ? makeEn : makeAr);
    final car = [make, model, if (year != null) '$year']
        .where((s) => s.isNotEmpty)
        .join(' ');
    return color.isEmpty ? car : '$car • ${'vehicles.color_$color'.tr()}';
  }

  static CardVehicle? fromMap(Object? raw) {
    if (raw is! Map) return null;
    return CardVehicle(
      makeAr: '${raw['make_ar'] ?? ''}',
      makeEn: '${raw['make_en'] ?? ''}',
      model: '${raw['model'] ?? ''}',
      year: (raw['year'] as num?)?.toInt(),
      color: '${raw['color'] ?? ''}',
    );
  }
}

/// كارت كما يراه موظف المغسلة بعد المسح (من `lookupWashCard`).
class ScannedCard {
  const ScannedCard({
    required this.id,
    required this.customerName,
    required this.customerPhone,
    required this.packageNameAr,
    required this.packageNameEn,
    required this.size,
    required this.plate,
    required this.washesTotal,
    required this.washesRemaining,
    required this.expiresAt,
    required this.branchScope,
    required this.branchId,
    required this.branchName,
    required this.status,
    required this.shortCode,
    this.vehicle,
    this.isTest = false,
    this.isPlatform = false,
    this.washValue = 0,
    this.maxPerWash = 0,
    this.usedHere = 0,
    this.recentRepeatMinutes,
    this.itemKind = 'package',
    this.quantity = 1,
  });

  /// package | product | offer — المنتج والعرض قسيمة بتتسلّم مرة واحدة.
  final String itemKind;
  final int quantity;

  bool get isVoucher => itemKind != 'package';

  final String id;
  final String customerName;
  final String customerPhone;
  final String packageNameAr;
  final String packageNameEn;
  final String size;
  final String? plate;

  /// ماركة/موديل/لون السيارة (للكروت اللي اتشرت بسيارة من "سياراتي").
  final CardVehicle? vehicle;
  final int washesTotal;
  final int washesRemaining;
  final DateTime? expiresAt;
  final String branchScope;
  final String? branchId;
  final String? branchName;

  /// active | used_up | expired | cancelled
  final String status;
  final String shortCode;

  /// كارت من البوابة التجريبية (مش مدفوع فعلاً).
  final bool isTest;

  /// كارت عرض "لايف لاينز" (يشتغل في كل المغاسل).
  final bool isPlatform;

  /// اللي بيتضاف لمحفظة المغسلة مع كل غسلة من كارت لايف لاينز.
  final double washValue;

  /// الحد في كل مغسلة، وعدد اللي اتغسل منه هنا قبل كده.
  final int maxPerWash;
  final int usedHere;

  /// اتسجلت عليه غسلة في نفس المغسلة من كام دقيقة (تحذير من التكرار).
  final int? recentRepeatMinutes;

  bool get canRedeem => status == 'active';

  factory ScannedCard.fromMap(Map<String, dynamic> m) => ScannedCard(
    id: '${m['id']}',
    customerName: '${m['customerName'] ?? ''}',
    customerPhone: '${m['customerPhone'] ?? ''}',
    packageNameAr: '${m['packageNameAr'] ?? ''}',
    packageNameEn: '${m['packageNameEn'] ?? ''}',
    size: '${m['size'] ?? ''}',
    plate: m['plate']?.toString(),
    vehicle: CardVehicle.fromMap(m['vehicle']),
    washesTotal: (m['washesTotal'] as num?)?.toInt() ?? 0,
    washesRemaining: (m['washesRemaining'] as num?)?.toInt() ?? 0,
    expiresAt: m['expiresAt'] is num
        ? DateTime.fromMillisecondsSinceEpoch((m['expiresAt'] as num).toInt())
        : null,
    branchScope: '${m['branchScope'] ?? 'all'}',
    branchId: m['branchId']?.toString(),
    branchName: m['branchName']?.toString(),
    status: '${m['status'] ?? 'active'}',
    shortCode: '${m['shortCode'] ?? ''}',
    isTest: m['isTest'] == true,
    isPlatform: m['isPlatform'] == true,
    washValue: (m['washValue'] as num?)?.toDouble() ?? 0,
    maxPerWash: (m['maxPerWash'] as num?)?.toInt() ?? 0,
    usedHere: (m['usedHere'] as num?)?.toInt() ?? 0,
    recentRepeatMinutes: (m['recentRepeatMinutes'] as num?)?.toInt(),
    itemKind: '${m['itemKind'] ?? 'package'}',
    quantity: (m['quantity'] as num?)?.toInt() ?? 1,
  );
}

class BranchOption {
  const BranchOption(this.id, this.name);
  final String id;
  final String name;
}

class CardLookup {
  const CardLookup({required this.card, required this.branches});
  final ScannedCard card;
  final List<BranchOption> branches;
}

class RedeemResult {
  const RedeemResult({required this.remaining, required this.washesTotal});
  final int remaining;
  final int washesTotal;
}

/// كروت العميل + البحث والخصم من ناحية المغسلة (عبر الـ API).
class WashCardService {
  WashCardService();

  static List<WashCard> _cards(Map<String, dynamic> json) =>
      apiDocs(json['cards']).map(WashCard.fromFirestore).toList();

  static List<WashRedemption> _redemptions(Map<String, dynamic> json) =>
      apiDocs(json['redemptions']).map(WashRedemption.fromFirestore).toList();

  /// العميل يفعّل كود عرض من مسوق ← رقم كارت لايف لاينز الجديد. يرمي
  /// [ApiException] برسالة جاهزة للعرض لو الكود مرفوض.
  Future<String> activateCoupon(String code) async {
    final data = await Api.post('/v1/coupons/activate', {'code': code.trim()});
    return '${data['cardId']}';
  }

  /// كروت العميل: الشغالة أولاً، ثم الأحدث.
  Stream<List<WashCard>> watchMyCards(String uid) => liveQuery(() async {
    final now = DateTime.now();
    final cards = _cards(await Api.get('/v1/cards'));
    cards.sort((a, b) {
      final aActive = a.statusAt(now) == WashCardStatus.active ? 0 : 1;
      final bActive = b.statusAt(now) == WashCardStatus.active ? 0 : 1;
      if (aActive != bActive) return aActive - bActive;
      return (b.purchasedAt ?? DateTime(0)).compareTo(a.purchasedAt ?? DateTime(0));
    });
    return cards;
  });

  Stream<List<WashRedemption>> watchRedemptions(String cardId) => liveQuery(
    () async => _redemptions(await Api.get('/v1/cards/${Uri.encodeComponent(cardId)}/redemptions')),
  );

  /// كروت المغسلة (اللي اتباعت منها أو اتمنحت) — "عملائي" عند صاحب المغسلة.
  /// الكروت التجريبية بتظهر كمان بعلامة "تجريبي".
  Stream<List<WashCard>> watchWashCards(String washId) => liveQuery(() async {
    final cards = _cards(await Api.get('/v1/wash/cards'));
    cards.sort((a, b) => (b.purchasedAt ?? DateTime(0)).compareTo(a.purchasedAt ?? DateTime(0)));
    return cards;
  });

  /// كل الغسلات اللي اتسجلت في المغسلة (كروتها + كروت عروض لايف لاينز)،
  /// الأحدث الأول.
  Stream<List<WashRedemption>> watchWashRedemptions(
    String washId, {
    int limit = 300,
  }) => liveQuery(
    () async => _redemptions(await Api.get('/v1/wash/redemptions', query: {'limit': limit})),
  );

  /// المغسلة مسحت QR أو كتبت الكود القصير.
  Future<CardLookup> lookup(String code) async {
    final data = await Api.post('/v1/wash/cards/lookup', {'code': code});
    return CardLookup(
      card: ScannedCard.fromMap(Map<String, dynamic>.from(data['card'] as Map)),
      branches: [
        for (final b in (data['branches'] as List? ?? const []))
          BranchOption('${(b as Map)['id']}', '${b['name'] ?? ''}'),
      ],
    );
  }

  /// [requestId] ثابت لنفس المحاولة — السيرفر ما يخصمش مرتين بيه.
  Future<RedeemResult> redeem({
    required String cardId,
    required String branchId,
    required String requestId,
    bool confirmRepeat = false,
  }) async {
    final data = await Api.post('/v1/wash/cards/${Uri.encodeComponent(cardId)}/redeem', {
      'branchId': branchId,
      'requestId': requestId,
      if (confirmRepeat) 'confirmRepeat': true,
    });
    return RedeemResult(
      remaining: (data['remaining'] as num).toInt(),
      washesTotal: (data['washesTotal'] as num).toInt(),
    );
  }

  /// كارت واحد (العدّاد بيتحدّث كل 10 ثواني والكارت مفتوح، عشان العميل
  /// يشوف الغسلة أول ما المغسلة تسجّلها).
  Stream<WashCard?> watchCard(String cardId) => liveQuery(() async {
    try {
      final json = await Api.get('/v1/cards/${Uri.encodeComponent(cardId)}');
      final card = json['card'];
      return card is Map ? WashCard.fromFirestore(ApiDoc.fromJson(Map<String, dynamic>.from(card))) : null;
    } on ApiException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }, every: const Duration(seconds: 10));

  static String newRequestId() {
    final random = Random.secure();
    return List.generate(
      20,
      (_) => random.nextInt(36).toRadixString(36),
    ).join();
  }
}

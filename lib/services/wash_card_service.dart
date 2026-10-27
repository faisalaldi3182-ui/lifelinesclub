import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/wash_card.dart';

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
    this.isTest = false,
    this.isPlatform = false,
    this.washValue = 0,
    this.maxPerWash = 0,
    this.usedHere = 0,
    this.recentRepeatMinutes,
  });

  final String id;
  final String customerName;
  final String customerPhone;
  final String packageNameAr;
  final String packageNameEn;
  final String size;
  final String? plate;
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

/// كروت العميل + البحث والخصم من ناحية المغسلة (عبر Cloud Functions).
class WashCardService {
  WashCardService({FirebaseFirestore? firestore, FirebaseFunctions? functions})
    : _db = firestore ?? FirebaseFirestore.instance,
      _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// العميل يفعّل كود عرض من مسوق ← رقم كارت لايف لاينز الجديد. يرمي
  /// [FirebaseFunctionsException] برسالة جاهزة للعرض لو الكود مرفوض.
  Future<String> activateCoupon(String code) async {
    final result = await _functions
        .httpsCallable('activateWashCoupon')
        .call<Object?>({'code': code.trim()});
    return '${Map<String, dynamic>.from(result.data as Map)['cardId']}';
  }

  /// كروت العميل: الشغالة أولاً، ثم الأحدث.
  Stream<List<WashCard>> watchMyCards(String uid) => _db
      .collection('wash_cards')
      .where('customer_id', isEqualTo: uid)
      .snapshots()
      .map((s) {
        final now = DateTime.now();
        final cards = s.docs.map(WashCard.fromFirestore).toList();
        cards.sort((a, b) {
          final aActive = a.statusAt(now) == WashCardStatus.active ? 0 : 1;
          final bActive = b.statusAt(now) == WashCardStatus.active ? 0 : 1;
          if (aActive != bActive) return aActive - bActive;
          return (b.purchasedAt ?? DateTime(0)).compareTo(
            a.purchasedAt ?? DateTime(0),
          );
        });
        return cards;
      });

  Stream<List<WashRedemption>> watchRedemptions(String cardId) => _db
      .collection('wash_cards')
      .doc(cardId)
      .collection('redemptions')
      .orderBy('at', descending: true)
      .snapshots()
      .map((s) => s.docs.map(WashRedemption.fromFirestore).toList());

  /// كروت المغسلة (اللي اتباعت منها أو اتمنحت) — "عملائي" عند صاحب المغسلة.
  Stream<List<WashCard>> watchWashCards(String washId) => _db
      .collection('wash_cards')
      .where('wash_id', isEqualTo: washId)
      .snapshots()
      .map((s) {
        final cards = s.docs
            .map(WashCard.fromFirestore)
            .where((c) => !c.isTest)
            .toList();
        cards.sort(
          (a, b) => (b.purchasedAt ?? DateTime(0)).compareTo(
            a.purchasedAt ?? DateTime(0),
          ),
        );
        return cards;
      });

  /// كل الغسلات اللي اتسجلت في المغسلة (كروتها + كروت عروض لايف لاينز)،
  /// الأحدث الأول.
  Stream<List<WashRedemption>> watchWashRedemptions(
    String washId, {
    int limit = 300,
  }) => _db
      .collectionGroup('redemptions')
      .where('wash_id', isEqualTo: washId)
      .orderBy('at', descending: true)
      .limit(limit)
      .snapshots()
      .map(
        (s) => s.docs
            .map(WashRedemption.fromFirestore)
            .where((r) => !r.isTest && !r.simulated)
            .toList(),
      );

  /// المغسلة مسحت QR أو كتبت الكود القصير.
  Future<CardLookup> lookup(String code) async {
    final result = await _functions
        .httpsCallable('lookupWashCard')
        .call<Object?>({'code': code});
    final data = Map<String, dynamic>.from(result.data as Map);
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
    final result = await _functions
        .httpsCallable('redeemWashCard')
        .call<Object?>({
          'cardId': cardId,
          'branchId': branchId,
          'requestId': requestId,
          if (confirmRepeat) 'confirmRepeat': true,
        });
    final data = Map<String, dynamic>.from(result.data as Map);
    return RedeemResult(
      remaining: (data['remaining'] as num).toInt(),
      washesTotal: (data['washesTotal'] as num).toInt(),
    );
  }

  /// كارت واحد لحظياً (العدّاد بيتحدّث أول ما غسلة تتسجّل).
  Stream<WashCard?> watchCard(String cardId) => _db
      .collection('wash_cards')
      .doc(cardId)
      .snapshots()
      .map((d) => d.exists ? WashCard.fromFirestore(d) : null);

  static String newRequestId() {
    final random = Random.secure();
    return List.generate(
      20,
      (_) => random.nextInt(36).toRadixString(36),
    ).join();
  }
}

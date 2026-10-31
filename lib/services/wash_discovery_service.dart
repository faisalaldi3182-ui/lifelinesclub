import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import '../models/car_wash_models.dart';
import 'geohash.dart';

/// مغسلة معروضة للعميل: بياناتها + فروعها وباقاتها الشغالة + أقرب فرع له.
class NearbyWash {
  NearbyWash({
    required this.wash,
    required this.branches,
    required this.packages,
    required this.nearestBranch,
    required this.distanceKm,
    required this.position,
  });

  final CarWashProfile wash;

  /// الفروع الشغالة، الأقرب أولاً.
  final List<WashBranch> branches;

  /// الباقات المتاحة للبيع، الأرخص أولاً.
  final List<WashPackage> packages;
  final WashBranch? nearestBranch;

  /// `null` لو موقع العميل غير معروف.
  final double? distanceKm;

  /// موقع العميل وقت التحميل (لحساب مسافة كل فرع في بروفايل المغسلة).
  final Position? position;

  double? get minPrice {
    final prices = packages.map((p) => p.minPrice).whereType<double>();
    return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
  }

  /// المسافة من العميل لفرع معيّن (`null` لو الموقع غير معروف).
  double? distanceTo(WashBranch branch) => position == null
      ? null
      : Geolocator.distanceBetween(
              position!.latitude,
              position!.longitude,
              branch.latitude,
              branch.longitude,
            ) /
            1000;
}

/// باقة في تبويب "الباقات" مع المغسلة اللي بتقدمها.
class PackageListing {
  const PackageListing({required this.package, required this.wash});

  final WashPackage package;
  final NearbyWash wash;
}

class WashCatalog {
  const WashCatalog({required this.washes, required this.position});

  /// المغاسل الظاهرة، الأقرب أولاً (أو بالاسم لو الموقع غير معروف).
  final List<NearbyWash> washes;
  final Position? position;

  /// كل الباقات، مرتبة بقرب المغسلة اللي بتقدمها ثم بالسعر.
  List<PackageListing> get packages => [
    for (final wash in washes)
      for (final package in wash.packages)
        PackageListing(package: package, wash: wash),
  ];

  static const empty = WashCatalog(washes: [], position: null);
}

/// يجيب المغاسل القريبة من العميل بس (مش كل المغاسل): الفروع اللي جوه دايرة
/// حواليه بالـ geohash، وبعدين مغاسلها وباقاتها. كده عدد القراءات وسرعة
/// الشاشة ثابتين مهما زاد عدد المغاسل في المملكة.
class WashDiscoveryService {
  WashDiscoveryService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// الدايرة الأولى، ولو ما لقيناش فيها حاجة نوسّع للتانية.
  static const searchRadiiKm = [50.0, 200.0];

  /// أقصى عدد مغاسل في الشاشة (الأقرب).
  static const maxWashes = 40;

  /// whereIn في Firestore بياخد 30 قيمة بالكتير.
  static const _inLimit = 30;

  /// موقع العميل لو سمح بالـ GPS — وإلا `null` (والترتيب بالاسم).
  static Future<Position?> currentPosition({bool ask = true}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<WashCatalog> load({Position? position}) async {
    var washIds = position == null
        ? <String>[]
        : await _nearbyWashIds(position);
    // من غير موقع (أو مفيش مغاسل في نطاق 200 كم): قايمة محدودة بالاسم
    if (washIds.isEmpty) washIds = await _someWashIds();
    if (washIds.isEmpty) {
      return WashCatalog(washes: const [], position: position);
    }

    final chunks = [
      for (var i = 0; i < washIds.length; i += _inLimit)
        washIds.sublist(i, math.min(i + _inLimit, washIds.length)),
    ];
    final (washSnaps, branchDocs, packageDocs) = await (
      // get لكل مغسلة: القواعد بتسمح بقراية المعتمدة بس، والمعلّقة بترجع رفض
      Future.wait(
        washIds.map(
          (id) => _db
              .collection('car_washes')
              .doc(id)
              .get()
              .then<DocumentSnapshot<Map<String, dynamic>>?>((d) => d)
              .catchError((_) => null),
        ),
      ),
      _inChunks('branches', chunks),
      _inChunks('packages', chunks),
    ).wait;
    final washDocs = washSnaps
        .whereType<DocumentSnapshot<Map<String, dynamic>>>()
        .where((d) => d.exists && d.data()?['status'] == 'approved');

    final branchesByWash = <String, List<WashBranch>>{};
    for (final doc in branchDocs) {
      final branch = WashBranch.fromFirestore(doc);
      if (!branch.isActive) continue;
      final washId = branch.washId.isEmpty
          ? doc.reference.parent.parent!.id
          : branch.washId;
      branchesByWash.putIfAbsent(washId, () => []).add(branch);
    }
    final packagesByWash = <String, List<WashPackage>>{};
    for (final doc in packageDocs) {
      final package = WashPackage.fromFirestore(doc);
      if (!package.isActive || package.prices.isEmpty) continue;
      final washId = package.washId.isEmpty
          ? doc.reference.parent.parent!.id
          : package.washId;
      packagesByWash.putIfAbsent(washId, () => []).add(package);
    }

    double? distance(WashBranch b) => position == null
        ? null
        : Geolocator.distanceBetween(
                position.latitude,
                position.longitude,
                b.latitude,
                b.longitude,
              ) /
              1000;

    final washes = <NearbyWash>[];
    for (final doc in washDocs) {
      final wash = CarWashProfile.fromFirestore(doc);
      final branches = List.of(branchesByWash[wash.id] ?? const <WashBranch>[]);
      final packages = List.of(
        packagesByWash[wash.id] ?? const <WashPackage>[],
      );
      // مغسلة من غير فرع أو باقة ما تظهرش (مفيش حاجة العميل يشتريها)
      if (branches.isEmpty || packages.isEmpty) continue;

      branches.sort((a, b) => (distance(a) ?? 0).compareTo(distance(b) ?? 0));
      packages.sort((a, b) => (a.minPrice ?? 0).compareTo(b.minPrice ?? 0));
      washes.add(
        NearbyWash(
          wash: wash,
          branches: branches,
          packages: packages,
          nearestBranch: branches.first,
          distanceKm: distance(branches.first),
          position: position,
        ),
      );
    }

    washes.sort((a, b) {
      final da = a.distanceKm;
      final db = b.distanceKm;
      if (da != null && db != null) return da.compareTo(db);
      return a.wash.name.compareTo(b.wash.name);
    });
    return WashCatalog(washes: washes, position: position);
  }

  /// أقرب [maxWashes] مغسلة ليها فرع شغال جوه الدايرة — بنوسّع الدايرة لو
  /// الأولى فاضية.
  Future<List<String>> _nearbyWashIds(Position position) async {
    for (final radiusKm in searchRadiiKm) {
      final bounds = geohashQueryBounds(
        position.latitude,
        position.longitude,
        radiusKm * 1000,
      );
      final snaps = await Future.wait(
        bounds.map(
          (b) => _db
              .collectionGroup('branches')
              .where('wash_approved', isEqualTo: true)
              .orderBy('geohash')
              .startAt([b.$1])
              .endAt([b.$2])
              .get(),
        ),
      );
      final nearest = <String, double>{};
      for (final doc in snaps.expand((s) => s.docs)) {
        final branch = WashBranch.fromFirestore(doc);
        if (!branch.isActive) continue;
        final km =
            Geolocator.distanceBetween(
              position.latitude,
              position.longitude,
              branch.latitude,
              branch.longitude,
            ) /
            1000;
        if (km > radiusKm) continue;
        final washId = branch.washId.isEmpty
            ? doc.reference.parent.parent!.id
            : branch.washId;
        if (km < (nearest[washId] ?? double.infinity)) nearest[washId] = km;
      }
      if (nearest.isNotEmpty) {
        final ids = nearest.keys.toList()
          ..sort((a, b) => nearest[a]!.compareTo(nearest[b]!));
        return ids.take(maxWashes).toList();
      }
    }
    return const [];
  }

  /// من غير موقع: أول [maxWashes] مغسلة معتمدة (والترتيب بالاسم بعدين).
  Future<List<String>> _someWashIds() async {
    final snap = await _db
        .collection('car_washes')
        .where('status', isEqualTo: 'approved')
        .limit(maxWashes)
        .get();
    return snap.docs.map((d) => d.id).toList();
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _inChunks(
    String group,
    List<List<String>> chunks,
  ) async {
    final snaps = await Future.wait(
      chunks.map(
        (ids) => _db
            .collectionGroup(group)
            .where('wash_approved', isEqualTo: true)
            .where('wash_id', whereIn: ids)
            .get(),
      ),
    );
    return [for (final s in snaps) ...s.docs];
  }

  /// مغسلة واحدة بفروعها وباقاتها الشغالة (لفتح عرض المغسلة) — `null`
  /// لو مش معتمدة أو ما عندهاش حاجة تتباع.
  Future<NearbyWash?> loadWash(String washId) async {
    final ref = _db.collection('car_washes').doc(washId);
    final results = await Future.wait([
      ref.collection('branches').where('wash_approved', isEqualTo: true).get(),
      ref.collection('packages').where('wash_approved', isEqualTo: true).get(),
    ]);
    final washDoc = await ref.get();
    if (!washDoc.exists) return null;
    final wash = CarWashProfile.fromFirestore(washDoc);
    final branches = results[0].docs
        .map(WashBranch.fromFirestore)
        .where((b) => b.isActive)
        .toList();
    final packages =
        results[1].docs
            .map(WashPackage.fromFirestore)
            .where((p) => p.isActive && p.prices.isNotEmpty)
            .toList()
          ..sort((a, b) => (a.minPrice ?? 0).compareTo(b.minPrice ?? 0));
    if (branches.isEmpty || packages.isEmpty) return null;
    return NearbyWash(
      wash: wash,
      branches: branches,
      packages: packages,
      nearestBranch: branches.first,
      distanceKm: null,
      position: null,
    );
  }
}

/// "1.2 كم" / "850 م" — مشتركة بين كل شاشات العميل.
String formatDistance(
  double km, {
  required String kmUnit,
  required String mUnit,
}) {
  if (km < 1) return '${(km * 1000).round()} $mUnit';
  return '${km < 10 ? km.toStringAsFixed(1) : km.round()} $kmUnit';
}

String formatPrice(double price) => price == price.roundToDouble()
    ? price.toInt().toString()
    : price.toStringAsFixed(2);

import 'package:geolocator/geolocator.dart';

import '../core/api/api_client.dart';
import '../models/car_wash_models.dart';

/// مغسلة معروضة للعميل: بياناتها + فروعها وباقاتها الشغالة + أقرب فرع له.
class NearbyWash {
  NearbyWash({
    required this.wash,
    required this.branches,
    required List<WashPackage> packages,
    required this.nearestBranch,
    required this.distanceKm,
    required this.position,
  }) : items = packages,
       packages = [
         for (final p in packages)
           if (p.isPackage && p.serviceCategory == 'wash') p,
       ];

  final CarWashProfile wash;

  /// الفروع الشغالة، الأقرب أولاً.
  final List<WashBranch> branches;

  /// كل اللي المركز بيبيعه (باقات + منتجات + عروض في كل الفئات)، الأرخص أولاً.
  final List<WashPackage> items;

  /// باقات الغسيل بس (الشاشات القديمة: "الباقات القريبة" وغيرها).
  final List<WashPackage> packages;

  /// غير باقات الغسيل: منتجات وعروض وباقات الفئات التانية.
  List<WashPackage> get otherItems => [
    for (final p in items)
      if (!(p.isPackage && p.serviceCategory == 'wash')) p,
  ];

  /// المركز بيقدّم الفئة دي؟
  bool offers(String category) =>
      items.any((p) => p.serviceCategory == category);
  final WashBranch? nearestBranch;

  /// `null` لو موقع العميل غير معروف.
  final double? distanceKm;

  /// موقع العميل وقت التحميل (لحساب مسافة كل فرع في بروفايل المغسلة).
  final Position? position;

  double? get minPrice {
    final prices = items.map((p) => p.minPrice).whereType<double>();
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

/// باقة / منتج / عرض مع المركز اللي بيقدّمه.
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

  /// باقات الغسيل، مرتبة بقرب المغسلة اللي بتقدمها ثم بالسعر.
  List<PackageListing> get packages => [
    for (final wash in washes)
      for (final package in wash.packages)
        PackageListing(package: package, wash: wash),
  ];

  /// المراكز اللي عندها باقات غسيل ("المغاسل القريبة").
  List<NearbyWash> get washCenters => [
    for (final w in washes)
      if (w.packages.isNotEmpty) w,
  ];

  /// كل العناصر في فئة (الأقرب ثم الأرخص).
  List<PackageListing> itemsIn(String category) => [
    for (final wash in washes)
      for (final item in wash.items)
        if (item.serviceCategory == category)
          PackageListing(package: item, wash: wash),
  ];

  /// الفئات اللي فيها حاجة قريبة من العميل.
  Set<String> get availableCategories => {
    for (final w in washes)
      for (final i in w.items) i.serviceCategory,
  };

  static const empty = WashCatalog(washes: [], position: null);
}

/// يجيب المغاسل القريبة من العميل بس (مش كل المغاسل): السيرفر بيدوّر على
/// الفروع اللي جوه دايرة حواليه ويرجّع مغاسلها وفروعها وعناصرها في طلب
/// واحد. كده سرعة الشاشة ثابتة مهما زاد عدد المغاسل.
class WashDiscoveryService {
  WashDiscoveryService();

  /// الدايرة الأولى، ولو ما لقيناش فيها حاجة نوسّع للتانية (على السيرفر).
  static const searchRadiiKm = [50.0, 200.0];

  /// أقصى عدد مغاسل في الشاشة (الأقرب).
  static const maxWashes = 40;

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

  /// مغسلة من رد السيرفر ← فروعها الشغالة وعناصرها المتاحة، أو `null` لو
  /// ما عندهاش حاجة تتباع.
  static NearbyWash? _build(Map<String, dynamic> raw, Position? position) {
    final center = raw['center'];
    if (center is! Map) return null;
    final wash = CarWashProfile.fromFirestore(ApiDoc.fromJson(Map<String, dynamic>.from(center)));
    final now = DateTime.now();
    final branches = apiDocs(raw['branches'])
        .map(WashBranch.fromFirestore)
        .where((b) => b.isActive)
        .toList();
    final packages = apiDocs(raw['items'])
        .map(WashPackage.fromFirestore)
        .where((p) => p.isActive && p.prices.isNotEmpty && p.isAvailableAt(now))
        .toList();
    // مغسلة من غير فرع أو باقة ما تظهرش (مفيش حاجة العميل يشتريها)
    if (branches.isEmpty || packages.isEmpty) return null;

    double? distance(WashBranch b) => position == null
        ? null
        : Geolocator.distanceBetween(
                position.latitude,
                position.longitude,
                b.latitude,
                b.longitude,
              ) /
              1000;

    branches.sort((a, b) => (distance(a) ?? 0).compareTo(distance(b) ?? 0));
    packages.sort((a, b) => (a.minPrice ?? 0).compareTo(b.minPrice ?? 0));
    return NearbyWash(
      wash: wash,
      branches: branches,
      packages: packages,
      nearestBranch: branches.first,
      distanceKm: distance(branches.first),
      position: position,
    );
  }

  Future<WashCatalog> load({Position? position}) async {
    final json = await Api.get('/v1/catalog/nearby', query: {
      'lat': position?.latitude,
      'lng': position?.longitude,
    });
    final washes = [
      for (final raw in listOf(json, 'washes')) ?_build(raw, position),
    ];
    washes.sort((a, b) {
      final da = a.distanceKm;
      final db = b.distanceKm;
      if (da != null && db != null) return da.compareTo(db);
      return a.wash.name.compareTo(b.wash.name);
    });
    return WashCatalog(washes: washes, position: position);
  }

  /// مغسلة واحدة بفروعها وباقاتها الشغالة (لفتح عرض المغسلة) — `null`
  /// لو مش معتمدة أو ما عندهاش حاجة تتباع.
  Future<NearbyWash?> loadWash(String washId) async {
    try {
      final json = await Api.get('/v1/catalog/centers/${Uri.encodeComponent(washId)}');
      return _build(json, null);
    } on ApiException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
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

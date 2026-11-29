import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../models/vehicle.dart';
import '../models/wash_card.dart';
import '../services/service_category_service.dart';
import '../services/vehicle_service.dart';
import '../services/wash_card_service.dart';
import '../services/wash_discovery_service.dart';
import '../v2/v2_favorites.dart';
import 'club_cart.dart';
import 'club_theme.dart';

/// بيانات الواجهة الجديدة: المراكز القريبة، الفئات، سيارات العميل وباقاته.
/// كل الشاشات بتسمع لنفس النسخة ([ClubData.of] عن طريق [ClubScope]).
class ClubData extends ChangeNotifier {
  ClubData({
    WashDiscoveryService? discovery,
    ServiceCategoryService? categoriesService,
    VehicleService? vehicles,
    WashCardService? cards,
    String? uid,
  }) : _discovery = discovery ?? WashDiscoveryService(),
       _categoriesService = categoriesService ?? ServiceCategoryService(),
       _vehiclesService = vehicles ?? VehicleService(),
       _cardsService = cards ?? WashCardService(),
       _uid = uid ?? FirebaseAuth.instance.currentUser?.uid;

  final WashDiscoveryService _discovery;
  final ServiceCategoryService _categoriesService;
  final VehicleService _vehiclesService;
  final WashCardService _cardsService;
  final String? _uid;

  WashCatalog catalog = WashCatalog.empty;
  List<ServiceCategory> categories = ServiceCategoryService.cached
      .where((c) => c.isActive)
      .toList();
  List<Vehicle> vehicles = const [];
  List<WashCard> cards = const [];
  bool cardsLoaded = false;
  String? placeName;
  bool loading = true;
  bool failed = false;

  StreamSubscription<List<Vehicle>>? _vehiclesSub;
  StreamSubscription<List<WashCard>>? _cardsSub;

  bool get isGuest => _uid == null;
  String? get uid => _uid;

  /// السيارة الأساسية (أو أول سيارة) — الأسعار بتتعرض على حجمها.
  Vehicle? get primaryVehicle {
    if (vehicles.isEmpty) return null;
    return vehicles.firstWhere((v) => v.isDefault, orElse: () => vehicles.first);
  }

  VehicleSize? get primarySize => primaryVehicle?.size;

  /// كل اللي في الكتالوج مع مراكزه.
  List<PackageListing> get allListings => [
    for (final w in catalog.washes)
      for (final p in w.items) PackageListing(package: p, wash: w),
  ];

  /// الباقات (والقسائم) الشغّالة دلوقتي.
  List<WashCard> activeCards(DateTime now) => [
    for (final c in cards)
      if (c.statusAt(now) == WashCardStatus.active) c,
  ];

  void start() {
    V2Favorites.start();
    ClubCart.load();
    load(ask: true);
    final uid = _uid;
    if (uid == null) {
      cardsLoaded = true;
      return;
    }
    _vehiclesSub = _vehiclesService.watch(uid).listen((list) {
      vehicles = list;
      notifyListeners();
    }, onError: (Object e) => debugPrint('⚠️ [Club] vehicles: $e'));
    _cardsSub = _cardsService.watchMyCards(uid).listen((list) {
      cards = list;
      cardsLoaded = true;
      notifyListeners();
    }, onError: (Object e) {
      debugPrint('⚠️ [Club] cards: $e');
      cardsLoaded = true;
      notifyListeners();
    });
  }

  Future<void> load({bool ask = false}) async {
    loading = catalog.washes.isEmpty;
    failed = false;
    notifyListeners();
    try {
      final results = await Future.wait([
        WashDiscoveryService.currentPosition(ask: ask),
        _categoriesService.load(),
      ]);
      final position = results[0] as Position?;
      catalog = await _discovery.load(position: position);
      categories = results[1] as List<ServiceCategory>;
      loading = false;
      notifyListeners();
      if (position != null) unawaited(_resolvePlace(position));
    } catch (e) {
      debugPrint('⚠️ [Club] load: $e');
      loading = false;
      failed = true;
      notifyListeners();
    }
  }

  Future<void> _resolvePlace(Position p) async {
    try {
      final places = await placemarkFromCoordinates(p.latitude, p.longitude);
      if (places.isEmpty) return;
      final first = places.first;
      final parts = [first.subLocality, first.locality]
          .where((s) => s != null && s.trim().isNotEmpty)
          .cast<String>()
          .toSet()
          .toList();
      if (parts.isNotEmpty) {
        placeName = parts.join('، ');
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _vehiclesSub?.cancel();
    _cardsSub?.cancel();
    super.dispose();
  }
}

/// بيوصّل [ClubData] لكل الشاشات تحت الواجهة الجديدة.
class ClubScope extends InheritedNotifier<ClubData> {
  const ClubScope({super.key, required ClubData data, required super.child})
    : super(notifier: data);

  static ClubData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ClubScope>()!.notifier!;

  /// من غير ما الويدجت يعيد البناء مع كل تغيير.
  static ClubData read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ClubScope>()!.notifier!;
}

/// فتح شاشة جديدة بثيم الواجهة الجديدة ونفس بياناتها.
Future<T?> clubPush<T>(BuildContext context, String name, Widget screen) {
  final scope = context.getInheritedWidgetOfExactType<ClubScope>();
  return Navigator.of(context).push<T>(
    MaterialPageRoute(
      settings: RouteSettings(name: name),
      builder: (ctx) {
        final themed = Theme(data: Club.theme(Theme.of(ctx)), child: screen);
        return scope == null ? themed : ClubScope(data: scope.notifier!, child: themed);
      },
    ),
  );
}

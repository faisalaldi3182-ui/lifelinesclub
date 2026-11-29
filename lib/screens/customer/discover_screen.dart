import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../../models/banner_model.dart';
import '../../models/car_wash_models.dart';
import '../../services/wash_discovery_service.dart';
import '../../widgets/dynamic_banner_slider.dart';
import '../../widgets/guest_gate.dart';
import '../my_wash/wash_ui.dart';
import '../notifications_screen.dart';
import 'browse_screens.dart';
import '../../services/wash_offer_service.dart' show OfferBook;
import 'customer_ui.dart';
import 'offer_screens.dart' show LiveOfferBanner;
import 'customer_widgets.dart';
import 'discover_cards.dart';
import 'package_details_screen.dart';
import 'marketplace_widgets.dart';
import '../../v2/app_v2.dart';
import 'wash_details_screen.dart';

/// الرئيسية بتاعة العميل: هيدر (صورته واسمه وموقعه) ← بحث ← بانر ←
/// المغاسل القريبة (جريد) ← أقسام الباقات. كله مرتب بقرب المغسلة.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.userName});

  final String userName;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _service = WashDiscoveryService();
  final _search = TextEditingController();

  PackageCategory? _category;
  WashCatalog _catalog = WashCatalog.empty;
  String? _placeName;
  bool _loading = true;
  bool _failed = false;

  bool get _isGuest => FirebaseAuth.instance.currentUser == null;

  @override
  void initState() {
    super.initState();
    _load(askLocation: true);
    // عروض المغاسل للعميل (لو الموديول ظاهر له): بانر + شارات على الباقات
    if (!_isGuest) OfferBook.start();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool askLocation = false}) async {
    setState(() {
      _loading = _catalog.washes.isEmpty;
      _failed = false;
    });
    try {
      final position = await WashDiscoveryService.currentPosition(
        ask: askLocation,
      );
      final catalog = await _service.load(position: position);
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _loading = false;
      });
      if (position != null) _resolvePlaceName(position);
    } catch (e) {
      debugPrint('⚠️ Failed to load car washes: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// "حي النرجس، الرياض" من موقع العميل.
  Future<void> _resolvePlaceName(Position position) async {
    try {
      final places = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (places.isEmpty || !mounted) return;
      final p = places.first;
      final parts = [p.subLocality, p.locality ?? p.administrativeArea]
          .where((s) => s != null && s.trim().isNotEmpty)
          .cast<String>()
          .toSet()
          .toList();
      if (parts.isNotEmpty) setState(() => _placeName = parts.join('، '));
    } catch (_) {}
  }

  Future<void> _enableLocation() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
    } else if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
    }
    await _load(askLocation: true);
  }

  void _openNotifications() {
    if (!ensureSignedIn(context)) return;
    final user = FirebaseAuth.instance.currentUser!;
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/notifications'),
        builder: (_) => NotificationsScreen(
          userId: user.uid,
          userRole: 'customer',
          joinedAt: user.metadata.creationTime,
        ),
      ),
    );
  }

  void _openWash(NearbyWash item) => Navigator.of(
    context,
  ).push(MaterialPageRoute(settings: const RouteSettings(name: '/wash_details'), builder: (_) => WashDetailsScreen(item: item)));

  void _openPackage(PackageListing listing) => Navigator.of(context).push(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/package_details'),
      builder: (_) =>
          PackageDetailsScreen(package: listing.package, wash: listing.wash),
    ),
  );

  void _seeAllWashes() => Navigator.of(
    context,
  ).push(MaterialPageRoute(settings: const RouteSettings(name: '/all_washes'), builder: (_) => AllWashesScreen(catalog: _catalog)));

  void _seeAllPackages() => Navigator.of(context).push(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/all_packages'),
      builder: (_) =>
          AllPackagesScreen(catalog: _catalog, initialCategory: _category),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: WashUi.neon,
        backgroundColor: WashUi.card,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            // "جرّب الشكل الجديد" — لو الإدارة فاتحاه للمستخدم ده
            const SliverToBoxAdapter(child: TryNewLookBanner()),
            SliverToBoxAdapter(child: _buildSearch()),
            if (query.isEmpty && !_isGuest)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(CUi.gutter, 16, CUi.gutter, 0),
                  child: LiveOfferBanner(),
                ),
              ),
            if (query.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: DynamicBannerSlider(
                    userRole: _isGuest ? 'guest' : 'customer',
                    placement: BannerPlacement.customerHome,
                  ),
                ),
              ),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(
                    color: WashUi.neon,
                    strokeWidth: 2.5,
                  ),
                ),
              )
            else if (_failed)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _Message(
                  icon: Icons.cloud_off_rounded,
                  text: 'customer.loadError'.tr(),
                  action: TextButton(
                    onPressed: _load,
                    child: Text('customer.retry'.tr(), style: CText.link),
                  ),
                ),
              )
            else if (_catalog.washes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _Message(
                  icon: Icons.local_car_wash_outlined,
                  text: 'customer.emptyCatalog'.tr(),
                ),
              )
            else if (query.isNotEmpty)
              ..._buildSearchResults(query)
            else
              ..._buildSections(),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // الهيدر: صورة العميل + الترحيب + الموقع + الإشعارات
  // ---------------------------------------------------------------------

  Widget _buildHeader() => DiscoverHeader(
    name: _isGuest ? 'guest.name'.tr() : widget.userName,
    placeName: _placeName,
    hasLocation: _catalog.position != null,
    onLocationTap: _catalog.position != null ? () => _load() : _enableLocation,
    onNotifications: _openNotifications,
  );

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(CUi.gutter, 16, CUi.gutter, 0),
      child: TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: CUi.search(
          'customer.searchPackages'.tr(),
          suffix: _search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: WashUi.dim,
                    size: 18,
                  ),
                  onPressed: () => setState(_search.clear),
                ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // الأقسام
  // ---------------------------------------------------------------------

  List<PackageListing> _filtered(List<PackageListing> list) => _category == null
      ? list
      : list.where((l) => l.package.category == _category).toList();

  SliverGridDelegate get _washGrid =>
      const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: WashGridCard.extent,
      );

  List<Widget> _buildSections() {
    final washes = _catalog.washCenters;
    final nearby = _filtered(_catalog.packages);
    final bestValue = List.of(nearby)
      ..sort(
        (a, b) => (perWashPrice(a.package) ?? double.infinity).compareTo(
          perWashPrice(b.package) ?? double.infinity,
        ),
      );

    return [
      // فئات الخدمات (غسيل / زيوت / كفرات ...)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: ServiceCategoryStrip(
            catalog: _catalog,
            onWash: _seeAllPackages,
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: DiscoverSection(
          title: 'discover.nearbyWashes'.tr(),
          subtitle: _catalog.position == null
              ? null
              : 'discover.sortedByDistance'.tr(),
          onSeeAll: washes.length > 4 ? _seeAllWashes : null,
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
        sliver: SliverGrid.builder(
          gridDelegate: _washGrid,
          itemCount: washes.length.clamp(0, 4),
          itemBuilder: (context, i) =>
              WashGridCard(item: washes[i], onTap: () => _openWash(washes[i])),
        ),
      ),
      SliverToBoxAdapter(
        child: DiscoverSection(
          title: 'discover.packagesNearYou'.tr(),
          onSeeAll: _seeAllPackages,
        ),
      ),
      SliverToBoxAdapter(
        child: CategoryChips(
          selected: _category,
          onSelected: (c) => setState(() => _category = c),
        ),
      ),
      if (nearby.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'customer.noMatches'.tr(),
              textAlign: TextAlign.center,
              style: CText.caption,
            ),
          ),
        )
      else ...[
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverToBoxAdapter(
          child: PackageCarousel(
            listings: nearby.take(10).toList(),
            onTap: _openPackage,
          ),
        ),
        SliverToBoxAdapter(
          child: DiscoverSection(
            title: 'discover.bestValue'.tr(),
            subtitle: 'discover.bestValueHint'.tr(),
          ),
        ),
        SliverToBoxAdapter(
          child: PackageCarousel(
            listings: bestValue.take(10).toList(),
            onTap: _openPackage,
          ),
        ),
      ],
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CUi.gutter, 20, CUi.gutter, 0),
          child: OutlinedButton(
            onPressed: _seeAllPackages,
            style: CUi.outline(),
            child: Text(
              'discover.allPackages'.tr(
                namedArgs: {'n': '${_catalog.packages.length}'},
              ),
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildSearchResults(String query) {
    final languageCode = context.locale.languageCode;
    final washes = _catalog.washes
        .where((w) => w.wash.name.toLowerCase().contains(query))
        .toList();
    // البحث في كل حاجة: باقات الغسيل والمنتجات والعروض (والماركة)
    final packages = [
      for (final w in _catalog.washes)
        for (final p in w.items) PackageListing(package: p, wash: w),
    ]
        .where(
          (l) =>
              l.package.name(languageCode).toLowerCase().contains(query) ||
              l.package.brand.toLowerCase().contains(query) ||
              l.wash.wash.name.toLowerCase().contains(query),
        )
        .toList();
    if (washes.isEmpty && packages.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Message(
            icon: Icons.search_off_rounded,
            text: 'customer.noMatches'.tr(),
          ),
        ),
      ];
    }
    return [
      if (washes.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: DiscoverSection(title: 'customer.tabWashes'.tr()),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
          sliver: SliverGrid.builder(
            gridDelegate: _washGrid,
            itemCount: washes.length,
            itemBuilder: (context, i) => WashGridCard(
              item: washes[i],
              onTap: () => _openWash(washes[i]),
            ),
          ),
        ),
      ],
      if (packages.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: DiscoverSection(title: 'customer.tabPackages'.tr()),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
          sliver: SliverList.separated(
            itemCount: packages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => packages[i].package.isPackage &&
                    packages[i].package.serviceCategory == 'wash'
                ? PackageCard(
                    package: packages[i].package,
                    wash: packages[i].wash,
                    onTap: () => _openPackage(packages[i]),
                  )
                : ItemTile(
                    listing: packages[i],
                    onTap: () => openItem(context, packages[i]),
                  ),
          ),
        ),
      ],
    ];
  }
}

/// هيدر الرئيسية: صورة العميل + الترحيب + الموقع + الإشعارات.
class DiscoverHeader extends StatelessWidget {
  const DiscoverHeader({
    super.key,
    required this.name,
    required this.placeName,
    required this.hasLocation,
    required this.onLocationTap,
    required this.onNotifications,
  });

  final String name;
  final String? placeName;
  final bool hasLocation;
  final VoidCallback onLocationTap;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'discover.goodMorning'.tr()
        : 'discover.goodEvening'.tr();

    return Padding(
      padding: const EdgeInsets.fromLTRB(CUi.gutter, 12, CUi.gutter, 0),
      child: Row(
        children: [
          _CustomerAvatar(name: name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting، $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CText.title.copyWith(fontSize: 15),
                ),
                // الموقع: سطر صغير قابل للضغط (تحديث / تفعيل)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onLocationTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          hasLocation
                              ? Icons.location_on_outlined
                              : Icons.location_off_outlined,
                          color: WashUi.neon,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            hasLocation
                                ? (placeName ?? 'discover.locating'.tr())
                                : 'customer.enableLocation'.tr(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CText.caption,
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: WashUi.dim,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: WashUi.card,
            shape: const CircleBorder(side: BorderSide(color: CUi.line)),
            child: IconButton(
              tooltip: 'discover.notifications'.tr(),
              onPressed: onNotifications,
              iconSize: 20,
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// فلتر نوع الخدمة — شرايح صغيرة أفقية.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final PackageCategory? selected;
  final ValueChanged<PackageCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget chip(PackageCategory? category, String label) {
      final isSelected = selected == category;
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Material(
          color: isSelected ? Colors.white : WashUi.card,
          shape: StadiumBorder(
            side: BorderSide(color: isSelected ? Colors.white : CUi.line),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => onSelected(category),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.black : CUi.textSoft,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
        children: [
          chip(null, 'customer.allCategories'.tr()),
          for (final c in PackageCategory.values)
            chip(c, 'carWash.category.${c.name}'.tr()),
        ],
      ),
    );
  }
}

/// صورة العميل: دايرة بأول حرف من اسمه (العملاء ما عندهمش صور).
class _CustomerAvatar extends StatelessWidget {
  const _CustomerAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: WashUi.neon.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initialOf(name),
        style: const TextStyle(
          color: WashUi.neon,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: WashUi.dim, size: 40),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: CText.body.copyWith(color: WashUi.dim),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// "جرّب الشكل الجديد": بيظهر بس للي الإدارة فاتحاله النسخة الجديدة.
class TryNewLookBanner extends StatelessWidget {
  const TryNewLookBanner({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AppV2.available,
    builder: (context, available, _) => !available || !AppV2.userChoice
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 14, CUi.gutter, 0),
            child: Material(
              color: WashUi.neon,
              borderRadius: BorderRadius.circular(CUi.radius),
              child: InkWell(
                borderRadius: BorderRadius.circular(CUi.radius),
                onTap: () => AppV2.setEnabled(true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.black,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'v2.tryTitle'.tr(),
                              style: const TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'v2.tryBody'.tr(),
                              style: const TextStyle(
                                color: Colors.black87,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.black,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
  );
}

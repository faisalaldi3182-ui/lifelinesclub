import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/contact_info.dart';
import '../models/banner_model.dart';
import '../models/service_category.dart';
import '../models/wash_card.dart';
import '../screens/customer/marketplace_widgets.dart';
import '../screens/customer/my_details_screen.dart';
import '../screens/customer/my_invoices_screen.dart';
import '../screens/customer/vehicles.dart';
import '../screens/customer/wash_card_screen.dart';
import '../screens/notifications_screen.dart';
import '../services/service_category_service.dart';
import '../services/wash_card_service.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/dynamic_banner_slider.dart';
import '../widgets/guest_gate.dart';
import 'app_v2.dart';
import 'v2_center_screen.dart';
import 'v2_favorites.dart';
import 'v2_home_parts.dart';
import 'v2_item_screen.dart';
import 'v2_theme.dart';
import 'v2_widgets.dart';

export 'v2_center_screen.dart' show V2CenterScreen;

/// النسخة الجديدة: متجر خدمات السيارات.
/// الرئيسية ← الخدمات ← المفضلة ← طلباتي ← حسابي (شريط أسود عايم).
class V2Shell extends StatefulWidget {
  const V2Shell({super.key, required this.userName, required this.profileTab});

  final String userName;

  /// شاشة الحساب الكاملة (الإعدادات واللغة والخروج) من النسخة الحالية.
  final Widget profileTab;

  @override
  State<V2Shell> createState() => _V2ShellState();
}

class _V2ShellState extends State<V2Shell> {
  final _service = WashDiscoveryService();
  int _index = 0;
  WashCatalog _catalog = WashCatalog.empty;
  List<ServiceCategory> _categories = ServiceCategoryService.cached
      .where((c) => c.isActive)
      .toList();
  String? _placeName;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    V2Favorites.start();
    V2.loadMode();
    _load(ask: true);
  }

  Future<void> _load({bool ask = false}) async {
    setState(() {
      _loading = _catalog.washes.isEmpty;
      _failed = false;
    });
    try {
      final results = await Future.wait([
        WashDiscoveryService.currentPosition(ask: ask),
        ServiceCategoryService().load(),
      ]);
      final position = results[0] as Position?;
      final catalog = await _service.load(position: position);
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _categories = results[1] as List<ServiceCategory>;
        _loading = false;
      });
      if (position != null) _resolvePlace(position);
    } catch (e) {
      debugPrint('⚠️ [V2] $e');
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _resolvePlace(Position p) async {
    try {
      final places = await placemarkFromCoordinates(p.latitude, p.longitude);
      if (places.isEmpty || !mounted) return;
      final first = places.first;
      final parts = [first.subLocality, first.locality]
          .where((s) => s != null && s.trim().isNotEmpty)
          .cast<String>()
          .toSet()
          .toList();
      if (parts.isNotEmpty) setState(() => _placeName = parts.join('، '));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: V2.mode,
    builder: (context, _, _) {
      // النهاري / الليلي (أو حسب الجهاز) — لازم قبل أي لون
      V2.resolve(context);
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: V2.overlay,
        // مفتاح بالوضع: تغيير الوضع بيعيد رسم كل التبويبات بالألوان الجديدة
        child: KeyedSubtree(
          key: ValueKey(V2.isDark),
          child: _buildShell(context),
        ),
      );
    },
  );

  Widget _buildShell(BuildContext context) {
    context.locale;
    final pages = [
      _V2Home(
        userName: widget.userName,
        catalog: _catalog,
        categories: _categories,
        placeName: _placeName,
        loading: _loading,
        failed: _failed,
        onRefresh: _load,
        onAllServices: () => setState(() => _index = 1),
      ),
      _V2Services(catalog: _catalog, categories: _categories),
      _V2FavoritesTab(catalog: _catalog),
      const _V2Orders(),
      _V2Account(userName: widget.userName, profileTab: widget.profileTab),
    ];
    return Theme(
      data: V2.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: V2.bg,
        extendBody: true,
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: V2FloatingNav(
          index: _index,
          onSelected: (i) => setState(() => _index = i),
          items: [
            (Icons.home_outlined, Icons.home_rounded, 'v2.navHome'.tr()),
            (
              Icons.grid_view_outlined,
              Icons.grid_view_rounded,
              'v2.navServices'.tr(),
            ),
            (
              Icons.favorite_border_rounded,
              Icons.favorite_rounded,
              'v2.navFavorites'.tr(),
            ),
            (
              Icons.receipt_long_outlined,
              Icons.receipt_long_rounded,
              'v2.navOrders'.tr(),
            ),
            (
              Icons.person_outline_rounded,
              Icons.person_rounded,
              'v2.navAccount'.tr(),
            ),
          ],
        ),
      ),
    );
  }
}

/// كل العناصر في الكتالوج مع مراكزها.
List<PackageListing> _allListings(WashCatalog catalog) => [
  for (final w in catalog.washes)
    for (final p in w.items) PackageListing(package: p, wash: w),
];

/// مساحة تحت المحتوى عشان الشريط العايم ما يغطيش آخره.
const double _navSpace = 110;

void _openList(
  BuildContext context, {
  required String title,
  required List<PackageListing> items,
}) => Navigator.of(context).push(
  MaterialPageRoute(
    settings: const RouteSettings(name: '/v2/list'),
    builder: (_) => Theme(
      data: V2.theme(Theme.of(context)),
      child: V2ListScreen(title: title, items: items),
    ),
  ),
);

// ---------------------------------------------------------------------------
// الرئيسية
// ---------------------------------------------------------------------------

class _V2Home extends StatefulWidget {
  const _V2Home({
    required this.userName,
    required this.catalog,
    required this.categories,
    required this.placeName,
    required this.loading,
    required this.failed,
    required this.onRefresh,
    required this.onAllServices,
  });

  final String userName;
  final WashCatalog catalog;
  final List<ServiceCategory> categories;
  final String? placeName;
  final bool loading;
  final bool failed;
  final Future<void> Function() onRefresh;
  final VoidCallback onAllServices;

  @override
  State<_V2Home> createState() => _V2HomeState();
}

class _V2HomeState extends State<_V2Home> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _isGuest => FirebaseAuth.instance.currentUser == null;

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

  void _openCategory(ServiceCategory c) => _openList(
    context,
    title: c.name(context.locale.languageCode),
    items: widget.catalog.itemsIn(c.id),
  );

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final q = _search.text.trim().toLowerCase();
    final all = _allListings(widget.catalog);
    // كل حاجة بالأقرب للعميل الأول (ولو نفس المسافة — اللي عليه خصم الأول)
    final feed = [...all]
      ..sort((a, b) {
        final da = a.wash.distanceKm ?? double.infinity;
        final db = b.wash.distanceKm ?? double.infinity;
        final byDistance = da.compareTo(db);
        if (byDistance != 0) return byDistance;
        final oa = discountPercent(a.package) ?? 0;
        final ob = discountPercent(b.package) ?? 0;
        return ob.compareTo(oa);
      });
    // بلوك لكل فئة من اللوحة فيها عناصر (فئة جديدة بتظهر لوحدها)
    final blocks = [
      for (final (i, c) in widget.categories.indexed)
        if (feed.where((l) => l.package.serviceCategory == c.id).toList()
            case final items when items.isNotEmpty)
          (c, i, items),
    ];
    // العروض: الأكبر خصماً الأول
    final offers =
        [
          for (final l in feed)
            if (l.package.kind == ItemKind.offer ||
                discountPercent(l.package) != null)
              l,
        ]..sort(
          (a, b) => (discountPercent(b.package) ?? 0).compareTo(
            discountPercent(a.package) ?? 0,
          ),
        );
    final installment = [
      for (final l in feed)
        if (v2InstallmentPart(l.package) != null) l,
    ];
    final open = [
      for (final l in feed)
        if (l.wash.wash.isOpen) l,
    ];
    final slides = [
      for (final l in offers.take(2))
        V2HeroSlide.offer(l, onTap: () => v2OpenItem(context, l)),
      if (installment.isNotEmpty)
        V2HeroSlide.installment(
          onTap: () => _openList(
            context,
            title: 'v2.chipInstallment'.tr(),
            items: installment,
          ),
        ),
    ];
    final firstName = widget.userName.trim().split(RegExp(r'\s+')).first;
    final guest = _isGuest || firstName.isEmpty;
    final hello = guest
        ? 'v2.greetingGuest'.tr()
        : (DateTime.now().hour < 12
                  ? 'v2.greetingMorning'
                  : 'v2.greetingEvening')
              .tr();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: V2.ink,
        onRefresh: widget.onRefresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: _navSpace),
          children: [
            // ---------- الهيدر: حساب • اللوجو • الإشعارات ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(V2.gutter, 10, V2.gutter, 0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: V2.tile,
                    child: Text(
                      _isGuest || widget.userName.isEmpty
                          ? '?'
                          : widget.userName.characters.first,
                      style: V2.h2,
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        'LIFELINES',
                        style: TextStyle(
                          fontFamily: V2.font,
                          color: V2.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4,
                        ),
                      ),
                    ),
                  ),
                  V2IconButton(
                    icon: Icons.notifications_none_rounded,
                    onTap: _openNotifications,
                  ),
                ],
              ),
            ),

            // ---------- الترحيب + الموقع ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(V2.gutter, 18, V2.gutter, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    guest ? hello : '$hello،',
                    style: V2.title.copyWith(
                      color: V2.selected,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (!guest)
                    Text(firstName, style: V2.h1.copyWith(fontSize: 22)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(V2.gutter, 4, V2.gutter, 0),
              child: InkWell(
                onTap: () => widget.onRefresh(),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      color: V2.success,
                      size: 17,
                    ),
                    const SizedBox(width: 4),
                    Text('v2.nearLabel'.tr(), style: V2.small),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        widget.placeName ??
                            (widget.catalog.position == null
                                ? 'customer.enableLocation'.tr()
                                : 'discover.locating'.tr()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: V2.title.copyWith(fontSize: 12.5),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: V2.ink,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),

            // ---------- البحث ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(V2.gutter, 14, V2.gutter, 0),
              child: Container(
                decoration: V2.card(r: 30),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  style: V2.title,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    prefixIcon: Icon(Icons.search_rounded, color: V2.ink),
                    hintText: 'v2.searchHint'.tr(),
                    hintStyle: V2.body,
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                ),
              ),
            ),

            if (widget.loading)
              Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator(color: V2.ink)),
              )
            else if (widget.failed)
              V2Message(
                icon: Icons.cloud_off_rounded,
                text: 'customer.loadError'.tr(),
                action: TextButton(
                  onPressed: widget.onRefresh,
                  child: Text('customer.retry'.tr()),
                ),
              )
            else if (q.isNotEmpty)
              ..._searchResults(all, q, lang)
            else if (feed.isEmpty)
              V2Message(
                icon: Icons.storefront_outlined,
                text: 'customer.emptyCatalog'.tr(),
              )
            else ...[
              // ---------- اختصارات ----------
              const SizedBox(height: 16),
              V2QuickChips(
                chips: [
                  (
                    Icons.near_me_outlined,
                    'v2.chipNearest'.tr(),
                    () => _openList(
                      context,
                      title: 'v2.chipNearest'.tr(),
                      items: feed,
                    ),
                  ),
                  if (offers.isNotEmpty)
                    (
                      Icons.local_offer_outlined,
                      'v2.chipOffers'.tr(),
                      () => _openList(
                        context,
                        title: 'v2.chipOffers'.tr(),
                        items: offers,
                      ),
                    ),
                  if (installment.isNotEmpty)
                    (
                      Icons.calendar_month_outlined,
                      'v2.chipInstallment'.tr(),
                      () => _openList(
                        context,
                        title: 'v2.chipInstallment'.tr(),
                        items: installment,
                      ),
                    ),
                  if (open.isNotEmpty)
                    (
                      Icons.schedule_rounded,
                      'v2.chipOpen'.tr(),
                      () => _openList(
                        context,
                        title: 'v2.chipOpen'.tr(),
                        items: open,
                      ),
                    ),
                ],
              ),

              // ---------- البانر الكبير ----------
              if (slides.isNotEmpty) ...[
                const SizedBox(height: 16),
                V2HeroCarousel(slides: slides),
              ],
              const SizedBox(height: 6),
              // إعلانات لوحة التحكم (لو فيه)
              DynamicBannerSlider(
                userRole: _isGuest ? 'guest' : 'customer',
                placement: BannerPlacement.customerHome,
              ),

              // ---------- الفئات ----------
              const SizedBox(height: 12),
              V2CategoryGrid(
                categories: widget.categories,
                onTap: _openCategory,
              ),

              // ---------- عروض اليوم (كروت أكبر) ----------
              if (offers.isNotEmpty) ...[
                V2Section(
                  'v2.todayOffers'.tr(),
                  onAll: () => _openList(
                    context,
                    title: 'v2.chipOffers'.tr(),
                    items: offers,
                  ),
                ),
                V2CardRow(
                  items: offers.take(10).toList(),
                  visible: 2.3,
                  onTap: (l) => v2OpenItem(context, l),
                ),
              ],

              // ---------- بلوك لكل فئة ----------
              // كل تالت بلوك بيبدأ بكارت ملوّن كبير بدل العنوان العادي
              for (final (n, (category, tintIndex, items))
                  in blocks.indexed) ...[
                if (n % 3 == 2)
                  V2Spotlight(
                    category: category,
                    tint: v2CategoryTint(tintIndex),
                    items: items,
                    onTap: () => _openCategory(category),
                  )
                else
                  V2BlockHeader(
                    category: category,
                    tint: v2CategoryTint(tintIndex),
                    items: items,
                    onAll: () => _openCategory(category),
                  ),
                V2CardRow(
                  items: items.take(10).toList(),
                  onTap: (l) => v2OpenItem(context, l),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _searchResults(List<PackageListing> all, String q, String lang) {
    final results = all
        .where(
          (l) =>
              l.package.name(lang).toLowerCase().contains(q) ||
              l.package.brand.toLowerCase().contains(q) ||
              l.package.specs.values.any((v) => v.toLowerCase().contains(q)) ||
              l.wash.wash.name.toLowerCase().contains(q),
        )
        .toList();
    if (results.isEmpty) {
      return [
        V2Message(
          icon: Icons.search_off_rounded,
          text: 'customer.noMatches'.tr(),
        ),
      ];
    }
    return [
      V2Section('v2.results'.tr(namedArgs: {'n': '${results.length}'})),
      V2ProductGrid(items: results, onTap: (l) => v2OpenItem(context, l)),
    ];
  }
}

class V2ListScreen extends StatefulWidget {
  const V2ListScreen({super.key, required this.title, required this.items});

  final String title;
  final List<PackageListing> items;

  @override
  State<V2ListScreen> createState() => _V2ListScreenState();
}

enum _Sort { nearest, cheapest, discount }

class _V2ListScreenState extends State<V2ListScreen> {
  ItemKind? _kind;
  _Sort _sort = _Sort.nearest;

  @override
  Widget build(BuildContext context) {
    final kinds = [
      for (final k in ItemKind.values)
        if (widget.items.any((l) => l.package.kind == k)) k,
    ];
    final list = [
      for (final l in widget.items)
        if (_kind == null || l.package.kind == _kind) l,
    ];
    switch (_sort) {
      case _Sort.cheapest:
        list.sort(
          (a, b) =>
              (itemPrice(a.package) ?? 0).compareTo(itemPrice(b.package) ?? 0),
        );
      case _Sort.discount:
        list.sort(
          (a, b) => (discountPercent(b.package) ?? 0).compareTo(
            discountPercent(a.package) ?? 0,
          ),
        );
      case _Sort.nearest:
        break;
    }

    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? V2.selected : V2.tile,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: V2.font,
              color: selected ? V2.onSelected : V2.ink,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: V2.bg,
      appBar: AppBar(
        backgroundColor: V2.bg,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        centerTitle: true,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 14),
          child: V2IconButton(
            icon: Directionality.of(context) == TextDirection.rtl
                ? Icons.arrow_forward_rounded
                : Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(widget.title, style: V2.h2.copyWith(fontSize: 16)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(V2.gutter, 6, V2.gutter, 0),
            child: Row(
              children: [
                if (kinds.length > 1) ...[
                  chip(
                    'customer.allCategories'.tr(),
                    _kind == null,
                    () => setState(() => _kind = null),
                  ),
                  for (final k in kinds)
                    chip(
                      'marketplace.${switch (k) {
                            ItemKind.product => 'products',
                            ItemKind.offer => 'offers',
                            ItemKind.package => 'packages',
                          }}'
                          .tr(),
                      _kind == k,
                      () => setState(() => _kind = k),
                    ),
                ],
                chip(
                  'v2.sort_${_sort.name}'.tr(),
                  false,
                  () => setState(
                    () => _sort =
                        _Sort.values[(_sort.index + 1) % _Sort.values.length],
                  ),
                ),
              ],
            ),
          ),
          if (list.isEmpty)
            V2Message(
              icon: Icons.inventory_2_outlined,
              text: 'marketplace.emptyCategory'.tr(),
            )
          else ...[
            V2Section('v2.results'.tr(namedArgs: {'n': '${list.length}'})),
            V2ProductGrid(items: list, onTap: (l) => v2OpenItem(context, l)),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الخدمات (كل الفئات + كل المراكز)
// ---------------------------------------------------------------------------

class _V2Services extends StatelessWidget {
  const _V2Services({required this.catalog, required this.categories});

  final WashCatalog catalog;
  final List<ServiceCategory> categories;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(bottom: _navSpace),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(V2.gutter, 16, V2.gutter, 4),
            child: Text('v2.navServices'.tr(), style: V2.h1),
          ),
          const SizedBox(height: 14),
          // نفس الفئات المضغوطة بتاعة الرئيسية (كل الفئات، من غير تمرير)
          V2CategoryGrid(
            categories: categories,
            scroll: false,
            onTap: (cat) => _openList(
              context,
              title: cat.name(lang),
              items: catalog.itemsIn(cat.id),
            ),
          ),
          if (catalog.washes.isNotEmpty) ...[
            V2Section('v2.allCenters'.tr()),
            for (final w in catalog.washes)
              Padding(
                padding: const EdgeInsets.fromLTRB(V2.gutter, 0, V2.gutter, 10),
                child: V2CenterCard(
                  center: w,
                  onTap: () => v2OpenCenter(context, w),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// المفضلة
// ---------------------------------------------------------------------------

class _V2FavoritesTab extends StatelessWidget {
  const _V2FavoritesTab({required this.catalog});

  final WashCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final signedIn = FirebaseAuth.instance.currentUser != null;
    return SafeArea(
      bottom: false,
      child: ValueListenableBuilder<Set<String>>(
        valueListenable: V2Favorites.keys,
        builder: (context, keys, _) {
          final items = [
            for (final l in _allListings(catalog))
              if (keys.contains(
                V2Favorites.keyOf(l.wash.wash.id, l.package.id),
              ))
                l,
          ];
          return ListView(
            padding: const EdgeInsets.only(bottom: _navSpace),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(V2.gutter, 16, V2.gutter, 4),
                child: Text('v2.navFavorites'.tr(), style: V2.h1),
              ),
              if (!signedIn)
                V2Message(
                  icon: Icons.favorite_border_rounded,
                  text: 'v2.signInForFavorites'.tr(),
                  action: TextButton(
                    onPressed: () => ensureSignedIn(context),
                    child: Text('v2.signIn'.tr()),
                  ),
                )
              else if (items.isEmpty)
                V2Message(
                  icon: Icons.favorite_border_rounded,
                  text: 'v2.noFavorites'.tr(),
                )
              else ...[
                const SizedBox(height: 12),
                V2ProductGrid(
                  items: items,
                  onTap: (l) => v2OpenItem(context, l),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// طلباتي (الكروت والقسائم)
// ---------------------------------------------------------------------------

class _V2Orders extends StatefulWidget {
  const _V2Orders();

  @override
  State<_V2Orders> createState() => _V2OrdersState();
}

class _V2OrdersState extends State<_V2Orders> {
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  late final Stream<List<WashCard>>? _cards = _uid == null
      ? null
      : WashCardService().watchMyCards(_uid);
  bool _showActive = true;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    Widget tab(String label, bool value) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () => setState(() => _showActive = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _showActive == value ? V2.selected : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: V2.font,
              color: _showActive == value ? V2.onSelected : V2.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(V2.gutter, 16, V2.gutter, _navSpace),
        children: [
          Text('v2.navOrders'.tr(), style: V2.h1),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: V2.tile,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                tab('v2.active'.tr(), true),
                tab('v2.history'.tr(), false),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_cards == null)
            V2Message(
              icon: Icons.lock_outline_rounded,
              text: 'v2.signInForOrders'.tr(),
              action: TextButton(
                onPressed: () => ensureSignedIn(context),
                child: Text('v2.signIn'.tr()),
              ),
            )
          else
            StreamBuilder<List<WashCard>>(
              stream: _cards,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(
                      child: CircularProgressIndicator(color: V2.ink),
                    ),
                  );
                }
                final now = DateTime.now();
                final list = snap.data!
                    .where(
                      (c) =>
                          (c.statusAt(now) == WashCardStatus.active) ==
                          _showActive,
                    )
                    .toList();
                if (list.isEmpty) {
                  return V2Message(
                    icon: Icons.receipt_long_outlined,
                    text: (_showActive ? 'v2.noActive' : 'v2.noHistory').tr(),
                  );
                }
                return Column(
                  children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _OrderCard(card: c, lang: lang),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.card, required this.lang});

  final WashCard card;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final status = card.statusAt(DateTime.now());
    final active = status == WashCardStatus.active;
    return InkWell(
      borderRadius: BorderRadius.circular(V2.radius),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: '/wash_card'),
          builder: (_) => WashCardScreen(cardId: card.id),
        ),
      ),
      child: Container(
        decoration: V2.card(),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: active ? V2.lime : V2.tile,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: card.imageUrl != null && card.imageUrl!.isNotEmpty
                  ? Image.network(card.imageUrl!, fit: BoxFit.cover)
                  : Icon(
                      active ? Icons.qr_code_2_rounded : Icons.check_rounded,
                      color: active ? V2.onLime : V2.ink,
                      size: 30,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.quantity > 1
                        ? '${card.packageName(lang)} × ${card.quantity}'
                        : card.packageName(lang),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: V2.title,
                  ),
                  Text(card.washName, style: V2.small),
                  const SizedBox(height: 6),
                  V2Badge(
                    card.isVoucher
                        ? (active ? 'v2.voucherReady' : 'v2.voucherUsed').tr()
                        : 'v2.usesLeft'.tr(
                            namedArgs: {
                              'n': '${card.washesRemaining}',
                              'total': '${card.washesTotal}',
                            },
                          ),
                    color: active ? V2.success : V2.muted,
                  ),
                ],
              ),
            ),
            if (active)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: V2.selected,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: V2.onSelected,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// حسابي
// ---------------------------------------------------------------------------

class _V2Account extends StatelessWidget {
  const _V2Account({required this.userName, required this.profileTab});

  final String userName;
  final Widget profileTab;

  void _push(BuildContext context, Widget screen, String name) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: RouteSettings(name: name),
          builder: (_) => screen,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final signedIn = FirebaseAuth.instance.currentUser != null;
    Widget tile(IconData icon, String key, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: V2.tile,
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: V2.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: V2.ink, size: 20),
          ),
          title: Text(key.tr(), style: V2.title),
          trailing: Icon(Icons.chevron_right_rounded, color: V2.muted),
          onTap: onTap,
        ),
      ),
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(V2.gutter, 16, V2.gutter, _navSpace),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: V2.strongGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  child: Text(
                    userName.isEmpty ? '?' : userName.characters.first,
                    style: V2.h2.copyWith(color: Colors.white),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        signedIn ? userName : 'guest.name'.tr(),
                        style: V2.h2.copyWith(color: Colors.white),
                      ),
                      Text(
                        'Lifelines Club',
                        style: V2.small.copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // ---------- المظهر: نهاري / ليلي / حسب الجهاز ----------
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: V2.tile,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('v2.appearance'.tr(), style: V2.title),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: V2.surface,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: [
                      for (final (m, icon, key) in const [
                        (
                          ThemeMode.light,
                          Icons.light_mode_outlined,
                          'v2.light',
                        ),
                        (ThemeMode.dark, Icons.dark_mode_outlined, 'v2.dark'),
                        (
                          ThemeMode.system,
                          Icons.brightness_auto_outlined,
                          'v2.system',
                        ),
                      ])
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(30),
                            onTap: () => V2.setMode(m),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: V2.mode.value == m
                                    ? V2.selected
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icon,
                                    size: 17,
                                    color: V2.mode.value == m
                                        ? V2.onSelected
                                        : V2.ink,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    key.tr(),
                                    style: TextStyle(
                                      fontFamily: V2.font,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: V2.mode.value == m
                                          ? V2.onSelected
                                          : V2.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (signedIn) ...[
            tile(
              Icons.badge_outlined,
              'v2.myDetails',
              () => _push(context, const MyDetailsScreen(), '/my_details'),
            ),
            tile(
              Icons.directions_car_outlined,
              'v2.myCars',
              () => _push(context, const MyVehiclesScreen(), '/vehicles'),
            ),
            tile(
              Icons.receipt_outlined,
              'v2.myInvoices',
              () => _push(context, const MyInvoicesScreen(), '/my_invoices'),
            ),
          ],
          tile(
            Icons.settings_outlined,
            'v2.settings',
            () =>
                _push(context, Scaffold(body: profileTab), '/account_settings'),
          ),
          tile(
            Icons.support_agent_outlined,
            'v2.support',
            () => launchUrl(
              LifelinesWhatsapp.support.uri(),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: V2.limeSoft,
              borderRadius: BorderRadius.circular(22),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('v2.betaTitle'.tr(), style: V2.title),
                const SizedBox(height: 4),
                Text('v2.betaBody'.tr(), style: V2.body),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: V2.outline(height: 46),
                  onPressed: () => AppV2.setEnabled(false),
                  icon: const Icon(Icons.undo_rounded),
                  label: Text('v2.backToClassic'.tr()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

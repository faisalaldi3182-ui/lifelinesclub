import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../screens/customer/marketplace_widgets.dart' show discountPercent;
import '../services/wash_discovery_service.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_market.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

// ---------------------------------------------------------------------------
// قسم (زيوت، كفرات...)
// ---------------------------------------------------------------------------

class ClubCategoryScreen extends StatefulWidget {
  const ClubCategoryScreen({super.key, required this.category});

  final ServiceCategory category;

  @override
  State<ClubCategoryScreen> createState() => _ClubCategoryScreenState();
}

enum _Sort { nearest, cheapest }

enum _CenterSort { nearest, rating, offers }

class _ClubCategoryScreenState extends State<ClubCategoryScreen> {
  _Sort _sort = _Sort.nearest;
  ItemKind? _kind;

  /// مراكز القسم أو عناصره: الغسيل يبدأ بالمراكز والباقي بالمنتجات.
  late bool _byCenter = widget.category.isWash;
  _CenterSort _centerSort = _CenterSort.nearest;
  bool _openOnly = false;

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final lang = context.locale.languageCode;
    final all = data.catalog.itemsIn(widget.category.id);
    final kinds = all.map((l) => l.package.kind).toSet();
    final items = [
      for (final l in all)
        if (_kind == null || l.package.kind == _kind) l,
    ];
    if (_sort == _Sort.cheapest) {
      items.sort((a, b) => (a.package.minPrice ?? 0).compareTo(b.package.minPrice ?? 0));
    }
    final centers = items.map((l) => l.wash.wash.id).toSet().length;
    final packagesOnly = items.isNotEmpty && items.every((l) => l.package.isPackage);
    final car = data.primaryVehicle;
    final washes = [
      for (final w in data.catalog.washes)
        if (w.offers(widget.category.id) && (!_openOnly || w.wash.isOpen))
          if (_centerSort != _CenterSort.offers || clubBestOff(w, widget.category.id) != null) w,
    ];
    if (_centerSort == _CenterSort.rating) {
      washes.sort((a, b) => (b.wash.ratingAvg ?? 0).compareTo(a.wash.ratingAvg ?? 0));
    }
    final prices = all.map((l) => l.package.minPrice).whereType<double>();
    Widget sortChip(_CenterSort sort, String label) =>
        _chip(label, _centerSort == sort, () => setState(() => _centerSort = sort));

    return Scaffold(
      backgroundColor: Club.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ClubCurvedHeader(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const ClubBackButton(),
                      Expanded(
                        child: Text(
                          widget.category.name(lang),
                          textAlign: TextAlign.center,
                          style: ClubText.title.copyWith(color: Colors.white),
                        ),
                      ),
                      ClubCircleButton(
                        icon: Icons.search_rounded,
                        tooltip: 'club.search'.tr(),
                        onTap: () => clubPush(context, '/club/search', const ClubSearchScreen()),
                      ),
                      const SizedBox(width: 10),
                      const ClubCartButton(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.category.isWash ? 'club.washTagline'.tr() : 'club.categoryTagline'.tr(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ClubText.h1.copyWith(color: Colors.white, fontSize: 25, height: 1.3),
                            ),
                            if (prices.isNotEmpty)
                              Text(
                                'club.fromPriceNear'.tr(
                                  namedArgs: {'price': formatPrice(prices.reduce((a, b) => a < b ? a : b))},
                                ),
                                style: ClubText.body.copyWith(color: Club.lime, fontSize: 15),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(widget.category.imageUrl.isEmpty ? 0 : 22),
                        child: SizedBox(
                          width: 104,
                          height: 96,
                          child: CategoryArt(icon: widget.category.icon, imageUrl: widget.category.imageUrl),
                        ),
                      ),
                    ],
                  ),
                  if (all.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ClubSegmented(
                      labels: ['club.centers'.tr(), 'club.itemsTab'.tr()],
                      index: _byCenter ? 0 : 1,
                      onChanged: (i) => setState(() => _byCenter = i == 0),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (_byCenter && all.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _chips([
                sortChip(_CenterSort.nearest, 'club.sortNearest'.tr()),
                sortChip(_CenterSort.rating, 'club.sortRating'.tr()),
                sortChip(_CenterSort.offers, 'club.withOffers'.tr()),
                _chip('club.openNow'.tr(), _openOnly, () => setState(() => _openOnly = !_openOnly)),
              ]),
            ),
            if (washes.isEmpty)
              SliverToBoxAdapter(
                child: ClubEmpty(icon: Icons.storefront_outlined, title: 'club.noCentersFilter'.tr()),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Club.gutter, 12, Club.gutter, 32),
              sliver: SliverList.separated(
                itemCount: washes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => ClubCenterStrip(wash: washes[i], category: widget.category.id),
              ),
            ),
          ],
          if (!_byCenter && kinds.length > 1)
            SliverToBoxAdapter(
              child: _chips([
                _chip('club.all'.tr(), _kind == null, () => setState(() => _kind = null)),
                for (final k in ItemKind.values)
                  if (kinds.contains(k)) _chip('club.kind.${k.name}'.tr(), _kind == k, () => setState(() => _kind = k)),
              ]),
            ),
          if (!_byCenter && all.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Club.gutter, 16, Club.gutter, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          'club.itemsFromCenters'.tr(namedArgs: {'items': '${items.length}', 'centers': '$centers'}),
                          if (car != null) 'club.forCar'.tr(namedArgs: {'car': car.label.isEmpty ? car.plate : car.label}),
                        ].join(' • '),
                        style: ClubText.small.copyWith(fontSize: 13),
                      ),
                    ),
                    PopupMenuButton<_Sort>(
                      initialValue: _sort,
                      onSelected: (s) => setState(() => _sort = s),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: _Sort.nearest, child: Text('club.sortNearest'.tr())),
                        PopupMenuItem(value: _Sort.cheapest, child: Text('club.sortCheapest'.tr())),
                      ],
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.sort_rounded, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            _sort == _Sort.nearest ? 'club.sortNearest'.tr() : 'club.sortCheapest'.tr(),
                            style: ClubText.bodyBold.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_byCenter && all.isNotEmpty)
            const SliverToBoxAdapter()
          else if (items.isEmpty)
            SliverToBoxAdapter(
              child: ClubEmpty(
                icon: Icons.storefront_outlined,
                title: 'club.noServicesYet'.tr(),
                body: 'club.noServicesBody'.tr(namedArgs: {'category': widget.category.name(lang)}),
              ),
            )
          else if (packagesOnly)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Club.gutter, 12, Club.gutter, 32),
              sliver: SliverList.list(
                children: [
                  for (final l in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ClubCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: ClubListingRow(listing: l),
                      ),
                    ),
                ],
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Club.gutter, 12, Club.gutter, 32),
              sliver: SliverGrid.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.6,
                children: [for (final l in items) ClubProductCard(listing: l)],
              ),
            ),
        ],
      ),
    );
  }

  Widget _chips(List<Widget> children) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(Club.gutter, 14, Club.gutter, 0),
    child: Row(children: children),
  );

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: Material(
      color: selected ? Club.lime : Club.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? Club.lime : Club.line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Text(
            label,
            style: ClubText.body.copyWith(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Club.ink : Club.text,
            ),
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// البحث
// ---------------------------------------------------------------------------

class ClubSearchScreen extends StatefulWidget {
  const ClubSearchScreen({super.key});

  @override
  State<ClubSearchScreen> createState() => _ClubSearchScreenState();
}

class _ClubSearchScreenState extends State<ClubSearchScreen> {
  static const _historyKey = 'club_search_history';
  final _controller = TextEditingController();
  List<String> _history = const [];
  int _filter = 0; // الكل / مراكز / باقات / منتجات

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_historyKey) ?? const [];
      if (mounted) setState(() => _history = list);
    } catch (_) {}
  }

  Future<void> _remember(String q) async {
    final value = q.trim();
    if (value.length < 2) return;
    final next = [value, ..._history.where((h) => h != value)].take(8).toList();
    setState(() => _history = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_historyKey, next);
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final lang = context.locale.languageCode;
    final q = _controller.text.trim().toLowerCase();
    bool hit(String s) => s.toLowerCase().contains(q);
    final centers = q.isEmpty || _filter == 2 || _filter == 3
        ? const <NearbyWash>[]
        : [
            for (final w in data.catalog.washes)
              if (hit(w.wash.name) || w.branches.any((b) => hit(b.name))) w,
          ];
    final listings = q.isEmpty || _filter == 1
        ? const <PackageListing>[]
        : [
            for (final l in data.allListings)
              if ((_filter == 0 || (_filter == 2) == l.package.isPackage) &&
                  (hit(l.package.name(lang)) ||
                      hit(l.package.brand) ||
                      hit(l.package.description(lang)) ||
                      l.package.includes.any(hit)))
                l,
          ];
    final filters = ['club.all'.tr(), 'club.centers'.tr(), 'club.packages'.tr(), 'club.products'.tr()];

    return Scaffold(
      backgroundColor: Club.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  ClubBackButton(background: Club.bg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: _remember,
                      style: ClubText.body.copyWith(fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'club.searchHint'.tr(),
                        hintStyle: ClubText.small.copyWith(fontSize: 14),
                        prefixIcon: Icon(Icons.search_rounded, color: Club.text),
                        suffixIcon: q.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'club.clear'.tr(),
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () => setState(_controller.clear),
                              ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide(color: Club.line, width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide(color: Club.strong, width: 2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final (i, f) in filters.indexed)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: _filter == i,
                        onSelected: (_) => setState(() => _filter = i),
                        showCheckmark: false,
                        selectedColor: Club.strong,
                        backgroundColor: Club.bg,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        labelStyle: ClubText.body.copyWith(
                          fontSize: 13,
                          color: _filter == i ? Club.onStrong : Club.text,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  if (q.isEmpty && _history.isNotEmpty) ...[
                    Text('club.recentSearches'.tr(), style: ClubText.small.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final h in _history)
                          ActionChip(
                            avatar: Icon(Icons.history_rounded, size: 16, color: Club.muted),
                            label: Text(h),
                            onPressed: () => setState(() {
                              _controller.text = h;
                              _controller.selection = TextSelection.collapsed(offset: h.length);
                            }),
                            backgroundColor: Club.surface,
                            side: BorderSide(color: Club.line),
                            shape: const StadiumBorder(),
                            labelStyle: ClubText.body.copyWith(fontSize: 13),
                          ),
                      ],
                    ),
                  ],
                  if (q.isNotEmpty && centers.isEmpty && listings.isEmpty)
                    ClubEmpty(icon: Icons.search_off_rounded, title: 'club.noResults'.tr()),
                  if (centers.isNotEmpty) ...[
                    Text('club.centers'.tr(), style: ClubText.small.copyWith(fontWeight: FontWeight.w700)),
                    for (final w in centers.take(10))
                      InkWell(
                        onTap: () {
                          _remember(_controller.text);
                          clubOpenCenter(context, w);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              ClubLogo(name: w.wash.name, url: w.wash.logoUrl, size: 46, tone: clubCenterTone(w)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(w.wash.name, style: ClubText.bodyBold),
                                    if (w.distanceKm != null) Text(clubDistance(w.distanceKm), style: ClubText.small),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                  if (listings.isNotEmpty) ...[
                    Text('club.packagesAndProducts'.tr(), style: ClubText.small.copyWith(fontWeight: FontWeight.w700)),
                    for (final l in listings.take(30))
                      Listener(
                        onPointerDown: (_) => _remember(_controller.text),
                        child: ClubListingRow(listing: l),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الخريطة
// ---------------------------------------------------------------------------

class ClubMapScreen extends StatefulWidget {
  const ClubMapScreen({super.key});

  @override
  State<ClubMapScreen> createState() => _ClubMapScreenState();
}

class _ClubMapScreenState extends State<ClubMapScreen> {
  NearbyWash? _selected;

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final washes = data.catalog.washes;
    final me = data.catalog.position;
    final first = washes.firstOrNull?.nearestBranch;
    final centerPoint = me != null
        ? LatLng(me.latitude, me.longitude)
        : first != null
        ? LatLng(first.latitude, first.longitude)
        : const LatLng(24.7136, 46.6753); // الرياض
    final selected = _selected ?? washes.firstOrNull;
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(initialCenter: centerPoint, initialZoom: 12),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.lifelinesclub.app',
              ),
              MarkerLayer(
                markers: [
                  if (me != null)
                    Marker(
                      point: LatLng(me.latitude, me.longitude),
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                      ),
                    ),
                  for (final w in washes)
                    for (final b in w.branches)
                      Marker(
                        point: LatLng(b.latitude, b.longitude),
                        width: 96,
                        height: 38,
                        child: _PricePin(
                          label: w.minPrice == null ? w.wash.name : '${formatPrice(w.minPrice!)} ${'club.sar'.tr()}',
                          selected: identical(w, selected),
                          onTap: () => setState(() => _selected = w),
                        ),
                      ),
                ],
              ),
            ],
          ),
          Positioned(
            top: top + 10,
            left: 16,
            right: 16,
            child: Row(
              children: [
                const ClubBackButton(),
                const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: Club.surface,
                    shape: const StadiumBorder(),
                    elevation: 3,
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => clubPush(context, '/club/search', const ClubSearchScreen()),
                      child: SizedBox(
                        height: 46,
                        child: Row(
                          children: [
                            const SizedBox(width: 14),
                            Icon(Icons.search_rounded, color: Club.muted, size: 20),
                            const SizedBox(width: 8),
                            Text('club.searchHint'.tr(), style: ClubText.small.copyWith(fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (selected != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ClubSheet(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    const ClubHandle(),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        ClubLogo(name: selected.wash.name, url: selected.wash.logoUrl, size: 60, tone: clubCenterTone(selected)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(selected.wash.name, style: ClubText.title),
                              Text(
                                [
                                  if (selected.distanceKm != null) clubDistance(selected.distanceKm),
                                  selected.wash.isOpen ? 'club.openNow'.tr() : 'club.closedNow'.tr(),
                                ].join(' • '),
                                style: ClubText.small,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClubPrimaryButton(
                      label: 'club.showCenter'.tr(),
                      onPressed: () => clubOpenCenter(context, selected),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PricePin extends StatelessWidget {
  const _PricePin({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Club.ink : Club.surface,
          borderRadius: BorderRadius.circular(99),
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 10, offset: Offset(0, 3))],
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ClubText.tiny.copyWith(fontSize: 12, color: selected ? Club.lime : Club.text),
        ),
      ),
    ),
  );
}

/// للاستخدام من أماكن تانية (مثلاً "غيّر الحجم").
String clubSizeLabel(VehicleSize s) => s.labelKey.tr();

// ---------------------------------------------------------------------------
// كل المنتجات
// ---------------------------------------------------------------------------

/// المنتجات (مش الباقات) من المراكز القريبة: الأقرب أولاً، ولو نفس المسافة
/// اللي عليه خصم أكبر.
List<PackageListing> clubNearbyProducts(List<PackageListing> all) {
  final list = [
    for (final l in all)
      if (!l.package.isPackage && l.wash.wash.isOpen) l,
  ];
  list.sort((a, b) {
    final d = (a.wash.distanceKm ?? double.infinity).compareTo(b.wash.distanceKm ?? double.infinity);
    if (d != 0) return d;
    final oa = a.package.originalPrice ?? 0;
    final ob = b.package.originalPrice ?? 0;
    return ob.compareTo(oa);
  });
  return list;
}

class ClubProductsScreen extends StatefulWidget {
  const ClubProductsScreen({super.key, this.initialCategory, this.dealsOnly = false});

  final String? initialCategory;

  /// "عروض ما تتفوّت": المخفّض بس.
  final bool dealsOnly;

  @override
  State<ClubProductsScreen> createState() => _ClubProductsScreenState();
}

class _ClubProductsScreenState extends State<ClubProductsScreen> {
  late String? _category = widget.initialCategory;

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final lang = context.locale.languageCode;
    final all = [
      for (final l in clubNearbyProducts(data.allListings))
        if (!widget.dealsOnly || discountPercent(l.package) != null) l,
    ];
    final cats = [
      for (final c in data.categories)
        if (all.any((l) => l.package.serviceCategory == c.id)) c,
    ];
    final items = [
      for (final l in all)
        if (_category == null || l.package.serviceCategory == _category) l,
    ];
    return Scaffold(
      backgroundColor: Club.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ClubCurvedHeader(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const ClubBackButton(),
                      Expanded(
                        child: Text(
                          (widget.dealsOnly ? 'club.todayDeals' : 'club.productsNearYou').tr(),
                          textAlign: TextAlign.center,
                          style: ClubText.title.copyWith(color: Colors.white),
                        ),
                      ),
                      const ClubCartButton(),
                    ],
                  ),
                  if (cats.length > 1) ...[
                    const SizedBox(height: 16),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _HeaderChip(label: 'club.all'.tr(), selected: _category == null, onTap: () => setState(() => _category = null)),
                          for (final c in cats)
                            _HeaderChip(
                              label: c.name(lang),
                              selected: _category == c.id,
                              onTap: () => setState(() => _category = c.id),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            SliverToBoxAdapter(child: ClubEmpty(icon: Icons.search_off_rounded, title: 'club.nothingHere'.tr()))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Club.gutter, 16, Club.gutter, 32),
              sliver: SliverGrid.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.6,
                children: [for (final l in items) ClubProductCard(listing: l)],
              ),
            ),
        ],
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: Material(
      color: selected ? Club.lime : Club.inkSoft,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: ClubText.body.copyWith(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Club.ink : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

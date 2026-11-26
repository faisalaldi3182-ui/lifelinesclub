import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../models/service_category.dart';
import '../../services/service_category_service.dart';
import '../../services/wash_discovery_service.dart';
import '../../widgets/guest_gate.dart';
import '../my_wash/wash_ui.dart';
import 'checkout_sheet.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'package_details_screen.dart';
import 'wash_details_screen.dart';

// ---------------------------------------------------------------------------
// أدوات مشتركة بين النسختين (الحالية والجديدة)
// ---------------------------------------------------------------------------

/// اسم الفئة (من آخر فئات اتحمّلت).
String categoryLabel(String id, String languageCode) =>
    ServiceCategoryService.byId(id)?.name(languageCode) ?? id;

/// العناصر متقسمة بالفئة، بترتيب الفئات في لوحة التحكم.
Map<String, List<WashPackage>> groupByCategory(List<WashPackage> items) {
  final order = [for (final c in ServiceCategoryService.cached) c.id];
  final map = <String, List<WashPackage>>{};
  for (final i in items) {
    map.putIfAbsent(i.serviceCategory, () => []).add(i);
  }
  final keys = map.keys.toList()
    ..sort((a, b) {
      final ia = order.indexOf(a), ib = order.indexOf(b);
      return (ia < 0 ? 999 : ia).compareTo(ib < 0 ? 999 : ib);
    });
  return {for (final k in keys) k: map[k]!};
}

/// يفتح العنصر: باقة الغسيل بشاشتها القديمة، والباقي بشاشة المنتج.
void openItem(
  BuildContext context,
  PackageListing listing, {
  bool fromWashScreen = false,
}) {
  final p = listing.package;
  Navigator.of(context).push(
    MaterialPageRoute(
      settings: RouteSettings(
        name: p.isPackage && p.serviceCategory == 'wash'
            ? '/package_details'
            : '/item_details',
      ),
      builder: (_) => p.isPackage && p.serviceCategory == 'wash'
          ? PackageDetailsScreen(
              package: p,
              wash: listing.wash,
              fromWashScreen: fromWashScreen,
            )
          : ItemDetailsScreen(
              listing: listing,
              fromWashScreen: fromWashScreen,
            ),
    ),
  );
}

void openCategory(
  BuildContext context,
  WashCatalog catalog,
  ServiceCategory category,
) => Navigator.of(context).push(
  MaterialPageRoute(
    settings: const RouteSettings(name: '/category'),
    builder: (_) => CategoryScreen(catalog: catalog, category: category),
  ),
);

/// سطر المواصفات: "موبيل • 5W-30 • 4 لتر".
String itemMetaLine(WashPackage p) => [
  if (p.brand.isNotEmpty) p.brand,
  ...p.specs.values,
].join(' • ');

double? itemPrice(WashPackage p) => p.prices.isEmpty ? null : p.minPrice;

/// خصم العرض بالنسبة: 20% من السعر قبل.
int? discountPercent(WashPackage p) {
  final before = p.originalPrice;
  final now = itemPrice(p);
  if (before == null || now == null || before <= now) return null;
  return (((before - now) / before) * 100).round();
}

// ---------------------------------------------------------------------------
// شريط الفئات في الرئيسية
// ---------------------------------------------------------------------------

class ServiceCategoryStrip extends StatefulWidget {
  const ServiceCategoryStrip({
    super.key,
    required this.catalog,
    required this.onWash,
  });

  final WashCatalog catalog;

  /// الغسيل بيفتح شاشة الباقات القديمة.
  final VoidCallback onWash;

  @override
  State<ServiceCategoryStrip> createState() => _ServiceCategoryStripState();
}

class _ServiceCategoryStripState extends State<ServiceCategoryStrip> {
  List<ServiceCategory> _categories = ServiceCategoryService.cached
      .where((c) => c.isActive)
      .toList();

  @override
  void initState() {
    super.initState();
    ServiceCategoryService().load().then((list) {
      if (mounted) setState(() => _categories = list);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    if (_categories.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final c = _categories[i];
          return SizedBox(
            width: 78,
            child: InkWell(
              borderRadius: BorderRadius.circular(CUi.radius),
              onTap: () => c.isWash
                  ? widget.onWash()
                  : openCategory(context, widget.catalog, c),
              child: Column(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: WashUi.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: CUi.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CategoryArt(icon: c.icon, imageUrl: c.imageUrl),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.name(lang),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CText.caption.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// كارت منتج / عرض
// ---------------------------------------------------------------------------

class ItemThumb extends StatelessWidget {
  const ItemThumb({super.key, required this.item, this.size = 72});

  final WashPackage item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final category = ServiceCategoryService.byId(item.serviceCategory);
    final art = Padding(
      padding: EdgeInsets.all(size * 0.08),
      child: CategoryArt(
        icon: category?.icon ?? item.serviceCategory,
        imageUrl: category?.imageUrl ?? '',
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: WashUi.field,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: item.imageUrls.isNotEmpty
          ? Image.network(
              item.imageUrls.first,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => art,
            )
          : art,
    );
  }
}

class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.listing,
    required this.onTap,
    this.showCenter = true,
  });

  final PackageListing listing;
  final VoidCallback onTap;
  final bool showCenter;

  @override
  Widget build(BuildContext context) {
    final p = listing.package;
    final lang = context.locale.languageCode;
    final price = itemPrice(p);
    final off = discountPercent(p);
    final meta = itemMetaLine(p);
    return Material(
      color: WashUi.card,
      shape: CUi.shape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ItemThumb(item: p),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (p.kind == ItemKind.offer) ...[
                          _Tag('items.kind_offer'.tr(), WashUi.warning),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            p.name(lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CText.title,
                          ),
                        ),
                      ],
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.caption,
                      ),
                    if (showCenter)
                      Text(
                        [
                          listing.wash.wash.name,
                          if (listing.wash.distanceKm != null)
                            distanceLabel(listing.wash.distanceKm!),
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.micro,
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (price != null)
                          Text(
                            '${formatPrice(price)} ${'carWash.currency'.tr()}',
                            style: CText.price.copyWith(fontSize: 15),
                          ),
                        if (p.originalPrice != null && off != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            formatPrice(p.originalPrice!),
                            style: CText.micro.copyWith(
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                          const SizedBox(width: 6),
                          _Tag('-$off%', WashUi.success),
                        ],
                        const Spacer(),
                        if (p.installmentEnabled)
                          _Tag('items.installmentTag'.tr(), WashUi.neon),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700),
    ),
  );
}

// ---------------------------------------------------------------------------
// شاشة الفئة (زيوت / كفرات ...)
// ---------------------------------------------------------------------------

enum _KindFilter { all, product, offer, package }

enum _Sort { nearest, cheapest }

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({
    super.key,
    required this.catalog,
    required this.category,
  });

  final WashCatalog catalog;
  final ServiceCategory category;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  final _search = TextEditingController();
  _KindFilter _kind = _KindFilter.all;
  _Sort _sort = _Sort.nearest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final q = _search.text.trim().toLowerCase();
    final all = widget.catalog.itemsIn(widget.category.id);
    final kinds = {for (final l in all) l.package.kind};
    final list = all.where((l) {
      final p = l.package;
      final kindOk = switch (_kind) {
        _KindFilter.all => true,
        _KindFilter.product => p.kind == ItemKind.product,
        _KindFilter.offer => p.kind == ItemKind.offer,
        _KindFilter.package => p.kind == ItemKind.package,
      };
      return kindOk &&
          (q.isEmpty ||
              p.name(lang).toLowerCase().contains(q) ||
              p.brand.toLowerCase().contains(q) ||
              p.specs.values.any((v) => v.toLowerCase().contains(q)) ||
              l.wash.wash.name.toLowerCase().contains(q));
    }).toList();
    if (_sort == _Sort.cheapest) {
      list.sort(
        (a, b) => (itemPrice(a.package) ?? 0).compareTo(
          itemPrice(b.package) ?? 0,
        ),
      );
    }

    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: Colors.white,
        backgroundColor: WashUi.card,
        labelStyle: TextStyle(
          color: selected ? Colors.black : CUi.textSoft,
          fontWeight: FontWeight.w500,
          fontSize: 12.5,
        ),
        side: BorderSide(color: selected ? Colors.white : CUi.line),
        showCheckmark: false,
      ),
    );

    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, widget.category.name(lang)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(CUi.gutter, 8, CUi.gutter, 32),
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: CUi.search(
              'marketplace.searchIn'.tr(
                namedArgs: {'category': widget.category.name(lang)},
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                chip(
                  'customer.allCategories'.tr(),
                  _kind == _KindFilter.all,
                  () => setState(() => _kind = _KindFilter.all),
                ),
                if (kinds.contains(ItemKind.product))
                  chip(
                    'marketplace.products'.tr(),
                    _kind == _KindFilter.product,
                    () => setState(() => _kind = _KindFilter.product),
                  ),
                if (kinds.contains(ItemKind.offer))
                  chip(
                    'marketplace.offers'.tr(),
                    _kind == _KindFilter.offer,
                    () => setState(() => _kind = _KindFilter.offer),
                  ),
                if (kinds.contains(ItemKind.package))
                  chip(
                    'marketplace.packages'.tr(),
                    _kind == _KindFilter.package,
                    () => setState(() => _kind = _KindFilter.package),
                  ),
                const SizedBox(width: 8),
                chip(
                  _sort == _Sort.nearest
                      ? 'marketplace.sortNearest'.tr()
                      : 'marketplace.sortCheapest'.tr(),
                  false,
                  () => setState(
                    () => _sort = _sort == _Sort.nearest
                        ? _Sort.cheapest
                        : _Sort.nearest,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 60),
              child: Column(
                children: [
                  Icon(
                    categoryIcon(widget.category.icon),
                    color: WashUi.dim,
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    all.isEmpty
                        ? 'marketplace.emptyCategory'.tr()
                        : 'customer.noMatches'.tr(),
                    textAlign: TextAlign.center,
                    style: CText.body.copyWith(color: WashUi.dim),
                  ),
                ],
              ),
            )
          else
            for (final l in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ItemTile(listing: l, onTap: () => openItem(context, l)),
              ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// تفاصيل منتج / عرض + الكمية + الشراء
// ---------------------------------------------------------------------------

class ItemDetailsScreen extends StatefulWidget {
  const ItemDetailsScreen({
    super.key,
    required this.listing,
    this.fromWashScreen = false,
  });

  final PackageListing listing;
  final bool fromWashScreen;

  @override
  State<ItemDetailsScreen> createState() => _ItemDetailsScreenState();
}

class _ItemDetailsScreenState extends State<ItemDetailsScreen> {
  int _qty = 1;
  int _image = 0;

  WashPackage get item => widget.listing.package;
  NearbyWash get wash => widget.listing.wash;

  SizePrice get _price => item.prices.first;

  void _buy() {
    if (!ensureSignedIn(context, messageKey: 'guest.buyPackageMessage')) {
      return;
    }
    showCheckoutSheet(
      context,
      package: item,
      wash: wash,
      size: _price.size,
      quantity: _qty,
    );
  }

  void _openWash() {
    if (widget.fromWashScreen) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: '/wash_details'),
          builder: (_) => WashDetailsScreen(item: wash),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final currency = 'carWash.currency'.tr();
    final total = _price.price * _qty;
    final installment = item.installmentEnabled && _price.hasDistinctInstallment
        ? _price.installmentPrice! * _qty
        : null;
    final off = discountPercent(item);
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: WashUi.bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: CRoundButton(
          icon: backIcon(context),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: WashUi.bg,
          border: Border(top: BorderSide(color: CUi.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 10, CUi.gutter, 10),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_qty > 1)
                      Text(
                        'marketplace.qtyTotal'.tr(namedArgs: {'n': '$_qty'}),
                        style: CText.micro,
                      ),
                    Text(
                      '${formatPrice(total)} $currency',
                      style: CText.price.copyWith(fontSize: 18),
                    ),
                    if (installment != null)
                      Text(
                        'packageScreen.installmentLine'.tr(
                          namedArgs: {
                            'price': '${formatPrice(installment)} $currency',
                          },
                        ),
                        style: CText.micro,
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    style: CUi.primary(),
                    onPressed: _buy,
                    child: Text('marketplace.buy'.tr()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ---------- الصور ----------
          SizedBox(
            height: 260 + top,
            child: item.imageUrls.isEmpty
                ? Container(
                    color: WashUi.card,
                    alignment: Alignment.center,
                    child: ItemThumb(item: item, size: 120),
                  )
                : Stack(
                    children: [
                      PageView(
                        onPageChanged: (i) => setState(() => _image = i),
                        children: [
                          for (final url in item.imageUrls)
                            Image.network(url, fit: BoxFit.cover),
                        ],
                      ),
                      if (item.imageUrls.length > 1)
                        Positioned(
                          bottom: 10,
                          left: 0,
                          right: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < item.imageUrls.length; i++)
                                Container(
                                  width: i == _image ? 16 : 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == _image
                                        ? WashUi.neon
                                        : Colors.white54,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 16, CUi.gutter, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _Tag(
                      categoryLabel(item.serviceCategory, lang),
                      WashUi.neon,
                    ),
                    const SizedBox(width: 6),
                    if (item.kind == ItemKind.offer)
                      _Tag('items.kind_offer'.tr(), WashUi.warning),
                    if (off != null) ...[
                      const SizedBox(width: 6),
                      _Tag('-$off%', WashUi.success),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(item.name(lang), style: CText.page),
                if (item.brand.isNotEmpty)
                  Text(item.brand, style: CText.caption),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${formatPrice(_price.price)} $currency',
                      style: CText.price.copyWith(fontSize: 22),
                    ),
                    if (item.originalPrice != null && off != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '${formatPrice(item.originalPrice!)} $currency',
                        style: CText.caption.copyWith(
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
                if (item.installmentEnabled && _price.hasDistinctInstallment)
                  Text(
                    'packageScreen.installmentLine'.tr(
                      namedArgs: {
                        'price':
                            '${formatPrice(_price.installmentPrice!)} $currency',
                      },
                    ),
                    style: CText.caption,
                  )
                else if (!item.installmentEnabled)
                  Text('marketplace.noInstallment'.tr(), style: CText.micro),
                if (item.kind == ItemKind.offer && item.endsAt != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'marketplace.offerEnds'.tr(
                      namedArgs: {
                        'date':
                            '${item.endsAt!.year}/${item.endsAt!.month}/${item.endsAt!.day}',
                      },
                    ),
                    style: CText.caption.copyWith(color: WashUi.warning),
                  ),
                ],

                // ---------- الكمية ----------
                if (item.maxQuantity > 1) ...[
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: CUi.card(),
                    child: Row(
                      children: [
                        Text('marketplace.quantity'.tr(), style: CText.title),
                        const Spacer(),
                        IconButton(
                          onPressed: _qty > 1
                              ? () => setState(() => _qty--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                          color: WashUi.neon,
                        ),
                        Text('$_qty', style: CText.section),
                        IconButton(
                          onPressed: _qty < item.maxQuantity
                              ? () => setState(() => _qty++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                          color: WashUi.neon,
                        ),
                      ],
                    ),
                  ),
                ],

                // ---------- المواصفات ----------
                if (item.specs.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text('marketplace.specs'.tr(), style: CText.section),
                  const SizedBox(height: 8),
                  Container(
                    decoration: CUi.card(),
                    child: Column(
                      children: [
                        for (final e in item.specs.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  'items.spec_${e.key}'.tr(),
                                  style: CText.caption,
                                ),
                                const Spacer(),
                                Text(e.value, style: CText.title),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (item.includes.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text('marketplace.includes'.tr(), style: CText.section),
                  const SizedBox(height: 8),
                  for (final line in item.includes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: WashUi.neon,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(line, style: CText.body)),
                        ],
                      ),
                    ),
                ],
                if (item.description(lang).isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(item.description(lang), style: CText.body),
                ],

                // ---------- إزاي ----------
                const SizedBox(height: 22),
                Text('customer.howItWorks'.tr(), style: CText.section),
                const SizedBox(height: 10),
                for (final (i, key) in const [
                  'marketplace.step1',
                  'marketplace.step2',
                  'marketplace.step3',
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: WashUi.neon.withValues(alpha: 0.15),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: WashUi.neon,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            key.tr(
                              namedArgs: {
                                'validity': validityLabel(item),
                              },
                            ),
                            style: CText.body,
                          ),
                        ),
                      ],
                    ),
                  ),

                // ---------- المركز ----------
                const SizedBox(height: 18),
                Text('customer.providedBy'.tr(), style: CText.section),
                const SizedBox(height: 10),
                Material(
                  color: WashUi.card,
                  shape: CUi.shape(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _openWash,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          WashLogo(
                            url: wash.wash.logoUrl,
                            name: wash.wash.name,
                            size: 44,
                            circle: true,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  wash.wash.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CText.title,
                                ),
                                Row(
                                  children: [
                                    OpenPill(isOpen: wash.wash.isOpen),
                                    if (wash.distanceKm != null) ...[
                                      const SizedBox(width: 10),
                                      Text(
                                        distanceLabel(wash.distanceKm!),
                                        style: CText.micro,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            lang == 'ar'
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            color: WashUi.dim,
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
    );
  }
}

/// هل العميل مسجّل؟ (للنسخة الجديدة)
bool get isSignedInCustomer => FirebaseAuth.instance.currentUser != null;

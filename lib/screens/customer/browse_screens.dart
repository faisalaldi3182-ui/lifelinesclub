import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../services/wash_discovery_service.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'discover_screen.dart' show CategoryChips;
import 'discover_cards.dart';
import 'package_details_screen.dart';
import 'wash_details_screen.dart';

/// كل المغاسل (جريد) — الأقرب أولاً.
class AllWashesScreen extends StatefulWidget {
  const AllWashesScreen({super.key, required this.catalog});

  final WashCatalog catalog;

  @override
  State<AllWashesScreen> createState() => _AllWashesScreenState();
}

class _AllWashesScreenState extends State<AllWashesScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final washes = widget.catalog.washCenters
        .where((w) => q.isEmpty || w.wash.name.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(
        context,
        'browse.allWashes'.tr(
          namedArgs: {'n': '${widget.catalog.washCenters.length}'},
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 4, CUi.gutter, 16),
            sliver: SliverToBoxAdapter(
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: CUi.search('customer.searchWashes'.tr()),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 0, CUi.gutter, 32),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: WashGridCard.extent,
              ),
              itemCount: washes.length,
              itemBuilder: (context, i) => WashGridCard(
                item: washes[i],
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/wash_details'),
                    builder: (_) => WashDetailsScreen(item: washes[i]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum PackageSort { nearest, cheapest, bestValue }

/// كل الباقات: فلتر بنوع الخدمة + ترتيب (الأقرب / الأرخص / الأوفر للغسلة).
class AllPackagesScreen extends StatefulWidget {
  const AllPackagesScreen({
    super.key,
    required this.catalog,
    this.initialCategory,
  });

  final WashCatalog catalog;
  final PackageCategory? initialCategory;

  @override
  State<AllPackagesScreen> createState() => _AllPackagesScreenState();
}

class _AllPackagesScreenState extends State<AllPackagesScreen> {
  final _search = TextEditingController();
  late PackageCategory? _category = widget.initialCategory;
  PackageSort _sort = PackageSort.nearest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<PackageListing> get _listings {
    final languageCode = context.locale.languageCode;
    final q = _search.text.trim().toLowerCase();
    final list = widget.catalog.packages.where((l) {
      if (_category != null && l.package.category != _category) return false;
      return q.isEmpty ||
          l.package.name(languageCode).toLowerCase().contains(q) ||
          l.wash.wash.name.toLowerCase().contains(q);
    }).toList();
    double key(double? v) => v ?? double.infinity;
    switch (_sort) {
      case PackageSort.nearest:
        break; // الكتالوج مرتب بالأقرب أصلاً
      case PackageSort.cheapest:
        list.sort(
          (a, b) => key(a.package.minPrice).compareTo(key(b.package.minPrice)),
        );
      case PackageSort.bestValue:
        list.sort(
          (a, b) => key(
            perWashPrice(a.package),
          ).compareTo(key(perWashPrice(b.package))),
        );
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final listings = _listings;
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'browse.allPackages'.tr()),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 4, CUi.gutter, 0),
            sliver: SliverToBoxAdapter(
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: CUi.search('customer.searchPackages'.tr()),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(top: 12),
            sliver: SliverToBoxAdapter(
              child: CategoryChips(
                selected: _category,
                onSelected: (c) => setState(() => _category = c),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 10, CUi.gutter, 12),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Icon(Icons.sort_rounded, color: WashUi.dim, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SegmentedButton<PackageSort>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        backgroundColor: WashUi.card,
                        foregroundColor: CUi.textSoft,
                        selectedBackgroundColor: Colors.white,
                        selectedForegroundColor: Colors.black,
                        side: const BorderSide(color: CUi.line),
                        visualDensity: VisualDensity.compact,
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      segments: [
                        ButtonSegment(
                          value: PackageSort.nearest,
                          label: Text('browse.sortNearest'.tr()),
                        ),
                        ButtonSegment(
                          value: PackageSort.cheapest,
                          label: Text('browse.sortCheapest'.tr()),
                        ),
                        ButtonSegment(
                          value: PackageSort.bestValue,
                          label: Text('browse.sortBestValue'.tr()),
                        ),
                      ],
                      selected: {_sort},
                      onSelectionChanged: (v) =>
                          setState(() => _sort = v.first),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (listings.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text('customer.noMatches'.tr(), style: CText.caption),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(CUi.gutter, 0, CUi.gutter, 32),
              sliver: SliverList.separated(
                itemCount: listings.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => PackageCard(
                  package: listings[i].package,
                  wash: listings[i].wash,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: '/package_details'),
                      builder: (_) => PackageDetailsScreen(
                        package: listings[i].package,
                        wash: listings[i].wash,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

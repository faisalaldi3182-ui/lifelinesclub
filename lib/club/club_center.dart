import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/car_wash_models.dart';
import '../services/wash_discovery_service.dart';
import 'club_booking.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_ratings_list.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// صفحة المركز: كارت المركز فوق الرأس، وتبويبات الباقات / المنتجات / الفروع.
class ClubCenterScreen extends StatefulWidget {
  const ClubCenterScreen({super.key, required this.wash});

  final NearbyWash wash;

  @override
  State<ClubCenterScreen> createState() => _ClubCenterScreenState();
}

class _ClubCenterScreenState extends State<ClubCenterScreen> {
  int _tab = 0;

  NearbyWash get w => widget.wash;

  List<WashPackage> get _packages => [
    for (final p in w.items)
      if (p.isPackage) p,
  ];

  List<WashPackage> get _products => [
    for (final p in w.items)
      if (!p.isPackage) p,
  ];

  @override
  void initState() {
    super.initState();
    if (_packages.isEmpty && _products.isNotEmpty) _tab = 1;
  }

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final tabs = [
      'club.tabPackages'.tr(namedArgs: {'n': '${_packages.length}'}),
      'club.tabProducts'.tr(namedArgs: {'n': '${_products.length}'}),
      'club.tabBranches'.tr(namedArgs: {'n': '${w.branches.length}'}),
      'club.tabRatings'.tr(),
    ];
    final size = data.primarySize;
    return Scaffold(
      backgroundColor: Club.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              children: [
                ClubCurvedHeader(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  child: Row(
                    children: [
                      const ClubBackButton(),
                      const Spacer(),
                      const ClubCartButton(),
                      const SizedBox(width: 10),
                      if (w.wash.phone.isNotEmpty)
                        ClubCircleButton(
                          icon: Icons.call_outlined,
                          tooltip: 'club.call'.tr(),
                          onTap: () => launchUrl(Uri(scheme: 'tel', path: w.wash.phone)),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, top + 72, 16, 0),
                  child: _CenterCard(wash: w),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            sliver: SliverToBoxAdapter(
              child: ClubSegmented(
                labels: tabs,
                index: _tab,
                onInk: false,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            sliver: switch (_tab) {
              0 => _packagesList(context, size),
              1 => _productsGrid(),
              2 => _branchesList(),
              _ => SliverToBoxAdapter(child: ClubRatingsList(washId: w.wash.id)),
            },
          ),
        ],
      ),
    );
  }

  Widget _packagesList(BuildContext context, VehicleSize? size) {
    final list = _packages;
    if (list.isEmpty) {
      return SliverToBoxAdapter(
        child: ClubEmpty(icon: Icons.inventory_2_outlined, title: 'club.noPackagesHere'.tr()),
      );
    }
    return SliverList.list(
      children: [
        for (final (i, p) in list.indexed) ...[
          _PackageCard(
            listing: PackageListing(package: p, wash: w),
            highlight: i == 0 && list.length > 1,
          ),
          const SizedBox(height: 10),
        ],
        if (size != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'club.pricesForSize'.tr(namedArgs: {'size': size.labelKey.tr()}),
              textAlign: TextAlign.center,
              style: ClubText.small,
            ),
          ),
      ],
    );
  }

  Widget _productsGrid() {
    final list = _products;
    if (list.isEmpty) {
      return SliverToBoxAdapter(
        child: ClubEmpty(icon: Icons.shopping_bag_outlined, title: 'club.noProductsHere'.tr()),
      );
    }
    return SliverGrid.count(
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.6,
      children: [
        for (final p in list)
          ClubProductCard(listing: PackageListing(package: p, wash: w), showCenter: false),
      ],
    );
  }

  Widget _branchesList() => SliverList.list(
    children: [
      for (final b in w.branches) ...[
        ClubCard(
          child: Row(
            children: [
              Icon(Icons.place_outlined, color: Club.strong),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name, style: ClubText.bodyBold),
                    if (b.address.isNotEmpty) Text(b.address, style: ClubText.small),
                    if (b.openNow case final open?)
                      Text(
                        open ? 'club.openNow'.tr() : 'club.closedNow'.tr(),
                        style: ClubText.small.copyWith(
                          color: open ? Club.okText : Club.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (b.workingHours.isNotEmpty) Text(b.workingHours, style: ClubText.small),
                    if (w.distanceTo(b) case final km?) Text(clubDistance(km), style: ClubText.small),
                    if (w.wash.bookingEnabled && w.wash.isOpen && b.hasHours)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ClubOutlineButton(
                          height: 40,
                          icon: Icons.event_outlined,
                          label: 'club.bookButton'.tr(),
                          onPressed: () => clubPush(context, '/club/booking', ClubBookingScreen(wash: w, branch: b)),
                        ),
                      ),
                  ],
                ),
              ),
              ClubCircleButton(
                icon: Icons.near_me_outlined,
                tooltip: 'club.directions'.tr(),
                background: Club.bg,
                onTap: () => launchUrl(
                  Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${b.latitude},${b.longitude}'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    ],
  );
}

class _CenterCard extends StatelessWidget {
  const _CenterCard({required this.wash});

  final NearbyWash wash;

  @override
  Widget build(BuildContext context) {
    final branch = wash.nearestBranch;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Club.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: Club.shadow, blurRadius: 20, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClubLogo(
                name: wash.wash.name,
                url: wash.wash.logoUrl,
                size: 56,
                circle: true,
                tone: clubCenterTone(wash),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(wash.wash.name, style: ClubText.title.copyWith(fontSize: 18)),
                    Text(
                      [
                        if (wash.wash.ratingAvg case final r?)
                          '★ ${r.toStringAsFixed(1)} (${'club.ratingsCount'.plural(wash.wash.ratingCount)})',
                        'club.branchesCount'.plural(wash.branches.length),
                      ].join(' • '),
                      style: ClubText.small,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (wash.wash.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              wash.wash.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: ClubText.small.copyWith(height: 1.6, fontSize: 13),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              wash.wash.isOpen
                  ? ClubPill('club.openNow'.tr(), height: 30)
                  : ClubPill('club.closedNow'.tr(), background: Club.dangerBg, color: Club.danger, height: 30),
              if (branch != null && wash.distanceKm != null)
                ClubPill(
                  'club.nearestBranch'.tr(namedArgs: {'distance': clubDistance(wash.distanceKm)}),
                  background: Club.bg,
                  color: Club.text,
                  height: 30,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({required this.listing, required this.highlight});

  final PackageListing listing;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final data = ClubScope.of(context);
    final p = listing.package;
    final price = clubPriceFor(p, data.primarySize);
    final validity = p.validityValue > 0
        ? (p.validityUnit == ValidityUnit.months
              ? 'club.validMonths'.plural(p.validityValue)
              : 'club.validDays'.plural(p.validityValue))
        : null;
    final sub = [
      if (p.includes.isNotEmpty) p.includes.take(3).join(' + '),
      ?validity,
    ].join(' • ');
    return ClubCard(
      borderColor: highlight ? Club.strong : Club.line,
      borderWidth: highlight ? 2 : 1,
      onTap: () => clubOpenListing(context, listing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(p.name(lang), style: ClubText.bodyBold.copyWith(fontSize: 15))),
              if (highlight) ClubPill('club.mostPopular'.tr(), background: Club.lime, color: Club.ink, height: 24),
            ],
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ClubText.small),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              if (p.isPackage && p.washesCount > 0)
                Text('club.washesCount'.plural(p.washesCount), style: ClubText.small.copyWith(color: Club.okText, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (price != null)
                ClubPrice(
                  formatPrice(price.price),
                  original: clubOriginal(p, price),
                  style: ClubText.title,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

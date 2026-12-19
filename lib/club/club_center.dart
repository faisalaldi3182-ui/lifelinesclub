import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/car_wash_models.dart';
import '../services/wash_discovery_service.dart';
import 'club_booking.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_market.dart';
import 'club_ratings_list.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// صفحة المركز: الغلاف واللوجو، وتبويبات الباقات والمنتجات (زي المنيو) والفروع،
/// وشريط السلة عايم تحت.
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
    final bookable = w.wash.bookingEnabled && w.wash.isOpen
        ? w.branches.where((b) => b.hasHours).firstOrNull
        : null;
    final list = CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              children: [
                SizedBox(height: top + 190, width: double.infinity, child: ClubCenterCover(wash: w)),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, top + 12, 16, 0),
                  child: Row(
                    children: [
                      const ClubBackButton(),
                      const Spacer(),
                      if (w.wash.phone.isNotEmpty) ...[
                        ClubCircleButton(
                          icon: Icons.call_outlined,
                          tooltip: 'club.call'.tr(),
                          onTap: () => launchUrl(Uri(scheme: 'tel', path: w.wash.phone)),
                        ),
                        const SizedBox(width: 10),
                      ],
                      const ClubCartButton(),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(top: top + 142),
                  child: ClubSheet(
                    padding: const EdgeInsets.fromLTRB(20, 48, 20, 0),
                    child: _CenterInfo(
                      wash: w,
                      onBook: bookable == null
                          ? null
                          : () => clubPush(context, '/club/booking', ClubBookingScreen(wash: w, branch: bookable)),
                    ),
                  ),
                ),
                Positioned(
                  top: top + 104,
                  left: 0,
                  right: 0,
                  child: Center(child: ClubRingLogo(wash: w, size: 72)),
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
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
            sliver: switch (_tab) {
              0 => _packagesList(context, size),
              1 => _productsList(),
              2 => _branchesList(),
              _ => SliverToBoxAdapter(child: ClubRatingsList(washId: w.wash.id)),
            },
          ),
        ],
    );
    return Scaffold(
      backgroundColor: Club.surface,
      body: Stack(
        children: [
          Positioned.fill(child: list),
          const Positioned(left: 0, right: 0, bottom: 0, child: ClubCartBar()),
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
        for (final p in list) ClubMenuRow(listing: PackageListing(package: p, wash: w)),
        if (size != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'club.pricesForSize'.tr(namedArgs: {'size': size.labelKey.tr()}),
              textAlign: TextAlign.center,
              style: ClubText.small,
            ),
          ),
      ],
    );
  }

  Widget _productsList() {
    final list = _products;
    if (list.isEmpty) {
      return SliverToBoxAdapter(
        child: ClubEmpty(icon: Icons.shopping_bag_outlined, title: 'club.noProductsHere'.tr()),
      );
    }
    return SliverList.list(
      children: [
        for (final p in list) ClubMenuRow(listing: PackageListing(package: p, wash: w)),
      ],
    );
  }

  Widget _branchesList() => SliverList.list(
    children: [
      const SizedBox(height: 10),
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

class _CenterInfo extends StatelessWidget {
  const _CenterInfo({required this.wash, required this.onBook});

  final NearbyWash wash;

  /// null = المركز ما يقبل حجز.
  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        wash.wash.name,
        textAlign: TextAlign.center,
        style: ClubText.h1.copyWith(fontSize: 21, height: 1.35),
      ),
      if (wash.wash.ratingAvg != null) Center(child: ClubRatingLine(wash: wash)),
      const SizedBox(height: 8),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          clubOpenPill(wash, height: 28),
          if (wash.distanceKm != null)
            ClubPill(
              'club.nearestBranch'.tr(namedArgs: {'distance': clubDistance(wash.distanceKm)}),
              background: Club.surfaceAlt,
              color: Club.text,
              height: 28,
            ),
          ClubPill(
            'club.branchesCount'.plural(wash.branches.length),
            background: Club.surfaceAlt,
            color: Club.text,
            height: 28,
          ),
        ],
      ),
      if (wash.wash.description.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          wash.wash.description,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: ClubText.small.copyWith(height: 1.6, fontSize: 13),
        ),
      ],
      if (onBook != null) ...[
        const SizedBox(height: 12),
        ClubOutlineButton(height: 44, icon: Icons.event_outlined, label: 'club.bookButton'.tr(), onPressed: onBook),
      ],
    ],
  );
}

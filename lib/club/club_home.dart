import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../screens/customer/marketplace_widgets.dart' show discountPercent;
import '../screens/customer/vehicles.dart';
import '../screens/notifications_screen.dart';
import '../services/notification_repository.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'club_browse.dart';
import 'club_banners.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_market.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// الرئيسية: الموقع والسيارة والبحث، الأقسام، البنرات والبوسترات، مشترياته
/// السابقة، العروض، المراكز القريبة، والمنتجات. وباقته الشغّالة عايمة تحت.
class ClubHome extends StatefulWidget {
  const ClubHome({super.key, required this.userName, required this.onOpenPackages});

  final String userName;
  final VoidCallback onOpenPackages;

  @override
  State<ClubHome> createState() => _ClubHomeState();
}

class _ClubHomeState extends State<ClubHome> {
  Stream<int>? _unread;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _unread = NotificationRepository(
        userId: user.uid,
        userRole: 'customer',
        joinedAt: user.metadata.creationTime,
      ).watchUnreadCount();
    }
  }

  void _openNotifications() {
    if (!ensureSignedIn(context)) return;
    final user = FirebaseAuth.instance.currentUser!;
    clubPush(
      context,
      '/notifications',
      NotificationsScreen(
        userId: user.uid,
        userRole: 'customer',
        joinedAt: user.metadata.creationTime,
      ),
    );
  }

  void _openCars() {
    if (!ensureSignedIn(context)) return;
    clubPush(context, '/club/cars', const MyVehiclesScreen());
  }

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final now = DateTime.now();
    final firstName = widget.userName.trim().split(RegExp(r'\s+')).first;
    final hello = data.isGuest || firstName.isEmpty
        ? 'club.helloGuest'.tr()
        : 'club.hello'.tr(namedArgs: {'name': firstName});

    final all = data.allListings;
    bool available(PackageListing l) => l.wash.wash.isOpen && !l.package.soldOut;
    int off(PackageListing l) => discountPercent(l.package) ?? 0;
    final offers = [
      for (final l in all)
        if (off(l) > 0 && available(l)) l,
    ]..sort((a, b) => off(b).compareTo(off(a)));
    final services = [
      for (final l in all)
        if (l.package.kind != ItemKind.product && available(l)) l,
    ].take(12).toList();
    final products = clubNearbyProducts(all).where((l) => l.package.kind == ItemKind.product).take(12).toList();
    final posters = clubPosters(data);
    final again = clubBuyAgain(data);
    final active = [
      for (final c in data.activeCards(now))
        if (!c.isVoucher) c,
    ];
    final car = data.primaryVehicle;
    Widget g(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: Club.gutter), child: w);
    void openCategory(ServiceCategory c) => clubPush(context, '/club/category', ClubCategoryScreen(category: c));
    final circles = ClubCategoryCircles(categories: data.categories, onTap: openCategory);

    final list = RefreshIndicator(
      color: Club.strong,
      onRefresh: data.load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: ClubCurvedHeader(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _CarTitle(
                          top: data.placeName ?? hello,
                          label: car == null
                              ? 'club.addCarShort'.tr()
                              : [car.label.isEmpty ? car.plate : car.label, car.size.labelKey.tr()].join('، '),
                          onTap: _openCars,
                        ),
                      ),
                      const SizedBox(width: 10),
                      StreamBuilder<int>(
                        stream: _unread,
                        builder: (context, snap) => ClubCircleButton(
                          icon: Icons.notifications_none_rounded,
                          tooltip: 'club.notifications'.tr(),
                          dot: (snap.data ?? 0) > 0,
                          onTap: _openNotifications,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const ClubCartButton(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _SearchPill(onTap: () => clubPush(context, '/club/search', const ClubSearchScreen())),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(0, 14, 0, active.isEmpty ? 24 : 96),
            sliver: SliverList.list(
              children: [
                if (data.loading && data.catalog.washes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (data.failed && data.catalog.washes.isEmpty)
                  g(ClubEmpty(
                    icon: Icons.wifi_off_rounded,
                    title: 'club.loadFailed'.tr(),
                    action: 'club.retry'.tr(),
                    onAction: data.load,
                  ))
                else if (data.catalog.washes.isEmpty) ...[
                  circles,
                  g(ClubEmpty(
                    icon: Icons.location_searching_rounded,
                    title: 'club.noCentersTitle'.tr(),
                    body: 'club.noCentersBody'.tr(),
                  )),
                ] else ...[
                  circles,
                  const SizedBox(height: 16),
                  g(const ClubBannerCarousel(gap: 14)),
                  if (posters.isNotEmpty) ClubPosterRail(posters: posters, onOpenCategory: openCategory),
                  if (again.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    // عنصر واحد: كارت بعرض الشاشة بدل صف فاضي
                    if (again.length == 1) ...[
                      g(ClubSectionTitle('club.buyAgain'.tr())),
                      const SizedBox(height: 10),
                      g(ClubCard(
                        border: false,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: ClubMenuRow(listing: again.first, divider: false),
                      )),
                    ] else
                      ClubListingRail(title: 'club.buyAgain'.tr(), items: again),
                  ],
                  // عرض أو اثنين يكفيهم البوستر
                  if (offers.length > 2) ...[
                    const SizedBox(height: 22),
                    ClubListingRail(title: 'club.offersNearYou'.tr(), items: offers.take(12).toList()),
                  ] else if (services.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    ClubListingRail(title: 'club.servicesNearYou'.tr(), items: services),
                  ],
                  const SizedBox(height: 22),
                  g(ClubSectionTitle(
                    'club.nearYou'.tr(),
                    action: 'club.showMap'.tr(),
                    onAction: () => clubPush(context, '/club/map', const ClubMapScreen()),
                  )),
                  const SizedBox(height: 8),
                  for (final w in data.catalog.washes.take(8)) ...[
                    g(ClubCenterCard(wash: w)),
                    const SizedBox(height: 12),
                  ],
                  if (products.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ClubListingRail(
                      title: 'club.productsNearYou'.tr(),
                      items: products,
                      onSeeAll: () => clubPush(context, '/club/products', const ClubProductsScreen()),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (active.isEmpty) return list;
    return Stack(
      children: [
        Positioned.fill(child: list),
        Positioned(left: 14, right: 14, bottom: 12, child: ClubPackageBar(card: active.first)),
      ],
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Club.surface,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: SizedBox(
        height: 50,
        child: Row(
          children: [
            const SizedBox(width: 16),
            Icon(Icons.search_rounded, color: Club.muted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'club.searchHint'.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ClubText.small.copyWith(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// الموقع وتحته السيارة (الأسعار حسب حجمها) — الضغط يفتح سياراتي.
class _CarTitle extends StatelessWidget {
  const _CarTitle({required this.top, required this.label, required this.onTap});

  final String top;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            top,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClubText.small.copyWith(color: Club.onInkDim, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.h1.copyWith(color: Colors.white, fontSize: 19),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Club.lime, size: 22),
            ],
          ),
        ],
      ),
    ),
  );
}

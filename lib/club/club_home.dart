import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../models/wash_card.dart';
import '../screens/customer/marketplace_widgets.dart' show discountPercent;
import '../screens/customer/vehicles.dart';
import '../screens/notifications_screen.dart';
import '../services/notification_repository.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'club_browse.dart';
import 'club_banners.dart';
import 'club_card.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// الرئيسية: تحية + بحث + سيارتي، الباقة الشغّالة، الفئات، عرض، قريب منك.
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
    final lang = context.locale.languageCode;
    final now = DateTime.now();
    final firstName = widget.userName.trim().split(RegExp(r'\s+')).first;
    final hello = data.isGuest || firstName.isEmpty
        ? 'club.helloGuest'.tr()
        : 'club.hello'.tr(namedArgs: {'name': firstName});
    final greeting = now.hour < 12 ? 'club.morning'.tr() : 'club.evening'.tr();

    // كل الفئات المفعّلة من اللوحة، حتى اللي لسه ما فيها خدمات
    final tiles = data.categories;
    final listings = data.allListings;
    final offer = ([
      for (final l in listings)
        if (discountPercent(l.package) != null) l,
    ]..sort((a, b) => discountPercent(b.package)!.compareTo(discountPercent(a.package)!)))
        .firstOrNull;
    final active = [
      for (final c in data.activeCards(now))
        if (!c.isVoucher) c,
    ];
    final car = data.primaryVehicle;
    // منتجات المراكز القريبة (الأقرب ثم اللي عليه خصم)
    final allProducts = clubNearbyProducts(listings);
    final products = allProducts.take(12).toList();
    // عروض: المخفّض، الأكبر خصماً أول
    final deals = [
      for (final l in allProducts)
        if (discountPercent(l.package) != null) l,
    ]..sort((a, b) => discountPercent(b.package)!.compareTo(discountPercent(a.package)!));
    // صف لكل قسم فيه منتجات كفاية (زيوت، كفرات، ...)
    final categoryRails = [
      for (final c in tiles)
        if (allProducts.where((l) => l.package.serviceCategory == c.id).toList() case final items when items.length >= 3)
          (category: c, items: items.take(12).toList()),
    ].take(3).toList();
    Widget g(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: Club.gutter), child: w);
    void openProducts({String? category, bool deals = false}) => clubPush(
      context,
      '/club/products',
      ClubProductsScreen(initialCategory: category, dealsOnly: deals),
    );

    return RefreshIndicator(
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.placeName ?? greeting,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ClubText.small.copyWith(color: Club.onInkDim, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hello,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ClubText.h1.copyWith(color: Colors.white, fontSize: 21),
                            ),
                          ],
                        ),
                      ),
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
                  const SizedBox(height: 14),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _CarChip(
                      label: car == null
                          ? 'club.addYourCar'.tr()
                          : 'club.myCar'.tr(namedArgs: {
                              'car': car.label.isEmpty ? car.plate : car.label,
                              'size': car.size.labelKey.tr(),
                            }),
                      onTap: _openCars,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 18, 0, 24),
            sliver: SliverList.list(
              children: [
                if (active.isNotEmpty) ...[
                  g(_ActivePackage(card: active.first, lang: lang, more: active.length - 1, onMore: widget.onOpenPackages)),
                  const SizedBox(height: 20),
                ],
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
                  g(Text('club.whatDoesYourCarNeed'.tr(), style: ClubText.section)),
                  const SizedBox(height: 12),
                  g(_CategoryGrid(categories: tiles, lang: lang)),
                  g(ClubEmpty(
                    icon: Icons.location_searching_rounded,
                    title: 'club.noCentersTitle'.tr(),
                    body: 'club.noCentersBody'.tr(),
                  )),
                ] else ...[
                  g(const ClubBannerCarousel()),
                  const SizedBox(height: 18),
                  g(Text('club.whatDoesYourCarNeed'.tr(), style: ClubText.section)),
                  const SizedBox(height: 12),
                  g(_CategoryGrid(categories: tiles, lang: lang)),
                  if (deals.length >= 2) ...[
                    const SizedBox(height: 22),
                    _ProductRail(
                      title: 'club.todayDeals'.tr(),
                      icon: Icons.local_fire_department_rounded,
                      items: deals.take(12).toList(),
                      onSeeAll: () => openProducts(deals: true),
                    ),
                  ],
                  if (products.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    _ProductRail(
                      title: 'club.productsNearYou'.tr(),
                      items: products,
                      onSeeAll: openProducts,
                    ),
                  ],
                  if (offer != null) ...[
                    const SizedBox(height: 22),
                    g(_OfferBanner(listing: offer, lang: lang)),
                  ],
                  for (final rail in categoryRails) ...[
                    const SizedBox(height: 22),
                    _ProductRail(
                      title: rail.category.name(lang),
                      items: rail.items,
                      onSeeAll: () => openProducts(category: rail.category.id),
                    ),
                  ],
                  const SizedBox(height: 22),
                  g(ClubSectionTitle(
                    'club.nearYou'.tr(),
                    action: 'club.showMap'.tr(),
                    onAction: () => clubPush(context, '/club/map', const ClubMapScreen()),
                  )),
                  const SizedBox(height: 8),
                  for (final w in data.catalog.washes.take(6)) ...[
                    g(ClubCenterRow(wash: w)),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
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

class _CarChip extends StatelessWidget {
  const _CarChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Club.inkSoft,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.directions_car_filled_outlined, color: Club.lime, size: 17),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ClubText.small.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.keyboard_arrow_down_rounded, color: Club.onInkDim, size: 18),
          ],
        ),
      ),
    ),
  );
}

class _ActivePackage extends StatelessWidget {
  const _ActivePackage({
    required this.card,
    required this.lang,
    required this.more,
    required this.onMore,
  });

  final WashCard card;
  final String lang;
  final int more;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final days = card.expiresAt?.difference(DateTime.now()).inDays;
    return ClubCard(
      onTap: () => clubPush(context, '/club/card', ClubCardScreen(cardId: card.id)),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: Club.okBg, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.qr_code_2_rounded, color: Club.okText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'club.yourPackageAt'.tr(namedArgs: {'center': card.washName}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.bodyBold,
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    'club.remainingOf'.tr(namedArgs: {
                      'left': '${card.washesRemaining}',
                      'total': '${card.washesTotal}',
                    }),
                    if (days != null) 'club.endsInDays'.plural(days < 0 ? 0 : days),
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ClubPill('club.showCode'.tr(), background: Club.ink, color: Club.lime, height: 32),
        ],
      ),
    );
  }
}

/// صف منتجات بيتسحب بعرض الشاشة كلها (زي المتاجر الكبيرة).
class _ProductRail extends StatelessWidget {
  const _ProductRail({required this.title, required this.items, required this.onSeeAll, this.icon});

  final String title;
  final IconData? icon;
  final List<PackageListing> items;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: Club.danger),
              const SizedBox(width: 4),
            ],
            Expanded(child: ClubSectionTitle(title, action: 'club.seeAll'.tr(), onAction: onSeeAll)),
          ],
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 270,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) => SizedBox(width: 152, child: ClubProductCard(listing: items[i])),
        ),
      ),
    ],
  );
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.categories, required this.lang});

  final List<ServiceCategory> categories;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    return GridView(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 124,
      ),
      children: [
        for (final c in categories)
          Builder(
            builder: (context) {
              final tone = categoryTone(c.id);
              final items = data.catalog.itemsIn(c.id);
              final centers = items.map((l) => l.wash.wash.id).toSet().length;
              final prices = items.map((l) => l.package.minPrice).whereType<double>();
              final dark = tone.bg == Club.ink;
              final sub = items.isEmpty
                  ? 'club.noServicesYet'.tr()
                  : c.id == 'wash' && prices.isNotEmpty
                  ? 'club.fromPrice'.tr(namedArgs: {'price': formatPrice(prices.reduce((a, b) => a < b ? a : b))})
                  : 'club.centersCount'.plural(centers);
              return Material(
                color: tone.bg,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => clubPush(
                    context,
                    '/club/category',
                    ClubCategoryScreen(category: c),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // الصورة اللي الإدارة حاطتها للفئة من اللوحة
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CategoryArt(icon: c.icon, imageUrl: c.imageUrl),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name(lang),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ClubText.bodyBold.copyWith(
                                fontSize: 15,
                                color: dark ? Colors.white : Club.text,
                              ),
                            ),
                            Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ClubText.tiny.copyWith(
                                fontWeight: FontWeight.w500,
                                color: dark ? Club.onInkDim : tone.fg,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _OfferBanner extends StatelessWidget {
  const _OfferBanner({required this.listing, required this.lang});

  final PackageListing listing;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final off = discountPercent(listing.package) ?? 0;
    return Material(
      color: Club.lime,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => clubOpenListing(context, listing),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'club.offerOf'.tr(namedArgs: {'center': listing.wash.wash.name}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.small.copyWith(color: Club.ink, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'club.offerTitle'.tr(namedArgs: {'off': '$off', 'item': listing.package.name(lang)}),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.title.copyWith(color: Club.ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(color: Club.ink, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward_rounded, color: Club.lime, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

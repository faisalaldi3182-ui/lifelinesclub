import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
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
import 'club_home_parts.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// الرئيسية: تحية + بحث + سيارتي، الباقة الشغّالة، البانر، الفئات (فلتر)،
/// العرض، الخدمات، المنتجات، والمراكز القريبة.
class ClubHome extends StatefulWidget {
  const ClubHome({super.key, required this.userName, required this.onOpenPackages});

  final String userName;
  final VoidCallback onOpenPackages;

  @override
  State<ClubHome> createState() => _ClubHomeState();
}

class _ClubHomeState extends State<ClubHome> {
  Stream<int>? _unread;

  /// الفئة المختارة من الشريط (null = الكل).
  String? _category;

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
    final category = data.categories.where((c) => c.id == _category).firstOrNull;
    final all = data.allListings;
    final listings = category == null
        ? all
        : [
            for (final l in all)
              if (l.package.serviceCategory == category.id) l,
          ];
    bool available(PackageListing l) => l.wash.wash.isOpen && !l.package.soldOut;
    // البانر: أرخص باقة غسيل متاحة، وإلا أي باقة
    final packages = all.where((l) => l.package.isPackage && available(l) && l.package.minPrice != null).toList()
      ..sort((a, b) {
        final wash = (a.package.serviceCategory == 'wash' ? 0 : 1) - (b.package.serviceCategory == 'wash' ? 0 : 1);
        return wash != 0 ? wash : a.package.minPrice!.compareTo(b.package.minPrice!);
      });
    final hero = packages.firstOrNull;
    final offer = ([
      for (final l in listings)
        if (discountPercent(l.package) != null && available(l)) l,
    ]..sort((a, b) => discountPercent(b.package)!.compareTo(discountPercent(a.package)!)))
        .firstOrNull;
    // المتاح أول، والمراكز أصلاً مرتبة بالأقرب
    final services = [
      ...listings.where((l) => l.package.kind != ItemKind.product && available(l)),
      ...listings.where((l) => l.package.kind != ItemKind.product && !available(l)),
    ].take(12).toList();
    final products = clubNearbyProducts(listings).where((l) => l.package.kind == ItemKind.product).take(12).toList();
    final centers = [
      for (final w in data.catalog.washes)
        if (category == null || w.items.any((p) => p.serviceCategory == category.id)) w,
    ];
    final active = [
      for (final c in data.activeCards(now))
        if (!c.isVoucher) c,
    ];
    final car = data.primaryVehicle;
    Widget g(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: Club.gutter), child: w);
    final chips = ClubCategoryChips(
      categories: data.categories,
      selected: category?.id,
      onSelected: (id) => setState(() => _category = id),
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
                  chips,
                  g(ClubEmpty(
                    icon: Icons.location_searching_rounded,
                    title: 'club.noCentersTitle'.tr(),
                    body: 'club.noCentersBody'.tr(),
                  )),
                ] else ...[
                  g(ClubBannerCarousel(fallback: hero == null ? null : ClubHero(listing: hero))),
                  const SizedBox(height: 14),
                  chips,
                  if (offer != null) ...[
                    const SizedBox(height: 14),
                    g(ClubOfferStrip(listing: offer)),
                  ],
                  if (category != null && listings.isEmpty)
                    g(ClubEmpty(
                      icon: Icons.search_off_rounded,
                      title: 'club.noServicesYet'.tr(),
                      body: 'club.noServicesBody'.tr(namedArgs: {'category': category.name(lang)}),
                    )),
                  if (services.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    ClubHomeRail(
                      title: 'club.servicesNearYou'.tr(),
                      items: services,
                      onSeeAll: category == null
                          ? null
                          : () => clubPush(context, '/club/category', ClubCategoryScreen(category: category)),
                    ),
                  ],
                  if (products.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    ClubHomeRail(
                      title: 'club.productsNearYou'.tr(),
                      items: products,
                      onSeeAll: () => clubPush(
                        context,
                        '/club/products',
                        ClubProductsScreen(initialCategory: category?.id),
                      ),
                    ),
                  ],
                  if (centers.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  g(ClubSectionTitle(
                    'club.nearYou'.tr(),
                    action: 'club.showMap'.tr(),
                    onAction: () => clubPush(context, '/club/map', const ClubMapScreen()),
                  )),
                  const SizedBox(height: 8),
                  for (final w in centers.take(6)) ...[
                    g(ClubCenterRow(wash: w)),
                    const SizedBox(height: 10),
                  ],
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

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../screens/customer/marketplace_widgets.dart' show discountPercent;
import '../services/wash_discovery_service.dart';
import 'club_add.dart';
import 'club_booking.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_fly.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// صورة العنصر، وإلا صورة نوعه الجاهزة، وإلا أيقونة الفئة.
class ClubItemPhoto extends StatelessWidget {
  const ClubItemPhoto({super.key, required this.package, this.preferStock = false});

  final WashPackage package;

  /// البانر: صورنا الجاهزة أول (مصوّرة بمساحة للكتابة).
  final bool preferStock;

  @override
  Widget build(BuildContext context) {
    final tone = categoryTone(package.serviceCategory);
    final stock = clubStockPhoto(package);
    final url = package.imageUrls.firstOrNull ?? '';
    final fallback = stock != null
        ? Image.asset(stock, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
        : ColoredBox(
            color: tone.bg,
            child: Center(child: Icon(tone.icon, color: tone.fg, size: 44)),
          );
    if (url.isEmpty || (preferStock && stock != null)) return fallback;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 800,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// صورة غامقة بعرض الكارت، والكتابة على الجهة الفاضية منها.
class _PhotoPanel extends StatelessWidget {
  const _PhotoPanel({required this.package, required this.height, required this.onTap, required this.child});

  final WashPackage package;
  final double height;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Club.ink,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Stack(
          children: [
            Positioned.fill(
              // السيارة يسار الصورة: في الإنجليزي نعكسها عشان الكتابة ما تغطّيها
              child: Transform.flip(
                flipX: Directionality.of(context) == TextDirection.ltr,
                child: ClubItemPhoto(package: package, preferStock: true),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    stops: [0.25, 0.8],
                    colors: [Color(0xE6111614), Color(0x00111614)],
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    ),
  );
}

/// البانر الكبير: خدمة حقيقية من الكتالوج بسعرها.
class ClubHero extends StatelessWidget {
  const ClubHero({super.key, required this.listing});

  final PackageListing listing;

  @override
  Widget build(BuildContext context) {
    final p = listing.package;
    final price = clubPriceFor(p, ClubScope.of(context).primarySize);
    return _PhotoPanel(
      package: p,
      height: 190,
      onTap: () => clubOpenListing(context, listing),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: FractionallySizedBox(
          widthFactor: 0.62,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_outlined, size: 15, color: Club.lime),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'club.featuredService'.tr(),
                      style: ClubText.small.copyWith(color: Club.lime, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                p.name(context.locale.languageCode),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ClubText.h1.copyWith(color: Colors.white, fontSize: 22, height: 1.3),
              ),
              Text(
                listing.wash.wash.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ClubText.small.copyWith(color: Club.onInkDim),
              ),
              if (price != null)
                Text(
                  'club.fromPrice'.tr(namedArgs: {'price': formatPrice(price.price)}),
                  style: ClubText.title.copyWith(color: Colors.white, fontSize: 18),
                ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: FilledButton(
                  onPressed: () => clubOpenListing(context, listing),
                  style: FilledButton.styleFrom(
                    backgroundColor: Club.lime,
                    foregroundColor: Club.ink,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: ClubText.bodyBold,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text('club.seeDetails'.tr(), overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط العرض: أكبر خصم حقيقي. يختفي لو ما فيه خصومات.
class ClubOfferStrip extends StatelessWidget {
  const ClubOfferStrip({super.key, required this.listing});

  final PackageListing listing;

  @override
  Widget build(BuildContext context) => _PhotoPanel(
    package: listing.package,
    height: 72,
    onTap: () => clubOpenListing(context, listing),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.local_offer_outlined, size: 14, color: Club.lime),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'club.offerOf'.tr(namedArgs: {'center': listing.wash.wash.name}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ClubText.small.copyWith(color: const Color(0xFFD5DAD7)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'club.offerTitle'.tr(
                    namedArgs: {
                      'off': '${discountPercent(listing.package) ?? 0}',
                      'item': listing.package.name(context.locale.languageCode),
                    },
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.bodyBold.copyWith(color: Colors.white, fontSize: 15),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 8, 7),
            decoration: BoxDecoration(color: const Color(0xCC111614), borderRadius: BorderRadius.circular(99)),
            child: Row(
              children: [
                Text('club.seeOffer'.tr(), style: ClubText.small.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// شريط الفئات: "الكل" وبعدها الفئات المفعّلة من اللوحة (بصورها).
class ClubCategoryChips extends StatelessWidget {
  const ClubCategoryChips({super.key, required this.categories, required this.selected, required this.onSelected});

  final List<ServiceCategory> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
      children: [
        _chip(null, 'club.all'.tr(), null),
        for (final c in categories) ...[
          const SizedBox(width: 8),
          _chip(
            c.id,
            c.name(context.locale.languageCode),
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: SizedBox(width: 26, height: 26, child: CategoryArt(icon: c.icon, imageUrl: c.imageUrl)),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _chip(String? id, String label, Widget? art) {
    final on = selected == id;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? Club.lime : Club.surface,
        shape: StadiumBorder(side: BorderSide(color: on ? Club.lime : Club.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onSelected(id),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(art == null ? 18 : 10, 0, 16, 0),
            child: Row(
              children: [
                if (art != null) ...[art, const SizedBox(width: 8)],
                Text(label, style: ClubText.bodyBold.copyWith(color: on ? Club.ink : Club.text)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// صف كروت الرئيسية: كرتين في الشاشة والباقي بالسحب.
class ClubHomeRail extends StatelessWidget {
  const ClubHomeRail({super.key, required this.title, required this.items, this.onSeeAll});

  final String title;
  final List<PackageListing> items;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final full = MediaQuery.sizeOf(context).width - Club.gutter * 2;
    final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
          child: ClubSectionTitle(title, action: onSeeAll == null ? null : 'club.seeAll'.tr(), onAction: onSeeAll),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120 + 116 * (scale < 1 ? 1 : scale),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(
              width: items.length == 1 ? full : (full - 10) / 2,
              child: ClubHomeCard(listing: items[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// كارت الرئيسية: صورة، تقييم المركز، الاسم، السعر، وزر واحد.
class ClubHomeCard extends StatefulWidget {
  const ClubHomeCard({super.key, required this.listing});

  final PackageListing listing;

  @override
  State<ClubHomeCard> createState() => _ClubHomeCardState();
}

class _ClubHomeCardState extends State<ClubHomeCard> {
  final _imageKey = GlobalKey();

  PackageListing get listing => widget.listing;

  /// فرع يقبل حجز موعد (لو المركز مفعّل الحجز).
  WashBranch? get _bookable {
    final w = listing.wash;
    if (listing.package.kind == ItemKind.product || !w.wash.bookingEnabled || !w.wash.isOpen) return null;
    final nearest = w.nearestBranch;
    if (nearest != null && nearest.hasHours) return nearest;
    return w.branches.where((b) => b.hasHours).firstOrNull;
  }

  void _action() {
    final branch = _bookable;
    if (branch != null) {
      clubPush(context, '/club/booking', ClubBookingScreen(wash: listing.wash, branch: branch));
      return;
    }
    // الحجم مو معروف: يختاره من صفحة العنصر
    if (!clubCanQuickAdd(listing, ClubScope.read(context).primarySize)) {
      clubOpenListing(context, listing);
      return;
    }
    if (listing.package.kind == ItemKind.product) {
      clubAddToCart(context, listing, from: clubRectOf(_imageKey));
      return;
    }
    final item = clubBuildItem(context, listing);
    if (item != null) showClubQuickPay(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final p = listing.package;
    final w = listing.wash;
    final price = clubPriceFor(p, ClubScope.of(context).primarySize);
    final exact = clubCanQuickAdd(listing, ClubScope.of(context).primarySize);
    final off = discountPercent(p);
    final enabled = w.wash.isOpen && !p.soldOut && price != null;
    final label = p.soldOut
        ? 'club.soldOut'
        : !w.wash.isOpen
        ? 'club.closedShort'
        : _bookable != null
        ? 'club.bookShort'
        : p.kind == ItemKind.product
        ? 'club.toCart'
        : 'club.buyShort';
    return Material(
      color: Club.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Club.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => clubOpenListing(context, listing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                key: _imageKey,
                fit: StackFit.expand,
                children: [
                  ClubItemPhoto(package: p),
                  if (w.wash.ratingAvg case final r?)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: _badge(
                        const Color(0xCC111614),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF2C26B)),
                            const SizedBox(width: 4),
                            Text(r.toStringAsFixed(1), style: ClubText.tiny.copyWith(color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  if (off != null)
                    PositionedDirectional(
                      top: 8,
                      end: 8,
                      child: _badge(
                        const Color(0xFFD92D20),
                        Text('-$off%', style: ClubText.tiny.copyWith(color: Colors.white)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name(context.locale.languageCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ClubText.bodyBold.copyWith(fontSize: 15, height: 1.4),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          w.wash.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ClubText.small.copyWith(height: 1.4),
                        ),
                      ),
                      if (w.distanceKm != null)
                        Text(' • ${clubDistance(w.distanceKm)}', style: ClubText.small.copyWith(height: 1.4)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: price == null
                            ? const SizedBox.shrink()
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: exact
                                    ? ClubPrice(formatPrice(price.price), style: ClubText.price)
                                    : Text(
                                        'club.fromPrice'.tr(namedArgs: {'price': formatPrice(price.price)}),
                                        style: ClubText.price,
                                      ),
                              ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 36,
                        child: FilledButton(
                          onPressed: enabled ? _action : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: Club.lime,
                            foregroundColor: Club.ink,
                            disabledBackgroundColor: Club.surfaceAlt,
                            disabledForegroundColor: Club.muted,
                            shape: const StadiumBorder(),
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            textStyle: ClubText.bodyBold.copyWith(fontSize: 13),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (enabled) ...[
                                Icon(_bookable != null ? Icons.event_outlined : Icons.add_rounded, size: 16),
                                const SizedBox(width: 4),
                              ],
                              Text(label.tr()),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(Color color, Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
    child: child,
  );
}

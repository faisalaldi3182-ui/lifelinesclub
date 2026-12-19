import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../models/wash_card.dart';
import '../screens/customer/marketplace_widgets.dart' show discountPercent;
import '../services/wash_discovery_service.dart';
import 'club_card.dart';
import 'club_cart.dart';
import 'club_checkout.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

// ---------------------------------------------------------------------------
// الأقسام والبوسترات (الرئيسية)
// ---------------------------------------------------------------------------

/// خلفية دائرة القسم: لون هادي لكل فئة ورا رسمتها.
Color clubArtTint(String categoryId) {
  final d = Club.isDark;
  return Color(switch (categoryId) {
    'wash' => d ? 0xFF16303F : 0xFFE1F0FB,
    'oil' || 'oils' => d ? 0xFF3A2A12 : 0xFFFCEFD3,
    'tires' || 'tyres' => d ? 0xFF172442 : 0xFFE3ECFA,
    'protection' || 'polish' || 'tint' || 'ppf' => d ? 0xFF2E1E3A : 0xFFF0E6F7,
    'accessories' => d ? 0xFF3A2028 : 0xFFFBE6EA,
    _ => d ? 0xFF272E2B : 0xFFE9EDE9,
  });
}

/// الأقسام بصورها في دوائر؛ الضغط يفتح صفحة القسم.
class ClubCategoryCircles extends StatelessWidget {
  const ClubCategoryCircles({super.key, required this.categories, required this.onTap});

  final List<ServiceCategory> categories;
  final ValueChanged<ServiceCategory> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 70 + 24 * clubTextScale(context),
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Club.gutter - 5),
      itemCount: categories.length,
      itemBuilder: (context, i) {
        final c = categories[i];
        return Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(Club.radius),
            onTap: () => onTap(c),
            child: SizedBox(
              width: 74,
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: clubArtTint(c.id), shape: BoxShape.circle),
                    padding: EdgeInsets.all(c.imageUrl.isEmpty ? 8 : 0),
                    child: CategoryArt(icon: c.icon, imageUrl: c.imageUrl),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.name(context.locale.languageCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ClubText.body.copyWith(fontSize: 13, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// بوستر قسم: أكبر خصم حقيقي فيه، وإلا أقل سعر ([off] = null).
typedef ClubPosterData = ({ServiceCategory category, PackageListing listing, int? off});

/// بوستر لكل قسم فيه شي متاح (اللي عليه خصم أول).
List<ClubPosterData> clubPosters(ClubData data) {
  int off(PackageListing l) => discountPercent(l.package) ?? 0;
  final posters = <ClubPosterData>[];
  for (final c in data.categories) {
    final items = [
      for (final l in data.catalog.itemsIn(c.id))
        if (l.wash.wash.isOpen && !l.package.soldOut && l.package.minPrice != null) l,
    ];
    if (items.isEmpty) continue;
    final best = items.reduce((a, b) => off(b) > off(a) ? b : a);
    final cheapest = items.reduce((a, b) => b.package.minPrice! < a.package.minPrice! ? b : a);
    posters.add(
      off(best) > 0
          ? (category: c, listing: best, off: off(best))
          : (category: c, listing: cheapest, off: null),
    );
  }
  posters.sort((a, b) => (b.off ?? 0).compareTo(a.off ?? 0));
  return posters.take(6).toList();
}

class ClubPosterRail extends StatelessWidget {
  const ClubPosterRail({super.key, required this.posters, required this.onOpenCategory});

  final List<ClubPosterData> posters;
  final ValueChanged<ServiceCategory> onOpenCategory;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 98 + 74 * clubTextScale(context),
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
      itemCount: posters.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, i) => ClubPoster(
        poster: posters[i],
        look: i % 3,
        onTap: () => posters[i].off == null
            ? onOpenCategory(posters[i].category)
            : clubOpenListing(context, posters[i].listing),
      ),
    ),
  );
}

class ClubPoster extends StatelessWidget {
  const ClubPoster({super.key, required this.poster, required this.look, required this.onTap});

  final ClubPosterData poster;

  /// 0 أسود، 1 ليموني، 2 لون القسم.
  final int look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final c = poster.category;
    final off = poster.off;
    final (bg, fg) = switch (look) {
      0 => (Club.isDark ? Club.inkSoft : Club.ink, Club.lime),
      1 => (Club.lime, Club.ink),
      _ => (clubArtTint(c.id), Club.text),
    };
    Widget line(String text, TextStyle style) =>
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(color: fg, height: 1.35));
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(Club.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 154,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              line(c.name(lang), ClubText.body.copyWith(fontSize: 13)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: line(
                  off != null
                      ? 'club.posterOff'.tr(namedArgs: {'off': '$off'})
                      : 'club.fromPrice'.tr(namedArgs: {'price': formatPrice(poster.listing.package.minPrice!)}),
                  ClubText.h1.copyWith(fontSize: 23),
                ),
              ),
              line(off != null ? poster.listing.package.name(lang) : 'club.posterNear'.tr(), ClubText.small),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.bottomEnd,
                  child: AspectRatio(
                    aspectRatio: 1.1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(c.imageUrl.isEmpty ? 0 : 14),
                      child: CategoryArt(icon: c.icon, imageUrl: c.imageUrl),
                    ),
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

/// آخر مشتريات العميل اللي لسه متاحة في الكتالوج (من غير تكرار).
List<PackageListing> clubBuyAgain(ClubData data) {
  final cards = [
    for (final c in data.cards)
      if (c.source == 'purchase' && c.rawStatus != 'cancelled') c,
  ]..sort((a, b) => (b.purchasedAt ?? DateTime(2000)).compareTo(a.purchasedAt ?? DateTime(2000)));
  final out = <PackageListing>[];
  for (final c in cards) {
    final wash = data.catalog.washes.where((w) => w.wash.id == c.washId).firstOrNull;
    // الكارت ما فيه رقم العنصر، فالمطابقة بالاسم والنوع عند نفس المركز
    final item = wash?.items.where((p) => p.nameAr == c.packageNameAr && p.kind == c.itemKind).firstOrNull;
    if (wash == null || item == null) continue;
    if (out.any((l) => l.package.id == item.id && l.wash.wash.id == wash.wash.id)) continue;
    out.add(PackageListing(package: item, wash: wash));
    if (out.length == 8) break;
  }
  return out;
}

// ---------------------------------------------------------------------------
// المراكز
// ---------------------------------------------------------------------------

/// صورة غلاف المركز، وإلا صورة خدمة عنده.
class ClubCenterCover extends StatelessWidget {
  const ClubCenterCover({super.key, required this.wash, this.category});

  final NearbyWash wash;

  /// في صفحة قسم: الصورة من نفس القسم.
  final String? category;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final p in wash.items)
        if (category == null || p.serviceCategory == category) p,
    ];
    final item =
        items.where((p) => p.imageUrls.isNotEmpty || clubStockPhoto(p) != null).firstOrNull ?? items.firstOrNull;
    final fallback = item == null ? const ColoredBox(color: Club.ink) : ClubItemPhoto(package: item);
    if (wash.wash.coverUrl.isEmpty) return fallback;
    return Image.network(
      wash.wash.coverUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 900,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// ★ 4.8 (126) • 1.8 كم
class ClubRatingLine extends StatelessWidget {
  const ClubRatingLine({super.key, required this.wash, this.extra = const []});

  final NearbyWash wash;
  final List<String> extra;

  @override
  Widget build(BuildContext context) {
    final r = wash.wash.ratingAvg;
    final rest = [
      if (r != null && wash.wash.ratingCount > 0) '(${wash.wash.ratingCount})',
      ...extra,
    ].join(' • ');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (r != null) ...[
          const Icon(Icons.star_rounded, size: 17, color: Club.star),
          const SizedBox(width: 4),
          Text(r.toStringAsFixed(1), style: ClubText.bodyBold.copyWith(fontSize: 13)),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            rest,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClubText.small.copyWith(fontSize: 13),
          ),
        ),
      ],
    );
  }
}

/// أكبر خصم عند المركز (في القسم لو محدد).
int? clubBestOff(NearbyWash wash, [String? category]) {
  final offs = [
    for (final p in wash.items)
      if (category == null || p.serviceCategory == category) ?discountPercent(p),
  ];
  return offs.isEmpty ? null : offs.reduce((a, b) => a > b ? a : b);
}

class ClubOffTag extends StatelessWidget {
  const ClubOffTag(this.off, {super.key, this.exact = false});

  final int off;

  /// خصم عنصر واحد (وإلا "لين X%" لمركز فيه كذا عرض).
  final bool exact;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: const Color(0xFFD92D20), borderRadius: BorderRadius.circular(8)),
    child: Text(
      (exact ? 'club.posterOff' : 'club.upToOff').tr(namedArgs: {'off': '$off'}),
      style: ClubText.tiny.copyWith(color: Colors.white, height: 1.3),
    ),
  );
}

ClubPill clubOpenPill(NearbyWash wash, {double height = 26}) => wash.wash.isOpen
    ? ClubPill('club.openNow'.tr(), height: height)
    : ClubPill('club.closedNow'.tr(), background: Club.dangerBg, color: Club.danger, height: height);

/// لوجو المركز بإطار بلون السطح (فوق الغلاف).
class ClubRingLogo extends StatelessWidget {
  const ClubRingLogo({super.key, required this.wash, required this.size});

  final NearbyWash wash;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: Club.surface, shape: BoxShape.circle),
    child: ClubLogo(name: wash.wash.name, url: wash.wash.logoUrl, size: size, circle: true, tone: clubCenterTone(wash)),
  );
}

/// كارت مركز كبير: الغلاف، واللوجو على حافته.
class ClubCenterCard extends StatelessWidget {
  const ClubCenterCard({super.key, required this.wash});

  final NearbyWash wash;

  @override
  Widget build(BuildContext context) {
    final off = clubBestOff(wash);
    final min = wash.minPrice;
    final branch = wash.nearestBranch?.name ?? '';
    return ClubCard(
      padding: EdgeInsets.zero,
      border: false,
      onTap: () => clubOpenCenter(context, wash),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 128, child: ClubCenterCover(wash: wash)),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 74),
                      child: Text(
                        wash.wash.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ClubText.section,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ClubRatingLine(
                      wash: wash,
                      extra: [
                        if (min != null) 'club.fromPrice'.tr(namedArgs: {'price': formatPrice(min)}),
                        if (branch.isNotEmpty) branch,
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        clubOpenPill(wash),
                        if (wash.distanceKm != null)
                          ClubPill(clubDistance(wash.distanceKm), background: Club.surfaceAlt, color: Club.text),
                        if (off != null) ClubOffTag(off),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          PositionedDirectional(top: 92, end: 14, child: ClubRingLogo(wash: wash, size: 60)),
        ],
      ),
    );
  }
}

/// صف مركز في صفحة القسم: صورة، تقييم ومسافة، و"من X ر.س" في القسم.
class ClubCenterStrip extends StatelessWidget {
  const ClubCenterStrip({super.key, required this.wash, required this.category});

  final NearbyWash wash;
  final String category;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final items = [
      for (final p in wash.items)
        if (p.serviceCategory == category) p,
    ];
    final prices = items.map((p) => p.minPrice).whereType<double>();
    final off = clubBestOff(wash, category);
    return ClubCard(
      padding: const EdgeInsets.all(10),
      border: false,
      onTap: () => clubOpenCenter(context, wash),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(width: 104, height: 108, child: ClubCenterCover(wash: wash, category: category)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(wash.wash.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.section),
                const SizedBox(height: 2),
                ClubRatingLine(wash: wash, extra: [if (wash.distanceKm != null) clubDistance(wash.distanceKm)]),
                const SizedBox(height: 2),
                Text(
                  items.take(2).map((p) => p.name(lang)).join('، '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.small.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (off != null && wash.wash.isOpen) ClubOffTag(off) else clubOpenPill(wash),
                    const SizedBox(width: 6),
                    if (prices.isNotEmpty)
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            'club.fromPrice'.tr(
                              namedArgs: {'price': formatPrice(prices.reduce((a, b) => a < b ? a : b))},
                            ),
                            style: ClubText.price,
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
    );
  }
}

/// خدمة في صفحة المركز زي المنيو: الكلام أول، وبعده الصورة وزر +.
class ClubMenuRow extends StatefulWidget {
  const ClubMenuRow({super.key, required this.listing, this.divider = true});

  final bool divider;

  final PackageListing listing;

  @override
  State<ClubMenuRow> createState() => _ClubMenuRowState();
}

class _ClubMenuRowState extends State<ClubMenuRow> {
  final _imageKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final listing = widget.listing;
    final p = listing.package;
    final price = clubPriceFor(p, ClubScope.of(context).primarySize);
    final original = clubOriginal(p, price);
    final about = p.includes.isNotEmpty
        ? p.includes.take(3).join(' + ')
        : p.description(lang).trim().isNotEmpty
        ? p.description(lang).trim()
        : p.brand;
    final sub = [
      if (p.isPackage && p.washesCount > 0) 'club.washesCount'.plural(p.washesCount),
      if (about.isNotEmpty) about,
      if (p.isPackage && p.validityValue > 0)
        p.validityUnit == ValidityUnit.months
            ? 'club.validMonths'.plural(p.validityValue)
            : 'club.validDays'.plural(p.validityValue),
    ].join(' • ');
    return InkWell(
      onTap: () => clubOpenListing(context, listing),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: widget.divider ? BoxDecoration(border: Border(bottom: BorderSide(color: Club.line))) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name(lang),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ClubText.bodyBold.copyWith(fontSize: 15),
                  ),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.small.copyWith(fontSize: 13, height: 1.5),
                    ),
                  ],
                  if (price != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('${formatPrice(price.price)} ${'club.sar'.tr()}', style: ClubText.section),
                        if (original != null) ...[
                          Text(
                            original,
                            style: ClubText.small.copyWith(decoration: TextDecoration.lineThrough),
                          ),
                          Text(
                            'club.youSave'.tr(namedArgs: {'amount': formatPrice(p.originalPrice! - price.price)}),
                            style: ClubText.small.copyWith(color: Club.okText, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              key: _imageKey,
              width: 104,
              height: 92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(borderRadius: BorderRadius.circular(16), child: ClubItemPhoto(package: p)),
                  PositionedDirectional(
                    bottom: 6,
                    end: 6,
                    child: ClubAddControl(listing: listing, imageKey: _imageKey),
                  ),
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
// الأشرطة العايمة
// ---------------------------------------------------------------------------

/// "شوف السلة  185 ر.س" — يختفي والسلة فاضية.
class ClubCartBar extends StatelessWidget {
  const ClubCartBar({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<CartItem>>(
    valueListenable: ClubCart.items,
    builder: (context, items, _) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, a) => SlideTransition(
        position: Tween(begin: const Offset(0, 1.4), end: Offset.zero).animate(a),
        child: child,
      ),
      child: items.isEmpty ? const SizedBox.shrink() : _bar(context),
    ),
  );

  Widget _bar(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(Club.gutter, 0, Club.gutter, 16),
    child: Material(
      color: Club.lime,
      shape: const StadiumBorder(),
      elevation: 6,
      shadowColor: Club.shadow,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => clubPush(context, '/club/cart', const ClubCartScreen()),
        child: Container(
          constraints: const BoxConstraints(minHeight: Club.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Club.ink, shape: BoxShape.circle),
                child: Text('${ClubCart.count}', style: ClubText.bodyBold.copyWith(color: Club.lime)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('club.viewCart'.tr(), style: ClubText.section.copyWith(color: Club.ink)),
              ),
              Text(
                '${formatPrice(ClubCart.total('card'))} ${'club.sar'.tr()}',
                style: ClubText.section.copyWith(color: Club.ink),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// الباقة الشغّالة عايمة فوق القائمة: ضغطة وحدة ويطلع الرمز.
class ClubPackageBar extends StatelessWidget {
  const ClubPackageBar({super.key, required this.card});

  final WashCard card;

  @override
  Widget build(BuildContext context) => Material(
    color: Club.isDark ? Club.inkSoft : Club.ink,
    shape: const StadiumBorder(side: BorderSide(color: Club.inkLine)),
    elevation: 6,
    shadowColor: Club.shadow,
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: () => clubPush(context, '/club/card', ClubCardScreen(cardId: card.id)),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 7, 7, 7),
        child: Row(
          children: [
            const Icon(Icons.qr_code_2_rounded, color: Club.lime, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'club.remainingOf'.tr(
                      namedArgs: {'left': '${card.washesRemaining}', 'total': '${card.washesTotal}'},
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ClubText.bodyBold.copyWith(color: Colors.white, height: 1.4),
                  ),
                  Text(
                    card.washName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ClubText.small.copyWith(color: Club.onInkDim, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(color: Club.lime, borderRadius: BorderRadius.circular(99)),
              child: Center(
                widthFactor: 1,
                child: Text('club.showCode'.tr(), style: ClubText.bodyBold.copyWith(color: Club.ink)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

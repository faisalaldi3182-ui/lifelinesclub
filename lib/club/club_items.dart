import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../screens/customer/marketplace_widgets.dart' show discountPercent;
import '../services/wash_discovery_service.dart';
import '../v2/v2_favorites.dart';
import '../widgets/guest_gate.dart';
import 'club_add.dart';
import 'club_cart.dart';
import 'club_center.dart';
import 'club_fly.dart';
import 'club_data.dart';
import 'club_item.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// السعر المناسب لسيارة العميل: حجمه لو موجود في العنصر، وإلا الأرخص.
SizePrice? clubPriceFor(WashPackage p, VehicleSize? size) {
  if (p.prices.isEmpty) return null;
  if (size != null) {
    for (final price in p.prices) {
      if (price.size == size) return price;
    }
  }
  for (final price in p.prices) {
    if (price.size == VehicleSize.any) return price;
  }
  return p.prices.reduce((a, b) => a.price <= b.price ? a : b);
}

/// السعر قبل الخصم (لو أعلى من الحالي).
String? clubOriginal(WashPackage p, SizePrice? price) {
  final o = p.originalPrice;
  if (o == null || price == null || o <= price.price) return null;
  return formatPrice(o);
}

/// صورة جاهزة لنوع الخدمة لو المركز ما رفع صورة. null = ما عندنا صورة مناسبة.
String? clubStockPhoto(WashPackage p) {
  final name = '${p.nameAr} ${p.nameEn}'.toLowerCase();
  bool has(List<String> words) => words.any(name.contains);
  final photo = switch (p.serviceCategory) {
    'oil' || 'oils' => 'oil',
    'ppf' || 'protection' || 'polish' => 'polish',
    'wash' when has(['تلميع', 'بوليش', 'polish']) => 'polish',
    'wash' when has(['داخلي', 'مقاعد', 'interior', 'seat']) && !has(['خارجي', 'exterior']) => 'interior',
    'wash' => 'foam',
    _ => null,
  };
  return photo == null ? null : 'assets/images/club/$photo.jpg';
}

/// صورة العنصر، وإلا الصورة الجاهزة لنوعه، وإلا رسمة القسم.
class ClubItemPhoto extends StatelessWidget {
  const ClubItemPhoto({super.key, required this.package, this.stockOnly = false});

  final WashPackage package;

  /// من غير صورة المركز (مكانها لو ما اتحمّلت).
  final bool stockOnly;

  @override
  Widget build(BuildContext context) {
    final stock = clubStockPhoto(package);
    final category = ClubScope.of(context).categories.where((c) => c.id == package.serviceCategory).firstOrNull;
    final fallback = stock != null
        ? Image.asset(stock, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
        : ColoredBox(
            color: categoryTone(package.serviceCategory).bg,
            child: Center(
              child: FractionallySizedBox(
                widthFactor: 0.62,
                heightFactor: 0.62,
                child: CategoryArt(icon: category?.icon ?? package.serviceCategory),
              ),
            ),
          );
    final url = package.imageUrls.firstOrNull ?? '';
    if (url.isEmpty || stockOnly) return fallback;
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

/// صورة صغيرة لعنصر اشتراه أو حطّه بالسلة (العنصر من الكتالوج لو لسه موجود).
class ClubMiniPhoto extends StatelessWidget {
  const ClubMiniPhoto({super.key, required this.listing, required this.category, this.imageUrl, this.size = 60});

  final PackageListing? listing;
  final String category;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    if (l == null || (imageUrl ?? '').isNotEmpty) {
      return ClubThumb(tone: categoryTone(category), imageUrl: imageUrl, size: size);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: SizedBox(width: size, height: size, child: ClubItemPhoto(package: l.package)),
    );
  }
}

/// تكبير خط الجهاز (1 وفوق).
double clubTextScale(BuildContext context) {
  final s = MediaQuery.textScalerOf(context).scale(100) / 100;
  return s < 1 ? 1 : s;
}

String clubDistance(double? km) => km == null
    ? ''
    : formatDistance(km, kmUnit: 'club.km'.tr(), mUnit: 'club.m'.tr());

void clubOpenListing(BuildContext context, PackageListing listing) =>
    clubPush(context, '/club/item', ClubItemScreen(listing: listing));

void clubOpenCenter(BuildContext context, NearbyWash wash) =>
    clubPush(context, '/club/center', ClubCenterScreen(wash: wash));

/// الفئة الغالبة في المركز (للونه لو ما عندوش شعار).
CategoryTone clubCenterTone(NearbyWash w) {
  if (w.packages.isNotEmpty) return categoryTone('wash');
  final first = w.items.firstOrNull;
  return categoryTone(first?.serviceCategory ?? '');
}

/// صف مركز: شعار + اسم + تقييم/مسافة/حي + "من X ر.س".
class ClubCenterRow extends StatelessWidget {
  const ClubCenterRow({super.key, required this.wash, this.trailing});

  final NearbyWash wash;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final min = wash.minPrice;
    final meta = [
      if (wash.wash.ratingAvg case final r?) '★ ${r.toStringAsFixed(1)}',
      if (wash.distanceKm != null) clubDistance(wash.distanceKm),
      if ((wash.nearestBranch?.name ?? '').isNotEmpty) wash.nearestBranch!.name,
    ].join(' • ');
    return ClubCard(
      padding: const EdgeInsets.all(12),
      onTap: () => clubOpenCenter(context, wash),
      child: Row(
        children: [
          ClubLogo(
            name: wash.wash.name,
            url: wash.wash.logoUrl,
            tone: clubCenterTone(wash),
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
                  style: ClubText.bodyBold,
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.small),
                ],
                if (!wash.wash.isOpen) ...[
                  const SizedBox(height: 4),
                  ClubPill(
                    'club.closedNow'.tr(),
                    background: Club.dangerBg,
                    color: Club.danger,
                    height: 22,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ??
              (min == null
                  ? const SizedBox.shrink()
                  : Text(
                      'club.fromPrice'.tr(namedArgs: {'price': formatPrice(min)}),
                      style: ClubText.bodyBold.copyWith(fontSize: 13),
                    )),
        ],
      ),
    );
  }
}

/// صف كروت أفقي بعنوان (مقترحات صفحة المنتج والسلة).
class ClubListingRail extends StatelessWidget {
  const ClubListingRail({
    super.key,
    required this.title,
    required this.items,
    this.showCenter = true,
    this.onSeeAll,
  });

  final VoidCallback? onSeeAll;

  final String title;
  final List<PackageListing> items;
  final bool showCenter;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
        child: ClubSectionTitle(title, action: onSeeAll == null ? null : 'club.seeAll'.tr(), onAction: onSeeAll),
      ),
      const SizedBox(height: 10),
      SizedBox(
        // الخط الكبير: الكارت يطول بدل ما يقص الاسم
        height: 250 + 70 * (clubTextScale(context) - 1),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) => SizedBox(
            width: 152,
            child: ClubProductCard(listing: items[i], showCenter: showCenter),
          ),
        ),
      ),
    ],
  );
}

/// كارت منتج بستايل المتاجر الكبيرة: صورة على خلفية فاتحة، شارة خصم
/// ومفضلة فوق، زرار "+" على ركن الصورة بيتحول لعدّاد (− 2 +) بعد الإضافة،
/// وتحت: السعر كبير والقديم مشطوب، التوفير، الاسم، المركز والتقييم والمسافة.
class ClubProductCard extends StatefulWidget {
  const ClubProductCard({super.key, required this.listing, this.showCenter = true});

  final PackageListing listing;
  final bool showCenter;

  @override
  State<ClubProductCard> createState() => _ClubProductCardState();
}

class _ClubProductCardState extends State<ClubProductCard> {
  /// مكان الصورة — بتطير منه للسلة.
  final _imageKey = GlobalKey();

  PackageListing get listing => widget.listing;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final data = ClubScope.of(context);
    final p = listing.package;
    final w = listing.wash;
    final tone = categoryTone(p.serviceCategory);
    final scale = clubTextScale(context);
    final price = clubPriceFor(p, data.primarySize);
    final off = discountPercent(p);
    final original = p.originalPrice;
    final saving = price != null && original != null && original > price.price ? original - price.price : null;
    final image = p.imageUrls.firstOrNull ?? '';
    final placeholder = ClubItemPhoto(package: p, stockOnly: true);
    final meta = [
      if (w.wash.ratingAvg case final r?) '★ ${r.toStringAsFixed(1)}',
      if (w.distanceKm != null) clubDistance(w.distanceKm),
    ].join('  •  ');

    return Material(
      color: Club.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => clubOpenListing(context, listing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // الصورة بتاخد المساحة الباقية (الكارت دايماً جوه شبكة أو صف بارتفاع ثابت)
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    key: _imageKey,
                    color: image.isEmpty ? tone.bg : Club.surfaceAlt,
                    child: image.isEmpty
                        ? placeholder
                        : Padding(
                            padding: const EdgeInsets.all(12),
                            child: Image.network(
                              image,
                              fit: BoxFit.contain,
                              cacheWidth: 450,
                              errorBuilder: (_, _, _) => placeholder,
                            ),
                          ),
                  ),
                  if (off != null)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFD92D20), borderRadius: BorderRadius.circular(8)),
                        child: Text('-$off%', style: ClubText.tiny.copyWith(color: Colors.white)),
                      ),
                    ),
                  PositionedDirectional(top: 8, end: 8, child: _FavButton(washId: w.wash.id, itemId: p.id)),
                  PositionedDirectional(
                    bottom: 8,
                    end: 8,
                    child: ClubAddControl(listing: listing, imageKey: _imageKey),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 24,
                    child: price == null
                        ? null
                        : FittedBox(
                            alignment: AlignmentDirectional.centerStart,
                            fit: BoxFit.scaleDown,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(formatPrice(price.price), style: ClubText.title.copyWith(fontSize: 18, height: 1.2)),
                                const SizedBox(width: 3),
                                Text('club.sar'.tr(), style: ClubText.tiny.copyWith(color: Club.muted)),
                                if (saving != null) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    formatPrice(original!),
                                    style: ClubText.small.copyWith(
                                      fontSize: 11,
                                      color: Club.faint,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                  ),
                  SizedBox(
                    height: 16 * scale,
                    child: saving == null
                        ? null
                        : Text(
                            'club.youSave'.tr(namedArgs: {'amount': formatPrice(saving)}),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ClubText.tiny.copyWith(color: Club.okText),
                          ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 36 * scale,
                    child: Text(
                      p.name(lang),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.body.copyWith(fontSize: 13, height: 1.35),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (widget.showCenter)
                        Expanded(
                          child: Text(
                            w.wash.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ClubText.small.copyWith(fontSize: 11, height: 1.3),
                          ),
                        ),
                      if (meta.isNotEmpty) ...[
                        if (widget.showCenter) const SizedBox(width: 6),
                        // خط الجهاز الكبير: نصغّر السطر بدل ما يطلع برّه الكارت
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(meta, style: ClubText.small.copyWith(fontSize: 11, height: 1.3)),
                          ),
                        ),
                      ],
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
}

/// زر "+" اللي يتحول لعدّاد بعد الإضافة (كروت المنتجات وصفوف المركز).
class ClubAddControl extends StatelessWidget {
  const ClubAddControl({super.key, required this.listing, required this.imageKey});

  final PackageListing listing;

  /// مكان الصورة اللي بتطير منه للسلة.
  final GlobalKey imageKey;

  /// "+": يضيف على طول (لو الحجم معروف)، وإلا يفتح التفاصيل يختار الحجم.
  void _quickAdd(BuildContext context) {
    final size = ClubScope.read(context).primarySize;
    if (!clubCanQuickAdd(listing, size)) {
      clubOpenListing(context, listing);
      return;
    }
    clubAddToCart(context, listing, from: clubRectOf(imageKey));
  }

  void _step(CartItem item, int delta) {
    HapticFeedback.selectionClick();
    final q = item.quantity + delta;
    if (q <= 0) {
      ClubCart.remove(item.key);
    } else {
      ClubCart.setQuantity(item.key, q);
      ClubCartTarget.arrivals.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = listing.package;
    final w = listing.wash;
    return ValueListenableBuilder<List<CartItem>>(
      valueListenable: ClubCart.items,
      builder: (context, items, _) {
        final inCart = items.where((i) => i.washId == w.wash.id && i.packageId == p.id).firstOrNull;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
          child: inCart == null
              ? _AddButton(key: const ValueKey('add'), onTap: () => _quickAdd(context))
              : _Stepper(
                  key: const ValueKey('stepper'),
                  quantity: inCart.quantity,
                  canAdd: inCart.quantity < inCart.maxQuantity,
                  onMinus: () => _step(inCart, -1),
                  onPlus: () => _step(inCart, 1),
                ),
        );
      },
    );
  }
}

class _FavButton extends StatelessWidget {
  const _FavButton({required this.washId, required this.itemId});

  final String washId;
  final String itemId;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: V2Favorites.keys,
    builder: (context, keys, _) {
      final fav = keys.contains(V2Favorites.keyOf(washId, itemId));
      return Semantics(
        button: true,
        label: 'club.favorite'.tr(),
        child: Material(
          color: Club.surface.withValues(alpha: 0.92),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () async {
              if (!ensureSignedIn(context)) return;
              HapticFeedback.lightImpact();
              await V2Favorites.toggle(washId, itemId);
            },
            child: SizedBox(
              width: 32,
              height: 32,
              child: Icon(
                fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 18,
                color: fav ? Club.heart : Club.muted,
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// "+" على ركن الصورة.
class _AddButton extends StatelessWidget {
  const _AddButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'club.addToCart'.tr(),
    child: Material(
      color: Club.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Club.shadow,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.add_rounded, color: Club.text, size: 22),
        ),
      ),
    ),
  );
}

/// العدّاد بعد الإضافة: (− 2 +) — الـ − على 1 بيشيله من السلة.
class _Stepper extends StatelessWidget {
  const _Stepper({
    super.key,
    required this.quantity,
    required this.canAdd,
    required this.onMinus,
    required this.onPlus,
  });

  final int quantity;
  final bool canAdd;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? onTap, String label) => Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 36,
          child: Icon(icon, size: 18, color: onTap == null ? Club.onInkDim : Club.lime),
        ),
      ),
    );
    return Material(
      color: Club.ink,
      shape: const StadiumBorder(),
      elevation: 3,
      shadowColor: Club.shadow,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(quantity == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded, onMinus, 'club.decrease'.tr()),
          SizedBox(
            width: 20,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: ClubText.bodyBold.copyWith(color: Colors.white),
            ),
          ),
          btn(Icons.add_rounded, canAdd ? onPlus : null, 'club.increase'.tr()),
        ],
      ),
    );
  }
}

/// صف عنصر (باقة أو منتج): أيقونة + اسم + وصف قصير + سعر.
class ClubListingRow extends StatelessWidget {
  const ClubListingRow({super.key, required this.listing, this.showCenter = true});

  final PackageListing listing;
  final bool showCenter;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final data = ClubScope.of(context);
    final p = listing.package;
    final price = clubPriceFor(p, data.primarySize);
    final sub = [
      if (showCenter) listing.wash.wash.name,
      if (p.isPackage && p.washesCount > 0) 'club.washesCount'.plural(p.washesCount),
      if (!p.isPackage && p.brand.isNotEmpty) p.brand,
    ].join(' • ');
    return InkWell(
      onTap: () => clubOpenListing(context, listing),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            ClubThumb(
              tone: categoryTone(p.serviceCategory),
              imageUrl: p.imageUrls.firstOrNull,
              size: 46,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.bodyBold),
                  if (sub.isNotEmpty)
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.small),
                ],
              ),
            ),
            if (price != null) ...[
              const SizedBox(width: 8),
              ClubPrice(formatPrice(price.price), style: ClubText.bodyBold),
            ],
          ],
        ),
      ),
    );
  }
}

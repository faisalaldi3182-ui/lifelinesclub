import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../models/service_category.dart';
import '../screens/customer/customer_widgets.dart' show distanceLabel;
import '../screens/customer/marketplace_widgets.dart';
import '../services/service_category_service.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'v2_favorites.dart';
import 'v2_theme.dart';

/// عنوان قسم + "عرض الكل" (أخضر في الصورة ← أسود بخط تحته عندنا).
class V2Section extends StatelessWidget {
  const V2Section(this.title, {super.key, this.onAll, this.subtitle});

  final String title;
  final String? subtitle;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(V2.gutter, 22, V2.gutter, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: V2.h2.copyWith(fontSize: 16)),
              if (subtitle != null) Text(subtitle!, style: V2.small),
            ],
          ),
        ),
        if (onAll != null) V2SeeAll(onTap: onAll!),
      ],
    ),
  );
}

/// "عرض الكل ←" بالأخضر.
class V2SeeAll extends StatelessWidget {
  const V2SeeAll({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'v2.seeAll'.tr(),
          style: V2.title.copyWith(fontSize: 12.5, color: V2.selected),
        ),
        const SizedBox(width: 3),
        Icon(
          Directionality.of(context) == TextDirection.rtl
              ? Icons.arrow_back_rounded
              : Icons.arrow_forward_rounded,
          size: 15,
          color: V2.selected,
        ),
      ],
    ),
  );
}

/// زرار دايري رمادي (رجوع، إشعارات، مشاركة ...).
class V2IconButton extends StatelessWidget {
  const V2IconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.badge = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool badge;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Material(
        color: V2.tile,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onTap,
          icon: Icon(icon, color: V2.ink, size: 22),
        ),
      ),
      if (badge)
        const PositionedDirectional(
          top: 6,
          end: 6,
          child: CircleAvatar(radius: 4.5, backgroundColor: V2.danger),
        ),
    ],
  );
}

/// دايرة فئة أو ماركة (زي صف الماركات في الصورة).
class V2Circle extends StatelessWidget {
  const V2Circle({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.imageUrl = '',
    this.text,
    this.selected = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final String imageUrl;

  /// للماركات من غير صورة: الحروف الأولى.
  final String? text;
  final bool selected;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 72,
    child: InkWell(
      borderRadius: BorderRadius.circular(40),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: selected ? V2.lime : V2.tile,
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: imageUrl.isNotEmpty
                ? Image.network(imageUrl, fit: BoxFit.cover)
                : text != null
                ? Text(
                    text!,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: V2.font,
                      color: V2.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  )
                : Icon(icon, color: V2.ink, size: 26),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: V2.small.copyWith(color: V2.ink, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

/// صورة العنصر أو أيقونة فئته على خلفية رمادي.
class V2ItemImage extends StatelessWidget {
  const V2ItemImage({
    super.key,
    required this.item,
    this.url,
    this.radius = 18,
    this.iconSize = 40,
  });

  final WashPackage item;
  final String? url;
  final double radius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final category = ServiceCategoryService.byId(item.serviceCategory);
    final image = url ?? (item.imageUrls.isEmpty ? null : item.imageUrls.first);
    return Container(
      decoration: BoxDecoration(
        color: V2.tile,
        borderRadius: BorderRadius.circular(radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: image != null
          ? Image.network(
              image,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            )
          // من غير صورة: رسمة الفئة في النص
          : Center(
              child: SizedBox.square(
                dimension: iconSize * 2,
                child: CategoryArt(
                  icon: category?.icon ?? item.serviceCategory,
                  imageUrl: category?.imageUrl ?? '',
                ),
              ),
            ),
    );
  }
}

class V2Badge extends StatelessWidget {
  V2Badge(this.text, {super.key, this.color, this.fill});

  final String text;

  /// لون الكتابة — الافتراضي: غامق فوق الليموني، وإلا لون الكتابة العادي.
  final Color? color;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? (fill == V2.lime ? V2.onLime : V2.ink);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill ?? fg.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: V2.font,
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// شريحة معلومة بإطار (زي "5 Pair Left" / "Sold 50").
class V2InfoChip extends StatelessWidget {
  const V2InfoChip(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: V2.line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: V2.ink),
          const SizedBox(width: 5),
        ],
        Text(text, style: V2.title.copyWith(fontSize: 12)),
      ],
    ),
  );
}

/// قلب المفضلة (أحمر لما يكون مختار).
class V2Heart extends StatelessWidget {
  const V2Heart({
    super.key,
    required this.washId,
    required this.itemId,
    this.size = 34,
  });

  final String washId;
  final String itemId;
  final double size;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: V2Favorites.keys,
    builder: (context, keys, _) {
      final on = keys.contains(V2Favorites.keyOf(washId, itemId));
      return Material(
        color: V2.surface,
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            if (!ensureSignedIn(context)) return;
            V2Favorites.toggle(washId, itemId);
          },
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: size * 0.55,
              color: on ? V2.danger : V2.muted,
            ),
          ),
        ),
      );
    },
  );
}

/// كارت منتج في الشبكة: صورة كبيرة رمادي + قلب + اسم + سعر.
class V2ProductCard extends StatelessWidget {
  const V2ProductCard({
    super.key,
    required this.listing,
    required this.onTap,
    this.compact = false,
  });

  final PackageListing listing;
  final VoidCallback onTap;

  /// كارت أصغر (3 في الصف): خط أصغر، والسطر التاني اسم المركز والمسافة.
  final bool compact;

  /// الهامش جوه الكارت الأبيض.
  static const double pad = 8;

  @override
  Widget build(BuildContext context) {
    final p = listing.package;
    final lang = context.locale.languageCode;
    final price = itemPrice(p);
    final off = discountPercent(p);
    final inset = compact ? 6.0 : 10.0;
    final km = listing.wash.distanceKm;
    final part = v2InstallmentPart(p);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(pad),
        decoration: V2.card(r: compact ? 16 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: V2ItemImage(
                      item: p,
                      radius: compact ? 11 : 14,
                      iconSize: compact ? 26 : 40,
                    ),
                  ),
                  PositionedDirectional(
                    top: compact ? 5 : 8,
                    end: compact ? 5 : 8,
                    child: V2Heart(
                      washId: listing.wash.wash.id,
                      itemId: p.id,
                      size: compact ? 26 : 34,
                    ),
                  ),
                  if (off != null)
                    PositionedDirectional(
                      top: inset,
                      start: inset,
                      child: V2Badge('-$off%', fill: V2.lime),
                    )
                  else if (p.kind == ItemKind.offer)
                    PositionedDirectional(
                      top: inset,
                      start: inset,
                      child: V2Badge('items.kind_offer'.tr(), fill: V2.lime),
                    ),
                ],
              ),
            ),
            SizedBox(height: compact ? 6 : 8),
            if (compact)
              // مساحة سطرين دايماً عشان الأسعار تيجي على نفس الخط في الصف
              SizedBox(
                height: 32,
                child: Text(
                  p.name(lang),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: V2.title.copyWith(fontSize: 12, height: 1.3),
                ),
              )
            else
              Text(
                p.name(lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: V2.title.copyWith(fontSize: 13.5),
              ),
            Text(
              compact
                  ? [
                      if (km != null) distanceLabel(km),
                      listing.wash.wash.name,
                    ].join(' • ')
                  : p.isPackage
                  ? '${'carWash.package.washesSummary'.tr(namedArgs: {'n': '${p.washesCount}'})} • ${listing.wash.wash.name}'
                  : [
                      if (p.brand.isNotEmpty) p.brand,
                      listing.wash.wash.name,
                    ].join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: compact ? V2.small.copyWith(fontSize: 10.5) : V2.small,
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                if (price != null)
                  Text(
                    '${formatPrice(price)} ${'carWash.currency'.tr()}',
                    style: V2.price.copyWith(fontSize: compact ? 13 : 15.5),
                  ),
                if (!compact && p.originalPrice != null && off != null) ...[
                  SizedBox(width: compact ? 4 : 6),
                  Flexible(
                    child: Text(
                      formatPrice(p.originalPrice!),
                      overflow: TextOverflow.ellipsis,
                      style: V2.small.copyWith(
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (part != null)
              Text(
                compact
                    ? 'v2.installmentShort'.tr(
                        namedArgs: {'amount': formatPrice(part.ceilToDouble())},
                      )
                    : 'v2.installmentLine'.tr(
                        namedArgs: {'amount': formatPrice(part)},
                      ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: V2.small.copyWith(fontSize: compact ? 10 : 11),
              ),
          ],
        ),
      ),
    );
  }
}

/// شبكة منتجات (جوه ListView): عمودين، أو 3 بكروت مضغوطة.
class V2ProductGrid extends StatelessWidget {
  const V2ProductGrid({
    super.key,
    required this.items,
    required this.onTap,
    this.limit,
    this.columns = 2,
  });

  final List<PackageListing> items;
  final ValueChanged<PackageListing> onTap;
  final int? limit;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final shown = limit == null ? items : items.take(limit!).toList();
    final compact = columns >= 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
      child: LayoutBuilder(
        builder: (context, c) {
          final gap = compact ? 10.0 : 14.0;
          // floor: عشان التقريب ما ينزّلش الكارت الأخير لصف جديد
          final w = ((c.maxWidth - gap * (columns - 1)) / columns)
              .floorToDouble();
          return Wrap(
            spacing: gap,
            runSpacing: compact ? 16 : 18,
            children: [
              for (final l in shown)
                SizedBox(
                  width: w,
                  child: V2ProductCard(
                    listing: l,
                    compact: compact,
                    onTap: () => onTap(l),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// صف عنصر (للبحث وصفحة المركز): صورة صغيرة + الاسم + السعر.
class V2ItemRow extends StatelessWidget {
  const V2ItemRow({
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
    final meta = p.isPackage
        ? 'carWash.package.washesSummary'.tr(
            namedArgs: {'n': '${p.washesCount}'},
          )
        : itemMetaLine(p);
    return InkWell(
      borderRadius: BorderRadius.circular(V2.radius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(width: 86, height: 86, child: V2ItemImage(item: p)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name(lang),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: V2.title,
                  ),
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: V2.small,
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
                      style: V2.small,
                    ),
                  const SizedBox(height: 4),
                  if (price != null)
                    Text(
                      '${formatPrice(price)} ${'carWash.currency'.tr()}',
                      style: V2.price.copyWith(fontSize: 15),
                    ),
                ],
              ),
            ),
            V2Heart(washId: listing.wash.wash.id, itemId: p.id, size: 32),
          ],
        ),
      ),
    );
  }
}

/// كارت مركز: اللوجو + الاسم + المسافة + فئاته.
class V2CenterCard extends StatelessWidget {
  const V2CenterCard({super.key, required this.center, required this.onTap});

  final NearbyWash center;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final w = center.wash;
    final categories = {for (final i in center.items) i.serviceCategory};
    final min = center.minPrice;
    return InkWell(
      borderRadius: BorderRadius.circular(V2.radius),
      onTap: onTap,
      child: Container(
        decoration: V2.card(),
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: V2.tile,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: w.logoUrl.isNotEmpty
                  ? Image.network(w.logoUrl, fit: BoxFit.cover)
                  : Text(
                      w.name.isEmpty ? '?' : w.name.characters.first,
                      style: V2.h1,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          w.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: V2.title,
                        ),
                      ),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: w.isOpen ? V2.success : V2.muted,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    [
                      if (center.distanceKm != null)
                        distanceLabel(center.distanceKm!),
                      if (min != null)
                        'v2.fromPrice'.tr(
                          namedArgs: {'price': formatPrice(min)},
                        ),
                    ].join(' • '),
                    style: V2.small,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final c in categories.take(3))
                        V2Badge(categoryLabel(c, lang), fill: V2.tile),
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

/// شريط التنقل الأسود العايم.
class V2FloatingNav extends StatelessWidget {
  const V2FloatingNav({
    super.key,
    required this.index,
    required this.onSelected,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onSelected;

  /// (أيقونة، أيقونة مختارة، اسم للقارئ)
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: V2.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      border: V2.isDark ? Border(top: BorderSide(color: V2.line)) : null,
      boxShadow: V2.isDark
          ? null
          : const [
              BoxShadow(
                color: Color(0x140B3D26),
                blurRadius: 20,
                offset: Offset(0, -4),
              ),
            ],
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 64,
        child: Row(
          children: [
            for (final (i, item) in items.indexed)
              Expanded(
                child: InkWell(
                  onTap: () => onSelected(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        i == index ? item.$2 : item.$1,
                        color: i == index ? V2.selected : V2.muted,
                        size: 24,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.$3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: V2.font,
                          color: i == index ? V2.selected : V2.muted,
                          fontSize: 11,
                          fontWeight: i == index
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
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

class V2Message extends StatelessWidget {
  const V2Message({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 32),
    child: Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: V2.tile, shape: BoxShape.circle),
          child: Icon(icon, color: V2.ink, size: 32),
        ),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: V2.body),
        ?action,
      ],
    ),
  );
}

/// خلفيات فاتحة للفئات (كل فئة بلون ثابت حسب ترتيبها).
const List<Color> _categoryTints = [
  Color(0xFFF3FBC2), // ليموني فاتح
  Color(0xFFE8F1FF),
  Color(0xFFFFEFE3),
  Color(0xFFEAF7EE),
  Color(0xFFF3ECFF),
  Color(0xFFFFF4D6),
  Color(0xFFE6F6F8),
  Color(0xFFFDEBEC),
];

/// لون خلفية الفئة رقم [i] (نفس مربعات الفئات) — أهدى في الليلي.
Color v2CategoryTint(int i) {
  final c = _categoryTints[i % _categoryTints.length];
  return V2.isDark ? c.withValues(alpha: 0.22) : c;
}

/// قسط واحد من 4 (تابي / تمارا) لو التقسيط متاح على العنصر — سعر التقسيط
/// لو متحدد، وإلا نفس سعر الكاش (زي الدفع).
double? v2InstallmentPart(WashPackage p) {
  if (!p.installmentEnabled || p.prices.isEmpty) return null;
  final cheapest = p.prices.reduce((a, b) => a.price <= b.price ? a : b);
  final total = cheapest.installmentPrice ?? cheapest.price;
  if (total <= 0) return null;
  return (total / 4 * 100).ceilToDouble() / 100;
}

/// الفئات بشكل مضغوط (مربعات صغيرة 4 في الصف): لحد 8 فئات صفين ثابتين،
/// وأكتر من كده صفين بيتمرروا بالعرض.
class V2CategoryGrid extends StatelessWidget {
  const V2CategoryGrid({
    super.key,
    required this.categories,
    required this.onTap,
    this.scroll = true,
  });

  final List<ServiceCategory> categories;
  final ValueChanged<ServiceCategory> onTap;

  /// أكتر من 8 فئات: صفين بيتمرروا بالعرض (الرئيسية)، أو كلهم صفوف تحت
  /// بعض (تبويب الخدمات).
  final bool scroll;

  static const double _tile = 62;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    Widget cell(int i) {
      final c = categories[i];
      return InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onTap(c),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: _tile,
              height: _tile,
              decoration: BoxDecoration(
                color: v2CategoryTint(i),
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: CategoryArt(icon: c.icon, imageUrl: c.imageUrl),
            ),
            const SizedBox(height: 6),
            Text(
              c.name(lang),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: V2.font,
                color: V2.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    // أكتر من 8: صفين بيتمرروا بالعرض (عمود فيه فئتين)
    if (scroll && categories.length > 8) {
      final columns = (categories.length / 2).ceil();
      return SizedBox(
        height: 2 * (_tile + 26) + 10,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
          itemCount: columns,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (context, col) => SizedBox(
            width: 72,
            child: Column(
              children: [
                cell(col * 2),
                const SizedBox(height: 10),
                if (col * 2 + 1 < categories.length) cell(col * 2 + 1),
              ],
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / 4;
          return Wrap(
            runSpacing: 12,
            children: [
              for (var i = 0; i < categories.length; i++)
                SizedBox(width: w, child: cell(i)),
            ],
          );
        },
      ),
    );
  }
}

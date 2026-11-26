import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/service_category.dart';
import '../screens/customer/marketplace_widgets.dart';
import '../services/wash_discovery_service.dart';
import 'v2_theme.dart';
import 'v2_widgets.dart';

// ---------------------------------------------------------------------------
// أجزاء الرئيسية: البانر المتحرك، الاختصارات، صف الكروت، رأس البلوك،
// وكارت الفئة المميّزة.
// ---------------------------------------------------------------------------

/// "5 مراكز" بصيغة عربية صحيحة (مركز واحد / مركزين / 3 مراكز / 11 مركز).
String v2CentersCount(int n) => switch (n) {
  1 => 'v2.centers1'.tr(),
  2 => 'v2.centers2'.tr(),
  >= 3 && <= 10 => 'v2.centersFew'.tr(namedArgs: {'n': '$n'}),
  _ => 'v2.centersMany'.tr(namedArgs: {'n': '$n'}),
};

/// شريحة في البانر المتحرك.
class V2HeroSlide {
  const V2HeroSlide.offer(this.listing, {required this.onTap})
    : installment = false;
  const V2HeroSlide.installment({required this.onTap})
    : listing = null,
      installment = true;

  final PackageListing? listing;
  final bool installment;
  final VoidCallback onTap;
}

/// البانر الكبير فوق: أكبر العروض + التقسيط، بيتقلّب لوحده.
class V2HeroCarousel extends StatefulWidget {
  const V2HeroCarousel({super.key, required this.slides});

  final List<V2HeroSlide> slides;

  @override
  State<V2HeroCarousel> createState() => _V2HeroCarouselState();
}

class _V2HeroCarouselState extends State<V2HeroCarousel> {
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.slides.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!_controller.hasClients) return;
        final next = (_page + 1) % widget.slides.length;
        _controller.animateToPage(
          next,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: 168,
        child: PageView(
          controller: _controller,
          onPageChanged: (i) => setState(() => _page = i),
          children: [
            for (final s in widget.slides)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
                child: s.installment
                    ? _InstallmentSlide(onTap: s.onTap)
                    : _OfferSlide(listing: s.listing!, onTap: s.onTap),
              ),
          ],
        ),
      ),
      if (widget.slides.length > 1) ...[
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page ? V2.selected : V2.line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    ],
  );
}

class _OfferSlide extends StatelessWidget {
  const _OfferSlide({required this.listing, required this.onTap});

  final PackageListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = listing.package;
    final lang = context.locale.languageCode;
    final off = discountPercent(p);
    final price = itemPrice(p);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 12, 16),
        decoration: BoxDecoration(
          gradient: V2.strongGradient,
          borderRadius: BorderRadius.circular(24),
          boxShadow: V2.shadow,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (off != null)
                    Text(
                      'v2.heroOff'.tr(namedArgs: {'n': '$off'}),
                      style: V2.h1.copyWith(color: V2.onStrong, fontSize: 26),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    p.name(lang),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: V2.title.copyWith(
                      color: V2.onStrong,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                  Text(
                    listing.wash.wash.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: V2.small.copyWith(
                      color: V2.onStrong.withValues(alpha: 0.6),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'v2.heroOrder'.tr(),
                          style: V2.title.copyWith(
                            color: V2.lime,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (price != null)
                        Flexible(
                          child: Text(
                            '${formatPrice(price)} ${'carWash.currency'.tr()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: V2.price.copyWith(
                              color: V2.onStrong,
                              fontSize: 14,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AspectRatio(
              aspectRatio: 1,
              child: V2ItemImage(item: p, radius: 18, iconSize: 34),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstallmentSlide extends StatelessWidget {
  const _InstallmentSlide({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: V2.limeSoft,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'v2.heroInstTitle'.tr(),
                  style: V2.h2.copyWith(height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  'v2.heroInstBody'.tr(),
                  style: V2.small.copyWith(
                    color: V2.ink.withValues(alpha: 0.7),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: V2.selected,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'v2.browse'.tr(),
                    style: V2.title.copyWith(
                      color: V2.onSelected,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // 4 دفعات: أربع خانات، أول واحدة مليانة
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var row = 0; row < 2; row++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var col = 0; col < 2; col++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: row == 0 && col == 0
                                ? V2.selected
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: V2.selected, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${row * 2 + col + 1}',
                            style: V2.title.copyWith(
                              color: row == 0 && col == 0
                                  ? V2.onSelected
                                  : V2.selected,
                              fontSize: 14,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// اختصارات تحت البحث (الأقرب، العروض، بالتقسيط، مفتوح الآن): مربعات
/// نعناعي بأيقونة خضرا والاسم تحتها.
class V2QuickChips extends StatelessWidget {
  const V2QuickChips({super.key, required this.chips});

  final List<(IconData, String, VoidCallback)> chips;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
    child: Row(
      children: [
        for (final (icon, label, onTap) in chips)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: V2.limeSoft,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(icon, color: V2.selected, size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: V2.small.copyWith(
                        color: V2.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// صف كروت بيتحرك بالعرض. [visible] = كام كارت باين في الشاشة (الكسر
/// بيبيّن إن فيه أكتر).
class V2CardRow extends StatelessWidget {
  const V2CardRow({
    super.key,
    required this.items,
    required this.onTap,
    this.visible = 3.25,
  });

  final List<PackageListing> items;
  final ValueChanged<PackageListing> onTap;
  final double visible;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 10.0;
      final compact = visible >= 3;
      final w = ((c.maxWidth - V2.gutter - gap * visible.floor()) / visible)
          .floorToDouble();
      // الصورة مربعة + الاسم (سطرين) + المركز + السعر + التقسيط
      // الصورة أصغر من الكارت بهامشه، والكارت أطول بنفس الهامش — فبيتلغوا
      // الكتابة بتكبر مع حجم خط الموبايل، فالارتفاع كمان
      final text = MediaQuery.textScalerOf(context).scale(compact ? 90 : 86);
      final h = w + text + 8;
      return SizedBox(
        height: h,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          // مساحة تحت عشان ظل الكروت ما يتقصّش
          padding: const EdgeInsets.fromLTRB(V2.gutter, 0, V2.gutter, 8),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: gap),
          itemBuilder: (context, i) => SizedBox(
            width: w,
            child: V2ProductCard(
              listing: items[i],
              compact: compact,
              onTap: () => onTap(items[i]),
            ),
          ),
        ),
      );
    },
  );
}

/// رأس بلوك الفئة: رسمة الفئة + الاسم + "تبدأ من ... • 5 مراكز" + عرض الكل.
class V2BlockHeader extends StatelessWidget {
  const V2BlockHeader({
    super.key,
    required this.category,
    required this.tint,
    required this.items,
    required this.onAll,
  });

  final ServiceCategory category;
  final Color tint;
  final List<PackageListing> items;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(V2.gutter, 24, V2.gutter, 12),
      child: InkWell(
        onTap: onAll,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(3),
              child: CategoryArt(
                icon: category.icon,
                imageUrl: category.imageUrl,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category.name(lang), style: V2.h2),
                  Text(
                    _summary(items),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: V2.small,
                  ),
                ],
              ),
            ),
            V2SeeAll(onTap: onAll),
          ],
        ),
      ),
    );
  }
}

/// "تبدأ من 99 ر.س • 5 مراكز"
String _summary(List<PackageListing> items) {
  final prices = [for (final l in items) ?itemPrice(l.package)];
  final centers = {for (final l in items) l.wash.wash.id}.length;
  return [
    if (prices.isNotEmpty)
      'v2.fromPrice'.tr(
        namedArgs: {
          'price': formatPrice(prices.reduce((a, b) => a < b ? a : b)),
        },
      ),
    v2CentersCount(centers),
  ].join(' • ');
}

/// كارت فئة مميّزة (بين البلوكات): خلفية بلون الفئة + الرسمة كبيرة +
/// أقل سعر وعدد المراكز.
class V2Spotlight extends StatelessWidget {
  const V2Spotlight({
    super.key,
    required this.category,
    required this.tint,
    required this.items,
    required this.onTap,
  });

  final ServiceCategory category;
  final Color tint;
  final List<PackageListing> items;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(V2.gutter, 26, V2.gutter, 14),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 118,
          padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 8, 14),
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      category.name(lang),
                      style: V2.h1.copyWith(fontSize: 21),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _summary(items),
                      style: V2.small.copyWith(color: V2.ink),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          'v2.browseAll'.tr(),
                          style: V2.title.copyWith(
                            fontSize: 13,
                            color: V2.selected,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_forward_rounded,
                          size: 16,
                          color: V2.selected,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              AspectRatio(
                aspectRatio: 1,
                child: CategoryArt(
                  icon: category.icon,
                  imageUrl: category.imageUrl,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

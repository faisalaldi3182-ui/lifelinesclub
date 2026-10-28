import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../services/wash_discovery_service.dart';
import '../../widgets/info_tip.dart';
import '../my_wash/wash_ui.dart';
import '../../widgets/offer_widgets.dart' show OfferPackageBadge;
import 'customer_ui.dart';
import 'customer_widgets.dart';

/// عنوان قسم + "عرض الكل".
class DiscoverSection extends StatelessWidget {
  const DiscoverSection({
    super.key,
    required this.title,
    this.subtitle,
    this.onSeeAll,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        CUi.gutter,
        24,
        CUi.gutter - 8,
        10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: subtitle == null
                ? Text(title, style: CText.section)
                : TitleWithInfo(
                    title: title,
                    info: subtitle!,
                    style: CText.section,
                  ),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(
                foregroundColor: WashUi.neon,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('discover.seeAll'.tr(), style: CText.link),
            ),
        ],
      ),
    );
  }
}

/// كارت مغسلة في الجريد: صورة الغلاف + لوجو صغير + الاسم والمعلومات
/// والسعر.
class WashGridCard extends StatelessWidget {
  const WashGridCard({super.key, required this.item, required this.onTap});

  final NearbyWash item;
  final VoidCallback onTap;

  /// ارتفاع الكارت في الجريد.
  static const double extent = 190;
  static const double coverHeight = 96;
  static const double logoSize = 34;

  @override
  Widget build(BuildContext context) {
    final wash = item.wash;
    final min = item.minPrice;
    return Material(
      color: WashUi.card,
      shape: CUi.shape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: coverHeight + logoSize / 2,
              child: Stack(
                children: [
                  SizedBox(
                    height: coverHeight,
                    width: double.infinity,
                    child: WashCover(url: wash.coverUrl, name: wash.name),
                  ),
                  if (item.distanceKm != null)
                    PositionedDirectional(
                      top: 8,
                      end: 8,
                      child: _GlassPill(label: distanceLabel(item.distanceKm!)),
                    ),
                  if (!wash.isOpen)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: _GlassPill(label: 'customer.closed'.tr()),
                    ),
                  PositionedDirectional(
                    start: 10,
                    bottom: 0,
                    child: WashLogo(
                      url: wash.logoUrl,
                      name: wash.name,
                      size: logoSize,
                      circle: true,
                      borderColor: WashUi.card,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wash.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CText.title.copyWith(fontSize: 13.5),
                    ),
                    MetaLine([
                      'customer.packagesCount'.tr(
                        namedArgs: {'n': '${item.packages.length}'},
                      ),
                      if (item.branches.length > 1)
                        'customer.branchesCount'.tr(
                          namedArgs: {'n': '${item.branches.length}'},
                        ),
                    ], style: CText.micro),
                    const Spacer(),
                    if (min != null) PriceFrom(price: min),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: CText.micro.copyWith(color: Colors.white)),
    );
  }
}

/// كارت باقة في الأقسام الأفقية: عدد الغسلات، الاسم، المغسلة ومسافتها،
/// والسعر + سعر الغسلة الواحدة.
class PackageTile extends StatelessWidget {
  const PackageTile({
    super.key,
    required this.package,
    required this.wash,
    required this.onTap,
    this.width = 232,
  });

  final WashPackage package;
  final NearbyWash wash;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final min = package.minPrice;
    final perWash = perWashPrice(package);

    return SizedBox(
      width: width,
      child: Material(
        color: WashUi.card,
        shape: CUi.shape(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WashesChip(count: package.washesCount, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            package.name(languageCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CText.title.copyWith(fontSize: 13.5),
                          ),
                          MetaLine([
                            'carWash.category.${package.category.name}'.tr(),
                            validityLabel(package),
                          ], style: CText.micro),
                          OfferPackageBadge(
                            washId: wash.wash.id,
                            packageId: package.id,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Row(
                  children: [
                    WashLogo(
                      url: wash.wash.logoUrl,
                      name: wash.wash.name,
                      size: 18,
                      circle: true,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        wash.wash.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.micro.copyWith(color: CUi.textSoft),
                      ),
                    ),
                    if (wash.distanceKm != null)
                      Text(distanceLabel(wash.distanceKm!), style: CText.micro),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1, color: CUi.line),
                ),
                Row(
                  children: [
                    Expanded(
                      child: min == null
                          ? const SizedBox()
                          : PriceFrom(price: min),
                    ),
                    const SizedBox(width: 6),
                    if (perWash != null)
                      Text(
                        'discover.perWashShort'.tr(
                          namedArgs: {'price': formatPerWash(perWash)},
                        ),
                        style: CText.micro,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// مربع "10 غسلات" البارز (في تفاصيل الباقة والدفع).
class WashesBadge extends StatelessWidget {
  const WashesBadge({super.key, required this.count, this.size = 52});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: WashUi.neon,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: Colors.black,
              fontSize: size * 0.36,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          Text(
            'discover.washesWord'.tr(),
            style: TextStyle(
              color: Colors.black.withValues(alpha: 0.7),
              fontSize: size * 0.19,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// قائمة أفقية من الباقات.
class PackageCarousel extends StatelessWidget {
  const PackageCarousel({
    super.key,
    required this.listings,
    required this.onTap,
  });

  final List<PackageListing> listings;
  final void Function(PackageListing listing) onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 146,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
        itemCount: listings.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) => PackageTile(
          package: listings[i].package,
          wash: listings[i].wash,
          onTap: () => onTap(listings[i]),
        ),
      ),
    );
  }
}

/// سعر الغسلة الواحدة في الباقة (أقل حجم سعراً) — للترتيب بـ"الأوفر".
double? perWashPrice(WashPackage package) {
  final min = package.minPrice;
  return min == null ? null : min / package.washesCount;
}

/// سعر الغسلة مقرّب لرقم عشري واحد.
String formatPerWash(double value) =>
    formatPrice(double.parse(value.toStringAsFixed(1)));

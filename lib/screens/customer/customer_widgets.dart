import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../services/wash_discovery_service.dart';
import '../my_wash/wash_ui.dart';
import '../../widgets/offer_widgets.dart' show OfferPackageBadge;
import 'customer_ui.dart';

String distanceLabel(double km) =>
    formatDistance(km, kmUnit: 'customer.km'.tr(), mUnit: 'customer.m'.tr());

String validityLabel(WashPackage p) => p.validityUnit == ValidityUnit.months
    ? 'carWash.package.validityMonths'.tr(
        namedArgs: {'n': '${p.validityValue}'},
      )
    : 'carWash.package.validityDays'.tr(namedArgs: {'n': '${p.validityValue}'});

/// لون ثابت لكل اسم (نفس المغسلة = نفس اللون دايماً) — للوجو والغلاف
/// البديلين لما المغسلة ما رفعتش صور.
const _brandPalette = [
  [Color(0xFF1E88E5), Color(0xFF00ACC1)],
  [Color(0xFF8E24AA), Color(0xFFD81B60)],
  [Color(0xFF00897B), Color(0xFF7CB342)],
  [Color(0xFFF4511E), Color(0xFFFFB300)],
  [Color(0xFF3949AB), Color(0xFF8E24AA)],
  [Color(0xFF6D4C41), Color(0xFFF4511E)],
  [Color(0xFF00838F), Color(0xFF1E88E5)],
];

List<Color> brandColors(String name) {
  var hash = 0;
  for (final unit in name.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return _brandPalette[hash % _brandPalette.length];
}

/// أول حرف من الاسم (من غير "مغسلة"/"ال") — للوجو البديل وصورة العميل.
String initialOf(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && w != 'مغسلة' && w != 'مغاسل')
      .toList();
  if (words.isEmpty) return '؟';
  var word = words.first;
  if (word.startsWith('ال') && word.length > 2) word = word.substring(2);
  return String.fromCharCode(word.runes.first).toUpperCase();
}

/// لوجو المغسلة — دائري ([circle]) أو مربع بحواف.
/// من غير لوجو: أول حرف من الاسم على لون المغسلة.
class WashLogo extends StatelessWidget {
  const WashLogo({
    super.key,
    required this.url,
    this.name = '',
    this.size = 44,
    this.circle = false,
    this.borderColor,
  });

  final String url;
  final String name;
  final double size;
  final bool circle;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = brandColors(name);
    final fallback = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      alignment: Alignment.center,
      child: name.isEmpty
          ? Icon(
              Icons.local_car_wash_rounded,
              color: Colors.white,
              size: size * 0.48,
            )
          : Text(
              initialOf(name),
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.4,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
    );
    final image = url.isEmpty
        ? fallback
        : Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
    final radius = circle ? size / 2 : size * 0.24;
    final border = borderColor == null ? 0.0 : (size * 0.045).clamp(1.5, 4.0);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(border),
      decoration: BoxDecoration(
        color: borderColor,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - border),
        child: SizedBox.expand(child: image),
      ),
    );
  }
}

/// غلاف المغسلة — من غير صورة: تدرّج هادي بألوان المغسلة.
class WashCover extends StatelessWidget {
  const WashCover({super.key, required this.url, required this.name});

  final String url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = brandColors(name);
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            colors.first.withValues(alpha: 0.75),
            colors.last.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: Icon(
            Icons.local_car_wash_rounded,
            size: 56,
            color: Colors.white.withValues(alpha: 0.14),
          ),
        ),
      ),
    );
    if (url.isEmpty) return fallback;
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// شارة صغيرة (مسافة / مفتوح / عدد غسلات...).
class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.icon,
    required this.label,
    this.color = WashUi.dim,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CText.micro.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// "مفتوح" / "مغلق" — نقطة ملونة + كلمة.
class OpenPill extends StatelessWidget {
  const OpenPill({super.key, required this.isOpen});

  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final color = isOpen ? WashUi.success : WashUi.dim;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          isOpen ? 'customer.open'.tr() : 'customer.closed'.tr(),
          style: CText.micro.copyWith(color: color),
        ),
      ],
    );
  }
}

/// سطر معلومات ثانوية مفصولة بنقطة: "3 باقات · 2 فرع · 1.2 كم".
class MetaLine extends StatelessWidget {
  const MetaLine(this.parts, {super.key, this.style = CText.caption});

  final List<String> parts;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Text(
      parts.where((p) => p.isNotEmpty).join('  ·  '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// كارت مغسلة في القوائم.
class WashListCard extends StatelessWidget {
  const WashListCard({super.key, required this.item, required this.onTap});

  final NearbyWash item;
  final VoidCallback onTap;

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
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              WashLogo(url: wash.logoUrl, name: wash.name, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wash.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CText.title,
                    ),
                    const SizedBox(height: 2),
                    MetaLine([
                      if (item.distanceKm != null)
                        distanceLabel(item.distanceKm!),
                      'customer.packagesCount'.tr(
                        namedArgs: {'n': '${item.packages.length}'},
                      ),
                      if (item.branches.length > 1)
                        'customer.branchesCount'.tr(
                          namedArgs: {'n': '${item.branches.length}'},
                        ),
                    ]),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        OpenPill(isOpen: wash.isOpen),
                        const SizedBox(width: 8),
                        if (min != null)
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: PriceFrom(price: min),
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
      ),
    );
  }
}

/// مربع عدد الغسلات الصغير ("12 غسلة") في كروت الباقات.
class WashesChip extends StatelessWidget {
  const WashesChip({super.key, required this.count, this.size = 48});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: WashUi.neon.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: WashUi.neon,
              fontSize: size * 0.36,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          Text(
            'discover.washesWord'.tr(),
            style: TextStyle(
              color: WashUi.neon.withValues(alpha: 0.75),
              fontSize: size * 0.2,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// كارت باقة — في "كل الباقات" (بيظهر فيه اسم المغسلة والمسافة) وفي
/// بروفايل المغسلة ([showWash] = false).
class PackageCard extends StatelessWidget {
  const PackageCard({
    super.key,
    required this.package,
    required this.wash,
    required this.onTap,
    this.showWash = true,
  });

  final WashPackage package;
  final NearbyWash wash;
  final VoidCallback onTap;
  final bool showWash;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final min = package.minPrice;
    return Material(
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
                  WashesChip(count: package.washesCount),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          package.name(languageCode),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CText.title,
                        ),
                        const SizedBox(height: 2),
                        MetaLine([
                          'carWash.category.${package.category.name}'.tr(),
                          validityLabel(package),
                        ]),
                        OfferPackageBadge(
                          washId: wash.wash.id,
                          packageId: package.id,
                        ),
                        if (min != null) ...[
                          const SizedBox(height: 6),
                          PriceFrom(price: min),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (showWash) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: CUi.line),
                ),
                Row(
                  children: [
                    WashLogo(
                      url: wash.wash.logoUrl,
                      name: wash.wash.name,
                      size: 22,
                      circle: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        wash.wash.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.caption.copyWith(color: CUi.textSoft),
                      ),
                    ),
                    if (wash.distanceKm != null)
                      Text(
                        distanceLabel(wash.distanceKm!),
                        style: CText.caption,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "من 150 ر.س" — تحت الاسم في الكروت.
class PriceFrom extends StatelessWidget {
  const PriceFrom({super.key, required this.price});

  final double price;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${'customer.from'.tr()} ', style: CText.micro),
          TextSpan(
            text: '${formatPrice(price)} ${'carWash.currency'.tr()}',
            style: CText.price.copyWith(fontSize: 14),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

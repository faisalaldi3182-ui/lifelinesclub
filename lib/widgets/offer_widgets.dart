import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/wash_offer.dart';
import '../screens/customer/customer_widgets.dart' show WashLogo;
import '../services/wash_discovery_service.dart' show formatPrice;
import '../services/wash_offer_service.dart' show OfferBook;

/// قالب عرض: شكل الكارت (تدرّج + لون) والنوع والنص الافتراضي. الصياغة
/// جاهزة بالفصحى عشان كل العروض تطلع بمستوى واحد، والمغسلة تعدّلها.
class OfferTemplate {
  const OfferTemplate({
    required this.key,
    required this.type,
    required this.glow,
    required this.base,
    required this.accent,
    required this.icon,
    required this.alignment,
  });

  final String key;

  /// bonus | discount | announcement
  final String type;
  final Color glow;
  final Color base;
  final Color accent;
  final IconData icon;
  final AlignmentGeometry alignment;

  static const all = [
    OfferTemplate(
      key: 'renewal',
      type: 'bonus',
      glow: Color(0xFF4A5C0C),
      base: Color(0xFF1E2410),
      accent: Color(0xFFD8FA00),
      icon: Icons.autorenew_rounded,
      alignment: Alignment.topRight,
    ),
    OfferTemplate(
      key: 'weekend',
      type: 'discount',
      glow: Color(0xFF0E3B4A),
      base: Color(0xFF10222A),
      accent: Color(0xFF60A5FA),
      icon: Icons.weekend_outlined,
      alignment: Alignment.topLeft,
    ),
    OfferTemplate(
      key: 'winback',
      type: 'discount',
      glow: Color(0xFF4A2A0C),
      base: Color(0xFF2A1C10),
      accent: Color(0xFFFBBF24),
      icon: Icons.favorite_border_rounded,
      alignment: Alignment.bottomRight,
    ),
    OfferTemplate(
      key: 'limited',
      type: 'bonus',
      glow: Color(0xFF3A0E4A),
      base: Color(0xFF22102A),
      accent: Color(0xFFC4B5FD),
      icon: Icons.hourglass_bottom_rounded,
      alignment: Alignment.bottomLeft,
    ),
    OfferTemplate(
      key: 'size',
      type: 'discount',
      glow: Color(0xFF0C4A2A),
      base: Color(0xFF102A1C),
      accent: Color(0xFF4ADE80),
      icon: Icons.directions_car_filled_outlined,
      alignment: Alignment.topCenter,
    ),
    OfferTemplate(
      key: 'announcement',
      type: 'announcement',
      glow: Color(0xFF2E2E3C),
      base: Color(0xFF1A1A24),
      accent: Color(0xFFFFFFFF),
      icon: Icons.campaign_outlined,
      alignment: Alignment.topRight,
    ),
  ];

  static OfferTemplate of(String key) =>
      all.firstWhere((t) => t.key == key, orElse: () => all.last);

  /// صياغة افتراضية (عنوان + نص) — المغسلة تعدّلها.
  ({String title, String body}) defaultCopy({
    required String gift,
    required int days,
  }) {
    switch (key) {
      case 'renewal':
        return (
          title: '$gift عند التجديد',
          body:
              'جدّد باقتك خلال $days أيام واحصل على $gift تُضاف إلى بطاقتك الجديدة تلقائياً.',
        );
      case 'weekend':
        return (
          title: '$gift لنهاية الأسبوع',
          body:
              'استمتع بـ$gift على باقات الغسيل لفترة محدودة، والعرض ساري $days أيام.',
        );
      case 'winback':
        return (
          title: 'اشتقنا لك — $gift',
          body: 'عُد إلينا خلال $days أيام واحصل على $gift مع أي باقة.',
        );
      case 'limited':
        return (
          title: '$gift لعدد محدود',
          body:
              'العرض متاح لعدد محدود من العملاء فقط. احجز مكانك واحصل على $gift.',
        );
      case 'size':
        return (
          title: '$gift لسيارتك',
          body: 'عرض خاص على باقات حجم سيارتك: $gift لمدة $days أيام.',
        );
      default:
        return (title: '', body: '');
    }
  }
}

/// "+2" / "20%" / "50 ر.س" — رقم العرض الكبير.
String offerHeadline(String type, {int? bonus, String? kind, double? value}) {
  if (type == 'bonus') return '+${bonus ?? 0}';
  if (type == 'discount') {
    final v = formatPrice(value ?? 0);
    return kind == 'percent' ? '$v%' : '$v ${'carWash.currency'.tr()}';
  }
  return '';
}

/// "غسلتان هدية" / "خصم 20%".
String offerGiftLabel(String type, {int? bonus, String? kind, double? value}) {
  if (type == 'bonus') {
    return 'washOffer.giftWashes'.plural(bonus ?? 0);
  }
  if (type == 'discount') {
    return 'washOffer.off'.tr(
      namedArgs: {
        'value': offerHeadline(type, bonus: bonus, kind: kind, value: value),
      },
    );
  }
  return '';
}

String offerHeadlineOf(WashOffer o) => offerHeadline(
  o.type,
  bonus: o.bonusWashes,
  kind: o.discountKind,
  value: o.discountValue,
);

String offerGiftOf(WashOffer o) => offerGiftLabel(
  o.type,
  bonus: o.bonusWashes,
  kind: o.discountKind,
  value: o.discountValue,
);

/// خلفية العرض: صورة المغسلة (لو مسموح) أو تدرّج القالب.
class OfferBackground extends StatelessWidget {
  const OfferBackground({
    super.key,
    required this.template,
    this.imageUrl,
    this.child,
  });

  final OfferTemplate template;
  final String? imageUrl;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: template.alignment.resolve(Directionality.of(context)),
          radius: 1.4,
          colors: [template.glow, template.base, const Color(0xFF14161A)],
          stops: const [0, 0.5, 1],
        ),
        image: imageUrl == null
            ? null
            : DecorationImage(
                image: NetworkImage(imageUrl!),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  Colors.black.withValues(alpha: 0.45),
                  BlendMode.darken,
                ),
              ),
      ),
      child: child,
    );
  }
}

/// كارت العرض: لوجو واسم المغسلة، الرقم الكبير، والهدية — نفس الشكل في
/// الرئيسية و"عروضي" والمعاينة عند المغسلة.
class OfferCard extends StatelessWidget {
  const OfferCard({
    super.key,
    required this.template,
    required this.washName,
    required this.washLogoUrl,
    required this.headline,
    required this.gift,
    required this.title,
    this.imageUrl,
    this.expiresAt,
    this.seatsLeft,
    this.badge,
    this.trailing,
    this.onTap,
    this.height = 132,
  });

  final OfferTemplate template;
  final String washName;
  final String washLogoUrl;
  final String headline;
  final String gift;
  final String title;
  final String? imageUrl;
  final DateTime? expiresAt;
  final int? seatsLeft;
  final String? badge;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double height;

  factory OfferCard.of(
    WashOffer o, {
    Key? key,
    String? badge,
    Widget? trailing,
    VoidCallback? onTap,
  }) => OfferCard(
    key: key,
    template: OfferTemplate.of(o.template),
    washName: o.washName,
    washLogoUrl: o.washLogoUrl,
    headline: offerHeadlineOf(o),
    gift: offerGiftOf(o),
    title: o.title,
    imageUrl: o.imageUrl,
    expiresAt: o.isLive ? o.expiresAt : null,
    seatsLeft: o.isLive ? o.seatsLeft : null,
    badge: badge,
    trailing: trailing,
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final accent = template.accent;
    return Material(
      color: const Color(0xFF1A1A24),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: height,
                child: OfferBackground(
                  template: template,
                  imageUrl: imageUrl,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            WashLogo(
                              url: washLogoUrl,
                              name: washName,
                              size: 26,
                              circle: true,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                washName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            if (badge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  badge!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const Spacer(),
                        if (headline.isNotEmpty)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                headline,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 32,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  gift,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Row(
                            children: [
                              Icon(template.icon, color: accent, size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (expiresAt != null || trailing != null || seatsLeft != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  child: Row(
                    children: [
                      if (expiresAt != null)
                        Expanded(child: OfferEndsIn(expiresAt: expiresAt!))
                      else
                        const Spacer(),
                      if (seatsLeft != null) ...[
                        Text(
                          'washOffer.seatsLeft'.plural(seatsLeft!),
                          style: const TextStyle(
                            color: Color(0xFFC4B5FD),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      ?trailing,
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

/// "ينتهي خلال يومين و 6 ساعات" — يتحدّث كل دقيقة.
class OfferEndsIn extends StatefulWidget {
  const OfferEndsIn({super.key, required this.expiresAt});

  final DateTime expiresAt;

  @override
  State<OfferEndsIn> createState() => _OfferEndsInState();
}

class _OfferEndsInState extends State<OfferEndsIn> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.expiresAt.difference(DateTime.now());
    final text = left.isNegative
        ? 'washOffer.expired'.tr()
        : left.inDays > 0
        ? 'washOffer.endsInDays'.tr(
            namedArgs: {
              'days': '${left.inDays}',
              'hours': '${left.inHours % 24}',
            },
          )
        : 'washOffer.endsInHours'.tr(
            namedArgs: {
              'hours': '${left.inHours}',
              'minutes': '${left.inMinutes % 60}',
            },
          );
    return Row(
      children: [
        const Icon(Icons.schedule_rounded, size: 16, color: Color(0xFFFBBF24)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}

/// عدّاد كبير (يوم / ساعة / دقيقة) لصفحة العرض — يتحدّث كل ثانية.
class OfferCountdown extends StatefulWidget {
  const OfferCountdown({super.key, required this.expiresAt, this.seatsLeft});

  final DateTime expiresAt;
  final int? seatsLeft;

  @override
  State<OfferCountdown> createState() => _OfferCountdownState();
}

class _OfferCountdownState extends State<OfferCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = widget.expiresAt.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    Widget cell(String value, String label, {Color? color}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color == null
              ? const Color(0xFF1A1A24)
              : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color ?? Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: color ?? const Color(0xFF8E8E93),
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
    String two(int n) => n.toString().padLeft(2, '0');
    return Row(
      children: [
        cell(two(left.inDays), 'washOffer.day'.tr()),
        const SizedBox(width: 8),
        cell(two(left.inHours % 24), 'washOffer.hour'.tr()),
        const SizedBox(width: 8),
        cell(two(left.inMinutes % 60), 'washOffer.minute'.tr()),
        if (widget.seatsLeft != null) ...[
          const SizedBox(width: 8),
          cell(
            '${widget.seatsLeft}',
            'washOffer.seats'.tr(),
            color: const Color(0xFFFBBF24),
          ),
        ],
      ],
    );
  }
}

/// شارة "+2 غسلة هدية مع عرضك" على الباقة لو عند العميل عرض ساري عليها.
class OfferPackageBadge extends StatelessWidget {
  const OfferPackageBadge({
    super.key,
    required this.washId,
    required this.packageId,
  });

  final String washId;
  final String packageId;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<WashOffer>>(
      valueListenable: OfferBook.live,
      builder: (context, _, _) {
        final offer = OfferBook.bestFor(washId: washId, packageId: packageId);
        if (offer == null) return const SizedBox.shrink();
        final accent = OfferTemplate.of(offer.template).accent;
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Icon(Icons.local_offer_rounded, size: 13, color: accent),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'washOffer.withYourOffer'.tr(
                    namedArgs: {'gift': offerGiftOf(offer)},
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

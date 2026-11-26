import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../models/wash_card.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';

String formatCardDate(DateTime? date) {
  if (date == null) return '—';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${date.year}/${two(date.month)}/${two(date.day)}';
}

/// عدّاد الغسلات الدائري: "6" كبيرة + "من 10" والحلقة بتقل مع كل غسلة.
class WashCounterRing extends StatelessWidget {
  const WashCounterRing({
    super.key,
    required this.remaining,
    required this.total,
    this.size = 72,
    this.color = Colors.white,
    this.trackColor = Colors.white24,
  });

  final int remaining;
  final int total;
  final double size;
  final Color color;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final value = total <= 0 ? 0.0 : (remaining / total).clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => CircularProgressIndicator(
              value: v,
              strokeWidth: size * 0.07,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: trackColor,
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$remaining',
                  style: TextStyle(
                    color: color,
                    fontSize: size * 0.33,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                Text(
                  'washWallet.ofTotal'.tr(namedArgs: {'total': '$total'}),
                  style: TextStyle(
                    color: color.withValues(alpha: 0.8),
                    fontSize: size * 0.14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الكارت بشكل كارت المحفظة: بألوان المغسلة، لوجوها واسمها، الباقة،
/// العدّاد الدائري، والصلاحية واللوحة.
class WalletCard extends StatelessWidget {
  const WalletCard({super.key, required this.card, this.onTap});

  final WashCard card;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final status = card.statusAt(DateTime.now());
    final active = status == WashCardStatus.active;
    // كارت لايف لاينز بلون التطبيق، والباقي بلون المغسلة
    final colors = card.isPlatform
        ? const [Color(0xFF55650A), Color(0xFF1E2410)]
        : brandColors(card.washName);
    final languageCode = context.locale.languageCode;

    final content = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: active
              ? [colors.first, colors.last]
              : [const Color(0xFF3A3A44), const Color(0xFF26262E)],
        ),
      ),
      child: Stack(
        children: [
          // زخرفة خفيفة زي كروت البنوك
          PositionedDirectional(
            end: -40,
            top: -50,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (card.isPlatform)
                      const PlatformBadge(size: 28)
                    else
                      WashLogo(
                        url: card.washLogoUrl,
                        name: card.washName,
                        size: 28,
                        circle: true,
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        card.washName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (!active) ...[
                      const SizedBox(width: 6),
                      _Tag(textKey: _statusKey(status)),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.quantity > 1
                                ? '${card.packageName(languageCode)} × ${card.quantity}'
                                : card.packageName(languageCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CText.section.copyWith(height: 1.35),
                          ),
                          const SizedBox(height: 8),
                          _Meta(
                            icon: Icons.event_available_rounded,
                            text: 'cards.expires'.tr(
                              namedArgs: {
                                'date': formatCardDate(card.expiresAt),
                              },
                            ),
                          ),
                          if (card.size != null && !card.isVoucher)
                            _Meta(
                              icon: Icons.directions_car_filled_rounded,
                              text: [
                                card.size!.labelKey.tr(),
                                ?card.plate,
                              ].join(' • '),
                            ),
                          _Meta(
                            icon: Icons.store_mall_directory_rounded,
                            text: card.isPlatform
                                ? [
                                    'washWallet.allWashes'.tr(),
                                    if (card.maxPerWash > 0)
                                      'washWallet.perWashLimit'.tr(
                                        namedArgs: {'n': '${card.maxPerWash}'},
                                      ),
                                  ].join(' • ')
                                : card.branchName ?? 'cards.allBranches'.tr(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // القسيمة (منتج / عرض) مرة واحدة: "جاهزة للاستلام" بدل العدّاد
                    if (card.isVoucher)
                      _VoucherBadge(used: card.washesRemaining <= 0)
                    else
                      WashCounterRing(
                        remaining: card.washesRemaining,
                        total: card.washesTotal,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: content),
    );
  }

  static String _statusKey(WashCardStatus status) => switch (status) {
    WashCardStatus.active => 'cards.statusActive',
    WashCardStatus.usedUp => 'cards.statusUsedUp',
    WashCardStatus.expired => 'cards.statusExpired',
    WashCardStatus.cancelled => 'cards.statusCancelled',
  };
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Icon(icon, size: 13, color: Colors.white60),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CText.micro.copyWith(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.textKey});

  final String textKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        textKey.tr(),
        style: CText.micro.copyWith(color: Colors.white),
      ),
    );
  }
}

/// شريط معلومات صغير تحت العنوان (مستخدم في أكتر من شاشة).
class SoftNote extends StatelessWidget {
  const SoftNote({
    super.key,
    required this.icon,
    required this.text,
    this.color = WashUi.neon,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(CUi.radiusSm + 2),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: CText.caption.copyWith(color: CUi.textSoft, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

/// شعار كروت "لايف لاينز" (كروت العروض اللي بتشتغل في كل المغاسل).
class PlatformBadge extends StatelessWidget {
  const PlatformBadge({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: WashUi.neon,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.all_inclusive_rounded,
        color: Colors.black,
        size: size * 0.6,
      ),
    );
  }
}

class _VoucherBadge extends StatelessWidget {
  const _VoucherBadge({required this.used});

  final bool used;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.black.withValues(alpha: 0.25),
        border: Border.all(
          color: used ? Colors.white38 : WashUi.neon,
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            used ? Icons.check_rounded : Icons.qr_code_2_rounded,
            color: used ? Colors.white60 : WashUi.neon,
            size: 22,
          ),
          Text(
            (used ? 'cards.voucherUsed' : 'cards.voucher').tr(),
            style: const TextStyle(color: Colors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

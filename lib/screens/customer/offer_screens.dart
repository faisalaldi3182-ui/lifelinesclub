import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../models/wash_offer.dart';
import '../../services/wash_discovery_service.dart';
import '../../services/wash_offer_service.dart';
import '../../widgets/offer_widgets.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'discover_cards.dart' show WashesBadge;
import 'package_details_screen.dart';
import 'wallet_card.dart' show SoftNote;

String _statusLabel(WashOffer offer) {
  if (offer.isStopped) return 'washOffer.stopped'.tr();
  if (offer.soldOut) return 'washOffer.soldOut'.tr();
  if (offer.isExpired) return 'washOffer.expired'.tr();
  return '';
}

/// بانر "عرض لك" في رئيسية العميل — أحسن عرض ساري وصله.
class LiveOfferBanner extends StatelessWidget {
  const LiveOfferBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<WashOffer>>(
      valueListenable: OfferBook.live,
      builder: (context, offers, _) {
        if (offers.isEmpty) return const SizedBox.shrink();
        final offer = offers.first;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: OfferCard.of(
            offer,
            badge: offers.length > 1
                ? 'washOffer.moreOffers'.tr(
                    namedArgs: {'n': '${offers.length}'},
                  )
                : 'washOffer.forYou'.tr(),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: OfferTemplate.of(offer.template).accent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'washOffer.use'.tr(),
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                settings: RouteSettings(
                  name: offers.length > 1 ? '/my_offers' : '/offer',
                ),
                builder: (_) => offers.length > 1
                    ? const MyOffersScreen()
                    : OfferScreen(offerId: offer.id),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "عروضي": العروض اللي وصلت للعميل من المغاسل اللي اشترك فيها.
class MyOffersScreen extends StatefulWidget {
  const MyOffersScreen({super.key});

  @override
  State<MyOffersScreen> createState() => _MyOffersScreenState();
}

class _MyOffersScreenState extends State<MyOffersScreen> {
  final _service = WashOfferService();
  late final _offers = _service.watchMyOffers(
    FirebaseAuth.instance.currentUser!.uid,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'washOffer.myTitle'.tr()),
      body: StreamBuilder<List<WashOffer>>(
        stream: _offers,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('washOffer.loadError'.tr(), style: CText.body),
            );
          }
          final list = snap.data;
          if (list == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'washOffer.myEmpty'.tr(),
                  textAlign: TextAlign.center,
                  style: CText.body,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(CUi.gutter),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final o = list[i];
              final status = _statusLabel(o);
              return Opacity(
                opacity: o.isLive ? 1 : 0.5,
                child: OfferCard.of(
                  o,
                  badge: status.isEmpty ? null : status,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      settings: const RouteSettings(name: '/offer'),
                      builder: (_) => OfferScreen(offerId: o.id),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// صفحة العرض: غلاف القالب، الرقم الكبير، عدّاد، الباقات المشمولة،
/// وإيقاف عروض المغسلة / الإبلاغ.
class OfferScreen extends StatefulWidget {
  const OfferScreen({super.key, required this.offerId});

  final String offerId;

  @override
  State<OfferScreen> createState() => _OfferScreenState();
}

class _OfferScreenState extends State<OfferScreen> {
  final _service = WashOfferService();
  final String _uid = FirebaseAuth.instance.currentUser!.uid;
  late final _offer = _service.watchOffer(widget.offerId);
  late final Future<bool> _used = _service.usedByMe(widget.offerId, _uid);
  Future<NearbyWash?>? _wash;
  Stream<bool>? _muted;

  @override
  void initState() {
    super.initState();
    _service.markOpened(widget.offerId, _uid);
  }

  void _ensureLoaded(WashOffer offer) {
    _wash ??= WashDiscoveryService().loadWash(offer.washId);
    _muted ??= _service.watchMuted(_uid, offer.washId);
  }

  Future<void> _setMuted(WashOffer offer, bool muted) async {
    try {
      await _service.setMuted(_uid, offer.washId, muted);
      if (mounted) {
        WashUi.snack(
          context,
          muted ? 'washOffer.mutedDone'.tr() : 'washOffer.unmutedDone'.tr(),
        );
      }
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'washOffer.saveError'.tr(), error: true);
      }
    }
  }

  Future<void> _report(WashOffer offer) async {
    final reasons = [
      'washOffer.reportSpam'.tr(),
      'washOffer.reportMisleading'.tr(),
      'washOffer.reportOffensive'.tr(),
    ];
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: WashUi.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('washOffer.reportTitle'.tr(), style: CText.section),
            ),
            for (final r in reasons)
              ListTile(
                title: Text(r, style: const TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(context, r),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (reason == null) return;
    try {
      await _service.report(offer.id, _uid, reason);
    } catch (_) {
      // بلّغ قبل كده — القواعد بتمنع التكرار
    }
    if (mounted) WashUi.snack(context, 'washOffer.reportDone'.tr());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      body: StreamBuilder<WashOffer?>(
        stream: _offer,
        builder: (context, snap) {
          if (!snap.hasData &&
              !snap.hasError &&
              snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          final offer = snap.data;
          if (snap.hasError || offer == null) {
            return Scaffold(
              backgroundColor: WashUi.bg,
              appBar: CUi.appBar(context, 'washOffer.title'.tr()),
              body: Center(
                child: Text('washOffer.unavailable'.tr(), style: CText.body),
              ),
            );
          }
          _ensureLoaded(offer);
          final template = OfferTemplate.of(offer.template);
          final status = _statusLabel(offer);
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              _Hero(offer: offer, template: template),
              Padding(
                padding: const EdgeInsets.all(CUi.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (offer.isLive && offer.expiresAt != null) ...[
                      OfferCountdown(
                        expiresAt: offer.expiresAt!,
                        seatsLeft: offer.seatsLeft,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (status.isNotEmpty) ...[
                      SoftNote(
                        icon: Icons.info_outline_rounded,
                        text: status,
                        color: WashUi.warning,
                      ),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      offer.body,
                      style: CText.body.copyWith(fontSize: 14, height: 1.7),
                    ),
                    const SizedBox(height: 18),
                    if (offer.hasBenefit && offer.isLive)
                      FutureBuilder<bool>(
                        future: _used,
                        builder: (context, used) => used.data == true
                            ? SoftNote(
                                icon: Icons.check_circle_outline_rounded,
                                text: 'washOffer.alreadyUsed'.tr(),
                                color: WashUi.success,
                              )
                            : _OfferPackages(offer: offer, wash: _wash!),
                      ),
                    if (!offer.hasBenefit)
                      FutureBuilder<NearbyWash?>(
                        future: _wash,
                        builder: (context, wash) => wash.data == null
                            ? const SizedBox.shrink()
                            : ElevatedButton(
                                style: CUi.primary(height: 52),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    settings: const RouteSettings(name: '/package_details'),
                                    builder: (_) => PackageDetailsScreen(
                                      package: wash.data!.packages.first,
                                      wash: wash.data!,
                                    ),
                                  ),
                                ),
                                child: Text('washOffer.viewPackages'.tr()),
                              ),
                      ),
                    const SizedBox(height: 22),
                    StreamBuilder<bool>(
                      stream: _muted,
                      builder: (context, muted) => CheckboxListTile(
                        value: muted.data ?? false,
                        onChanged: muted.hasData
                            ? (v) => _setMuted(offer, v ?? false)
                            : null,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: WashUi.warning,
                        checkColor: Colors.black,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'washOffer.mute'.tr(
                            namedArgs: {'wash': offer.washName},
                          ),
                          style: CText.caption,
                        ),
                        subtitle: Text(
                          'washOffer.muteHint'.tr(),
                          style: CText.micro,
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => _report(offer),
                        icon: const Icon(
                          Icons.flag_outlined,
                          size: 16,
                          color: WashUi.dim,
                        ),
                        label: Text(
                          'washOffer.report'.tr(),
                          style: const TextStyle(color: WashUi.dim),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.offer, required this.template});

  final WashOffer offer;
  final OfferTemplate template;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final headline = offerHeadlineOf(offer);
    return SizedBox(
      height: 290 + top,
      child: OfferBackground(
        template: template,
        imageUrl: offer.imageUrl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(CUi.gutter, top + 8, CUi.gutter, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CRoundButton(
                icon: backIcon(context),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              Row(
                children: [
                  WashLogo(
                    url: offer.washLogoUrl,
                    name: offer.washName,
                    size: 30,
                    circle: true,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      offer.washName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (headline.isNotEmpty)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      headline,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: template.accent,
                        fontSize: 52,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        offerGiftOf(offer),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              Text(offer.title, style: CText.page.copyWith(fontSize: 19)),
            ],
          ),
        ),
      ),
    );
  }
}

/// الباقات المشمولة بالعرض: قبل وبعد — الضغط يفتح الباقة بالعرض.
class _OfferPackages extends StatelessWidget {
  const _OfferPackages({required this.offer, required this.wash});

  final WashOffer offer;
  final Future<NearbyWash?> wash;

  @override
  Widget build(BuildContext context) {
    final currency = 'carWash.currency'.tr();
    final languageCode = context.locale.languageCode;
    final accent = OfferTemplate.of(offer.template).accent;
    final size = VehicleSizeX.fromKey(offer.size);
    return FutureBuilder<NearbyWash?>(
      future: wash,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: WashUi.neon),
          );
        }
        final data = snap.data;
        final packages =
            data?.packages
                .where(
                  (p) =>
                      offer.appliesTo(p.id) &&
                      (size == null ||
                          p.anySize ||
                          p.prices.any((x) => x.size == size)),
                )
                .toList() ??
            const <WashPackage>[];
        if (data == null || packages.isEmpty) {
          return SoftNote(
            icon: Icons.info_outline_rounded,
            text: 'washOffer.noPackages'.tr(),
            color: WashUi.warning,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('washOffer.choosePackage'.tr(), style: CText.section),
            if (size != null) ...[
              const SizedBox(height: 4),
              Text(
                'washOffer.sizeOnly'.tr(
                  namedArgs: {'size': size.labelKey.tr()},
                ),
                style: CText.caption,
              ),
            ],
            const SizedBox(height: 10),
            for (final p in packages) ...[
              _OfferPackageTile(
                package: p,
                offer: offer,
                accent: accent,
                currency: currency,
                languageCode: languageCode,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/package_details'),
                    builder: (_) => PackageDetailsScreen(
                      package: p,
                      wash: data,
                      offer: offer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _OfferPackageTile extends StatelessWidget {
  const _OfferPackageTile({
    required this.package,
    required this.offer,
    required this.accent,
    required this.currency,
    required this.languageCode,
    required this.onTap,
  });

  final WashPackage package;
  final WashOffer offer;
  final Color accent;
  final String currency;
  final String languageCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final price = package.minPrice ?? 0;
    final bonus = offer.isBonus ? (offer.bonusWashes ?? 0) : 0;
    return Material(
      color: WashUi.card,
      shape: CUi.shape(border: accent.withValues(alpha: 0.6)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              WashesBadge(count: package.washesCount + bonus, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(package.name(languageCode), style: CText.title),
                    const SizedBox(height: 2),
                    if (bonus > 0)
                      Text(
                        'washOffer.washesInstead'.tr(
                          namedArgs: {
                            'n': '${package.washesCount + bonus}',
                            'old': '${package.washesCount}',
                          },
                        ),
                        style: CText.micro.copyWith(color: accent),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (offer.isDiscount)
                    Text(
                      '${formatPrice(price)} $currency',
                      style: CText.micro.copyWith(
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Text(
                    '${'washOffer.from'.tr()} ${formatPrice(offer.discountedPrice(price))} $currency',
                    style: CText.price.copyWith(fontSize: 15),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

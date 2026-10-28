import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/wash_offer.dart';
import '../../services/wash_discovery_service.dart';
import '../../services/wash_offer_service.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'discover_cards.dart' show WashesBadge;
import 'package_details_screen.dart';
import 'wallet_card.dart' show SoftNote;

/// "الخصم": 20% أو 50 ر.س.
String offerDiscountLabel(WashOffer offer) {
  final value = offer.discountValue ?? 0;
  return offer.discountKind == 'percent'
      ? '${formatPrice(value)}%'
      : '${formatPrice(value)} ${'carWash.currency'.tr()}';
}

String _expiryLabel(BuildContext context, WashOffer offer) {
  if (offer.isStopped) return 'washOffer.stopped'.tr();
  if (offer.isExpired || offer.expiresAt == null)
    return 'washOffer.expired'.tr();
  return 'washOffer.validUntil'.tr(
    namedArgs: {
      'date': DateFormat.yMMMd(
        context.locale.languageCode,
      ).format(offer.expiresAt!.toLocal()),
    },
  );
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
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _OfferTile(
              offer: list[i],
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OfferScreen(offerId: list[i].id),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({required this.offer, required this.onTap});

  final WashOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final live = offer.isLive;
    return Opacity(
      opacity: live ? 1 : 0.55,
      child: Material(
        color: WashUi.card,
        shape: CUi.shape(border: live && offer.isDiscount ? WashUi.neon : null),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                WashLogo(
                  url: offer.washLogoUrl,
                  name: offer.washName,
                  size: 44,
                  circle: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(offer.washName, style: CText.micro),
                      Text(
                        offer.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.title,
                      ),
                      const SizedBox(height: 2),
                      Text(_expiryLabel(context, offer), style: CText.caption),
                    ],
                  ),
                ),
                if (offer.isDiscount)
                  _DiscountBadge(label: offerDiscountLabel(offer)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscountBadge extends StatelessWidget {
  const _DiscountBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: WashUi.neon,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        'washOffer.off'.tr(namedArgs: {'value': label}),
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }
}

/// عرض واحد (من الإشعار أو من "عروضي"): نص المغسلة + الباقات بعد الخصم
/// + إيقاف عروض المغسلة دي.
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
  Future<NearbyWash?>? _wash;
  Future<bool>? _used;
  Stream<bool>? _muted;

  @override
  void initState() {
    super.initState();
    _service.markOpened(widget.offerId, _uid);
    _used = _service.usedByMe(widget.offerId, _uid);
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
      if (mounted)
        WashUi.snack(context, 'washOffer.saveError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'washOffer.title'.tr()),
      body: StreamBuilder<WashOffer?>(
        stream: _offer,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('washOffer.unavailable'.tr(), style: CText.body),
            );
          }
          if (!snap.hasData &&
              snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          final offer = snap.data;
          if (offer == null) {
            return Center(
              child: Text('washOffer.unavailable'.tr(), style: CText.body),
            );
          }
          _ensureLoaded(offer);
          return ListView(
            padding: const EdgeInsets.all(CUi.gutter),
            children: [
              Row(
                children: [
                  WashLogo(
                    url: offer.washLogoUrl,
                    name: offer.washName,
                    size: 40,
                    circle: true,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(offer.washName, style: CText.title)),
                  if (offer.isDiscount)
                    _DiscountBadge(label: offerDiscountLabel(offer)),
                ],
              ),
              const SizedBox(height: 16),
              Text(offer.title, style: CText.page),
              const SizedBox(height: 8),
              Text(offer.body, style: CText.body.copyWith(fontSize: 14)),
              const SizedBox(height: 10),
              Text(
                _expiryLabel(context, offer),
                style: CText.caption.copyWith(
                  color: offer.isLive ? WashUi.neon : WashUi.dim,
                ),
              ),
              const SizedBox(height: 20),
              if (offer.isDiscount && offer.isLive)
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
              if (!offer.isDiscount && offer.isLive)
                FutureBuilder<NearbyWash?>(
                  future: _wash,
                  builder: (context, wash) => wash.data == null
                      ? const SizedBox.shrink()
                      : OutlinedButton.icon(
                          style: CUi.outline(),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PackageDetailsScreen(
                                package: wash.data!.packages.first,
                                wash: wash.data!,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.storefront_outlined),
                          label: Text('washOffer.viewPackages'.tr()),
                        ),
                ),
              const SizedBox(height: 28),
              StreamBuilder<bool>(
                stream: _muted,
                builder: (context, muted) => Container(
                  decoration: CUi.card(),
                  child: SwitchListTile(
                    value: muted.data ?? false,
                    onChanged: muted.hasData
                        ? (v) => _setMuted(offer, v)
                        : null,
                    activeThumbColor: WashUi.warning,
                    title: Text(
                      'washOffer.mute'.tr(namedArgs: {'wash': offer.washName}),
                      style: CText.title.copyWith(fontSize: 14),
                    ),
                    subtitle: Text(
                      'washOffer.muteHint'.tr(),
                      style: CText.micro,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// الباقات اللي عليها الخصم بالسعر قبل وبعد — الضغط يفتح الباقة بالعرض.
class _OfferPackages extends StatelessWidget {
  const _OfferPackages({required this.offer, required this.wash});

  final WashOffer offer;
  final Future<NearbyWash?> wash;

  @override
  Widget build(BuildContext context) {
    final currency = 'carWash.currency'.tr();
    final languageCode = context.locale.languageCode;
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
            data?.packages.where((p) => offer.appliesTo(p.id)).toList() ??
            const [];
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
            const SizedBox(height: 10),
            for (final p in packages) ...[
              Material(
                color: WashUi.card,
                shape: CUi.shape(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PackageDetailsScreen(
                        package: p,
                        wash: data,
                        offer: offer,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        WashesBadge(count: p.washesCount, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(p.name(languageCode), style: CText.title),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${formatPrice(p.minPrice ?? 0)} $currency',
                              style: CText.micro.copyWith(
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                            Text(
                              '${'washOffer.from'.tr()} ${formatPrice(offer.discountedPrice(p.minPrice ?? 0))} $currency',
                              style: CText.price.copyWith(fontSize: 15),
                            ),
                          ],
                        ),
                      ],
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

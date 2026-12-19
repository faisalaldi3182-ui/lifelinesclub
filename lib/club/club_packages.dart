import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/wash_card.dart';
import '../screens/customer/coupon_sheet.dart';
import '../widgets/guest_gate.dart';
import 'club_card.dart';
import 'club_data.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// باقاتي: الباقات الشغّالة فوق والمنتهية في تبويب تاني.
class ClubMyPackages extends StatefulWidget {
  const ClubMyPackages({super.key});

  @override
  State<ClubMyPackages> createState() => _ClubMyPackagesState();
}

class _ClubMyPackagesState extends State<ClubMyPackages> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final now = DateTime.now();
    final packages = [
      for (final c in data.cards)
        if (!c.isVoucher) c,
    ];
    final active = [
      for (final c in packages)
        if (c.statusAt(now) == WashCardStatus.active) c,
    ];
    final ended = [
      for (final c in packages)
        if (c.statusAt(now) != WashCardStatus.active) c,
    ];
    final list = _tab == 0 ? active : ended;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: ClubCurvedHeader(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('club.navPackages'.tr(), style: ClubText.h1.copyWith(color: Colors.white)),
                    ),
                    if (!data.isGuest)
                      TextButton.icon(
                        onPressed: () => showActivateCouponSheet(context),
                        style: TextButton.styleFrom(foregroundColor: Club.lime, textStyle: ClubText.bodyBold),
                        icon: const Icon(Icons.confirmation_number_outlined, size: 18),
                        label: Text('club.haveCoupon'.tr()),
                      ),
                  ],
                ),
                if (!data.isGuest) ...[
                  const SizedBox(height: 16),
                  ClubSegmented(
                    labels: [
                      'club.activeN'.tr(namedArgs: {'n': '${active.length}'}),
                      'club.endedN'.tr(namedArgs: {'n': '${ended.length}'}),
                    ],
                    index: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (data.isGuest)
          SliverToBoxAdapter(
            child: ClubEmpty(
              icon: Icons.credit_card_rounded,
              title: 'club.guestPackagesTitle'.tr(),
              body: 'club.guestPackagesBody'.tr(),
              action: 'club.signIn'.tr(),
              onAction: () => ensureSignedIn(context),
            ),
          )
        else if (!data.cardsLoaded)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(60),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (list.isEmpty)
          SliverToBoxAdapter(
            child: ClubEmpty(
              icon: Icons.local_car_wash_outlined,
              title: _tab == 0 ? 'club.noActivePackages'.tr() : 'club.noEndedPackages'.tr(),
              body: _tab == 0 ? 'club.noActivePackagesBody'.tr() : null,
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Club.gutter, 18, Club.gutter, 24),
            sliver: SliverList.list(
              children: [
                for (final (i, c) in list.indexed) ...[
                  _PackageTile(card: c, featured: _tab == 0 && i == 0),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _PackageTile extends StatelessWidget {
  const _PackageTile({required this.card, required this.featured});

  final WashCard card;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final name = lang == 'en' && card.packageNameEn.isNotEmpty ? card.packageNameEn : card.packageNameAr;
    final status = card.statusAt(DateTime.now());
    final ratio = card.washesTotal <= 0 ? 0.0 : card.washesRemaining / card.washesTotal;
    final expires = card.expiresAt;
    final dateText = expires == null
        ? ''
        : 'club.endsOn'.tr(namedArgs: {'date': DateFormat.MMMd(lang).format(expires)});
    void open() => clubPush(context, '/club/card', ClubCardScreen(cardId: card.id));

    if (featured) {
      return ClubCard(
        border: false,
        padding: const EdgeInsets.all(16),
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClubLogo(name: card.washName, url: card.washLogoUrl, size: 48, circle: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ClubText.section),
                      Text(
                        [card.washName, if ((card.plate ?? '').isNotEmpty) card.plate!].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ClubText.small.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ClubPill('club.statusReady'.tr()),
              ],
            ),
            const SizedBox(height: 16),
            // الرمز دايماً أسود على أبيض عشان يتقرا في الوضع الداكن
            Center(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(Club.radius),
                  border: Border.all(color: Club.line),
                ),
                child: Semantics(
                  label: 'club.showToStaff'.tr(),
                  image: true,
                  child: QrImageView(
                    data: card.qrData,
                    size: 176,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Club.ink),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Club.ink,
                    ),
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text('club.orShortCode'.tr(), textAlign: TextAlign.center, style: ClubText.small.copyWith(fontSize: 13)),
            Text(
              card.displayCode,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: ClubText.h1.copyWith(fontSize: 25, letterSpacing: 3, height: 1.4),
            ),
            const SizedBox(height: 12),
            if (card.washesTotal > 0 && card.washesTotal <= 12)
              Row(
                children: [
                  for (var i = 0; i < card.washesTotal; i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    Expanded(
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: i < card.washesRemaining ? Club.okDot : Club.line,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ],
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  backgroundColor: Club.line,
                  color: Club.okDot,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'club.remainingOf'.tr(
                      namedArgs: {'left': '${card.washesRemaining}', 'total': '${card.washesTotal}'},
                    ),
                    style: ClubText.bodyBold,
                  ),
                ),
                Text(dateText, style: ClubText.small.copyWith(fontSize: 13)),
              ],
            ),
          ],
        ),
      );
    }

    final (label, bg, fg) = switch (status) {
      WashCardStatus.active => ('club.statusReady'.tr(), Club.okBg, Club.okText),
      WashCardStatus.usedUp => ('club.statusUsed'.tr(), Club.bg, Club.muted),
      WashCardStatus.expired => ('club.statusExpired'.tr(), Club.warnBg, Club.warnText),
      WashCardStatus.cancelled => ('club.statusCancelled'.tr(), Club.dangerBg, Club.danger),
    };
    return ClubCard(
      border: false,
      padding: const EdgeInsets.all(16),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClubLogo(name: card.washName, url: card.washLogoUrl, size: 40, circle: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(card.washName, style: ClubText.bodyBold.copyWith(fontSize: 15)),
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.small),
                  ],
                ),
              ),
              ClubPill(label, background: bg, color: fg),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'club.remainingOf'.tr(namedArgs: {'left': '${card.washesRemaining}', 'total': '${card.washesTotal}'}),
                  style: ClubText.small,
                ),
              ),
              Text(dateText, style: ClubText.small),
            ],
          ),
        ],
      ),
    );
  }
}

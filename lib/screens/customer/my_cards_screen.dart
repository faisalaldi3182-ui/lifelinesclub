import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/wash_card.dart';
import '../../services/wash_card_service.dart';
import '../../widgets/guest_gate.dart';
import '../my_wash/wash_ui.dart';
import 'coupon_sheet.dart';
import 'customer_ui.dart';
import 'wallet_card.dart';
import 'wash_card_screen.dart';

export 'wallet_card.dart' show formatCardDate;

/// "باقاتي": كروت الغسيل زي كروت المحفظة — الشغالة فوق، وتحتها المنتهية.
class MyCardsScreen extends StatefulWidget {
  const MyCardsScreen({super.key, this.service, this.userId});

  /// للاختبارات بس — الافتراضي الخدمة الحقيقية والمستخدم الحالي.
  final WashCardService? service;
  final String? userId;

  @override
  State<MyCardsScreen> createState() => _MyCardsScreenState();
}

class _MyCardsScreenState extends State<MyCardsScreen> {
  late final _service = widget.service ?? WashCardService();
  Stream<List<WashCard>>? _cards;

  @override
  void initState() {
    super.initState();
    final uid = widget.userId ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) _cards = _service.watchMyCards(uid);
  }

  void _open(WashCard card) => Navigator.of(context).push(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/wash_card'),
      builder: (_) => WashCardScreen(cardId: card.id, service: widget.service),
    ),
  );

  /// كود عرض من مسوق ← كارت لايف لاينز جديد، ونفتحه على طول.
  Future<void> _activateCoupon() async {
    final cardId = await showActivateCouponSheet(
      context,
      service: widget.service,
    );
    if (cardId == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/wash_card'),
        builder: (_) => WashCardScreen(cardId: cardId, service: widget.service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    return SafeArea(
      bottom: false,
      child: cards == null
          ? _Empty(
              title: 'cards.guestTitle'.tr(),
              body: 'cards.guestBody'.tr(),
              action: ElevatedButton(
                style: CUi.primary(),
                onPressed: () => ensureSignedIn(
                  context,
                  messageKey: 'guest.buyPackageMessage',
                ),
                child: Text('guest.signInButton'.tr()),
              ),
            )
          : StreamBuilder<List<WashCard>>(
              stream: cards,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _Empty(title: 'cards.loadError'.tr(), body: '');
                }
                final list = snapshot.data;
                if (list == null) {
                  return const Center(
                    child: CircularProgressIndicator(color: WashUi.neon),
                  );
                }
                return _buildList(list);
              },
            ),
    );
  }

  Widget _buildList(List<WashCard> list) {
    final now = DateTime.now();
    final active = list
        .where((c) => c.statusAt(now) == WashCardStatus.active)
        .toList();
    final past = list
        .where((c) => c.statusAt(now) != WashCardStatus.active)
        .toList();
    final washesLeft = active
        .where((c) => !c.isVoucher)
        .fold<int>(0, (a, c) => a + c.washesRemaining);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(CUi.gutter, 14, CUi.gutter, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Expanded(child: Text('cards.title'.tr(), style: CText.page)),
                TextButton.icon(
                  onPressed: _activateCoupon,
                  style: TextButton.styleFrom(foregroundColor: WashUi.neon),
                  icon: const Icon(
                    Icons.confirmation_number_outlined,
                    size: 18,
                  ),
                  label: Text('coupon.haveCode'.tr(), style: CText.link),
                ),
              ],
            ),
          ),
        ),
        if (list.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _Empty(
              title: 'customer.myCardsEmptyTitle'.tr(),
              body: 'customer.myCardsEmptyBody'.tr(),
            ),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 12, CUi.gutter, 4),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  _Summary(
                    icon: Icons.credit_card_rounded,
                    value: '${active.length}',
                    label: 'washWallet.activeCards'.tr(),
                  ),
                  const SizedBox(width: 8),
                  _Summary(
                    icon: Icons.local_car_wash_rounded,
                    value: '$washesLeft',
                    label: 'washWallet.washesLeft'.tr(),
                    highlight: true,
                  ),
                ],
              ),
            ),
          ),
          if (active.isNotEmpty) ...[
            _sectionTitle('washWallet.activeSection'.tr()),
            _cardsList(active),
          ],
          if (past.isNotEmpty) ...[
            _sectionTitle('washWallet.pastSection'.tr()),
            _cardsList(past),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ],
    );
  }

  Widget _sectionTitle(String text) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(CUi.gutter, 20, CUi.gutter, 10),
    sliver: SliverToBoxAdapter(child: Text(text, style: CText.section)),
  );

  Widget _cardsList(List<WashCard> cards) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: CUi.gutter),
    sliver: SliverList.separated(
      itemCount: cards.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) =>
          WalletCard(card: cards[i], onTap: () => _open(cards[i])),
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.icon,
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: CUi.card(),
        child: Row(
          children: [
            Icon(icon, size: 20, color: highlight ? WashUi.neon : WashUi.dim),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      color: highlight ? WashUi.neon : Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CText.micro,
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

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body, this.action});

  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: WashUi.neon.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.credit_card_rounded,
                color: WashUi.neon,
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: CText.section),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                body,
                textAlign: TextAlign.center,
                style: CText.caption.copyWith(height: 1.6),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

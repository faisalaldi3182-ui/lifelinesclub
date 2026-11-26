import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../models/wash_card.dart';
import '../../services/wash_card_service.dart';
import 'wash_ui.dart';

/// "عملائي والحركات" عند صاحب المغسلة: العملاء اللي اشتروا باقاته وفاضل
/// لكل واحد كام غسلة، وكل الغسلات اللي اتسجلت عنده — منها غسلات عروض
/// لايف لاينز اللي اتضاف قيمتها لمحفظته.
class WashCustomersScreen extends StatefulWidget {
  const WashCustomersScreen({super.key, this.washId, this.service});

  /// للاختبارات بس — الافتراضي المستخدم الحالي والخدمة الحقيقية.
  final String? washId;
  final WashCardService? service;

  @override
  State<WashCustomersScreen> createState() => _WashCustomersScreenState();
}

enum _CardsFilter { active, finished, all }

class _WashCustomersScreenState extends State<WashCustomersScreen> {
  late final _service = widget.service ?? WashCardService();
  late final String _washId =
      widget.washId ?? FirebaseAuth.instance.currentUser!.uid;
  late final _cards = _service.watchWashCards(_washId);
  late final _washes = _service.watchWashRedemptions(_washId);
  final _search = TextEditingController();
  _CardsFilter _filter = _CardsFilter.active;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: WashUi.bg,
        appBar: AppBar(
          backgroundColor: WashUi.bg,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            'washCustomers.title'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          bottom: TabBar(
            labelColor: WashUi.neon,
            unselectedLabelColor: WashUi.dim,
            indicatorColor: WashUi.neon,
            tabs: [
              Tab(text: 'washCustomers.tabCustomers'.tr()),
              Tab(text: 'washCustomers.tabActivity'.tr()),
            ],
          ),
        ),
        body: StreamBuilder<List<WashCard>>(
          stream: _cards,
          builder: (context, cardsSnap) => StreamBuilder<List<WashRedemption>>(
            stream: _washes,
            builder: (context, washesSnap) {
              if (cardsSnap.hasError || washesSnap.hasError) {
                return _Message('washCustomers.loadError'.tr());
              }
              final cards = cardsSnap.data;
              final washes = washesSnap.data;
              if (cards == null || washes == null) {
                return const Center(
                  child: CircularProgressIndicator(color: WashUi.neon),
                );
              }
              return Column(
                children: [
                  _Summary(cards: cards, washes: washes),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildCustomers(cards),
                        _buildActivity(cards, washes),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // العملاء والكروت
  // ---------------------------------------------------------------------

  Widget _buildCustomers(List<WashCard> cards) {
    final now = DateTime.now();
    final q = _search.text.trim().toLowerCase();
    final visible = cards.where((c) {
      final active = c.statusAt(now) == WashCardStatus.active;
      final passes = switch (_filter) {
        _CardsFilter.active => active,
        _CardsFilter.finished => !active,
        _CardsFilter.all => true,
      };
      if (!passes) return false;
      return q.isEmpty ||
          c.customerName.toLowerCase().contains(q) ||
          c.customerPhone.contains(q) ||
          c.shortCode.toLowerCase().contains(q.replaceAll('-', '')) ||
          (c.plate ?? '').toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(color: Colors.white),
          decoration: WashUi.input(
            'washCustomers.search'.tr(),
            icon: Icons.search_rounded,
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<_CardsFilter>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: WashUi.card,
            foregroundColor: Colors.white70,
            selectedBackgroundColor: WashUi.neon,
            selectedForegroundColor: Colors.black,
            side: BorderSide.none,
          ),
          segments: [
            for (final f in _CardsFilter.values)
              ButtonSegment(
                value: f,
                label: Text('washCustomers.filter_${f.name}'.tr()),
              ),
          ],
          selected: {_filter},
          onSelectionChanged: (v) => setState(() => _filter = v.first),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          _Message('washCustomers.noCards'.tr())
        else
          for (final c in visible)
            _CardTile(
              card: c,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  settings: const RouteSettings(name: '/wash_subscription'),
                  builder: (_) =>
                      WashSubscriptionScreen(cardId: c.id, service: _service),
                ),
              ),
            ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // الحركات (كل الغسلات)
  // ---------------------------------------------------------------------

  Widget _buildActivity(List<WashCard> cards, List<WashRedemption> washes) {
    if (washes.isEmpty) return _Message('washCustomers.noWashes'.tr());
    final byId = {for (final c in cards) c.id: c};
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: washes.length,
      itemBuilder: (context, i) =>
          _WashTile(wash: washes[i], card: byId[washes[i].cardId]),
    );
  }
}

String _date(DateTime? d, {bool time = false}) {
  if (d == null) return '—';
  String two(int v) => v.toString().padLeft(2, '0');
  final day = '${d.year}/${two(d.month)}/${two(d.day)}';
  return time ? '$day  ${two(d.hour)}:${two(d.minute)}' : day;
}

String _money(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

class _Summary extends StatelessWidget {
  const _Summary({required this.cards, required this.washes});

  final List<WashCard> cards;
  final List<WashRedemption> washes;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final active = cards
        .where((c) => c.statusAt(now) == WashCardStatus.active)
        .toList();
    final monthStart = DateTime(now.year, now.month);
    final thisMonth = washes
        .where((w) => w.at != null && !w.at!.isBefore(monthStart))
        .length;
    final promo = washes.where((w) => w.isCoupon).toList();
    final promoValue = promo.fold<double>(0, (a, w) => a + w.washValue);

    Widget stat(String value, String label, {Color color = Colors.white}) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: WashUi.card,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
                ),
              ],
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              stat(
                '${active.length}',
                'washCustomers.statActive'.tr(),
                color: WashUi.success,
              ),
              const SizedBox(width: 8),
              stat(
                '${active.fold<int>(0, (a, c) => a + c.washesRemaining)}',
                'washCustomers.statLeft'.tr(),
                color: WashUi.neon,
              ),
              const SizedBox(width: 8),
              stat('$thisMonth', 'washCustomers.statMonth'.tr()),
            ],
          ),
          if (promo.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WashUi.neon.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: WashUi.neon.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.all_inclusive_rounded, color: WashUi.neon),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'washCustomers.promoSummary'.tr(
                        namedArgs: {
                          'n': '${promo.length}',
                          'amount': _money(promoValue),
                        },
                      ),
                      style: const TextStyle(color: Colors.white, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// كارت عميل: الاسم والجوال، الباقة، الغسلات الفاضلة، والصلاحية.
class _CardTile extends StatelessWidget {
  const _CardTile({required this.card, this.onTap});

  final WashCard card;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final status = card.statusAt(DateTime.now());
    final active = status == WashCardStatus.active;
    final progress = card.washesTotal == 0
        ? 0.0
        : card.washesRemaining / card.washesTotal;
    final statusLabel = switch (status) {
      WashCardStatus.active => 'cards.statusActive'.tr(),
      WashCardStatus.usedUp => 'cards.statusUsedUp'.tr(),
      WashCardStatus.expired => 'cards.statusExpired'.tr(),
      WashCardStatus.cancelled => 'cards.statusCancelled'.tr(),
    };
    final tile = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: WashUi.neon.withValues(alpha: 0.12),
                child: Text(
                  card.customerName.isEmpty
                      ? '?'
                      : card.customerName.characters.first,
                  style: const TextStyle(
                    color: WashUi.neon,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.customerName.isEmpty ? '—' : card.customerName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (card.customerPhone.isNotEmpty)
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          card.customerPhone,
                          style: const TextStyle(
                            color: WashUi.dim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${card.washesRemaining}',
                      style: TextStyle(
                        color: active ? WashUi.neon : WashUi.dim,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextSpan(
                      text: ' / ${card.washesTotal}',
                      style: const TextStyle(color: WashUi.dim),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: Colors.white10,
              color: active ? WashUi.neon : WashUi.dim,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            [
              card.packageName(languageCode),
              if (card.size != null) card.size!.labelKey.tr(),
              if (card.plate != null && card.plate!.isNotEmpty) card.plate!,
              if (card.branchName != null) card.branchName!,
            ].join(' • '),
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${'washCustomers.bought'.tr(namedArgs: {'date': _date(card.purchasedAt)})}  •  '
                  '${'washCustomers.expires'.tr(namedArgs: {'date': _date(card.expiresAt)})}',
                  style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
                ),
              ),
              if (card.isTest) ...[const _TestChip(), const SizedBox(width: 6)],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (active ? WashUi.success : WashUi.dim).withValues(
                    alpha: 0.15,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: active ? WashUi.success : WashUi.dim,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return tile;
    return GestureDetector(onTap: onTap, child: tile);
  }
}

/// غسلة في سجل الحركات.
class _WashTile extends StatelessWidget {
  const _WashTile({required this.wash, required this.card});

  final WashRedemption wash;

  /// `null` لغسلات عروض لايف لاينز (الكارت مش تبع المغسلة).
  final WashCard? card;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final title = wash.isCoupon
        ? 'washCustomers.promoWash'.tr()
        : (card?.customerName.isNotEmpty ?? false)
        ? card!.customerName
        : 'washCustomers.customer'.tr();
    final subtitle = [
      if (wash.isCoupon && wash.couponCode != null) wash.couponCode!,
      if (!wash.isCoupon && card != null) card!.packageName(languageCode),
      if (wash.branchName.isNotEmpty) wash.branchName,
    ].join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (wash.isCoupon ? WashUi.neon : WashUi.success).withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              wash.isCoupon
                  ? Icons.all_inclusive_rounded
                  : Icons.local_car_wash_rounded,
              color: wash.isCoupon ? WashUi.neon : WashUi.success,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: WashUi.dim, fontSize: 12),
                  ),
                Text(
                  _date(wash.at, time: true),
                  style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (wash.isCoupon)
                Text(
                  '+${_money(wash.washValue)} ${'carWash.currency'.tr()}',
                  style: const TextStyle(
                    color: WashUi.neon,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                Text(
                  'cards.leftAfter'.tr(
                    namedArgs: {'n': '${wash.remainingAfter}'},
                  ),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              if (wash.isTest || wash.simulated) ...[
                const SizedBox(height: 4),
                const _TestChip(),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// كارت أو غسلة من البوابة التجريبية (مش فلوس حقيقية).
class _TestChip extends StatelessWidget {
  const _TestChip();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: WashUi.warning.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      'washCustomers.test'.tr(),
      style: const TextStyle(
        color: WashUi.warning,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: WashUi.dim, height: 1.6),
      ),
    ),
  );
}

/// تفاصيل اشتراك عميل واحد عند المغسلة — بتفتح من إشعار "بيع باقة جديدة"
/// أو "اتسجّلت غسلة"، أو بالضغط على كارت العميل في "عملائي والحركات".
class WashSubscriptionScreen extends StatefulWidget {
  const WashSubscriptionScreen({super.key, required this.cardId, this.service});

  final String cardId;

  /// للاختبارات بس — الافتراضي الخدمة الحقيقية.
  final WashCardService? service;

  @override
  State<WashSubscriptionScreen> createState() => _WashSubscriptionScreenState();
}

class _WashSubscriptionScreenState extends State<WashSubscriptionScreen> {
  late final _service = widget.service ?? WashCardService();
  late final _card = _service.watchCard(widget.cardId);
  late final _washes = _service.watchRedemptions(widget.cardId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: AppBar(
        backgroundColor: WashUi.bg,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'washSubscription.title'.tr(),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: StreamBuilder<WashCard?>(
        stream: _card,
        builder: (context, snap) {
          // كارت اتمسح أو مش تبع المغسلة دي (القواعد بترفض القراية)
          if (snap.hasError ||
              (snap.connectionState == ConnectionState.active &&
                  snap.data == null)) {
            return _Message('washSubscription.unavailable'.tr());
          }
          final card = snap.data;
          if (card == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _CardTile(card: card),
              _SubscriptionDetails(card: card),
              const SizedBox(height: 16),
              Text(
                'washSubscription.history'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<WashRedemption>>(
                stream: _washes,
                builder: (context, washesSnap) {
                  final washes = washesSnap.data;
                  if (washesSnap.hasError) {
                    return _Message('washCustomers.loadError'.tr());
                  }
                  if (washes == null) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: CircularProgressIndicator(color: WashUi.neon),
                      ),
                    );
                  }
                  if (washes.isEmpty) {
                    return _Message('washSubscription.noWashes'.tr());
                  }
                  return Column(
                    children: [
                      for (final w in washes) _WashTile(wash: w, card: card),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// بيانات الاشتراك نفسه: الكود، السعر، والتواريخ.
class _SubscriptionDetails extends StatelessWidget {
  const _SubscriptionDetails({required this.card});

  final WashCard card;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {bool ltr = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: WashUi.dim, fontSize: 13),
            ),
          ),
          Directionality(
            textDirection: ltr ? TextDirection.ltr : Directionality.of(context),
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );

    final used = card.washesTotal - card.washesRemaining;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          row('washSubscription.code'.tr(), card.displayCode, ltr: true),
          if (card.price > 0)
            row(
              'washSubscription.paid'.tr(),
              '${_money(card.price)} ${'carWash.currency'.tr()}',
            ),
          row(
            'washSubscription.source'.tr(),
            'washSubscription.source_${card.source}'.tr(),
          ),
          row(
            'washSubscription.used'.tr(),
            '$used / ${card.washesTotal}',
            ltr: true,
          ),
          row(
            'washSubscription.purchased'.tr(),
            _date(card.purchasedAt, time: true),
            ltr: true,
          ),
          row(
            'washSubscription.expires'.tr(),
            _date(card.expiresAt),
            ltr: true,
          ),
        ],
      ),
    );
  }
}

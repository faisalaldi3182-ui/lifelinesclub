import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_client.dart' show apiDate;
import '../core/contact_info.dart';
import '../screens/customer/my_invoices_screen.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'club_card.dart';
import 'club_cart.dart';
import 'club_data.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// طلباتي: المنتجات اللي العميل اشتراها — المركز بيتواصل معاه للاستلام أو
/// التوصيل (اتبعت ← تواصل ← اتسلّم).
class ClubOrders extends StatefulWidget {
  const ClubOrders({super.key, this.service = const ProductOrderService()});

  final ProductOrderService service;

  @override
  State<ClubOrders> createState() => _ClubOrdersState();
}

class _ClubOrdersState extends State<ClubOrders> {
  int _tab = 0;
  Stream<List<ProductOrder>>? _orders;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_orders == null && !ClubScope.read(context).isGuest) _orders = widget.service.watchMine();
  }

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    return StreamBuilder<List<ProductOrder>>(
      stream: _orders,
      builder: (context, snap) {
        final orders = snap.data ?? const <ProductOrder>[];
        final open = [
          for (final o in orders)
            if (o.step < 2) o,
        ];
        final done = [
          for (final o in orders)
            if (o.step == 2) o,
        ];
        final list = _tab == 0 ? open : done;
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: ClubCurvedHeader(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('club.ordersTitle'.tr(), style: ClubText.h1.copyWith(color: Colors.white)),
                    if (!data.isGuest) ...[
                      const SizedBox(height: 16),
                      ClubSegmented(
                        labels: [
                          'club.openN'.tr(namedArgs: {'n': '${open.length}'}),
                          'club.doneN'.tr(namedArgs: {'n': '${done.length}'}),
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
                  icon: Icons.shopping_bag_outlined,
                  title: 'club.guestOrdersTitle'.tr(),
                  action: 'club.signIn'.tr(),
                  onAction: () => ensureSignedIn(context),
                ),
              )
            else if (!snap.hasData && !snap.hasError)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator())),
              )
            else if (list.isEmpty)
              SliverToBoxAdapter(
                child: ClubEmpty(
                  icon: Icons.shopping_bag_outlined,
                  title: _tab == 0 ? 'club.noOpenOrders'.tr() : 'club.noDoneOrders'.tr(),
                  body: _tab == 0 ? 'club.noOpenOrdersBody'.tr() : null,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Club.gutter, 18, Club.gutter, 12),
                sliver: SliverList.list(
                  children: [
                    for (final o in list) ...[
                      _OrderTile(order: o),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 4, 32, 24),
                child: Text(
                  'club.ordersNote'.tr(),
                  textAlign: TextAlign.center,
                  style: ClubText.small.copyWith(height: 1.7),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

(String, Color, Color) _statusLook(ProductOrder o) => switch (o.step) {
  2 when o.cancelled => ('club.orderCancelled'.tr(), Club.dangerBg, Club.danger),
  2 => ('club.orderCompleted'.tr(), Club.okBg, Club.okText),
  1 => ('club.orderContacted'.tr(), Club.surfaceAlt, Club.text),
  _ => ('club.orderWaiting'.tr(), Club.warnBg, Club.warnText),
};

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final ProductOrder order;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final (label, bg, fg) = _statusLook(order);
    return ClubCard(
      radius: 22,
      padding: const EdgeInsets.all(16),
      onTap: () => clubPush(context, '/club/order', ClubOrderScreen(order: order)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    '#${order.id.length > 8 ? order.id.substring(0, 8) : order.id}',
                    if (order.paidAt != null) DateFormat.MMMd(lang).format(order.paidAt!),
                  ].join(' • '),
                  style: ClubText.small,
                ),
              ),
              ClubPill(label, background: bg, color: fg),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ClubThumb(tone: categoryTone(order.category), imageUrl: order.imageUrl, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.quantity > 1 ? '${order.name} × ${order.quantity}' : order.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.bodyBold,
                    ),
                    Text(order.washName, style: ClubText.small),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ClubPrice(formatPrice(order.amount), style: ClubText.bodyBold),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: order.cancelled ? Club.danger : (i <= order.step ? Club.okDot : Club.line),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// حالة الطلب
// ---------------------------------------------------------------------------

class ClubOrderScreen extends StatelessWidget {
  const ClubOrderScreen({super.key, required this.order});

  final ProductOrder order;

  String _whatsAppNumber(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('05')) return '966${digits.substring(1)}';
    if (digits.startsWith('5') && digits.length == 9) return '966$digits';
    return digits;
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    String? time(DateTime? d) => d == null ? null : DateFormat.MMMd(lang).add_jm().format(d);
    final how = switch (order.method) {
      'delivery' => 'club.byDelivery'.tr(),
      'pickup' => 'club.byPickup'.tr(),
      _ => null,
    };
    final steps = [
      ('club.stepSent'.tr(), time(order.paidAt) ?? '', order.step >= 0),
      if (order.cancelled)
        ('club.orderCancelled'.tr(), time(apiDate(order.raw['refunded_at'])) ?? '', true)
      else ...[
      (
        'club.stepContacted'.tr(),
        order.step >= 1 ? [?time(order.contactedAt), ?how].join(' • ') : 'club.stepContactedHint'.tr(),
        order.step >= 1,
      ),
      (
        'club.stepCompleted'.tr(),
        order.step >= 2 ? time(order.completedAt) ?? '' : 'club.stepCompletedHint'.tr(),
        order.step >= 2,
      ),
      ],
    ];
    final phone = order.washPhone;
    final title = switch (order.step) {
      2 when order.cancelled => 'club.orderCancelled'.tr(),
      2 => 'club.orderCompletedTitle'.tr(),
      1 => 'club.orderContactedTitle'.tr(),
      _ => 'club.orderWaitingTitle'.tr(),
    };
    final subtitle = switch (order.step) {
      2 when order.cancelled => 'club.orderCancelledBody'.tr(),
      2 => 'club.orderCompletedBody'.tr(),
      1 => 'club.orderContactedBody'.tr(namedArgs: {'center': order.washName}),
      _ => 'club.orderWaitingBody'.tr(namedArgs: {'center': order.washName}),
    };

    return ClubInkScaffold(
      top: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const ClubBackButton(),
                Expanded(
                  child: Text(
                    'club.orderNo'.tr(namedArgs: {'no': order.id.length > 8 ? order.id.substring(0, 8) : order.id}),
                    textAlign: TextAlign.center,
                    style: ClubText.body.copyWith(color: Colors.white),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ClubText.h1.copyWith(color: Colors.white, fontSize: 22)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: ClubText.small.copyWith(color: Club.onInkDim, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          for (final (i, (label, sub, done)) in steps.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? Club.okDot : Colors.transparent,
                        border: done ? null : Border.all(color: Club.line, width: 2),
                      ),
                      child: done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                    ),
                    if (i < steps.length - 1)
                      Container(width: 2, height: 36, color: i < order.step ? Club.okDot : Club.line),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: ClubText.bodyBold.copyWith(color: done ? Club.text : Club.faint)),
                        if (sub.isNotEmpty) Text(sub, style: ClubText.small),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Club.surfaceAlt, borderRadius: BorderRadius.circular(14)),
              child: Text(order.note, style: ClubText.small.copyWith(fontSize: 13)),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Club.bg, borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                Row(
                  children: [
                    ClubLogo(name: order.washName, url: order.washLogoUrl, size: 40, circle: true, tone: categoryTone(order.category)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(order.washName, style: ClubText.bodyBold)),
                  ],
                ),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: () => launchUrl(
                              Uri.parse('https://wa.me/${_whatsAppNumber(phone)}?text=${Uri.encodeComponent('club.whatsappAboutOrder'.tr(namedArgs: {'item': order.name}))}'),
                              mode: LaunchMode.externalApplication,
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: Club.whatsapp,
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.chat_rounded, size: 18),
                            label: Text('club.whatsapp'.tr()),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClubOutlineButton(
                          height: 44,
                          icon: Icons.call_outlined,
                          label: 'club.call'.tr(),
                          onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.quantity > 1 ? '${order.name} × ${order.quantity}' : order.name,
                  style: ClubText.body.copyWith(fontSize: 13),
                ),
              ),
              ClubPrice(formatPrice(order.amount), style: ClubText.bodyBold),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (order.cardId.isNotEmpty && order.step < 2)
                TextButton.icon(
                  onPressed: () => clubPush(context, '/club/card', ClubCardScreen(cardId: order.cardId)),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  label: Text('club.pickupCode'.tr()),
                  style: TextButton.styleFrom(foregroundColor: Club.strong),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => clubPush(context, '/club/invoices', const MyInvoicesScreen()),
                style: TextButton.styleFrom(foregroundColor: Club.strong),
                child: Text('club.invoice'.tr()),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => launchUrl(
                LifelinesWhatsapp.support.uri(
                  message: 'club.supportAboutOrder'.tr(namedArgs: {'no': order.id}),
                ),
                mode: LaunchMode.externalApplication,
              ),
              style: TextButton.styleFrom(foregroundColor: Club.muted),
              child: Text('club.orderProblem'.tr()),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_client.dart' show apiDate;
import '../core/contact_info.dart';
import '../screens/customer/my_invoices_screen.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'club_add.dart';
import 'club_booking.dart';
import 'club_card.dart';
import 'club_cart.dart';
import 'club_data.dart';
import 'club_fly.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// طلباتي: المواعيد والمنتجات في مكان واحد (الجارية أول، وبعدها السابقة).
/// المنتجات: المركز بيتواصل مع العميل للاستلام أو التوصيل.
class ClubOrders extends StatefulWidget {
  const ClubOrders({
    super.key,
    this.service = const ProductOrderService(),
    this.appointments = const AppointmentService(),
  });

  final ProductOrderService service;
  final AppointmentService appointments;

  @override
  State<ClubOrders> createState() => _ClubOrdersState();
}

class _ClubOrdersState extends State<ClubOrders> {
  /// 0 الكل، 1 مواعيد، 2 منتجات.
  int _tab = 0;
  Stream<List<ProductOrder>>? _orders;
  Stream<List<ClubAppointment>>? _appts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_orders == null && !ClubScope.read(context).isGuest) _subscribe();
  }

  void _subscribe() {
    _orders = widget.service.watchMine();
    _appts = widget.appointments.watchMine();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ProductOrder>>(
    stream: _orders,
    builder: (context, orders) => StreamBuilder<List<ClubAppointment>>(
      stream: _appts,
      builder: (context, appts) => _page(context, orders, appts),
    ),
  );

  Widget _page(
    BuildContext context,
    AsyncSnapshot<List<ProductOrder>> orderSnap,
    AsyncSnapshot<List<ClubAppointment>> apptSnap,
  ) {
    final data = ClubScope.of(context);
    final now = DateTime.now();
    final orders = _tab == 1 ? const <ProductOrder>[] : orderSnap.data ?? const <ProductOrder>[];
    final appts = _tab == 2 ? const <ClubAppointment>[] : apptSnap.data ?? const <ClubAppointment>[];
    final upcoming = [
      for (final a in appts)
        if (a.isUpcoming(now)) a,
    ]..sort((a, b) => a.startsAt!.compareTo(b.startsAt!));
    final current = <Widget>[
      for (final a in upcoming) ClubAppointmentCard(appointment: a, service: widget.appointments),
      for (final o in orders)
        if (o.step < 2) _OrderTile(order: o),
    ];
    final past = <(DateTime, Widget)>[
      for (final a in appts)
        if (!a.isUpcoming(now))
          (a.startsAt ?? DateTime(2000), ClubAppointmentCard(appointment: a, service: widget.appointments)),
      for (final o in orders)
        if (o.step == 2) (o.completedAt ?? o.paidAt ?? DateTime(2000), _OrderTile(order: o)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final snaps = [if (_tab != 1) orderSnap, if (_tab != 2) apptSnap];
    final waiting = snaps.any((s) => !s.hasData && !s.hasError);
    final failed = snaps.any((s) => s.hasError && !s.hasData);
    final empty = current.isEmpty && past.isEmpty;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: ClubCurvedHeader(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('club.navOrders'.tr(), style: ClubText.h1.copyWith(color: Colors.white)),
                if (!data.isGuest) ...[
                  const SizedBox(height: 16),
                  ClubSegmented(
                    labels: ['club.all'.tr(), 'club.apptsTab'.tr(), 'club.products'.tr()],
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
        else if (empty && waiting)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(60),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (empty && failed)
          SliverToBoxAdapter(
            child: ClubEmpty(
              icon: Icons.wifi_off_rounded,
              title: 'club.ordersFailed'.tr(),
              action: 'club.retry'.tr(),
              onAction: () => setState(_subscribe),
            ),
          )
        else if (empty)
          SliverToBoxAdapter(
            child: ClubEmpty(
              icon: _tab == 1 ? Icons.event_outlined : Icons.shopping_bag_outlined,
              title: _tab == 1 ? 'club.noAppointments'.tr() : 'club.noOrdersYet'.tr(),
              body: switch (_tab) {
                1 => 'club.noAppointmentsBody'.tr(),
                2 => 'club.noOpenOrdersBody'.tr(),
                _ => 'club.noOrdersYetBody'.tr(),
              },
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Club.gutter, 16, Club.gutter, 24),
            sliver: SliverList.list(
              children: [
                // مصدر واحد تعطّل: نعرض الموجود وننبّه
                if (failed) ...[
                  Text('club.ordersPartial'.tr(), style: ClubText.small.copyWith(color: Club.warnText)),
                  const SizedBox(height: 10),
                ],
                if (current.isNotEmpty) ...[
                  Text('club.ordersNow'.tr(), style: ClubText.section),
                  const SizedBox(height: 10),
                  for (final w in current) ...[w, const SizedBox(height: 12)],
                ],
                if (past.isNotEmpty) ...[
                  if (current.isNotEmpty) const SizedBox(height: 6),
                  Text('club.ordersPast'.tr(), style: ClubText.section),
                  const SizedBox(height: 10),
                  for (final (_, w) in past) ...[w, const SizedBox(height: 12)],
                ],
              ],
            ),
          ),
      ],
    );
  }
}

(String, Color, Color) _statusLook(ProductOrder o) => switch (o.step) {
  2 when o.cancelled => ('club.orderCancelled'.tr(), Club.dangerBg, Club.danger),
  2 => ('club.orderCompleted'.tr(), Club.okBg, Club.okText),
  1 => ('club.orderContacted'.tr(), Club.surfaceAlt, Club.text),
  _ => ('club.orderWaiting'.tr(), Club.warnBg, Club.warnText),
};

class _OrderTile extends StatefulWidget {
  const _OrderTile({required this.order});

  final ProductOrder order;

  @override
  State<_OrderTile> createState() => _OrderTileState();
}

class _OrderTileState extends State<_OrderTile> {
  final _again = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final order = widget.order;
    final (label, bg, fg) = _statusLook(order);
    // العنصر لو لسه يُباع: صورته، و"اطلب مرة ثانية"
    final listing = ClubScope.of(context).allListings
        .where((l) => l.wash.wash.id == order.washId && l.package.nameAr == order.name && !l.package.isPackage)
        .firstOrNull;
    final canRepeat = order.step == 2 && listing != null && listing.wash.wash.isOpen && !listing.package.soldOut;
    return ClubCard(
      border: false,
      onTap: () => clubPush(context, '/club/order', ClubOrderScreen(order: order)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClubMiniPhoto(listing: listing, category: order.category, imageUrl: order.imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.quantity > 1 ? '${order.name} × ${order.quantity}' : order.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.bodyBold.copyWith(fontSize: 15),
                    ),
                    Text(
                      [
                        if (order.paidAt != null) DateFormat.MMMd(lang).format(order.paidAt!),
                        order.washName,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.small.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    ClubPill(label, background: bg, color: fg),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ClubPrice(formatPrice(order.amount), style: ClubText.bodyBold),
            ],
          ),
          if (order.step < 2) ...[
            const SizedBox(height: 14),
            ClubSteps(
              icons: const [Icons.check_rounded, Icons.call_rounded, Icons.inventory_2_rounded],
              labels: ['club.orderStepPaid'.tr(), 'club.orderStepContact'.tr(), 'club.orderStepDone'.tr()],
              done: order.step,
            ),
            if (order.cardId.isNotEmpty) ...[
              const SizedBox(height: 14),
              ClubSmallButton(
                label: 'club.pickupCode'.tr(),
                icon: Icons.qr_code_2_rounded,
                onPressed: () => clubPush(context, '/club/card', ClubCardScreen(cardId: order.cardId)),
              ),
            ],
          ] else if (canRepeat) ...[
            const SizedBox(height: 12),
            ClubOutlineButton(
              key: _again,
              height: 46,
              label: 'club.buyAgain'.tr(),
              icon: Icons.refresh_rounded,
              onPressed: () => clubCanQuickAdd(listing, ClubScope.read(context).primarySize)
                  ? clubAddToCart(context, listing, from: clubRectOf(_again))
                  : clubOpenListing(context, listing),
            ),
          ],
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
                    ClubLogo(
                      name: order.washName,
                      url: order.washLogoUrl,
                      size: 40,
                      circle: true,
                      tone: categoryTone(order.category),
                    ),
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
                              Uri.parse(
                                'https://wa.me/${_whatsAppNumber(phone)}?text=${Uri.encodeComponent('club.whatsappAboutOrder'.tr(namedArgs: {'item': order.name}))}',
                              ),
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
                LifelinesWhatsapp.support.uri(message: 'club.supportAboutOrder'.tr(namedArgs: {'no': order.id})),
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

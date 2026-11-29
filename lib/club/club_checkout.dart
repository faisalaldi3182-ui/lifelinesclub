import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_client.dart';
import '../models/car_wash_models.dart';
import '../screens/customer/my_invoices_screen.dart';
import '../services/wash_discovery_service.dart';
import 'club_card.dart';
import 'club_cart.dart';
import 'club_data.dart';
import 'club_fly.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// طرق الدفع — المفتاح بيتبعت للسيرفر وصفحة الدفع بتفتح عليه.
const _methods = <(String, IconData)>[
  ('card', Icons.credit_card_rounded),
  ('apple_pay', Icons.apple),
  ('tabby', Icons.splitscreen_rounded),
  ('tamara', Icons.calendar_view_month_rounded),
];

/// السلة والدفع: العناصر مجمّعة بالمركز، طريقة الدفع، والإجمالي.
class ClubCartScreen extends StatefulWidget {
  const ClubCartScreen({super.key, this.service = const CartCheckoutService()});

  final CartCheckoutService service;

  @override
  State<ClubCartScreen> createState() => _ClubCartScreenState();
}

class _ClubCartScreenState extends State<ClubCartScreen> {
  String _method = 'card';
  bool _busy = false;
  String? _error;
  int? _errorIndex;
  CartSession? _session;
  StreamSubscription<CartStatus>? _sub;

  @override
  void initState() {
    super.initState();
    ClubCart.load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _pay() async {
    final items = ClubCart.items.value;
    if (items.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _errorIndex = null;
    });
    try {
      final session = await widget.service.checkout(items, method: _method);
      _session = session;
      await _sub?.cancel();
      _sub = widget.service.watch(session.groupId).listen((s) {
        if (!mounted) return;
        if (s.status == 'paid') {
          _sub?.cancel();
          HapticFeedback.mediumImpact();
          final paidItems = ClubCart.items.value;
          ClubCart.clear();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              settings: const RouteSettings(name: '/club/paid'),
              builder: (ctx) => Theme(
                data: Club.theme(Theme.of(ctx)),
                child: ClubPaidScreen(status: s, items: paidItems, amount: session.amount),
              ),
            ),
          );
        } else if (s.status == 'cancelled' || s.status == 'failed') {
          _sub?.cancel();
          setState(() {
            _session = null;
            _error = 'club.payNotCompleted'.tr();
          });
        }
      });
      setState(() => _busy = false);
      await _openPayment();
    } on ApiException catch (e) {
      if (!mounted) return;
      final details = e.details;
      setState(() {
        _busy = false;
        _error = e.message.isEmpty ? 'club.payError'.tr() : e.message;
        _errorIndex = details is Map && details['index'] is num ? (details['index'] as num).toInt() : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'club.payError'.tr();
      });
    }
  }

  Future<void> _openPayment() async {
    final session = _session;
    if (session == null) return;
    final opened = await launchUrl(session.checkoutUrl, mode: LaunchMode.inAppBrowserView);
    if (!opened && mounted) setState(() => _error = 'club.payOpenFailed'.tr());
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    return ValueListenableBuilder<List<CartItem>>(
      valueListenable: ClubCart.items,
      builder: (context, items, _) {
        final installment = ClubCart.installmentAllowed;
        if (!installment && (_method == 'tabby' || _method == 'tamara')) _method = 'card';
        final total = ClubCart.total(_method);
        // تجميع بالمركز مع الحفاظ على ترتيب الإضافة
        final groups = <String, List<(int, CartItem)>>{};
        for (final (i, item) in items.indexed) {
          groups.putIfAbsent(item.washId, () => []).add((i, item));
        }
        final waiting = _session != null;

        return ClubInkScaffold(
          sheetPadding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
          top: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
            child: Row(
              children: [
                const ClubBackButton(),
                Expanded(
                  child: Text(
                    'club.cartTitle'.tr(),
                    textAlign: TextAlign.center,
                    style: ClubText.title.copyWith(color: Colors.white),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
          ),
          body: items.isEmpty
              ? ClubEmpty(
                  icon: Icons.shopping_bag_outlined,
                  title: 'club.cartEmpty'.tr(),
                  body: 'club.cartEmptyBody'.tr(),
                  action: 'club.browse'.tr(),
                  onAction: () => Navigator.of(context).maybePop(),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Club.okBg, borderRadius: BorderRadius.circular(16)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, color: Club.okText, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'club.cartNote'.tr(),
                              style: ClubText.small.copyWith(color: Club.okText, height: 1.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final entry in groups.entries) ...[
                      _CenterGroup(
                        items: entry.value,
                        lang: lang,
                        method: _method,
                        errorIndex: _errorIndex,
                        locked: waiting,
                      ),
                      const SizedBox(height: 14),
                    ],
                    Text('club.payMethod'.tr(), style: ClubText.bodyBold),
                    const SizedBox(height: 8),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 3,
                      children: [
                        for (final (key, icon) in _methods)
                          _MethodTile(
                            label: 'club.method.$key'.tr(),
                            hint: key == 'tabby' || key == 'tamara' ? 'club.method.${key}Hint'.tr() : null,
                            icon: icon,
                            selected: _method == key,
                            enabled: !waiting && (installment || (key != 'tabby' && key != 'tamara')),
                            onTap: () => setState(() => _method = key),
                          ),
                      ],
                    ),
                    if (!installment && items.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('club.installmentUnavailable'.tr(), style: ClubText.small),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Club.dangerBg, borderRadius: BorderRadius.circular(14)),
                        child: Text(_error!, style: ClubText.small.copyWith(color: Club.danger, fontSize: 13)),
                      ),
                    ],
                  ],
                ),
          bottom: items.isEmpty
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('club.totalWithVat'.tr(), style: ClubText.small.copyWith(fontSize: 13))),
                        ClubPrice(formatPrice(total), style: ClubText.title),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (waiting) ...[
                      Row(
                        children: [
                          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          Expanded(child: Text('club.waitingPayment'.tr(), style: ClubText.small.copyWith(fontSize: 13))),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClubPrimaryButton(label: 'club.reopenPayment'.tr(), onPressed: _openPayment),
                    ] else
                      ClubPrimaryButton(
                        label: 'club.payAmount'.tr(namedArgs: {'amount': formatPrice(total)}),
                        loading: _busy,
                        onPressed: _pay,
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _CenterGroup extends StatelessWidget {
  const _CenterGroup({
    required this.items,
    required this.lang,
    required this.method,
    required this.errorIndex,
    required this.locked,
  });

  final List<(int, CartItem)> items;
  final String lang;
  final String method;
  final int? errorIndex;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final first = items.first.$2;
    final hasProducts = items.any((e) => !e.$2.isPackage);
    final hasPackages = items.any((e) => e.$2.isPackage);
    final sub = [
      if (hasPackages) 'club.groupPackages'.tr(),
      if (hasProducts) 'club.groupProducts'.tr(),
    ].join(' • ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ClubLogo(name: first.washName, url: first.washLogoUrl, size: 34, circle: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(first.washName, style: ClubText.bodyBold.copyWith(fontSize: 15)),
                  Text(sub, style: ClubText.small),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final (index, item) in items) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Club.bg,
              borderRadius: BorderRadius.circular(18),
              border: index == errorIndex ? Border.all(color: Club.danger, width: 1.5) : null,
            ),
            child: Row(
              children: [
                ClubThumb(tone: categoryTone(item.category), imageUrl: item.imageUrl, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name(lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: ClubText.bodyBold),
                      const SizedBox(height: 4),
                      if (item.isPackage)
                        Text(item.size.labelKey.tr(), style: ClubText.small)
                      else
                        _MiniStepper(
                          value: item.quantity,
                          max: item.maxQuantity,
                          enabled: !locked,
                          onChanged: (q) => ClubCart.setQuantity(item.key, q),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ClubPrice(formatPrice(item.priceFor(method)), style: ClubText.bodyBold),
                    if (!locked)
                      IconButton(
                        tooltip: 'club.remove'.tr(),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.delete_outline_rounded, color: Club.muted, size: 20),
                        onPressed: () => ClubCart.remove(item.key),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _MiniStepper extends StatelessWidget {
  const _MiniStepper({required this.value, required this.max, required this.enabled, required this.onChanged});

  final int value;
  final int max;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _round(Icons.remove_rounded, enabled && value > 1 ? () => onChanged(value - 1) : null, 'club.less'.tr()),
      SizedBox(width: 30, child: Text('$value', textAlign: TextAlign.center, style: ClubText.bodyBold)),
      _round(Icons.add_rounded, enabled && value < max ? () => onChanged(value + 1) : null, 'club.more'.tr()),
    ],
  );

  Widget _round(IconData icon, VoidCallback? onTap, String label) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 18,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: onTap == null ? Club.line : Club.text, width: 1.5),
        ),
        child: Icon(icon, size: 14, color: onTap == null ? Club.faint : Club.text),
      ),
    ),
  );
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.hint,
  });

  final String label;
  final String? hint;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : 0.4,
    child: Material(
      color: selected ? Club.okBg : Club.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? Club.strong : Club.line, width: selected ? 2 : 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: Club.text),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.bodyBold.copyWith(fontSize: 13)),
                    if (hint != null)
                      Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.small.copyWith(fontSize: 10)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// تم الدفع
// ---------------------------------------------------------------------------

class ClubPaidScreen extends StatelessWidget {
  const ClubPaidScreen({super.key, required this.status, required this.items, required this.amount});

  final CartStatus status;
  final List<CartItem> items;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final packages = [
      for (final o in status.orders)
        if ('${o['item_kind']}' == 'package') o,
    ];
    final products = [
      for (final o in status.orders)
        if ('${o['item_kind']}' != 'package') o,
    ];
    final firstPackageCard = packages.map((o) => '${o['card_id'] ?? ''}').where((id) => id.isNotEmpty).firstOrNull;
    final centers = products.map((o) => '${o['wash_name']}').toSet().join('، ');

    void goHome() => Navigator.of(context).popUntil((r) => r.isFirst);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goHome();
      },
      child: ClubInkScaffold(
        top: Padding(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
          child: Column(
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Club.lime,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Club.lime.withValues(alpha: 0.18), spreadRadius: 16)],
                ),
                child: const Icon(Icons.check_rounded, color: Club.ink, size: 54),
              ),
              const SizedBox(height: 26),
              Text('club.paidTitle'.tr(), style: ClubText.h1.copyWith(color: Colors.white)),
              const SizedBox(height: 4),
              Text(
                'club.paidAmount'.tr(namedArgs: {'amount': formatPrice(amount)}),
                style: ClubText.small.copyWith(color: Club.onInkDim, fontSize: 13),
              ),
            ],
          ),
        ),
        body: ListView(
          children: [
            if (packages.isNotEmpty)
              _PaidNote(
                icon: Icons.qr_code_2_rounded,
                bg: Club.okBg,
                fg: Club.okText,
                title: 'club.paidPackagesTitle'.tr(),
                body: 'club.paidPackagesBody'.tr(),
              ),
            if (products.isNotEmpty) ...[
              const SizedBox(height: 10),
              _PaidNote(
                icon: Icons.call_outlined,
                bg: Club.warnBg,
                fg: Club.warnText,
                title: 'club.paidProductsTitle'.tr(),
                body: 'club.paidProductsBody'.tr(namedArgs: {'centers': centers}),
              ),
            ],
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: () => clubPush(context, '/club/invoices', const MyInvoicesScreen()),
                child: Text('club.invoiceReady'.tr(), style: ClubText.small.copyWith(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (firstPackageCard != null)
              ClubPrimaryButton(
                label: 'club.showPackageCode'.tr(),
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/club/card'),
                    builder: (ctx) => Theme(data: Club.theme(Theme.of(ctx)), child: ClubCardScreen(cardId: firstPackageCard)),
                  ),
                ),
              )
            else
              ClubPrimaryButton(label: 'club.backHome'.tr(), onPressed: goHome),
            if (firstPackageCard != null) ...[
              const SizedBox(height: 8),
              ClubOutlineButton(label: 'club.backHome'.tr(), onPressed: goHome),
            ],
          ],
        ),
      ),
    );
  }
}

class _PaidNote extends StatelessWidget {
  const _PaidNote({required this.icon, required this.bg, required this.fg, required this.title, required this.body});

  final IconData icon;
  final Color bg;
  final Color fg;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => ClubCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, color: fg, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ClubText.bodyBold),
              const SizedBox(height: 3),
              Text(body, style: ClubText.small.copyWith(height: 1.6)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// زرار السلة (بعدد العناصر) للرؤوس — وهو هدف أنيميشن "طار للسلة".
class ClubCartButton extends StatefulWidget {
  const ClubCartButton({super.key});

  @override
  State<ClubCartButton> createState() => _ClubCartButtonState();
}

class _ClubCartButtonState extends State<ClubCartButton> {
  final _key = GlobalKey();

  @override
  void initState() {
    super.initState();
    ClubCartTarget.register(_key);
  }

  @override
  void dispose() {
    ClubCartTarget.unregister(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<CartItem>>(
    valueListenable: ClubCart.items,
    builder: (context, items, _) => ClubCartBounce(
      child: ClubCircleButton(
        key: _key,
        icon: Icons.shopping_bag_outlined,
        tooltip: 'club.cartTitle'.tr(),
        badge: ClubCart.count,
        onTap: () => clubPush(context, '/club/cart', const ClubCartScreen()),
      ),
    ),
  );
}

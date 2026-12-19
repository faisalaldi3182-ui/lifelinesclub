import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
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
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// طرق الدفع — المفتاح بيتبعت للسيرفر وصفحة الدفع بتفتح عليه.
const _methods = <(String, IconData)>[
  ('card', Icons.credit_card_rounded),
  ('apple_pay', Icons.apple),
  ('tabby', Icons.splitscreen_rounded),
  ('tamara', Icons.calendar_view_month_rounded),
];

/// Apple Pay يشتغل على أجهزة أبل بس.
bool get _applePay => defaultTargetPlatform == TargetPlatform.iOS;

bool _isInstallment(String method) => method == 'tabby' || method == 'tamara';

/// مسار الدفع المشترك (السلة و"اشترِ الآن"): يفتح صفحة الدفع، يتابع الحالة،
/// وبعدها شاشة "تم الدفع".
mixin _PayFlow<T extends StatefulWidget> on State<T> {
  String _method = 'card';
  bool _busy = false;
  String? _error;
  int? _errorIndex;
  CartSession? _session;
  StreamSubscription<CartStatus>? _sub;

  CartCheckoutService get service;

  /// العناصر اللي بتندفع الحين.
  List<CartItem> get payItems;

  /// بعد نجاح الدفع (السلة تفضى).
  void onPaid() {}

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _pay() async {
    final items = payItems;
    if (items.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _errorIndex = null;
    });
    try {
      final session = await service.checkout(items, method: _method);
      if (!mounted) return;
      _session = session;
      await _sub?.cancel();
      _sub = service.watch(session.groupId).listen((s) {
        if (!mounted) return;
        if (s.status == 'paid') {
          _sub?.cancel();
          HapticFeedback.mediumImpact();
          onPaid();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              settings: const RouteSettings(name: '/club/paid'),
              builder: (ctx) => Theme(
                data: Club.theme(Theme.of(ctx)),
                child: ClubPaidScreen(status: s, items: items, amount: session.amount),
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
}

/// السلة والدفع: العناصر مجمّعة بالمركز، طريقة الدفع، والإجمالي.
class ClubCartScreen extends StatefulWidget {
  const ClubCartScreen({super.key, this.service = const CartCheckoutService()});

  final CartCheckoutService service;

  @override
  State<ClubCartScreen> createState() => _ClubCartScreenState();
}

class _ClubCartScreenState extends State<ClubCartScreen> with _PayFlow {
  @override
  CartCheckoutService get service => widget.service;

  @override
  List<CartItem> get payItems => ClubCart.items.value;

  @override
  void onPaid() => ClubCart.clear();

  @override
  void initState() {
    super.initState();
    ClubCart.load();
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    return ValueListenableBuilder<List<CartItem>>(
      valueListenable: ClubCart.items,
      builder: (context, items, _) {
        final installment = ClubCart.installmentAllowed;
        if (!installment && _isInstallment(_method)) _method = 'card';
        final total = ClubCart.total(_method);
        // تجميع بالمركز مع الحفاظ على ترتيب الإضافة
        final groups = <String, List<(int, CartItem)>>{};
        for (final (i, item) in items.indexed) {
          groups.putIfAbsent(item.washId, () => []).add((i, item));
        }
        final waiting = _session != null;
        Widget g(Widget w) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
          child: w,
        );

        // التوفير من الأسعار قبل الخصم في الكتالوج، ومشتريات تكمّل من نفس المراكز
        final listings = ClubScope.of(context).allListings;
        PackageListing? listingOf(CartItem i) =>
            listings.where((l) => l.wash.wash.id == i.washId && l.package.id == i.packageId).firstOrNull;
        final saved = items.fold<double>(0, (sum, i) {
          final original = listingOf(i)?.package.originalPrice;
          return original == null || original <= i.unitPrice ? sum : sum + (original - i.unitPrice) * i.quantity;
        });
        final extras = [
          for (final l in listings)
            if (groups.containsKey(l.wash.wash.id) && l.wash.wash.isOpen && !l.package.soldOut)
              if (!items.any((i) => i.washId == l.wash.wash.id && i.packageId == l.package.id)) l,
        ].take(8).toList();

        return _CartScaffold(
          body: items.isEmpty
              ? const _EmptyCart()
              : ListView(
                  padding: const EdgeInsets.fromLTRB(0, 12, 0, 20),
                  children: [
                    for (final entry in groups.entries) ...[
                      _CenterGroup(
                        listingOf: listingOf,
                        items: entry.value,
                        lang: lang,
                        method: _method,
                        errorIndex: _errorIndex,
                        locked: waiting,
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 4),
                    g(Text('club.payMethod'.tr(), style: ClubText.section)),
                    const SizedBox(height: 8),
                    g(
                      _MethodList(
                        selected: _method,
                        installment: installment,
                        enabled: !waiting && !_busy,
                        onChanged: (m) => setState(() => _method = m),
                      ),
                    ),
                    if (!installment && items.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      g(Text('club.installmentUnavailable'.tr(), style: ClubText.small)),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: Club.gutter),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Club.dangerBg, borderRadius: BorderRadius.circular(14)),
                        child: Text(_error!, style: ClubText.small.copyWith(color: Club.danger, fontSize: 13)),
                      ),
                    ],
                    if (extras.isNotEmpty && !waiting) ...[
                      const SizedBox(height: 22),
                      ClubListingRail(title: 'club.completeOrder'.tr(), items: extras, showCenter: groups.length > 1),
                    ],
                  ],
                ),
          bottom: items.isEmpty
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (saved > 0 && !_isInstallment(_method)) ...[
                      Row(
                        children: [
                          Icon(Icons.local_offer_outlined, size: 17, color: Club.okText),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'club.savedInOrder'.tr(namedArgs: {'amount': formatPrice(saved)}),
                              style: ClubText.small.copyWith(
                                fontSize: 13,
                                color: Club.okText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      children: [
                        Expanded(child: Text('club.totalWithVat'.tr(), style: ClubText.small.copyWith(fontSize: 13))),
                        ClubPrice(formatPrice(total), style: ClubText.h1.copyWith(fontSize: 21)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (waiting) ...[
                      Row(
                        children: [
                          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text('club.waitingPayment'.tr(), style: ClubText.small.copyWith(fontSize: 13)),
                          ),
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
                    const SizedBox(height: 8),
                    const _SecureNote(),
                  ],
                ),
        );
      },
    );
  }
}

/// رأس منحني، محتوى على خلفية الشاشة، وشريط الدفع ثابت تحت.
class _CartScaffold extends StatelessWidget {
  const _CartScaffold({required this.body, this.bottom});

  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Club.bg,
    body: Column(
      children: [
        ClubCurvedHeader(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 34),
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
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: body),
        ),
        if (bottom != null)
          Container(
            decoration: BoxDecoration(
              color: Club.surface,
              border: Border(top: BorderSide(color: Club.line)),
            ),
            padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + MediaQuery.paddingOf(context).bottom),
            child: bottom,
          ),
      ],
    ),
  );
}

class _CenterGroup extends StatelessWidget {
  const _CenterGroup({
    required this.listingOf,
    required this.items,
    required this.lang,
    required this.method,
    required this.errorIndex,
    required this.locked,
  });

  final PackageListing? Function(CartItem) listingOf;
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
    final sub = [if (hasPackages) 'club.groupPackages'.tr(), if (hasProducts) 'club.groupProducts'.tr()].join(' • ');
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Club.gutter),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(color: Club.surface, borderRadius: BorderRadius.circular(Club.radius)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClubLogo(name: first.washName, url: first.washLogoUrl, size: 38, circle: true),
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
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: index == errorIndex ? 10 : 0),
              margin: EdgeInsets.only(bottom: index == errorIndex ? 10 : 0),
              decoration: index == errorIndex
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Club.danger, width: 1.5),
                    )
                  : BoxDecoration(
                      border: Border(top: BorderSide(color: Club.line)),
                    ),
              child: Row(
                children: [
                  ClubMiniPhoto(listing: listingOf(item), category: item.category, imageUrl: item.imageUrl),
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
          ],
        ],
      ),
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
      SizedBox(
        width: 30,
        child: Text('$value', textAlign: TextAlign.center, style: ClubText.bodyBold),
      ),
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

/// السلة الفاضية: دعوة للتصفّح + مقترحات بدل المساحة الفاضية.
class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final l in ClubScope.of(context).allListings)
        if (l.wash.wash.isOpen && !l.package.soldOut) l,
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ClubEmpty(
          icon: Icons.shopping_bag_outlined,
          title: 'club.cartEmpty'.tr(),
          body: 'club.cartEmptyBody'.tr(),
          action: 'club.browse'.tr(),
          onAction: () => Navigator.of(context).popUntil((r) => r.isFirst),
        ),
        if (items.isNotEmpty) ClubListingRail(title: 'club.youMayLike'.tr(), items: items.take(10).toList()),
      ],
    );
  }
}

class _SecureNote extends StatelessWidget {
  const _SecureNote();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(Icons.lock_outline_rounded, size: 15, color: Club.muted),
      const SizedBox(width: 6),
      Flexible(child: Text('club.securePayment'.tr(), style: ClubText.small.copyWith(fontSize: 12.5))),
    ],
  );
}

/// طرق الدفع في صفحة السلة: صف لكل طريقة.
class _MethodList extends StatelessWidget {
  const _MethodList({
    required this.selected,
    required this.installment,
    required this.enabled,
    required this.onChanged,
  });

  final String selected;
  final bool installment;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final methods = [
      for (final m in _methods)
        if (m.$1 != 'apple_pay' || _applePay) m,
    ];
    return Material(
      color: Club.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, (key, icon)) in methods.indexed) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: Club.line),
            _row(key, icon, enabled && (installment || !_isInstallment(key))),
          ],
        ],
      ),
    );
  }

  Widget _row(String key, IconData icon, bool on) => Semantics(
    selected: selected == key,
    button: true,
    child: InkWell(
      onTap: on ? () => onChanged(key) : null,
      child: Opacity(
        opacity: on || selected == key ? 1 : 0.4,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected == key ? Club.lime : null,
                  border: selected == key ? null : Border.all(color: Club.faint, width: 2),
                ),
                child: selected == key ? const Icon(Icons.check_rounded, size: 16, color: Club.ink) : null,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('club.method.$key'.tr(), style: ClubText.bodyBold)),
              if (_isInstallment(key))
                Text('club.method.${key}Hint'.tr(), style: ClubText.small.copyWith(fontSize: 12.5)),
              const SizedBox(width: 10),
              Icon(icon, size: 22, color: Club.muted),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// اشترِ الآن
// ---------------------------------------------------------------------------

/// نافذة دفع سريعة لعنصر واحد من غير ما نلمس السلة.
Future<void> showClubQuickPay(
  BuildContext context,
  CartItem item, {
  CartCheckoutService service = const CartCheckoutService(),
}) {
  final theme = Club.theme(Theme.of(context));
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Club.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => Theme(
      data: theme,
      child: _QuickPaySheet(item: item, service: service),
    ),
  );
}

class _QuickPaySheet extends StatefulWidget {
  const _QuickPaySheet({required this.item, required this.service});

  final CartItem item;
  final CartCheckoutService service;

  @override
  State<_QuickPaySheet> createState() => _QuickPaySheetState();
}

class _QuickPaySheetState extends State<_QuickPaySheet> with _PayFlow {
  /// الطريقة المختارة من المربعات (Apple Pay له زر لوحده فوق).
  String _tile = 'card';

  @override
  CartCheckoutService get service => widget.service;

  @override
  List<CartItem> get payItems => [widget.item];

  void _payWith(String method) {
    _method = method;
    _pay();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final amount = formatPrice(item.priceFor(_tile));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: Club.handle, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('club.quickPayTitle'.tr(), style: ClubText.h1.copyWith(fontSize: 21))),
              ClubCircleButton(
                icon: Icons.close_rounded,
                background: Club.surfaceAlt,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              ClubThumb(tone: categoryTone(item.category), imageUrl: item.imageUrl, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name(context.locale.languageCode),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.bodyBold.copyWith(fontSize: 15),
                    ),
                    Text(
                      [
                        item.washName,
                        if (item.isPackage) item.size.labelKey.tr() else '${'club.quantity'.tr()} ${item.quantity}',
                      ].join(' • '),
                      style: ClubText.small.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ClubPrice(amount, style: ClubText.title),
            ],
          ),
          const SizedBox(height: 18),
          if (_session != null) ...[
            Row(
              children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Expanded(child: Text('club.waitingPayment'.tr(), style: ClubText.small.copyWith(fontSize: 13))),
              ],
            ),
            const SizedBox(height: 14),
            ClubPrimaryButton(label: 'club.reopenPayment'.tr(), onPressed: _openPayment),
          ] else ...[
            if (_applePay) ...[
              SizedBox(
                height: Club.buttonHeight,
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _payWith('apple_pay'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Club.strong,
                    foregroundColor: Club.onStrong,
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.apple, size: 24),
                  label: Text(
                    'club.method.apple_pay'.tr(),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Divider(color: Club.line)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('club.orOtherMethod'.tr(), style: ClubText.small.copyWith(fontSize: 13)),
                  ),
                  Expanded(child: Divider(color: Club.line)),
                ],
              ),
            ] else
              Text('club.payMethod'.tr(), style: ClubText.bodyBold),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (key, icon)) in _methods.where((m) => m.$1 != 'apple_pay').indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _QuickTile(
                        icon: icon,
                        label: 'club.method.$key'.tr(),
                        hint: _isInstallment(key) ? 'club.method.${key}Hint'.tr() : 'club.payFull'.tr(),
                        selected: _tile == key,
                        enabled: !_busy && (item.installmentEnabled || !_isInstallment(key)),
                        onTap: () => setState(() => _tile = key),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            ClubPrimaryButton(
              label: 'club.payAmount'.tr(namedArgs: {'amount': amount}),
              loading: _busy,
              onPressed: () => _payWith(_tile),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Club.dangerBg, borderRadius: BorderRadius.circular(14)),
              child: Text(_error!, style: ClubText.small.copyWith(color: Club.danger, fontSize: 13)),
            ),
          ],
          const SizedBox(height: 12),
          const _SecureNote(),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.hint,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Opacity(
      opacity: enabled || selected ? 1 : 0.4,
      child: Material(
        color: selected ? Club.surfaceAlt : Club.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? Club.strong : Club.line, width: selected ? 2 : 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: selected ? Club.text : Club.muted),
                const SizedBox(height: 8),
                Text(label, style: ClubText.bodyBold),
                Text(hint, style: ClubText.small),
              ],
            ),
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
                    builder: (ctx) => Theme(
                      data: Club.theme(Theme.of(ctx)),
                      child: ClubCardScreen(cardId: firstPackageCard),
                    ),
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
  const ClubCartButton({super.key, this.background});

  /// فوق الصور (وإلا لون السطح).
  final Color? background;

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
        background: widget.background,
        iconColor: widget.background == null ? null : Club.ink,
        badge: ClubCart.count,
        onTap: () => clubPush(context, '/club/cart', const ClubCartScreen()),
      ),
    ),
  );
}

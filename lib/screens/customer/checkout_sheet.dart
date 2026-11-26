import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../models/car_wash_models.dart';
import '../../models/wash_card.dart';
import '../../models/wash_offer.dart';
import '../../widgets/offer_widgets.dart' show offerGiftOf;
import '../../services/package_order_service.dart';
import '../../services/wash_card_service.dart';
import '../../services/wash_discovery_service.dart';
import '../../widgets/info_tip.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'marketplace_widgets.dart' show ItemThumb, itemMetaLine;
import 'wallet_card.dart';
import 'wash_card_screen.dart';

/// شراء باقة: ملخص + الفرع (لو الكارت لفرع واحد) + اللوحة (لو مطلوبة) +
/// طريقة الدفع ← صفحة الدفع ← استنى تأكيد السيرفر ← الكارت جاهز.
Future<void> showCheckoutSheet(
  BuildContext context, {
  required WashPackage package,
  required NearbyWash wash,
  required VehicleSize size,
  String? plate,
  String? vehicleId,
  WashOffer? offer,
  int quantity = 1,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: WashUi.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => CheckoutSheet(
      package: package,
      wash: wash,
      size: size,
      initialPlate: plate,
      vehicleId: vehicleId,
      offer: offer,
      quantity: quantity,
    ),
  );
}

enum _Step { details, waiting, paid }

/// طرق الدفع — المفتاح بيتبعت للسيرفر (`method`) وصفحة الدفع بتفتح عليه.
class _PayMethod {
  const _PayMethod(this.key, this.icon, this.color);
  final String key;
  final IconData icon;
  final Color color;
}

const _methods = [
  _PayMethod('apple_pay', Icons.apple, Colors.white),
  _PayMethod('card', Icons.credit_card_rounded, Color(0xFF64B5F6)),
  _PayMethod('tabby', Icons.splitscreen_rounded, Color(0xFF3BFFC1)),
  _PayMethod('tamara', Icons.calendar_view_month_rounded, Color(0xFFFFB74D)),
];

class CheckoutSheet extends StatefulWidget {
  const CheckoutSheet({
    super.key,
    required this.package,
    required this.wash,
    required this.size,
    this.initialPlate,
    this.vehicleId,
    this.offer,
    this.orderService,
    this.quantity = 1,
  });

  /// كمية المنتج (كفرات مثلاً) — الباقة دايماً 1.
  final int quantity;

  final WashPackage package;
  final NearbyWash wash;
  final VehicleSize size;

  /// لوحة السيارة اللي العميل اختارها من "سياراتي".
  final String? initialPlate;

  /// السيارة من "سياراتي" — السيرفر بينسخ تفاصيلها على الكارت عشان المغسلة
  /// تشوفها وهي بتمسح.
  final String? vehicleId;

  /// عرض خصم من المغسلة — السعر النهائي بيتحسب في السيرفر برضه.
  final WashOffer? offer;

  /// للاختبارات بس — الافتراضي الخدمة الحقيقية.
  final PackageOrderService? orderService;

  @override
  State<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<CheckoutSheet> {
  late final _service = widget.orderService ?? PackageOrderService();
  final _formKey = GlobalKey<FormState>();
  late final _plate = TextEditingController(text: widget.initialPlate);
  late String? _branchId = widget.package.branchScope == BranchScope.single
      ? widget.wash.branches.first.id
      : null;

  _Step _step = _Step.details;
  String _method = 'card';
  bool _busy = false;
  String? _error;
  CheckoutSession? _session;
  StreamSubscription<String>? _statusSub;

  SizePrice get _sizePrice =>
      widget.package.prices.firstWhere((p) => p.size == widget.size);

  /// طرق الدفع المتاحة: من غير تابي وتمارا لو المركز قافل التقسيط.
  List<_PayMethod> get _available => [
    for (final m in _methods)
      if (widget.package.installmentEnabled ||
          !kInstallmentMethods.contains(m.key))
        m,
  ];

  int get _qty => widget.package.isPackage ? 1 : widget.quantity;

  /// سعر الكاش أو التقسيط حسب طريقة الدفع المختارة × الكمية (السيرفر
  /// بيحسبه برضه).
  double get _fullPrice => _sizePrice.priceFor(_method) * _qty;

  WashOffer? get _offer =>
      widget.package.isPackage &&
          widget.offer != null &&
          widget.offer!.isLive &&
          widget.offer!.appliesTo(widget.package.id, size: widget.size.key)
      ? widget.offer
      : null;

  double get _price => _offer?.discountedPrice(_fullPrice) ?? _fullPrice;

  String get _amount => '${formatPrice(_price)} ${'carWash.currency'.tr()}';

  /// السعر النهائي (بعد العرض) لو العميل دفع بطريقة [method].
  String _priceLabel(String method) {
    final base = _sizePrice.priceFor(method) * _qty;
    final price = _offer?.discountedPrice(base) ?? base;
    return '${formatPrice(price)} ${'carWash.currency'.tr()}';
  }

  @override
  void dispose() {
    _plate.dispose();
    _statusSub?.cancel();
    super.dispose();
  }

  Future<void> _pay() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await _service.createOrder(
        washId: widget.wash.wash.id,
        packageId: widget.package.id,
        size: widget.size.key,
        branchId: _branchId,
        plate: widget.package.requiresPlate ? _plate.text : null,
        method: _method,
        offerId: _offer?.id,
        quantity: _qty,
        // اللوحة لو اتغيّرت يدوي ما تبقاش نفس السيارة المحفوظة
        vehicleId: _plate.text.trim() == (widget.initialPlate ?? '').trim()
            ? widget.vehicleId
            : null,
      );
      _session = session;
      await _statusSub?.cancel();
      _statusSub = _service.watchStatus(session.orderId).listen((status) {
        if (!mounted) return;
        if (status == 'paid') {
          HapticFeedback.mediumImpact();
          setState(() => _step = _Step.paid);
          _statusSub?.cancel();
        } else if (status == 'cancelled' || status == 'failed') {
          setState(() {
            _step = _Step.details;
            _error = 'checkout.notCompleted'.tr();
          });
        }
      });
      setState(() {
        _busy = false;
        _step = _Step.waiting;
      });
      await _openPaymentPage();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = (e.message.isEmpty ? 'checkout.error'.tr() : e.message);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'checkout.error'.tr();
      });
    }
  }

  /// صفحة الدفع جوه التطبيق (Safari View / Custom Tab) — بتدعم Apple Pay.
  Future<void> _openPaymentPage() async {
    final session = _session;
    if (session == null) return;
    final opened = await launchUrl(
      session.checkoutUrl,
      mode: LaunchMode.inAppBrowserView,
    );
    if (!opened && mounted) {
      setState(() => _error = 'checkout.openFailed'.tr());
    }
  }

  /// الكارت بيتعمل برقم الطلب نفسه.
  void _openCard() {
    final session = _session;
    if (session == null) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/wash_card'),
        builder: (_) => WashCardScreen(cardId: session.orderId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(CUi.gutter, 10, CUi.gutter, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    _Step.details => _buildDetails(),
                    _Step.waiting => _buildWaiting(),
                    _Step.paid => _buildPaid(),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetails() {
    final package = widget.package;
    final wash = widget.wash;
    final languageCode = context.locale.languageCode;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'checkout.title'.tr(),
            style: CText.section.copyWith(fontSize: 17),
          ),
          const SizedBox(height: 12),

          // ---------- ملخص الطلب ----------
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WashUi.bg,
              borderRadius: BorderRadius.circular(CUi.radius),
              border: Border.all(color: CUi.line),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    if (package.isPackage)
                      WashesChip(count: package.washesCount, size: 44)
                    else
                      ItemThumb(item: package, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            package.name(languageCode),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CText.title,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              WashLogo(
                                url: wash.wash.logoUrl,
                                name: wash.wash.name,
                                size: 16,
                                circle: true,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  wash.wash.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CText.caption,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (package.isPackage) ...[
                  _Row('checkout.size'.tr(), widget.size.labelKey.tr()),
                  _Row(
                    'checkout.washes'.tr(),
                    'carWash.package.washesSummary'.tr(
                      namedArgs: {'n': '${package.washesCount}'},
                    ),
                  ),
                ] else ...[
                  if (itemMetaLine(package).isNotEmpty)
                    _Row('marketplace.details'.tr(), itemMetaLine(package)),
                  _Row('marketplace.quantity'.tr(), '$_qty'),
                ],
                _Row('packageScreen.validity'.tr(), validityLabel(package)),
                if (_offer?.isBonus == true)
                  _Row('washOffer.bonusRow'.tr(), offerGiftOf(_offer!)),
                if (_offer?.isDiscount == true)
                  _Row(
                    'washOffer.discountRow'.tr(),
                    '- ${formatPrice(_fullPrice - _price)} ${'carWash.currency'.tr()}',
                  ),
                const Divider(color: CUi.line, height: 18),
                Row(
                  children: [
                    Text('checkout.total'.tr(), style: CText.caption),
                    if (_sizePrice.hasDistinctInstallment &&
                        kInstallmentMethods.contains(_method)) ...[
                      const SizedBox(width: 6),
                      Text(
                        '(${'checkout.installmentPriceNote'.tr()})',
                        style: CText.micro,
                      ),
                    ],
                    const Spacer(),
                    Text(_amount, style: CText.price.copyWith(fontSize: 18)),
                  ],
                ),
              ],
            ),
          ),

          if (package.branchScope == BranchScope.single) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _branchId,
              isExpanded: true,
              dropdownColor: WashUi.card,
              style: const TextStyle(color: Colors.white),
              decoration:
                  WashUi.input(
                    'checkout.branch'.tr(),
                    icon: Icons.store_mall_directory_outlined,
                  ).copyWith(
                    suffixIcon: InfoTip(
                      'checkout.branchHint'.tr(),
                      title: 'checkout.branch'.tr(),
                    ),
                  ),
              items: [
                for (final b in wash.branches)
                  DropdownMenuItem(value: b.id, child: Text(b.name)),
              ],
              onChanged: (v) => setState(() => _branchId = v),
            ),
          ],
          if (package.requiresPlate) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _plate,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(20)],
              style: const TextStyle(color: Colors.white),
              decoration:
                  WashUi.input(
                    'checkout.plate'.tr(),
                    hint: 'ABC 1234',
                    icon: Icons.pin_outlined,
                  ).copyWith(
                    suffixIcon: InfoTip(
                      'checkout.plateHint'.tr(),
                      title: 'checkout.plate'.tr(),
                    ),
                  ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'checkout.plateRequired'.tr()
                  : null,
            ),
          ],

          // ---------- طريقة الدفع ----------
          const SizedBox(height: 16),
          Text('checkout.payWith'.tr(), style: CText.title),
          const SizedBox(height: 8),
          for (final m in _available)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _MethodTile(
                method: m,
                selected: _method == m.key,
                // سعر كل طريقة ظاهر جنبها لما سعر التقسيط مختلف عن الكاش
                price: _sizePrice.hasDistinctInstallment &&
                        package.installmentEnabled
                    ? _priceLabel(m.key)
                    : null,
                onTap: () => setState(() => _method = m.key),
              ),
            ),
          if (!package.installmentEnabled)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'marketplace.noInstallment'.tr(),
                style: CText.micro,
              ),
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: WashUi.dim,
              ),
              const SizedBox(width: 6),
              Text('checkout.secure'.tr(), style: CText.micro),
              InfoTip(
                'checkout.secureNote'.tr(),
                title: 'checkout.secure'.tr(),
                size: 15,
              ),
            ],
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WashUi.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                style: CText.caption.copyWith(color: Colors.white),
              ),
            ),
          ],
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: CUi.primary(),
            onPressed: _busy ? null : _pay,
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.black,
                    ),
                  )
                : const Icon(Icons.lock_outline_rounded, size: 18),
            label: Text('checkout.pay'.tr(namedArgs: {'amount': _amount})),
          ),
        ],
      ),
    );
  }

  Widget _buildWaiting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        const Center(
          child: SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              color: WashUi.neon,
              strokeWidth: 3,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'checkout.waitingTitle'.tr(),
          textAlign: TextAlign.center,
          style: CText.section,
        ),
        const SizedBox(height: 4),
        Text(
          'checkout.waitingBody'.tr(),
          textAlign: TextAlign.center,
          style: CText.caption.copyWith(height: 1.6),
        ),
        const SizedBox(height: 14),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: WashUi.bg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(_amount, style: CText.price),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _openPaymentPage,
          style: CUi.outline(),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text('checkout.reopen'.tr()),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('checkout.close'.tr(), style: CText.caption),
        ),
      ],
    );
  }

  Widget _buildPaid() {
    final orderId = _session?.orderId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut,
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: const Icon(
            Icons.check_circle_rounded,
            color: WashUi.success,
            size: 56,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'checkout.paidTitle'.tr(),
          textAlign: TextAlign.center,
          style: CText.section.copyWith(fontSize: 17),
        ),
        const SizedBox(height: 4),
        Text(
          'checkout.paidBody'.tr(),
          textAlign: TextAlign.center,
          style: CText.caption.copyWith(height: 1.6),
        ),
        const SizedBox(height: 16),
        // الكارت نفسه بيظهر أول ما السيرفر يعمله
        if (orderId != null)
          StreamBuilder<WashCard?>(
            stream: WashCardService().watchCard(orderId),
            builder: (context, snapshot) {
              final card = snapshot.data;
              if (card == null) {
                return const SizedBox(
                  height: 60,
                  child: Center(
                    child: CircularProgressIndicator(color: WashUi.neon),
                  ),
                );
              }
              return WalletCard(card: card, onTap: _openCard);
            },
          ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          style: CUi.primary(),
          onPressed: _openCard,
          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
          label: Text('checkout.showCard'.tr()),
        ),
      ],
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.method,
    required this.selected,
    required this.onTap,
    this.price,
  });

  final _PayMethod method;
  final bool selected;
  final VoidCallback onTap;

  /// سعر الباقة بالطريقة دي (بيظهر لما الكاش والتقسيط مختلفين).
  final String? price;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? WashUi.neon.withValues(alpha: 0.06) : WashUi.bg,
      shape: CUi.shape(r: 12, border: selected ? WashUi.neon : CUi.line),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: method.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(method.icon, color: method.color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'checkout.method.${method.key}'.tr(),
                      style: CText.title.copyWith(fontSize: 13.5),
                    ),
                    Text(
                      'checkout.methodHint.${method.key}'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CText.micro,
                    ),
                  ],
                ),
              ),
              if (price != null) ...[
                Text(
                  price!,
                  style: CText.title.copyWith(
                    fontSize: 12.5,
                    color: selected ? WashUi.neon : WashUi.dim,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? WashUi.neon : WashUi.dim,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: CText.caption)),
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: CText.caption.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

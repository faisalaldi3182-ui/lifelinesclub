import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/car_wash_models.dart';
import '../screens/customer/checkout_sheet.dart';
import '../screens/customer/customer_widgets.dart'
    show distanceLabel, validityLabel;
import '../screens/customer/marketplace_widgets.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'v2_center_screen.dart';
import 'v2_theme.dart';
import 'v2_widgets.dart';

/// يفتح أي عنصر (باقة / منتج / عرض) بصفحة النسخة الجديدة.
void v2OpenItem(BuildContext context, PackageListing listing) =>
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/v2/item'),
        builder: (_) => Theme(
          data: V2.theme(Theme.of(context)),
          child: V2ItemScreen(listing: listing),
        ),
      ),
    );

/// تفاصيل العنصر: صورة كبيرة + المصغّرات + الاسم والسعر + شرايح معلومات +
/// الاختيار (حجم العربية للباقة، الكمية للمنتج) + المركز + "اشترِ الآن".
class V2ItemScreen extends StatefulWidget {
  const V2ItemScreen({super.key, required this.listing});

  final PackageListing listing;

  @override
  State<V2ItemScreen> createState() => _V2ItemScreenState();
}

class _V2ItemScreenState extends State<V2ItemScreen> {
  late SizePrice _price = item.prices.first;
  int _qty = 1;
  int _image = 0;

  WashPackage get item => widget.listing.package;
  NearbyWash get center => widget.listing.wash;

  void _buy() {
    if (!ensureSignedIn(context, messageKey: 'guest.buyPackageMessage')) {
      return;
    }
    showCheckoutSheet(
      context,
      package: item,
      wash: center,
      size: _price.size,
      quantity: _qty,
    );
  }

  Future<void> _whatsapp() async {
    final digits = center.wash.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final intl = digits.startsWith('05')
        ? '966${digits.substring(1)}'
        : digits.startsWith('5') && digits.length == 9
        ? '966$digits'
        : digits;
    final text = Uri.encodeComponent(
      'v2.whatsappAbout'.tr(
        namedArgs: {'item': item.name(context.locale.languageCode)},
      ),
    );
    try {
      await launchUrl(
        Uri.parse('https://wa.me/$intl?text=$text'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  void _share() => SharePlus.instance.share(
    ShareParams(
      text:
          '${item.name(context.locale.languageCode)} — ${center.wash.name}\n${'v2.shareTail'.tr()}',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final currency = 'carWash.currency'.tr();
    final total = _price.price * _qty;
    final off = discountPercent(item);
    final installment = item.installmentEnabled && _price.hasDistinctInstallment
        ? _price.installmentPrice! * _qty
        : null;
    final images = item.imageUrls;

    return Scaffold(
      backgroundColor: V2.bg,
      appBar: AppBar(
        backgroundColor: V2.bg,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        centerTitle: true,
        titleSpacing: V2.gutter,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 14),
          child: V2IconButton(
            icon: Directionality.of(context) == TextDirection.rtl
                ? Icons.arrow_forward_rounded
                : Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(
          (item.isPackage ? 'v2.packageDetails' : 'v2.itemDetails').tr(),
          style: V2.h2.copyWith(fontSize: 16),
        ),
        actions: [
          V2IconButton(icon: Icons.ios_share_rounded, onTap: _share),
          const SizedBox(width: 14),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(V2.gutter, 10, V2.gutter, 10),
          decoration: BoxDecoration(
            color: V2.bg,
            border: Border(top: BorderSide(color: V2.line)),
          ),
          child: Row(
            children: [
              if (center.wash.phone.isNotEmpty) ...[
                SizedBox(
                  width: 52,
                  height: 52,
                  child: OutlinedButton(
                    style: V2.outline().copyWith(
                      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                      minimumSize: const WidgetStatePropertyAll(Size(52, 52)),
                      side: WidgetStatePropertyAll(BorderSide(color: V2.line)),
                    ),
                    onPressed: _whatsapp,
                    child: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: ElevatedButton(
                  style: V2.primary(),
                  onPressed: _buy,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('marketplace.buy'.tr()),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: V2.onSelected,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${formatPrice(total)} $currency',
                          style: TextStyle(
                            fontFamily: V2.font,
                            color: V2.selected,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(V2.gutter, 6, V2.gutter, 28),
        children: [
          // ---------- الصورة الكبيرة ----------
          AspectRatio(
            aspectRatio: 1.08,
            child: Stack(
              children: [
                Positioned.fill(
                  child: images.length <= 1
                      ? V2ItemImage(item: item, radius: 28, iconSize: 90)
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: PageView(
                            onPageChanged: (i) => setState(() => _image = i),
                            children: [
                              for (final url in images)
                                V2ItemImage(item: item, url: url, radius: 0),
                            ],
                          ),
                        ),
                ),
                if (off != null)
                  PositionedDirectional(
                    top: 14,
                    start: 14,
                    child: V2Badge('-$off%', fill: V2.lime),
                  ),
              ],
            ),
          ),
          if (images.length > 1) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 62,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => Container(
                  width: 62,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: i == _image ? V2.ink : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  padding: const EdgeInsets.all(2),
                  child: V2ItemImage(item: item, url: images[i], radius: 12),
                ),
              ),
            ),
          ],

          // ---------- الاسم والسعر ----------
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name(lang), style: V2.h1.copyWith(fontSize: 20)),
                    if (item.brand.isNotEmpty) Text(item.brand, style: V2.body),
                  ],
                ),
              ),
              V2Heart(washId: center.wash.id, itemId: item.id, size: 40),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${formatPrice(_price.price)} $currency',
                style: V2.price.copyWith(fontSize: 24),
              ),
              if (item.originalPrice != null && off != null) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '${formatPrice(item.originalPrice!)} $currency',
                    style: V2.body.copyWith(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (installment != null)
            Text(
              'v2.orInstallments'.tr(
                namedArgs: {
                  'price': '${formatPrice(_price.installmentPrice!)} $currency',
                },
              ),
              style: V2.body,
            ),

          // ---------- شرايح المعلومات ----------
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (item.isPackage)
                V2InfoChip(
                  'carWash.package.washesSummary'.tr(
                    namedArgs: {'n': '${item.washesCount}'},
                  ),
                  icon: Icons.repeat_rounded,
                ),
              if (item.installmentEnabled)
                V2InfoChip(
                  'v2.installmentAvailable'.tr(),
                  icon: Icons.credit_card_rounded,
                ),
              if (center.distanceKm != null)
                V2InfoChip(
                  distanceLabel(center.distanceKm!),
                  icon: Icons.near_me_outlined,
                ),
              V2InfoChip(
                validityLabel(item),
                icon: Icons.event_available_outlined,
              ),
              if (item.kind == ItemKind.offer && item.endsAt != null)
                V2InfoChip(
                  'marketplace.offerEnds'.tr(
                    namedArgs: {
                      'date':
                          '${item.endsAt!.year}/${item.endsAt!.month}/${item.endsAt!.day}',
                    },
                  ),
                  icon: Icons.timer_outlined,
                ),
            ],
          ),
          Divider(height: 34, color: V2.line),

          // ---------- الاختيار ----------
          if (item.prices.length > 1 || (item.isPackage && !item.anySize)) ...[
            Text('v2.selectCarSize'.tr(), style: V2.h2.copyWith(fontSize: 15)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in item.prices)
                  _Pill(
                    label: '${p.size.labelKey.tr()} • ${formatPrice(p.price)}',
                    selected: p.size == _price.size,
                    onTap: () => setState(() => _price = p),
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],
          if (item.maxQuantity > 1) ...[
            Text(
              'marketplace.quantity'.tr(),
              style: V2.h2.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var q = 1; q <= item.maxQuantity.clamp(1, 8); q++)
                  _Pill(
                    label: '$q',
                    selected: q == _qty,
                    onTap: () => setState(() => _qty = q),
                    square: true,
                  ),
              ],
            ),
            const SizedBox(height: 18),
          ],

          // ---------- المواصفات والعرض ----------
          if (item.specs.isNotEmpty) ...[
            Text('marketplace.specs'.tr(), style: V2.h2.copyWith(fontSize: 15)),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: V2.tile,
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(
                children: [
                  for (final (i, e) in item.specs.entries.indexed) ...[
                    if (i > 0) Divider(height: 1, color: V2.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Text('items.spec_${e.key}'.tr(), style: V2.body),
                          const Spacer(),
                          Text(e.value, style: V2.title),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          if (item.includes.isNotEmpty) ...[
            Text(
              'marketplace.includes'.tr(),
              style: V2.h2.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 10),
            for (final line in item.includes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: V2.lime,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: V2.onLime,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(line, style: V2.title)),
                  ],
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (item.description(lang).isNotEmpty) ...[
            Text(item.description(lang), style: V2.body),
            const SizedBox(height: 18),
          ],

          // ---------- إزاي ----------
          Container(
            decoration: BoxDecoration(
              gradient: V2.strongGradient,
              borderRadius: BorderRadius.circular(22),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'customer.howItWorks'.tr(),
                  style: V2.h2.copyWith(color: Colors.white, fontSize: 15),
                ),
                const SizedBox(height: 10),
                for (final (i, key) in const [
                  'marketplace.step1',
                  'marketplace.step2',
                  'marketplace.step3',
                ].indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: Colors.white,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontFamily: V2.font,
                              color: V2.lime,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            key.tr(
                              namedArgs: {'validity': validityLabel(item)},
                            ),
                            style: V2.body.copyWith(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // ---------- المركز ----------
          const SizedBox(height: 18),
          Text('customer.providedBy'.tr(), style: V2.h2.copyWith(fontSize: 15)),
          const SizedBox(height: 10),
          V2CenterCard(
            center: center,
            onTap: () => v2OpenCenter(context, center),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.square = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool square;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(30),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: BoxConstraints(minWidth: square ? 48 : 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? V2.selected : V2.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: selected ? V2.selected : V2.line),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: V2.font,
          color: selected ? V2.onSelected : V2.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    ),
  );
}

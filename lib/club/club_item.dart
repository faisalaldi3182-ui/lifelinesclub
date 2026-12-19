import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';

import 'club_add.dart';
import 'club_checkout.dart';
import '../services/wash_discovery_service.dart';
import '../v2/v2_favorites.dart';
import '../widgets/guest_gate.dart';
import 'club_data.dart';
import 'club_fly.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// تفاصيل الباقة أو المنتج + الشراء.
class ClubItemScreen extends StatefulWidget {
  const ClubItemScreen({super.key, required this.listing});

  final PackageListing listing;

  @override
  State<ClubItemScreen> createState() => _ClubItemScreenState();
}

class _ClubItemScreenState extends State<ClubItemScreen> {
  SizePrice? _price;
  int _qty = 1;

  WashPackage get p => widget.listing.package;
  NearbyWash get center => widget.listing.wash;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _price ??= clubPriceFor(p, ClubScope.of(context).primarySize);
  }

  /// مكان صورة العنصر فوق — الصورة بتطير منه للسلة.
  final _imageKey = GlobalKey();
  bool _adding = false;

  /// يضيف للسلة (الصورة بتطير لأيقونة السلة).
  Future<void> _addToCart() async {
    if (_adding) return;
    _adding = true;
    try {
      await clubAddToCart(context, widget.listing, price: _price, quantity: _qty, from: clubRectOf(_imageKey));
    } finally {
      _adding = false;
    }
  }

  /// "اشترِ الآن": نافذة دفع للعنصر هذا بس، والسلة ما تتأثر.
  void _buyNow() {
    final item = clubBuildItem(context, widget.listing, price: _price, quantity: _qty);
    if (item != null) showClubQuickPay(context, item);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final tone = categoryTone(p.serviceCategory);
    final image = p.imageUrls.firstOrNull ?? '';
    final price = _price;
    final maxQty = p.maxQuantity > 0 ? p.maxQuantity : 1;
    final total = price == null ? null : price.price * _qty;
    final validity = p.validityValue > 0
        ? (p.validityUnit == ValidityUnit.months
              ? 'club.validMonths'.plural(p.validityValue)
              : 'club.validDays'.plural(p.validityValue))
        : null;
    final canBuy = price != null && !p.soldOut && center.wash.isOpen;
    final oneBranch = p.branchScope == BranchScope.single || center.branches.length <= 1;

    // مقترحات: باقي خدمات المركز، وبعدها المراكز الثانية (نفس الفئة أول)
    final fromCenter = [
      for (final i in center.items)
        if (i.id != p.id && !i.soldOut) PackageListing(package: i, wash: center),
    ];
    final others = [
      for (final l in ClubScope.of(context).allListings)
        if (l.wash.wash.id != center.wash.id && l.wash.wash.isOpen && !l.package.soldOut) l,
    ];
    final similar = [
      ...others.where((l) => l.package.serviceCategory == p.serviceCategory),
      ...others.where((l) => l.package.serviceCategory != p.serviceCategory),
    ].take(10).toList();
    final stock = clubStockPhoto(p);
    final placeholder = stock != null
        ? Image.asset(stock, fit: BoxFit.cover)
        : ColoredBox(
            color: Club.inkSoft,
            child: Icon(tone.icon, color: Club.lime, size: 60),
          );
    return ClubInkScaffold(
      sheetPadding: const EdgeInsets.only(top: 24),
      top: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const ClubBackButton(),
                Expanded(
                  child: Text(
                    center.wash.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ClubText.body.copyWith(color: Club.onInkDim),
                  ),
                ),
                const ClubCartButton(),
                const SizedBox(width: 10),
                ValueListenableBuilder<Set<String>>(
                  valueListenable: V2Favorites.keys,
                  builder: (context, keys, _) {
                    final fav = keys.contains(V2Favorites.keyOf(center.wash.id, p.id));
                    return ClubCircleButton(
                      icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      iconColor: fav ? Club.heart : Club.text,
                      tooltip: 'club.favorite'.tr(),
                      onTap: () async {
                        if (!ensureSignedIn(context)) return;
                        await V2Favorites.toggle(center.wash.id, p.id);
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Club.gutter, 16, Club.gutter, 18),
            child: Row(
              children: [
                SizedBox(
                  key: _imageKey,
                  width: 124,
                  height: 124,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: image.isEmpty
                        ? placeholder
                        : ColoredBox(
                            color: Colors.white,
                            child: Image.network(
                              image,
                              fit: BoxFit.contain,
                              cacheHeight: 400,
                              errorBuilder: (_, _, _) => placeholder,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name(lang),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: ClubText.h1.copyWith(fontSize: 20, color: Colors.white, height: 1.35),
                      ),
                      if (p.brand.isNotEmpty)
                        Text(p.brand, style: ClubText.small.copyWith(fontSize: 13, color: Club.onInkDim)),
                      const SizedBox(height: 6),
                      if (price != null)
                        Wrap(
                          spacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ClubPrice(formatPrice(price.price), style: ClubText.h1.copyWith(fontSize: 24, color: Club.lime)),
                            if (clubOriginal(p, price) case final o?)
                              Text(
                                '$o ${'club.sar'.tr()}',
                                style: ClubText.small.copyWith(
                                  color: Club.onInkDim,
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: Club.onInkDim,
                                ),
                              ),
                          ],
                        ),
                      if (p.stockLeft case final n?)
                        Text(
                          'club.stockLeft'.tr(namedArgs: {'n': '$n'}),
                          style: ClubText.small.copyWith(color: const Color(0xFFF2C26B)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (p.description(lang).isNotEmpty)
                  Text(p.description(lang), style: ClubText.small.copyWith(fontSize: 14, height: 1.7)),
                if (p.prices.length > 1) ...[
                  const SizedBox(height: 16),
                  Text('club.carSize'.tr(), style: ClubText.bodyBold),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final sp in p.prices)
                        ChoiceChip(
                          label: Text('${sp.size.labelKey.tr()} • ${formatPrice(sp.price)}'),
                          selected: sp.size == price?.size,
                          onSelected: (_) => setState(() => _price = sp),
                          selectedColor: Club.okBg,
                          backgroundColor: Club.surface,
                          side: BorderSide(color: sp.size == price?.size ? Club.strong : Club.line, width: 1.5),
                          labelStyle: ClubText.body.copyWith(fontSize: 13),
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                        ),
                    ],
                  ),
                ],
                if (p.includes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('club.includes'.tr(), style: ClubText.bodyBold),
                  const SizedBox(height: 6),
                  for (final line in p.includes)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_rounded, color: Club.okText, size: 18),
                          const SizedBox(width: 10),
                          Expanded(child: Text(line, style: ClubText.body)),
                        ],
                      ),
                    ),
                ],
                if (p.specs.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _FactsGrid(facts: [for (final e in p.specs.entries) (e.key, e.value)]),
                ],
                if (!p.isPackage && maxQty > 1) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('club.quantity'.tr(), style: ClubText.bodyBold),
                            if (_qty > 1 && total != null)
                              Text(
                                'club.qtyTotal'.tr(namedArgs: {'amount': formatPrice(total)}),
                                style: ClubText.small.copyWith(fontSize: 13),
                              ),
                          ],
                        ),
                      ),
                      _Stepper(value: _qty, max: maxQty, onChanged: (v) => setState(() => _qty = v)),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(color: Club.bg, borderRadius: BorderRadius.circular(20)),
                  child: Column(
                    children: [
                      if (p.isPackage && p.washesCount > 0)
                        _InfoLine(
                          icon: Icons.local_car_wash_outlined,
                          title: 'club.washesCount'.plural(p.washesCount),
                          sub: 'club.packageHowTo'.tr(),
                        ),
                      if (validity != null)
                        _InfoLine(icon: Icons.event_available_outlined, title: validity, sub: 'club.fromPurchase'.tr()),
                      _InfoLine(
                        icon: Icons.place_outlined,
                        title: oneBranch
                            ? 'club.oneBranch'.tr()
                            : 'club.allBranches'.tr(namedArgs: {'n': '${center.branches.length}'}),
                        sub: center.branches.length == 1 ? center.branches.first.name : '',
                      ),
                      if (!p.isPackage)
                        _InfoLine(
                          icon: Icons.local_shipping_outlined,
                          title: 'club.pickupOrDelivery'.tr(),
                          sub: 'club.productHowTo'.tr(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => clubOpenCenter(context, center),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        ClubLogo(name: center.wash.name, url: center.wash.logoUrl, size: 44, tone: tone),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(center.wash.name, style: ClubText.bodyBold.copyWith(fontSize: 15)),
                              Text('club.seeCenterServices'.tr(), style: ClubText.small.copyWith(fontSize: 13)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: Club.muted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (fromCenter.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClubListingRail(title: 'club.moreFromCenter'.tr(), items: fromCenter.take(10).toList(), showCenter: false),
          ],
          if (similar.isNotEmpty) ...[
            const SizedBox(height: 20),
            ClubListingRail(title: 'club.youMayLike'.tr(), items: similar),
          ],
        ],
      ),
      bottom: Row(
        children: [
          Expanded(
            flex: 3,
            child: ClubPrimaryButton(
              label: p.soldOut
                  ? 'club.soldOut'.tr()
                  : p.isPackage
                  ? 'club.buyPackage'.tr()
                  : 'club.buyProduct'.tr(),
              onPressed: canBuy ? _buyNow : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Semantics(
              label: 'club.addToCart'.tr(),
              child: ClubOutlineButton(
                label: 'club.toCart'.tr(),
                icon: Icons.add_shopping_cart_rounded,
                height: Club.buttonHeight,
                onPressed: canBuy ? _addToCart : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// سطر معلومة بأيقونة (الصلاحية، الفروع، طريقة الاستخدام).
class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.title, required this.sub});

  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        Icon(icon, size: 22, color: Club.okText),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ClubText.bodyBold),
              if (sub.isNotEmpty) Text(sub, style: ClubText.small.copyWith(fontSize: 12.5, height: 1.5)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FactsGrid extends StatelessWidget {
  const _FactsGrid({required this.facts});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 8.0;
      final cols = facts.length >= 3 ? 3 : facts.length.clamp(1, 3);
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (k, v) in facts)
            Container(
              width: w,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Club.bg, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.small.copyWith(fontSize: 11)),
                  Text(v, maxLines: 2, overflow: TextOverflow.ellipsis, style: ClubText.bodyBold),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.max, required this.onChanged});

  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _round(Icons.remove_rounded, value > 1 ? () => onChanged(value - 1) : null, 'club.less'.tr()),
      SizedBox(
        width: 40,
        child: Text('$value', textAlign: TextAlign.center, style: ClubText.title),
      ),
      _round(Icons.add_rounded, value < max ? () => onChanged(value + 1) : null, 'club.more'.tr()),
    ],
  );

  Widget _round(IconData icon, VoidCallback? onTap, String label) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: onTap == null ? Club.line : Club.text, width: 1.5),
        ),
        child: Icon(icon, size: 16, color: onTap == null ? Club.faint : Club.text),
      ),
    ),
  );
}

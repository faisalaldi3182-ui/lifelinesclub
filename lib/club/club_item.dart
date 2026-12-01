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

  /// يضيف للسلة (الصورة بتطير لأيقونة السلة). [checkout] = "اشترِ الآن".
  Future<void> _addToCart({required bool checkout}) async {
    if (_adding) return;
    _adding = true;
    try {
      final added = await clubAddToCart(
        context,
        widget.listing,
        price: _price,
        quantity: _qty,
        from: clubRectOf(_imageKey),
      );
      if (added && checkout && mounted) clubPush(context, '/club/cart', const ClubCartScreen());
    } finally {
      _adding = false;
    }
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
    final facts = <(String, String)>[
      ?(validity == null ? null : ('club.validity'.tr(), validity)),
      if (p.isPackage && p.washesCount > 0) ('club.washes'.tr(), '${p.washesCount}'),
      (
        'club.branches'.tr(),
        p.branchScope == BranchScope.single || center.branches.length <= 1
            ? 'club.oneBranch'.tr()
            : 'club.allBranches'.tr(namedArgs: {'n': '${center.branches.length}'}),
      ),
    ];
    return ClubInkScaffold(
      sheetPadding: const EdgeInsets.fromLTRB(22, 28, 22, 0),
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
          SizedBox(
            height: 180,
            child: Center(
              key: _imageKey,
              child: image.isEmpty
                  ? Container(
                      width: 136,
                      height: 136,
                      decoration: const BoxDecoration(color: Club.inkSoft, shape: BoxShape.circle),
                      child: Icon(tone.icon, color: Club.lime, size: 72),
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.network(
                        image,
                        height: 150,
                        fit: BoxFit.contain,
                        cacheHeight: 450,
                        errorBuilder: (_, _, _) => Icon(tone.icon, color: Club.lime, size: 72),
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Text(p.name(lang), style: ClubText.h1.copyWith(fontSize: 22)),
          if (p.brand.isNotEmpty) Text(p.brand, style: ClubText.small.copyWith(fontSize: 13)),
          if (p.description(lang).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(p.description(lang), style: ClubText.small.copyWith(fontSize: 13, height: 1.7)),
          ],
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
          const SizedBox(height: 16),
          _FactsGrid(facts: facts),
          if (!p.isPackage && maxQty > 1) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text('club.quantity'.tr(), style: ClubText.bodyBold)),
                _Stepper(
                  value: _qty,
                  max: maxQty,
                  onChanged: (v) => setState(() => _qty = v),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(
            p.isPackage ? 'club.packageHowTo'.tr() : 'club.productHowTo'.tr(),
            style: ClubText.small.copyWith(fontSize: 12, height: 1.7),
          ),
        ],
      ),
      bottom: Row(
        children: [
          if (total != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (clubOriginal(p, price) case final o? when _qty == 1)
                  Text(
                    '$o ${'club.sar'.tr()}',
                    style: ClubText.small.copyWith(color: Club.faint, decoration: TextDecoration.lineThrough),
                  ),
                ClubPrice(formatPrice(total), style: ClubText.h1.copyWith(fontSize: 20)),
                if (p.stockLeft case final n?)
                  Text('club.stockLeft'.tr(namedArgs: {'n': '$n'}), style: ClubText.small.copyWith(color: Club.warnText)),
              ],
            ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'club.addToCart'.tr(),
            child: SizedBox(
              width: 56,
              height: 56,
              child: OutlinedButton(
                onPressed: price == null || p.soldOut || !center.wash.isOpen ? null : () => _addToCart(checkout: false),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                  side: BorderSide(color: Club.strong, width: 1.5),
                  foregroundColor: Club.strong,
                ),
                child: const Icon(Icons.add_shopping_cart_rounded),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClubPrimaryButton(
              label: p.soldOut
                  ? 'club.soldOut'.tr()
                  : p.isPackage
                  ? 'club.buyPackage'.tr()
                  : 'club.buyProduct'.tr(),
              onPressed: price == null || p.soldOut || !center.wash.isOpen ? null : () => _addToCart(checkout: true),
            ),
          ),
        ],
      ),
    );
  }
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

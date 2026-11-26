import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/customer/customer_widgets.dart' show distanceLabel;
import '../screens/customer/marketplace_widgets.dart';
import '../services/wash_discovery_service.dart';
import 'v2_item_screen.dart';
import 'v2_theme.dart';
import 'v2_widgets.dart';

void v2OpenCenter(BuildContext context, NearbyWash center) =>
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/v2/center'),
        builder: (_) => Theme(
          data: V2.theme(Theme.of(context)),
          child: V2CenterScreen(center: center),
        ),
      ),
    );

/// صفحة المركز: الغلاف + الاسم + اتصال/اتجاهات + فلتر بالفئة + شبكة
/// اللي بيبيعه.
class V2CenterScreen extends StatefulWidget {
  const V2CenterScreen({super.key, required this.center});

  final NearbyWash center;

  @override
  State<V2CenterScreen> createState() => _V2CenterScreenState();
}

class _V2CenterScreenState extends State<V2CenterScreen> {
  String? _category;

  Future<void> _launch(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final center = widget.center;
    final w = center.wash;
    final groups = groupByCategory(center.items);
    final branch = center.nearestBranch;
    final shown = [
      for (final p in center.items)
        if (_category == null || p.serviceCategory == _category)
          PackageListing(package: p, wash: center),
    ];
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: V2.bg,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          // ---------- الغلاف ----------
          SizedBox(
            height: 200 + top,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: V2.tile,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(30),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: w.coverUrl.isNotEmpty
                        ? Image.network(w.coverUrl, fit: BoxFit.cover)
                        : Icon(
                            Icons.storefront_rounded,
                            size: 70,
                            color: V2.muted,
                          ),
                  ),
                ),
                PositionedDirectional(
                  top: top + 8,
                  start: 14,
                  child: V2IconButton(
                    icon: Directionality.of(context) == TextDirection.rtl
                        ? Icons.arrow_forward_rounded
                        : Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(V2.gutter, 16, V2.gutter, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: V2.tile,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: w.logoUrl.isNotEmpty
                          ? Image.network(w.logoUrl, fit: BoxFit.cover)
                          : Text(
                              w.name.isEmpty ? '?' : w.name.characters.first,
                              style: V2.h2,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(w.name, style: V2.h1.copyWith(fontSize: 19)),
                          Text(
                            [
                              (w.isOpen ? 'v2.openNow' : 'v2.closedNow').tr(),
                              if (center.distanceKm != null)
                                distanceLabel(center.distanceKm!),
                              if (branch != null) branch.name,
                            ].join(' • '),
                            style: V2.small,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (w.description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(w.description, style: V2.body),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (w.phone.isNotEmpty) ...[
                      Expanded(
                        child: ElevatedButton.icon(
                          style: V2.primary(height: 48),
                          onPressed: () =>
                              _launch(Uri(scheme: 'tel', path: w.phone)),
                          icon: const Icon(Icons.call_outlined, size: 18),
                          label: Text('customer.call'.tr()),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    if (branch != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          style: V2.outline(height: 48),
                          onPressed: () => _launch(
                            Uri.parse(
                              'https://www.google.com/maps/dir/?api=1&destination=${branch.latitude},${branch.longitude}',
                            ),
                          ),
                          icon: const Icon(Icons.directions_outlined, size: 18),
                          label: Text('customer.directions'.tr()),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // ---------- فلتر الفئات ----------
          if (groups.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
                  children: [
                    _Tab(
                      label: 'customer.allCategories'.tr(),
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    for (final c in groups.keys)
                      _Tab(
                        label: categoryLabel(c, lang),
                        selected: _category == c,
                        onTap: () => setState(() => _category = c),
                      ),
                  ],
                ),
              ),
            ),
          V2Section('v2.whatTheySell'.tr(namedArgs: {'n': '${shown.length}'})),
          V2ProductGrid(items: shown, onTap: (l) => v2OpenItem(context, l)),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? V2.selected : V2.tile,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: V2.font,
            color: selected ? V2.onSelected : V2.ink,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    ),
  );
}

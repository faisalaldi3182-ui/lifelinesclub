import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/car_wash_models.dart';
import '../../services/wash_discovery_service.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'discover_cards.dart';
import 'package_details_screen.dart';
import 'marketplace_widgets.dart';

enum _Tab { packages, branches, about }

/// بروفايل المغسلة للعميل: غلاف، لوجو دائري نازل عليه، البيانات وأزرار
/// سريعة، وبعدين تبويبات الباقات / الفروع / عن المغسلة.
class WashDetailsScreen extends StatefulWidget {
  const WashDetailsScreen({super.key, required this.item});

  final NearbyWash item;

  @override
  State<WashDetailsScreen> createState() => _WashDetailsScreenState();
}

class _WashDetailsScreenState extends State<WashDetailsScreen> {
  _Tab _tab = _Tab.packages;

  static const double _coverHeight = 160;
  static const double _logoSize = 76;

  NearbyWash get item => widget.item;

  Future<void> _open(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw Exception('cannot open $uri');
      }
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'customer.openFailed'.tr(), error: true);
      }
    }
  }

  Uri _directions(WashBranch b) => Uri.parse(
    'https://www.google.com/maps/dir/?api=1&destination=${b.latitude},${b.longitude}',
  );

  void _share() {
    final branch = item.nearestBranch;
    SharePlus.instance.share(
      ShareParams(
        text: [
          'washProfile.shareText'.tr(namedArgs: {'name': item.wash.name}),
          if (branch != null)
            'https://maps.google.com/?q=${branch.latitude},${branch.longitude}',
        ].join('\n'),
      ),
    );
  }

  void _openPackage(WashPackage package) => Navigator.of(context).push(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/package_details'),
      builder: (_) => PackageDetailsScreen(
        package: package,
        wash: item,
        fromWashScreen: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      // الأزرار عايمة فوق الغلاف — الغلاف واللوجو جزء من المحتوى
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: CRoundButton(
          icon: backIcon(context),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          CRoundButton(
            icon: Icons.ios_share_rounded,
            tooltip: 'washProfile.share'.tr(),
            onPressed: _share,
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildCover()),
          SliverToBoxAdapter(child: _buildIdentity()),
          SliverToBoxAdapter(child: _buildTabs()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 14, CUi.gutter, 40),
            sliver: SliverList.list(
              children: switch (_tab) {
                _Tab.packages => _buildPackages(),
                _Tab.branches => _buildBranches(),
                _Tab.about => _buildAbout(),
              },
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // الهوية: اللوجو النازل على الغلاف + الاسم + الأزرار + الأرقام
  // ---------------------------------------------------------------------

  Widget _buildCover() {
    final wash = item.wash;
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: _coverHeight + top + _logoSize / 2,
      child: Stack(
        children: [
          SizedBox(
            height: _coverHeight + top,
            width: double.infinity,
            child: WashCover(url: wash.coverUrl, name: wash.name),
          ),
          PositionedDirectional(
            start: CUi.gutter,
            bottom: 0,
            child: WashLogo(
              url: wash.logoUrl,
              name: wash.name,
              size: _logoSize,
              circle: true,
              borderColor: WashUi.bg,
            ),
          ),
          PositionedDirectional(
            end: CUi.gutter,
            bottom: 6,
            child: OpenPill(isOpen: wash.isOpen),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentity() {
    final wash = item.wash;
    final min = item.minPrice;
    return Padding(
      padding: const EdgeInsets.fromLTRB(CUi.gutter, 10, CUi.gutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: Text(wash.name, style: CText.page)),
              const SizedBox(width: 6),
              const Icon(Icons.verified_rounded, color: WashUi.neon, size: 18),
            ],
          ),
          MetaLine([
            if (item.distanceKm != null)
              'washProfile.nearestBranch'.tr(
                namedArgs: {'distance': distanceLabel(item.distanceKm!)},
              ),
            if (item.nearestBranch != null) item.nearestBranch!.name,
          ]),
          if (wash.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              wash.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CText.body,
            ),
          ],
          if (!wash.isOpen) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: WashUi.warning.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(CUi.radiusSm),
              ),
              child: Text(
                'customer.closedNotice'.tr(),
                style: CText.caption.copyWith(color: WashUi.warning),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              if (wash.phone.isNotEmpty) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: CUi.primary(height: 42),
                    onPressed: () =>
                        _open(Uri(scheme: 'tel', path: wash.phone)),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: Text('customer.call'.tr()),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (item.nearestBranch != null)
                Expanded(
                  child: OutlinedButton.icon(
                    style: CUi.outline(height: 42),
                    onPressed: () => _open(_directions(item.nearestBranch!)),
                    icon: const Icon(Icons.directions_outlined, size: 18),
                    label: Text('customer.directions'.tr()),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          // الأرقام في شريط واحد مقسوم
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: CUi.card(),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _Stat(
                    value: '${item.items.length}',
                    label: 'washProfile.statPackages'.tr(),
                  ),
                  const VerticalDivider(width: 1, color: CUi.line),
                  _Stat(
                    value: '${item.branches.length}',
                    label: 'washProfile.statBranches'.tr(),
                  ),
                  const VerticalDivider(width: 1, color: CUi.line),
                  _Stat(
                    value: min == null ? '—' : formatPrice(min),
                    label: 'washProfile.statFrom'.tr(),
                    highlight: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    Widget tab(_Tab value, String label) {
      final selected = _tab == value;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() => _tab = value),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? WashUi.neon : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? Colors.white : WashUi.dim,
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CUi.line)),
      ),
      child: Row(
        children: [
          tab(
            _Tab.packages,
            'washProfile.tabPackages'.tr(
              namedArgs: {'n': '${item.items.length}'},
            ),
          ),
          tab(
            _Tab.branches,
            'washProfile.tabBranches'.tr(
              namedArgs: {'n': '${item.branches.length}'},
            ),
          ),
          tab(_Tab.about, 'washProfile.tabAbout'.tr()),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------
  // التبويبات
  // ---------------------------------------------------------------------

  List<Widget> _buildPackages() => [
    for (final package in item.packages)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: PackageOfferCard(
          package: package,
          branchesCount: item.branches.length,
          onTap: () => _openPackage(package),
        ),
      ),
    // منتجات وعروض المركز (زيوت / كفرات ...) متقسمة بالفئة
    for (final group in groupByCategory(item.otherItems).entries) ...[
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Text(
          categoryLabel(group.key, context.locale.languageCode),
          style: CText.section,
        ),
      ),
      for (final p in group.value)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ItemTile(
            listing: PackageListing(package: p, wash: item),
            showCenter: false,
            onTap: () => openItem(
              context,
              PackageListing(package: p, wash: item),
              fromWashScreen: true,
            ),
          ),
        ),
    ],
  ];

  List<Widget> _buildBranches() {
    final position = item.position;
    final points = [
      for (final b in item.branches) LatLng(b.latitude, b.longitude),
    ];
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(CUi.radius),
        child: SizedBox(
          height: 180,
          child: FlutterMap(
            options: MapOptions(
              initialCameraFit: points.length > 1
                  ? CameraFit.coordinates(
                      coordinates: points,
                      padding: const EdgeInsets.all(48),
                    )
                  : null,
              initialCenter: points.first,
              initialZoom: 14,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.lifelinesclub.app',
              ),
              MarkerLayer(
                markers: [
                  for (final p in points)
                    Marker(
                      point: p,
                      width: 36,
                      height: 36,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on,
                        color: WashUi.neon,
                        size: 36,
                        shadows: [Shadow(blurRadius: 4)],
                      ),
                    ),
                  if (position != null)
                    Marker(
                      point: LatLng(position.latitude, position.longitude),
                      width: 18,
                      height: 18,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blueAccent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      for (final branch in item.branches)
        _BranchCard(
          branch: branch,
          distanceKm: item.distanceTo(branch),
          isNearest:
              branch.id == item.nearestBranch?.id && item.branches.length > 1,
          onDirections: () => _open(_directions(branch)),
          onCall: branch.phone.isEmpty
              ? null
              : () => _open(Uri(scheme: 'tel', path: branch.phone)),
        ),
    ];
  }

  List<Widget> _buildAbout() {
    final wash = item.wash;
    return [
      if (wash.description.isNotEmpty)
        _AboutBlock(
          title: 'washProfile.aboutTitle'.tr(),
          child: Text(wash.description, style: CText.body),
        ),
      if (wash.phone.isNotEmpty)
        _AboutBlock(
          title: 'washProfile.contact'.tr(),
          child: InkWell(
            onTap: () => _open(Uri(scheme: 'tel', path: wash.phone)),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(wash.phone, style: CText.link.copyWith(fontSize: 14)),
            ),
          ),
        ),
      _AboutBlock(
        title: 'washProfile.hours'.tr(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final b in item.branches)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(b.name, style: CText.body)),
                    Text(
                      b.workingHours.isEmpty ? '—' : b.workingHours,
                      style: CText.caption,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlight ? WashUi.neon : Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(label, style: CText.micro),
        ],
      ),
    );
  }
}

/// كارت باقة في بروفايل المغسلة: عدد الغسلات، الاسم، الأسعار لكل حجم،
/// والسعر وزرار اختيار.
class PackageOfferCard extends StatelessWidget {
  const PackageOfferCard({
    super.key,
    required this.package,
    required this.branchesCount,
    required this.onTap,
  });

  final WashPackage package;
  final int branchesCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final description = package.description(languageCode);
    final min = package.minPrice;
    final perWash = perWashPrice(package);

    return Material(
      color: WashUi.card,
      shape: CUi.shape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WashesChip(count: package.washesCount),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(package.name(languageCode), style: CText.title),
                        const SizedBox(height: 2),
                        MetaLine([
                          'carWash.category.${package.category.name}'.tr(),
                          validityLabel(package),
                          package.branchScope == BranchScope.single
                              ? 'washProfile.oneBranch'.tr()
                              : branchesCount > 1
                              ? 'washProfile.allBranches'.tr()
                              : '',
                          if (package.requiresPlate) 'washProfile.oneCar'.tr(),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CText.body.copyWith(fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in package.prices)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: WashUi.field,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${p.size.labelKey.tr()}  ',
                              style: CText.micro,
                            ),
                            TextSpan(
                              text: formatPrice(p.price),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: CUi.line),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (min != null) PriceFrom(price: min),
                        if (perWash != null)
                          Text(
                            'discover.perWashShort'.tr(
                              namedArgs: {'price': formatPerWash(perWash)},
                            ),
                            style: CText.micro,
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: ElevatedButton(
                      onPressed: onTap,
                      style: CUi.primary(height: 36).copyWith(
                        minimumSize: const WidgetStatePropertyAll(Size(88, 36)),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 18),
                        ),
                      ),
                      child: Text('washProfile.choose'.tr()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.branch,
    required this.distanceKm,
    required this.isNearest,
    required this.onDirections,
    required this.onCall,
  });

  final WashBranch branch;
  final double? distanceKm;
  final bool isNearest;
  final VoidCallback onDirections;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: CUi.card(
        border: isNearest ? WashUi.neon.withValues(alpha: 0.35) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: WashUi.field,
              borderRadius: BorderRadius.circular(CUi.radiusSm),
            ),
            child: const Icon(
              Icons.storefront_outlined,
              color: WashUi.neon,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        branch.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.title,
                      ),
                    ),
                    if (isNearest) ...[
                      const SizedBox(width: 6),
                      Text(
                        'washProfile.nearest'.tr(),
                        style: CText.micro.copyWith(color: WashUi.neon),
                      ),
                    ],
                  ],
                ),
                MetaLine([
                  if (distanceKm != null) distanceLabel(distanceKm!),
                  branch.workingHours,
                  branch.address,
                ]),
              ],
            ),
          ),
          const SizedBox(width: 6),
          _SmallIconButton(
            icon: Icons.directions_outlined,
            tooltip: 'customer.directions'.tr(),
            onPressed: onDirections,
          ),
          if (onCall != null) ...[
            const SizedBox(width: 6),
            _SmallIconButton(
              icon: Icons.call_outlined,
              tooltip: 'customer.call'.tr(),
              onPressed: onCall!,
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  const _SmallIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(side: BorderSide(color: Color(0x29FFFFFF))),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class _AboutBlock extends StatelessWidget {
  const _AboutBlock({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: CUi.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: CText.caption),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

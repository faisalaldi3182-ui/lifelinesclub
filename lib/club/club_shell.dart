import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'club_cart.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/dynamic_banner_slider.dart' show BannerLinks;
import 'club_data.dart';
import 'club_items.dart';
import 'club_rating.dart';
import 'club_home.dart';
import 'club_orders.dart';
import 'club_packages.dart';
import 'club_profile.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// واجهة العميل الجديدة: الرئيسية ← باقاتي ← طلباتي ← حسابي.
class ClubShell extends StatefulWidget {
  const ClubShell({
    super.key,
    required this.userName,
    required this.profileTab,
    this.data,
  });

  final String userName;

  /// شاشة الحساب الكاملة القديمة (الإعدادات واللغة والخروج) — بتتفتح من
  /// "حسابي" لحد ما كل أجزائها تتنقل للشكل الجديد.
  final Widget profileTab;

  /// للاختبارات بس.
  final ClubData? data;

  @override
  State<ClubShell> createState() => _ClubShellState();
}

class _ClubShellState extends State<ClubShell> {
  late final ClubData _data = widget.data ?? ClubData();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    Club.loadMode();
    BannerLinks.handler = _openAppLink;
    if (widget.data == null) {
      _data.start();
      WidgetsBinding.instance.addPostFrameCallback((_) => _askForRating());
    }
  }

  /// روابط البنرات جوه التطبيق: `lifelines://center/<id>` و
  /// `lifelines://item/<centerId>/<itemId>`. بيرجّع false لو الرابط مش معروف.
  bool _openAppLink(BuildContext context, Uri uri) {
    final kind = uri.host;
    final parts = uri.pathSegments;
    if (kind != 'center' && kind != 'item') return false;
    if (parts.isEmpty || (kind == 'item' && parts.length < 2)) return false;
    () async {
      final washId = parts.first;
      var wash = _data.catalog.washes.where((w) => w.wash.id == washId).firstOrNull;
      try {
        wash ??= await WashDiscoveryService().loadWash(washId);
      } catch (_) {}
      if (wash == null || !context.mounted) return;
      if (kind == 'center') {
        clubOpenCenter(context, wash);
        return;
      }
      final item = wash.items.where((p) => p.id == parts[1]).firstOrNull;
      if (item == null) {
        clubOpenCenter(context, wash);
      } else {
        clubOpenListing(context, PackageListing(package: item, wash: wash));
      }
    }();
    return true;
  }

  /// آخر زيارة ما اتقيّمتش ← نطلب التقييم مرة.
  Future<void> _askForRating() async {
    if (_data.isGuest) return;
    try {
      final visit = await const RatingService().pending();
      if (visit == null || !mounted) return;
      await showClubRatingSheet(context, visit);
    } catch (e) {
      debugPrint('⚠️ [Club] rating: $e');
    }
  }

  @override
  void dispose() {
    if (BannerLinks.handler == _openAppLink) BannerLinks.handler = null;
    if (widget.data == null) _data.dispose();
    super.dispose();
  }

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: Club.mode,
    builder: (context, _, _) {
      // فاتح / داكن (أو حسب الجهاز) — لازم قبل أي لون
      Club.resolve(context);
      // مفتاح بالوضع: تغييره بيعيد رسم كل التبويبات بالألوان الجديدة
      return KeyedSubtree(key: ValueKey(Club.isDark), child: _build(context));
    },
  );

  Widget _build(BuildContext context) {
    context.locale;
    final pages = [
      ClubHome(userName: widget.userName, onOpenPackages: () => _select(1)),
      const ClubMyPackages(),
      const ClubOrders(),
      ClubProfile(userName: widget.userName, legacyProfile: widget.profileTab),
    ];
    return ClubScope(
      data: _data,
      child: Theme(
        data: Club.theme(Theme.of(context)),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: Club.overlay,
          child: Scaffold(
            backgroundColor: Club.bg,
            body: IndexedStack(index: _index, children: pages),
            bottomNavigationBar: ClubNavBar(
              index: _index,
              onSelected: _select,
              items: [
                (icon: Icons.home_rounded, label: 'club.navHome'.tr()),
                (icon: Icons.credit_card_rounded, label: 'club.navPackages'.tr()),
                (icon: Icons.shopping_bag_outlined, label: 'club.navOrders'.tr()),
                (icon: Icons.person_outline_rounded, label: 'club.navAccount'.tr()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

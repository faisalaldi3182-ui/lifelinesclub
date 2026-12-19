import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../models/vehicle.dart';
import '../models/wash_card.dart';
import '../screens/customer/car_make_logo.dart';
import '../screens/customer/my_details_screen.dart';
import '../screens/customer/my_invoices_screen.dart';
import '../screens/customer/vehicles.dart';
import '../screens/notifications_screen.dart';
import '../services/wash_discovery_service.dart';
import '../v2/app_v2.dart';
import '../v2/v2_favorites.dart';
import '../widgets/guest_gate.dart';
import 'club_checkout.dart';
import 'club_booking.dart';
import 'club_data.dart';
import 'club_items.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// حسابي: بيانات العميل + أرقامه، وقائمة سياراتي/المفضلة/فواتيري/...
class ClubProfile extends StatelessWidget {
  const ClubProfile({super.key, required this.userName, required this.legacyProfile});

  final String userName;
  final Widget legacyProfile;

  void _open(BuildContext context, String name, Widget screen) {
    if (!ensureSignedIn(context)) return;
    clubPush(context, name, screen);
  }

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    final user = FirebaseAuth.instance.currentUser;
    final now = DateTime.now();
    final activePackages = [
      for (final c in data.cards)
        if (!c.isVoucher && c.statusAt(now) == WashCardStatus.active) c,
    ].length;
    final used = data.cards
        .where((c) => !c.isVoucher)
        .fold<int>(0, (sum, c) => sum + (c.washesTotal - c.washesRemaining).clamp(0, 1 << 20));
    final name = userName.trim().isEmpty ? 'club.guest'.tr() : userName.trim();
    final top = MediaQuery.paddingOf(context).top;

    final menu = <(IconData, String, VoidCallback, String?)>[
      (
        Icons.favorite_border_rounded,
        'club.favorites'.tr(),
        () => _open(context, '/club/favorites', const ClubFavoritesScreen()),
        null,
      ),
      (
        Icons.event_outlined,
        'club.appointments'.tr(),
        () => _open(context, '/club/appointments', const ClubAppointmentsScreen()),
        null,
      ),
      (
        Icons.receipt_long_outlined,
        'club.myInvoices'.tr(),
        () => _open(context, '/club/invoices', const MyInvoicesScreen()),
        null,
      ),
      (
        Icons.badge_outlined,
        'club.myDetails'.tr(),
        () => _open(context, '/club/details', const MyDetailsScreen()),
        null,
      ),
      (
        Icons.notifications_none_rounded,
        'club.notifications'.tr(),
        () {
          if (!ensureSignedIn(context)) return;
          clubPush(
            context,
            '/notifications',
            NotificationsScreen(userId: user!.uid, userRole: 'customer', joinedAt: user.metadata.creationTime),
          );
        },
        null,
      ),
      (
        Icons.dark_mode_outlined,
        'club.appearance'.tr(),
        () => _pickAppearance(context),
        switch (Club.mode.value) {
          ThemeMode.light => 'club.themeLight'.tr(),
          ThemeMode.dark => 'club.themeDark'.tr(),
          ThemeMode.system => 'club.themeSystem'.tr(),
        },
      ),
      (
        Icons.settings_outlined,
        'club.settings'.tr(),
        () => Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: '/club/settings'),
            builder: (_) => Scaffold(
              appBar: AppBar(title: Text('club.settings'.tr())),
              body: legacyProfile,
            ),
          ),
        ),
        null,
      ),
    ];

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              ClubCurvedHeader(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
                child: Text('club.navAccount'.tr(), style: ClubText.h1.copyWith(color: Colors.white)),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, top + 70, 20, 0),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Club.surface,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: Club.shadow, blurRadius: 20, offset: const Offset(0, 6))],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          ClubLogo(
                            name: name,
                            size: 56,
                            circle: true,
                            tone: (bg: Club.lime, fg: Club.ink, icon: Icons.person),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: ClubText.title),
                                if ((user?.phoneNumber ?? '').isNotEmpty)
                                  Text(
                                    user!.phoneNumber!,
                                    textDirection: TextDirection.ltr,
                                    style: ClubText.small.copyWith(fontSize: 13),
                                  ),
                              ],
                            ),
                          ),
                          if (data.isGuest)
                            TextButton(onPressed: () => ensureSignedIn(context), child: Text('club.signIn'.tr())),
                        ],
                      ),
                      if (!data.isGuest) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _stat('$activePackages', 'club.activePackagesStat'.tr()),
                            const SizedBox(width: 8),
                            _stat('$used', 'club.washesSoFar'.tr()),
                            const SizedBox(width: 8),
                            _stat('${data.vehicles.length}', 'club.carsStat'.tr(), highlight: true),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
            child: ClubSectionTitle(
              'club.myCars'.tr(),
              action: data.vehicles.isEmpty ? null : 'club.manageCars'.tr(),
              onAction: () => _open(context, '/club/cars', const MyVehiclesScreen()),
            ),
          ),
          const SizedBox(height: 8),
          _CarsRow(vehicles: data.vehicles, onOpen: () => _open(context, '/club/cars', const MyVehiclesScreen())),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Material(
              color: Club.surface,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, (icon, label, onTap, trailing)) in menu.indexed) ...[
                    if (i > 0) Divider(height: 1, indent: 52, color: Club.lineSoft),
                    ListTile(
                      leading: Icon(icon, color: Club.strong),
                      title: Text(label, style: ClubText.body),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (trailing != null) Text(trailing, style: ClubText.small),
                          const SizedBox(width: 4),
                          Icon(
                            Directionality.of(context) == TextDirection.rtl
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            color: Club.faint,
                          ),
                        ],
                      ),
                      onTap: onTap,
                    ),
                  ],
                ],
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: AppV2.available,
            builder: (context, available, _) => !available || !AppV2.userChoice
                ? const SizedBox(height: 24)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: TextButton(
                      onPressed: () => AppV2.setEnabled(false),
                      child: Text(
                        'club.backToClassic'.tr(),
                        style: ClubText.small.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAppearance(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Club.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ClubHandle(),
            const SizedBox(height: 14),
            Text('club.appearance'.tr(), style: ClubText.title),
            const SizedBox(height: 8),
            for (final (m, icon, label) in [
              (ThemeMode.system, Icons.brightness_auto_rounded, 'club.themeSystem'.tr()),
              (ThemeMode.light, Icons.light_mode_outlined, 'club.themeLight'.tr()),
              (ThemeMode.dark, Icons.dark_mode_outlined, 'club.themeDark'.tr()),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon, color: Club.strong),
                title: Text(label, style: ClubText.body),
                trailing: Club.mode.value == m ? Icon(Icons.check_circle_rounded, color: Club.okDot) : null,
                onTap: () {
                  Navigator.of(sheet).pop();
                  Club.setMode(m);
                },
              ),
          ],
        ),
      ),
    ),
  );

  Widget _stat(String value, String label, {bool highlight = false}) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(color: highlight ? Club.okBg : Club.bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Text(value, style: ClubText.title.copyWith(color: highlight ? Club.okText : Club.text)),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ClubText.small.copyWith(fontSize: 11, color: highlight ? Club.okText : Club.muted),
          ),
        ],
      ),
    ),
  );
}

/// سيارات العميل كروت جنب بعض (الأساسية أول)، أو كارت إضافة.
class _CarsRow extends StatelessWidget {
  const _CarsRow({required this.vehicles, required this.onOpen});

  final List<Vehicle> vehicles;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    if (vehicles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
        child: ClubCard(
          border: false,
          onTap: onOpen,
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: Club.okBg, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.add_rounded, color: Club.okText),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('club.addYourCar'.tr(), style: ClubText.body)),
            ],
          ),
        ),
      );
    }
    final cars = [...vehicles.where((v) => v.isDefault), ...vehicles.where((v) => !v.isDefault)];
    final full = MediaQuery.sizeOf(context).width - Club.gutter * 2;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Club.gutter),
      child: Row(
        children: [
          for (final (i, v) in cars.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            SizedBox(
              width: cars.length == 1 ? full : (full - 10) / 2,
              child: ClubCard(
                onTap: onOpen,
                borderColor: i == 0 ? Club.strong : Club.line,
                borderWidth: i == 0 ? 1.5 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CarMakeLogo(makeKey: v.make, name: v.displayName(lang), size: 42),
                        const SizedBox(width: 6),
                        if (i == 0 && cars.length > 1)
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: ClubPill('club.mainCar'.tr(), background: Club.lime, color: Club.ink),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      v.displayName(lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.bodyBold.copyWith(fontSize: 15),
                    ),
                    Text(
                      v.size.labelKey.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ClubText.small.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// المفضلة: العناصر اللي العميل حطّ عليها قلب (من الكتالوج القريب).
class ClubFavoritesScreen extends StatelessWidget {
  const ClubFavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = ClubScope.of(context);
    return Scaffold(
      backgroundColor: Club.bg,
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: V2Favorites.keys,
        builder: (context, keys, _) {
          final items = <PackageListing>[
            for (final l in data.allListings)
              if (keys.contains(V2Favorites.keyOf(l.wash.wash.id, l.package.id))) l,
          ];
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: ClubCurvedHeader(
                  child: Row(
                    children: [
                      const ClubBackButton(),
                      Expanded(
                        child: Text(
                          'club.favorites'.tr(),
                          textAlign: TextAlign.center,
                          style: ClubText.title.copyWith(color: Colors.white),
                        ),
                      ),
                      const ClubCartButton(),
                    ],
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: ClubEmpty(
                    icon: Icons.favorite_border_rounded,
                    title: 'club.noFavorites'.tr(),
                    body: 'club.noFavoritesBody'.tr(),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Club.gutter, 18, Club.gutter, 32),
                  sliver: SliverGrid.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.6,
                    children: [for (final l in items) ClubProductCard(listing: l)],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart';
import 'wash_tax_screen.dart';
import 'wash_invoices_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/car_wash_models.dart';
import '../../services/car_wash_repository.dart';
import '../../services/wash_offer_service.dart';
import '../../models/wash_offer.dart' show OffersAccess;
import '../../widgets/info_tip.dart';
import 'branch_form_screen.dart';
import 'package_form_screen.dart';
import 'scan_card_screen.dart';
import 'wash_customers_screen.dart';
import 'wash_offers_screen.dart';
import 'wash_profile_form_screen.dart';
import 'wash_ui.dart';

/// "مغسلتي": بروفايل المغسلة اللي هيظهر للعملاء + فروعها + باقاتها.
class MyCarWashScreen extends StatefulWidget {
  const MyCarWashScreen({super.key});

  @override
  State<MyCarWashScreen> createState() => _MyCarWashScreenState();
}

class _MyCarWashScreenState extends State<MyCarWashScreen> {
  final _repository = CarWashRepository();
  final String _uid = FirebaseAuth.instance.currentUser!.uid;
  late final _profile = _repository.watchProfile(_uid);
  late final _branches = _repository.watchBranches(_uid);
  late final _packages = _repository.watchPackages(_uid);

  /// "عروض لعملائي": الإدارة فاتحة الموديول للمغسلة دي ومفعّلاه لها؟
  late final _offersAccess = WashOfferService().access();

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('carWash.title'.tr()),
      body: StreamBuilder<CarWashProfile?>(
        stream: _profile,
        builder: (context, profileSnap) {
          if (profileSnap.hasError) {
            return _Message('carWash.loadError'.tr());
          }
          if (!profileSnap.hasData &&
              profileSnap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          final profile = profileSnap.data;
          if (profile == null) {
            return _Onboarding(
              onStart: () => _open(const WashProfileFormScreen()),
            );
          }

          return StreamBuilder<List<WashBranch>>(
            stream: _branches,
            builder: (context, branchSnap) {
              final branches = branchSnap.data ?? const <WashBranch>[];
              return StreamBuilder<List<WashPackage>>(
                stream: _packages,
                builder: (context, packageSnap) {
                  final packages = packageSnap.data ?? const <WashPackage>[];
                  return _buildContent(profile, branches, packages);
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildContent(
    CarWashProfile profile,
    List<WashBranch> branches,
    List<WashPackage> packages,
  ) {
    final languageCode = context.locale.languageCode;
    final hasBranch = branches.any((b) => b.isActive);
    final hasPackage = packages.any((p) => p.isActive);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        _ProfileHeader(
          profile: profile,
          onEdit: () => _open(WashProfileFormScreen(existing: profile)),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          style: WashUi.primaryButton(),
          onPressed: () => _open(const ScanCardScreen()),
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: Text('scanCard.title'.tr()),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _open(const WashCustomersScreen()),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: Colors.white24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.people_alt_outlined, color: WashUi.neon),
          label: Text('washCustomers.title'.tr()),
        ),
        // عروض لعملائي: بتظهر بس لو الإدارة فعّلتها للمغسلة دي
        FutureBuilder<OffersAccess>(
          future: _offersAccess,
          builder: (context, snap) => snap.data?.wash != true
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: OutlinedButton.icon(
                    onPressed: () => _open(const WashOffersScreen()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(
                      Icons.campaign_rounded,
                      color: WashUi.neon,
                    ),
                    label: Text('washOffers.title'.tr()),
                  ),
                ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SmallAction(
                icon: Icons.receipt_long_outlined,
                label: 'washInvoices.title'.tr(),
                onTap: () => _open(const WashInvoicesScreen()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SmallAction(
                icon: Icons.account_balance_outlined,
                label: 'washTax.title'.tr(),
                onTap: () => _open(const WashTaxScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _StatusBanner(status: profile.status),
        const SizedBox(height: 12),
        if (!hasBranch || !hasPackage) ...[
          _Checklist(hasBranch: hasBranch, hasPackage: hasPackage),
          const SizedBox(height: 12),
        ],
        Container(
          decoration: BoxDecoration(
            color: WashUi.card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: SwitchListTile(
            value: profile.isOpen,
            activeThumbColor: WashUi.success,
            onChanged: (v) async {
              try {
                await _repository.setOpen(_uid, isOpen: v);
              } catch (_) {
                if (mounted) {
                  WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
                }
              }
            },
            secondary: Icon(
              profile.isOpen ? Icons.storefront_rounded : Icons.store_outlined,
              color: profile.isOpen ? WashUi.success : WashUi.dim,
            ),
            title: TitleWithInfo(
              title: profile.isOpen
                  ? 'carWash.openNow'.tr()
                  : 'carWash.closedNow'.tr(),
              info: 'carWash.openHint'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // ---------------- الفروع ----------------
        WashSectionTitle(
          'carWash.branches'.tr(namedArgs: {'count': '${branches.length}'}),
          action: TextButton.icon(
            onPressed: () => _open(const BranchFormScreen()),
            icon: const Icon(Icons.add_rounded, color: WashUi.neon),
            label: Text(
              'carWash.addBranch'.tr(),
              style: const TextStyle(color: WashUi.neon),
            ),
          ),
        ),
        if (branches.isEmpty)
          _EmptyCard('carWash.noBranches'.tr())
        else
          for (final branch in branches)
            _ItemCard(
              icon: Icons.store_mall_directory_outlined,
              title: branch.name,
              subtitle: branch.address,
              trailing: branch.isActive ? null : 'carWash.inactive'.tr(),
              onTap: () => _open(BranchFormScreen(existing: branch)),
            ),
        const SizedBox(height: 20),

        // ---------------- الباقات ----------------
        WashSectionTitle(
          'carWash.packages'.tr(namedArgs: {'count': '${packages.length}'}),
          action: TextButton.icon(
            onPressed: () =>
                _open(PackageFormScreen(branchesCount: branches.length)),
            icon: const Icon(Icons.add_rounded, color: WashUi.neon),
            label: Text(
              'carWash.addPackage'.tr(),
              style: const TextStyle(color: WashUi.neon),
            ),
          ),
        ),
        if (packages.isEmpty)
          _EmptyCard('carWash.noPackages'.tr())
        else
          for (final package in packages)
            _ItemCard(
              icon: Icons.local_car_wash_rounded,
              title: package.name(languageCode),
              subtitle: _packageSummary(package),
              trailing: package.isActive ? null : 'carWash.inactive'.tr(),
              onTap: () => _open(
                PackageFormScreen(
                  existing: package,
                  branchesCount: branches.length,
                ),
              ),
            ),
      ],
    );
  }

  String _packageSummary(WashPackage p) {
    final validity = p.validityUnit == ValidityUnit.months
        ? 'carWash.package.validityMonths'.tr(
            namedArgs: {'n': '${p.validityValue}'},
          )
        : 'carWash.package.validityDays'.tr(
            namedArgs: {'n': '${p.validityValue}'},
          );
    final min = p.minPrice;
    return [
      'carWash.package.washesSummary'.tr(namedArgs: {'n': '${p.washesCount}'}),
      validity,
      if (min != null)
        'carWash.package.fromPrice'.tr(
          namedArgs: {'price': min.toStringAsFixed(min % 1 == 0 ? 0 : 2)},
        ),
    ].join(' • ');
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile, required this.onEdit});

  final CarWashProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 110,
            decoration: BoxDecoration(
              color: WashUi.field,
              image: profile.coverUrl.isEmpty
                  ? null
                  : DecorationImage(
                      image: NetworkImage(profile.coverUrl),
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 56,
                    height: 56,
                    color: WashUi.field,
                    child: profile.logoUrl.isEmpty
                        ? const Icon(
                            Icons.storefront_rounded,
                            color: WashUi.neon,
                          )
                        : Image.network(profile.logoUrl, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (profile.description.isNotEmpty)
                        Text(
                          profile.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: WashUi.dim,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'carWash.editProfile'.tr(),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, color: WashUi.neon),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final WashStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, icon, title, body) = switch (status) {
      WashStatus.approved => (
        WashUi.success,
        Icons.verified_rounded,
        'carWash.status.approved'.tr(),
        'carWash.status.approvedBody'.tr(),
      ),
      WashStatus.suspended => (
        WashUi.danger,
        Icons.block_rounded,
        'carWash.status.suspended'.tr(),
        'carWash.status.suspendedBody'.tr(),
      ),
      WashStatus.pending => (
        WashUi.warning,
        Icons.hourglass_top_rounded,
        'carWash.status.pending'.tr(),
        'carWash.status.pendingBody'.tr(),
      ),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
          InfoTip(body, title: title, color: color),
        ],
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist({required this.hasBranch, required this.hasPackage});

  final bool hasBranch;
  final bool hasPackage;

  @override
  Widget build(BuildContext context) {
    Widget row(bool done, String label) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            color: done ? WashUi.success : WashUi.dim,
            size: 20,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(color: done ? WashUi.dim : Colors.white),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'carWash.checklistTitle'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          row(true, 'carWash.checklistProfile'.tr()),
          row(hasBranch, 'carWash.checklistBranch'.tr()),
          row(hasPackage, 'carWash.checklistPackage'.tr()),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inactive = trailing != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: WashUi.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: inactive ? WashUi.dim : WashUi.neon,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: inactive ? WashUi.dim : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: WashUi.dim,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      trailing!,
                      style: const TextStyle(color: WashUi.dim, fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: WashUi.dim, height: 1.5),
      ),
    );
  }
}

class _Onboarding extends StatelessWidget {
  const _Onboarding({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: WashUi.neon.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.storefront_rounded,
                color: WashUi.neon,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'carWash.onboardingTitle'.tr(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                InfoTip(
                  'carWash.onboardingBody'.tr(),
                  title: 'carWash.onboardingTitle'.tr(),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: WashUi.primaryButton(),
              onPressed: onStart,
              child: Text('carWash.onboardingStart'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(text, style: const TextStyle(color: WashUi.dim)),
  );
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(46),
      side: const BorderSide(color: Colors.white24),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    icon: Icon(icon, color: WashUi.neon, size: 20),
    label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

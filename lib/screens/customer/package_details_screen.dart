import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/vehicle_service.dart';
import '../../models/vehicle.dart';
import '../../models/car_wash_models.dart';
import '../../models/wash_offer.dart';
import '../../services/wash_offer_service.dart';
import '../../widgets/offer_widgets.dart';
import '../../services/wash_discovery_service.dart';
import '../../widgets/guest_gate.dart';
import '../my_wash/wash_ui.dart';
import 'checkout_sheet.dart';
import 'customer_ui.dart';
import 'customer_widgets.dart';
import 'discover_cards.dart';
import 'car_make_logo.dart';
import 'vehicles.dart';
import 'wallet_card.dart' show SoftNote;
import 'wash_details_screen.dart';

/// تفاصيل باقة: هيدر بألوان المغسلة، اختيار حجم العربية، ملخص السعر،
/// خطوات الاستخدام، وتفاصيل الباقة والمغسلة اللي بتقدمها.
class PackageDetailsScreen extends StatefulWidget {
  const PackageDetailsScreen({
    super.key,
    required this.package,
    required this.wash,
    this.fromWashScreen = false,
    this.offer,
  });

  final WashPackage package;
  final NearbyWash wash;

  /// جاي من عرض خصم من المغسلة — السعر بيظهر بعد الخصم.
  final WashOffer? offer;

  /// جاي من بروفايل المغسلة؟ كارت المغسلة يرجّع بدل ما يفتحها تاني.
  final bool fromWashScreen;

  @override
  State<PackageDetailsScreen> createState() => _PackageDetailsScreenState();
}

class _PackageDetailsScreenState extends State<PackageDetailsScreen> {
  late VehicleSize _size = widget.package.prices.first.size;

  /// السيارة المختارة من "سياراتي" (اختياري) — بتحدد الحجم واللوحة.
  Vehicle? _vehicle;
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  late final Stream<List<Vehicle>>? _vehicles = _uid == null
      ? null
      : VehicleService().watch(_uid);

  @override
  void initState() {
    super.initState();
    // السيارة الأساسية بتتختار لوحدها لو الباقة متاحة لحجمها
    final uid = _uid;
    if (uid != null) {
      VehicleService().watch(uid).first.then((list) {
        if (!mounted || _vehicle != null) return;
        for (final v in list) {
          if (v.isDefault && _offers(v)) return _pickVehicle(v);
        }
      }, onError: (_) {});
    }
  }

  /// السيارة دي ينفع لها الباقة؟ (سعر موحد أو حجمها متاح)
  bool _offers(Vehicle v) =>
      package.anySize || package.prices.any((p) => p.size == v.size);

  void _pickVehicle(Vehicle v) => setState(() {
    _vehicle = v;
    if (!package.anySize) _size = v.size;
  });

  Future<void> _addVehicle() async {
    if (!ensureSignedIn(context, messageKey: 'guest.buyPackageMessage')) {
      return;
    }
    final v = await showAddVehicleSheet(context);
    if (v != null && mounted && _offers(v)) _pickVehicle(v);
  }

  WashPackage get package => widget.package;
  NearbyWash get wash => widget.wash;

  double get _fullPrice =>
      package.prices.firstWhere((p) => p.size == _size).price;

  /// العرض: اللي جه بيه العميل، وإلا أحسن عرض ساري له على الباقة دي
  /// (بيتطبّق لوحده من غير ما يفتح الإشعار).
  WashOffer? get _offer {
    final given = widget.offer;
    if (given != null &&
        given.isLive &&
        given.appliesTo(package.id, size: _size.key)) {
      return given;
    }
    return OfferBook.bestFor(
      washId: wash.wash.id,
      packageId: package.id,
      size: _size.key,
      price: _fullPrice,
    );
  }

  double get _price => _offer?.discountedPrice(_fullPrice) ?? _fullPrice;

  /// سعر التقسيط (بعد العرض) — لو المغسلة حاطة سعر تقسيط مختلف عن الكاش.
  double? get _installmentPrice {
    final p = package.prices.firstWhere((p) => p.size == _size);
    if (!p.hasDistinctInstallment) return null;
    return _offer?.discountedPrice(p.installmentPrice!) ?? p.installmentPrice;
  }

  void _buy() {
    // الزائر يتصفح عادي، لكن الشراء لازم حساب
    if (!ensureSignedIn(context, messageKey: 'guest.buyPackageMessage')) {
      return;
    }
    showCheckoutSheet(
      context,
      package: package,
      wash: wash,
      size: _size,
      plate: _vehicle?.plate,
      vehicleId: _vehicle?.id,
      offer: _offer,
    );
  }

  void _openWash() {
    if (widget.fromWashScreen) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(settings: const RouteSettings(name: '/wash_details'), builder: (_) => WashDetailsScreen(item: wash)));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: OfferBook.live,
    builder: (context, _, _) => _buildPage(context),
  );

  Widget _buildPage(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final offer = _offer;
    final bonus = offer?.isBonus == true ? (offer!.bonusWashes ?? 0) : 0;
    final perWash = _price / (package.washesCount + bonus);
    final currency = 'carWash.currency'.tr();

    return Scaffold(
      backgroundColor: WashUi.bg,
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
      ),
      bottomNavigationBar: _BuyBar(
        price: _price,
        fullPrice: offer?.isDiscount == true ? _fullPrice : null,
        installmentPrice: _installmentPrice,
        bonusLabel: bonus > 0 ? offerGiftOf(offer!) : null,
        sizeLabel: _size.labelKey.tr(),
        onBuy: _buy,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Hero(package: package, wash: wash),
          Padding(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 16, CUi.gutter, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (offer != null) ...[
                  SoftNote(
                    icon: Icons.local_offer_rounded,
                    text: offer.isBonus
                        ? 'washOffer.appliedBonus'.tr(
                            namedArgs: {
                              'title': offer.title,
                              'n': '${package.washesCount + bonus}',
                            },
                          )
                        : 'washOffer.appliedNote'.tr(
                            namedArgs: {'title': offer.title},
                          ),
                    color: OfferTemplate.of(offer.template).accent,
                  ),
                  const SizedBox(height: 16),
                ],
                if (package.description(languageCode).isNotEmpty) ...[
                  Text(package.description(languageCode), style: CText.body),
                  const SizedBox(height: 20),
                ],

                // ---------- سيارتك ----------
                if (_vehicles != null) ...[
                  _VehiclePicker(
                    vehicles: _vehicles,
                    selected: _vehicle,
                    offers: _offers,
                    onPick: _pickVehicle,
                    onAdd: _addVehicle,
                  ),
                  const SizedBox(height: 18),
                ],

                // ---------- حجم السيارة ----------
                if (package.anySize)
                  SoftNote(
                    icon: Icons.all_inclusive_rounded,
                    text: 'customer.anySizeNote'.tr(),
                    color: WashUi.neon,
                  )
                else ...[
                  Text('customer.chooseSize'.tr(), style: CText.section),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: package.prices.length == 1 ? 1 : 2,
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: package.prices.length == 1 ? 5.5 : 2.7,
                    children: [
                      for (final p in package.prices)
                        _SizeOption(
                          price: p,
                          selected: p.size == _size,
                          onTap: () => setState(() {
                            _size = p.size;
                            if (_vehicle?.size != p.size) _vehicle = null;
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: CUi.card(),
                  child: Row(
                    children: [
                      Text('packageScreen.perWash'.tr(), style: CText.caption),
                      const Spacer(),
                      Text(
                        '${formatPerWash(perWash)} $currency',
                        style: CText.title,
                      ),
                    ],
                  ),
                ),

                // ---------- إزاي تستخدمها ----------
                const SizedBox(height: 24),
                Text('customer.howItWorks'.tr(), style: CText.section),
                const SizedBox(height: 12),
                _Step(
                  number: 1,
                  title: 'packageScreen.step1Title'.tr(),
                  body: 'packageScreen.step1Body'.tr(),
                ),
                _Step(
                  number: 2,
                  title: 'packageScreen.step2Title'.tr(),
                  body: 'packageScreen.step2Body'.tr(
                    namedArgs: {'n': '${package.washesCount}'},
                  ),
                ),
                _Step(
                  number: 3,
                  title: 'packageScreen.step3Title'.tr(),
                  body: 'packageScreen.step3Body'.tr(),
                  isLast: true,
                ),

                // ---------- تفاصيل ----------
                const SizedBox(height: 20),
                Container(
                  decoration: CUi.card(),
                  child: Column(
                    children: [
                      _Detail(
                        icon: Icons.event_available_outlined,
                        title: 'packageScreen.validity'.tr(),
                        value: 'customer.validityInfo'.tr(
                          namedArgs: {'validity': validityLabel(package)},
                        ),
                      ),
                      const Divider(height: 1, color: CUi.line, indent: 46),
                      _Detail(
                        icon: Icons.storefront_outlined,
                        title: 'packageScreen.where'.tr(),
                        value: package.branchScope == BranchScope.single
                            ? 'customer.scopeSingle'.tr()
                            : 'customer.scopeAll'.tr(
                                namedArgs: {'n': '${wash.branches.length}'},
                              ),
                      ),
                      if (package.requiresPlate) ...[
                        const Divider(height: 1, color: CUi.line, indent: 46),
                        _Detail(
                          icon: Icons.directions_car_outlined,
                          title: 'packageScreen.oneCar'.tr(),
                          value: 'customer.requiresPlate'.tr(),
                        ),
                      ],
                    ],
                  ),
                ),

                // ---------- المغسلة ----------
                const SizedBox(height: 24),
                Text('customer.providedBy'.tr(), style: CText.section),
                const SizedBox(height: 10),
                Material(
                  color: WashUi.card,
                  shape: CUi.shape(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _openWash,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          WashLogo(
                            url: wash.wash.logoUrl,
                            name: wash.wash.name,
                            size: 44,
                            circle: true,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  wash.wash.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CText.title,
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    OpenPill(isOpen: wash.wash.isOpen),
                                    if (wash.distanceKm != null) ...[
                                      const SizedBox(width: 10),
                                      Text(
                                        distanceLabel(wash.distanceKm!),
                                        style: CText.micro,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            languageCode == 'ar'
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            color: WashUi.dim,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// هيدر بألوان المغسلة: المغسلة + عدد الغسلات + الاسم + النوع والصلاحية.
class _Hero extends StatelessWidget {
  const _Hero({required this.package, required this.wash});

  final WashPackage package;
  final NearbyWash wash;

  @override
  Widget build(BuildContext context) {
    final colors = brandColors(wash.wash.name);
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(CUi.gutter, top + 60, CUi.gutter, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.first.withValues(alpha: 0.55), WashUi.bg],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              WashLogo(
                url: wash.wash.logoUrl,
                name: wash.wash.name,
                size: 22,
                circle: true,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  wash.wash.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CText.caption.copyWith(color: Colors.white),
                ),
              ),
              if (wash.distanceKm != null)
                Text(
                  distanceLabel(wash.distanceKm!),
                  style: CText.caption.copyWith(color: Colors.white70),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WashesBadge(count: package.washesCount, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      package.name(context.locale.languageCode),
                      style: CText.page,
                    ),
                    const SizedBox(height: 2),
                    MetaLine([
                      'carWash.category.${package.category.name}'.tr(),
                      validityLabel(package),
                    ], style: CText.caption.copyWith(color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SizeOption extends StatelessWidget {
  const _SizeOption({
    required this.price,
    required this.selected,
    required this.onTap,
  });

  final SizePrice price;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? WashUi.neon.withValues(alpha: 0.08) : WashUi.card,
      shape: CUi.shape(r: 12, border: selected ? WashUi.neon : CUi.line),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      price.size.labelKey.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CText.caption.copyWith(
                        color: selected ? Colors.white : CUi.textSoft,
                      ),
                    ),
                    Text(
                      '${formatPrice(price.price)} ${'carWash.currency'.tr()}',
                      style: TextStyle(
                        color: selected ? WashUi.neon : Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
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

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.body,
    this.isLast = false,
  });

  final int number;
  final String title;
  final String body;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: WashUi.neon, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$number',
                  style: const TextStyle(
                    color: WashUi.neon,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(child: Container(width: 1, color: CUi.line)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16, top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: CText.title.copyWith(fontSize: 13.5)),
                  Text(body, style: CText.caption.copyWith(height: 1.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: WashUi.neon, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: CText.title.copyWith(fontSize: 13.5)),
                Text(value, style: CText.caption.copyWith(height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuyBar extends StatelessWidget {
  const _BuyBar({
    required this.price,
    this.fullPrice,
    this.installmentPrice,
    this.bonusLabel,
    required this.sizeLabel,
    required this.onBuy,
  });

  final double price;

  /// السعر قبل خصم العرض (يظهر مشطوب).
  final double? fullPrice;

  /// سعر التقسيط لو مختلف عن الكاش (تابي / تمارا).
  final double? installmentPrice;

  /// "+2 غسلة هدية" من عرض المغسلة.
  final String? bonusLabel;
  final String sizeLabel;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WashUi.bg,
        border: Border(top: BorderSide(color: CUi.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CUi.gutter, 10, CUi.gutter, 10),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sizeLabel, style: CText.micro),
                  if (bonusLabel != null)
                    Text(
                      bonusLabel!,
                      style: CText.micro.copyWith(
                        color: WashUi.neon,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (fullPrice != null)
                    Text(
                      '${formatPrice(fullPrice!)} ${'carWash.currency'.tr()}',
                      style: CText.micro.copyWith(
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Text(
                    '${formatPrice(price)} ${'carWash.currency'.tr()}',
                    style: CText.price.copyWith(fontSize: 18),
                  ),
                  if (installmentPrice != null)
                    Text(
                      'packageScreen.installmentLine'.tr(
                        namedArgs: {
                          'price':
                              '${formatPrice(installmentPrice!)} ${'carWash.currency'.tr()}',
                        },
                      ),
                      style: CText.micro,
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  style: CUi.primary(),
                  onPressed: onBuy,
                  child: Text('customer.buy'.tr()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "سيارتك": سيارات العميل المسجّلة — اختيار واحدة بيحدد الحجم واللوحة.
class _VehiclePicker extends StatelessWidget {
  const _VehiclePicker({
    required this.vehicles,
    required this.selected,
    required this.offers,
    required this.onPick,
    required this.onAdd,
  });

  final Stream<List<Vehicle>> vehicles;
  final Vehicle? selected;
  final bool Function(Vehicle) offers;
  final ValueChanged<Vehicle> onPick;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Vehicle>>(
      stream: vehicles,
      builder: (context, snap) {
        final list = snap.data ?? const <Vehicle>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('vehicles.yourCar'.tr(), style: CText.section),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in list)
                  ChoiceChip(
                    avatar: v.make.isNotEmpty
                        ? CarMakeLogo(
                            makeKey: v.make,
                            name: v.makeName(context.locale.languageCode),
                            size: 22,
                          )
                        : Icon(
                            Icons.directions_car_rounded,
                            size: 18,
                            color: selected?.id == v.id
                                ? Colors.black
                                : WashUi.neon,
                          ),
                    label: Text(
                      offers(v)
                          ? '${v.displayName(context.locale.languageCode)} • ${v.plate}'
                          : '${v.displayName(context.locale.languageCode)} • ${'vehicles.notOffered'.tr()}',
                    ),
                    selected: selected?.id == v.id,
                    onSelected: offers(v) ? (_) => onPick(v) : null,
                    selectedColor: WashUi.neon,
                    backgroundColor: WashUi.field,
                    disabledColor: WashUi.field.withValues(alpha: 0.5),
                    labelStyle: TextStyle(
                      color: selected?.id == v.id
                          ? Colors.black
                          : offers(v)
                          ? Colors.white
                          : WashUi.dim,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide.none,
                    showCheckmark: false,
                  ),
                ActionChip(
                  avatar: const Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: WashUi.neon,
                  ),
                  label: Text('vehicles.add'.tr()),
                  onPressed: onAdd,
                  backgroundColor: WashUi.field,
                  labelStyle: const TextStyle(color: Colors.white),
                  side: BorderSide.none,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

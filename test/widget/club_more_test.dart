import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_booking.dart';
import 'package:lifeliensclub/club/club_cart.dart';
import 'package:lifeliensclub/club/club_checkout.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/club/club_item.dart';
import 'package:lifeliensclub/club/club_orders.dart';
import 'package:lifeliensclub/club/club_packages.dart';
import 'package:lifeliensclub/club/club_profile.dart';
import 'package:lifeliensclub/club/club_theme.dart';
import 'package:lifeliensclub/club/club_widgets.dart';
import 'package:lifeliensclub/core/guest_session.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/vehicle.dart';
import 'package:lifeliensclub/models/wash_card.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_test_helper.dart';
import '../support/club_demo.dart';
import 'test_localization_helper.dart';

const _preview = bool.fromEnvironment('PREVIEW');
const _dark = bool.fromEnvironment('DARK');
const _scale = int.fromEnvironment('SCALE', defaultValue: 100);
const _lang = String.fromEnvironment('LANG', defaultValue: 'ar');

WashCard _card(String id, String name, {required int left, int total = 5, int days = 18}) => WashCard(
  id: id,
  washId: 'w1',
  washName: 'مغسلة الاتحاد',
  washLogoUrl: '',
  packageNameAr: name,
  packageNameEn: name,
  size: null,
  plate: 'ABJ 1234',
  washesTotal: total,
  washesRemaining: left,
  branchScope: BranchScope.all,
  branchName: null,
  purchasedAt: DateTime.now(),
  expiresAt: DateTime.now().add(Duration(days: days)),
  rawStatus: 'active',
  qrToken: 't',
  shortCode: 'K7QM3XPA',
);

class _Orders extends ProductOrderService {
  _Orders(this.list);
  final List<ProductOrder> list;
  @override
  Stream<List<ProductOrder>> watchMine() => Stream.value(list);
}

class _Appts extends AppointmentService {
  _Appts({this.fail = false});
  final bool fail;
  final cancelled = <String>[];
  @override
  Stream<List<ClubAppointment>> watchMine() => fail
      ? Stream.error('down')
      : Stream.value([
          ClubAppointment({
            'id': 'a1', 'wash_name': 'لمعة', 'branch_name': 'حي الملقا', 'service': 'غسيل خارجي',
            'wash_phone': '0110000000', 'status': 'confirmed', 'starts_at': '2030-01-01T06:00:00Z',
            'latitude': 24.8, 'longitude': 46.6, //
          }),
          ClubAppointment({
            'id': 'a0',
            'wash_name': 'مركز قديم',
            'status': 'completed',
            'starts_at': '2020-01-01T06:00:00Z',
          }),
        ]);
  @override
  Future<void> cancel(String id) async => cancelled.add(id);
}

/// الخدمة، السلة، باقاتي، طلباتي، حسابي.
void main() {
  late ClubData data;

  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
    if (_dark) {
      SharedPreferences.setMockInitialValues({'club_theme_mode': 'dark'});
      Club.debugDark = true;
    }
    if (_preview) await loadClubFonts();
    GuestSession.isSignedInOverride = () => true;
    data = await clubDemoData(banner: false);
    WashPackage pkg(String id, String name, double price, {double? original}) => WashPackage(
      id: id,
      washId: 'w1',
      nameAr: name,
      nameEn: name,
      serviceCategory: 'wash',
      kind: ItemKind.package,
      washesCount: 4,
      originalPrice: original,
      validityValue: 30,
      validityUnit: ValidityUnit.days,
      descriptionAr: 'شفط المقاعد والأرضيات ومسح الطبلون والزجاج من الداخل.',
      descriptionEn: '',
      category: PackageCategory.other,
      branchScope: BranchScope.all,
      requiresPlate: false,
      isActive: true,
      prices: [SizePrice(VehicleSize.sedan, price), SizePrice(VehicleSize.suv, price + 20)],
      includes: const ['شفط المقاعد', 'تنظيف الزجاج'],
    );
    data.catalog = WashCatalog(
      washes: [
        NearbyWash(
          wash: const CarWashProfile(
            id: 'w1',
            name: 'مغسلة الاتحاد',
            description: '',
            phone: '',
            logoUrl: '',
            coverUrl: '',
            status: WashStatus.approved,
            isOpen: true,
          ),
          branches: data.catalog.washes.first.branches,
          packages: [pkg('p1', 'تنظيف داخلي', 65, original: 89), pkg('p2', 'غسيل خارجي', 25), pkg('p3', 'تلميع', 95)],
          nearestBranch: null,
          distanceKm: 1.8,
          position: null,
        ),
        ...data.catalog.washes,
      ],
      position: null,
    );
    data.cards = [_card('c1', 'باقة 5 غسلات', left: 3), _card('c2', 'باقة السنة', left: 30, total: 40, days: 90)];
    data.vehicles = const [
      Vehicle(
        id: 'v1',
        plate: 'ABJ 1234',
        size: VehicleSize.sedan,
        make: 'toyota',
        makeAr: 'تويوتا',
        makeEn: 'Toyota',
        model: 'Camry',
        isDefault: true,
      ),
      Vehicle(
        id: 'v2',
        plate: 'XYZ 99',
        size: VehicleSize.suv,
        make: 'gmc',
        makeAr: 'جي إم سي',
        makeEn: 'GMC',
        model: 'Yukon',
      ),
    ];
  });

  testWidgets('item, cart, packages, orders and account', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = _scale / 100;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);

    Future<void> shot(String name, {double height = 844}) async {
      if (!_preview) return;
      tester.view.physicalSize = Size(390, height);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          final image = (e.widget as Image).image;
          if (image is AssetImage || image is ResizeImage && image.imageProvider is AssetImage)
            await precacheImage(image, e);
        }
      });
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/new_${name}_$_lang${_dark ? '_dark' : ''}${_scale == 100 ? '' : '_$_scale'}.png'),
      );
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
    }

    final screen = ValueNotifier<Widget>(const SizedBox());
    await pumpLocalized(
      tester,
      ClubScope(
        data: data,
        child: ValueListenableBuilder<Widget>(
          valueListenable: screen,
          builder: (_, w, _) => Navigator(
            key: ValueKey(w),
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => w is SizedBox || w is ClubItemScreen || w is ClubCartScreen
                  ? w
                  : Scaffold(backgroundColor: Club.bg, body: w),
            ),
          ),
        ),
      ),
      locale: _lang == 'en' ? const Locale('en', 'US') : const Locale('ar', 'SA'),
    );
    Future<void> show(Widget w) async {
      screen.value = w;
      await tester.pumpAndSettle();
    }

    final listings = data.allListings.where((l) => l.wash.wash.isOpen).toList();
    final sale = listings.firstWhere(
      (l) => l.package.isPackage && (l.package.originalPrice ?? 0) > l.package.prices.first.price,
    );

    // الخدمة: السعر على الزر يتبع حجم السيارة
    await show(ClubItemScreen(listing: sale));
    await shot('4_item', height: 1300);
    if (_lang == 'ar') {
      String buy(int i) => 'اشترِ الآن • ${formatPrice(sale.package.prices[i].price)} ر.س';
      expect(find.text(buy(0)), findsOneWidget);
      final suv = find.text('${formatPrice(sale.package.prices[1].price)} ر.س').first;
      await tester.ensureVisible(suv);
      await tester.tap(suv);
      await tester.pumpAndSettle();
      expect(find.text(buy(1)), findsOneWidget);
    }

    // السلة: التوفير من السعر قبل الخصم، والمقترحات من نفس المركز ومش موجودة بالسلة
    ClubCart.clear();
    ClubCart.add(CartItem.from(sale, price: sale.package.prices.first));
    final other = listings.firstWhere((l) => l.wash.wash.id != sale.wash.wash.id && !l.package.isPackage);
    ClubCart.add(CartItem.from(other, price: other.package.prices.first));
    await show(const ClubCartScreen());
    await shot('5_cart', height: 1250);
    if (_lang == 'ar') {
      final lineSaving = sale.package.originalPrice! - sale.package.prices.first.price;
      final otherSaving = (other.package.originalPrice ?? 0) - other.package.prices.first.price;
      final saved = lineSaving + (otherSaving > 0 ? otherSaving : 0);
      expect(find.text('وفّرت ${formatPrice(saved)} ر.س في هالطلب'), findsOneWidget);
    }
    ClubCart.clear();

    // باقاتي
    await show(ClubMyPackages());
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('K7QM-3XPA'), findsOneWidget);
    await shot('6_packages', height: 1000);

    // طلباتي: الكل، فلتر، والإلغاء
    final product = listings.firstWhere((l) => !l.package.isPackage);
    ProductOrder order(String id, String status) => ProductOrder({
      'id': id, 'wash_id': product.wash.wash.id, 'wash_name': product.wash.wash.name,
      'package_name_ar': product.package.nameAr, 'service_category': product.package.serviceCategory,
      'amount': 140, 'quantity': 1, 'fulfillment_status': status, 'card_id': 'c9', 'paid_at': '2026-12-10T10:00:00Z', //
    });
    final appts = _Appts();
    final orders = _Orders([order('o1', 'contacted'), order('o2', 'completed'), order('o3', 'cancelled')]);
    await show(ClubOrders(service: orders, appointments: appts));
    await shot('7_orders', height: 1400);
    if (_lang == 'en') {
      await show(const ClubProfile(userName: 'Mohammed', legacyProfile: SizedBox()));
      await shot('8_account', height: 1100);
      return;
    }
    expect(find.text('الجارية'), findsOneWidget);
    await tester.tap(find.text('مواعيد'));
    await tester.pumpAndSettle();
    expect(find.byType(ClubAppointmentCard), findsNWidgets(2));
    expect(find.text('رمز الاستلام'), findsNothing);
    await tester.tap(find.text('إلغاء الموعد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء الموعد').last);
    await tester.pumpAndSettle();
    expect(appts.cancelled, ['a1']);
    await tester.tap(find.text('منتجات'));
    await tester.pumpAndSettle();
    expect(find.byType(ClubAppointmentCard), findsNothing);
    final again = find.text('اطلب مرة ثانية').first;
    await tester.ensureVisible(again);
    await tester.pumpAndSettle();
    expect(find.text('اطلب مرة ثانية'), findsWidgets);

    // مصدر واحد وقع: الباقي يظهر مع تنبيه، ولو كله فاضي رسالة وإعادة محاولة
    await show(ClubOrders(service: orders, appointments: _Appts(fail: true)));
    expect(find.textContaining('بعض طلباتك ما تحمّلت'), findsOneWidget);
    await show(ClubOrders(service: _Orders(const []), appointments: _Appts(fail: true)));
    expect(find.text('ما قدرنا نحمّل طلباتك'), findsOneWidget);
    expect(find.byType(ClubEmpty), findsOneWidget);

    // حسابي
    await show(const ClubProfile(userName: 'محمد العتيبي', legacyProfile: SizedBox()));
    expect(find.text('سياراتي'), findsOneWidget);
    expect(find.text('الأساسية'), findsOneWidget);
    await shot('8_account', height: 1100);
  });
}

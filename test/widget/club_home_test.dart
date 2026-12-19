import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_cart.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/club/club_items.dart';
import 'package:lifeliensclub/club/club_market.dart';
import 'package:lifeliensclub/club/club_shell.dart';
import 'package:lifeliensclub/core/guest_session.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/wash_card.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_test_helper.dart';
import '../support/club_demo.dart';
import 'test_localization_helper.dart';

const _preview = bool.fromEnvironment('PREVIEW');
const _dark = bool.fromEnvironment('DARK');
const _scale = int.fromEnvironment('SCALE', defaultValue: 100);
const _lang = String.fromEnvironment('LANG', defaultValue: 'ar');

WashPackage _package(String wash, String id, String name, double price, {double? original, String cat = 'wash', int sizes = 1}) =>
    WashPackage(
      id: id,
      washId: wash,
      nameAr: name,
      nameEn: name,
      serviceCategory: cat,
      kind: ItemKind.package,
      washesCount: 4,
      originalPrice: original,
      validityValue: 30,
      validityUnit: ValidityUnit.days,
      descriptionAr: '',
      descriptionEn: '',
      category: PackageCategory.other,
      branchScope: BranchScope.all,
      requiresPlate: false,
      isActive: true,
      prices: [
        SizePrice(sizes == 1 ? VehicleSize.any : VehicleSize.sedan, price),
        if (sizes > 1) SizePrice(VehicleSize.suv, price + 20),
      ],
    );

WashCard _card(String name, {required int left}) => WashCard(
  id: 'card_$name',
  washId: 'w1',
  washName: 'مغسلة الاتحاد',
  washLogoUrl: '',
  packageNameAr: name,
  packageNameEn: name,
  size: null,
  plate: null,
  washesTotal: 5,
  washesRemaining: left,
  branchScope: BranchScope.all,
  branchName: null,
  purchasedAt: DateTime.now(),
  expiresAt: DateTime.now().add(const Duration(days: 18)),
  rawStatus: 'active',
  qrToken: 't',
  shortCode: 'K7QM3XPA',
);

/// الرئيسية والقسم والمركز: البوسترات، "اطلب مرة ثانية"، الباقة العايمة، وشريط السلة.
void main() {
  late ClubData data;

  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
    if (_dark) SharedPreferences.setMockInitialValues({'club_theme_mode': 'dark'});
    if (_preview) await loadClubFonts();
    GuestSession.isSignedInOverride = () => true;
    data = await clubDemoData(banner: false);
    NearbyWash center(String id, String name, List<WashPackage> items, {bool booking = false, double? rating}) => NearbyWash(
      wash: CarWashProfile(
        id: id,
        name: name,
        description: '',
        phone: '',
        logoUrl: '',
        coverUrl: '',
        status: WashStatus.approved,
        isOpen: true,
        ratingAvg: rating,
        ratingCount: rating == null ? 0 : 126,
        bookingEnabled: booking,
      ),
      branches: [
        WashBranch(
          id: 'b_$id',
          washId: id,
          name: 'حي الملقا',
          address: '',
          latitude: 24.8,
          longitude: 46.6,
          phone: '',
          workingHours: '8ص - 11م',
          isActive: true,
          hasHours: booking,
        ),
      ],
      packages: items,
      nearestBranch: null,
      distanceKm: 1.8,
      position: null,
    );
    data.catalog = WashCatalog(
      washes: [
        center('w1', 'مغسلة الاتحاد', [
          _package('w1', 'p1', 'غسيل خارجي بالرغوة', 25),
          _package('w1', 'p2', 'تنظيف داخلي', 65, sizes: 2),
        ], rating: 4.8),
        center('w2', 'لمعة', [_package('w2', 'p3', 'تلميع خارجي', 95, original: 130)], rating: 4.7, booking: true),
        ...data.catalog.washes,
      ],
      position: null,
    );
    data.cards = [_card('غسيل خارجي بالرغوة', left: 3), _card('باقة ما عادت موجودة', left: 0)];
  });

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_preview) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        final image = (e.widget as Image).image;
        if (image is AssetImage) await precacheImage(image, e);
      }
    });
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/new_${name}_$_lang${_dark ? '_dark' : ''}${_scale == 100 ? '' : '_$_scale'}.png'),
    );
  }

  testWidgets('home, category, center and cart bar', (tester) async {
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = _scale / 100;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    await pumpLocalized(
      tester,
      ClubShell(userName: 'ahmed', profileTab: const SizedBox(), data: data),
      locale: _lang == 'en' ? const Locale('en', 'US') : const Locale('ar', 'SA'),
    );
    await shot(tester, '1_home');
    if (_lang == 'en') return;

    // بوستر الغسيل = أكبر خصم حقيقي، و"اطلب مرة ثانية" من مشترياته المتاحة بس
    expect(find.descendant(of: find.byType(ClubPoster), matching: find.text('خصم 29%')), findsWidgets);
    expect(find.text('اطلب مرة ثانية'), findsOneWidget);
    expect(clubBuyAgain(data).map((l) => l.package.id), ['p1']);
    expect(find.descendant(of: find.byType(ClubPackageBar), matching: find.text('متبقي 3 من 5')), findsOneWidget);
    expect(find.byType(ClubCenterCard), findsWidgets);

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    // القسم: مراكزه، وفلتر العروض
    await tester.tap(find.descendant(of: find.byType(ClubCategoryCircles), matching: find.text('غسيل')));
    await tester.pumpAndSettle();
    expect(find.byType(ClubCenterStrip), findsWidgets);
    await shot(tester, '2_category');
    expect(find.widgetWithText(ClubCenterStrip, 'مغسلة الاتحاد'), findsOneWidget);
    await tester.ensureVisible(find.text('عليها عروض'));
    await tester.tap(find.text('عليها عروض'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ClubCenterStrip, 'مغسلة الاتحاد'), findsNothing);
    expect(find.widgetWithText(ClubCenterStrip, 'لمعة'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خدمات ومنتجات'));
    await tester.pumpAndSettle();
    expect(find.byType(ClubProductCard), findsWidgets);
    await tester.tap(find.text('مراكز'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('الأقرب'));
    await tester.tap(find.text('الأقرب'));
    await tester.pumpAndSettle();

    // المركز: + يضيف والشريط يطلع بالمبلغ
    await tester.tap(find.widgetWithText(ClubCenterStrip, 'مغسلة الاتحاد'));
    await tester.pumpAndSettle();
    expect(find.byType(ClubMenuRow), findsNWidgets(2));
    expect(find.text('شوف السلة'), findsNothing);
    final row = find.widgetWithText(ClubMenuRow, 'غسيل خارجي بالرغوة');
    await tester.tap(find.descendant(of: row, matching: find.byIcon(Icons.add_rounded)));
    await tester.pumpAndSettle();
    expect(ClubCart.items.value.single.packageId, 'p1');
    expect(find.descendant(of: find.byType(ClubCartBar), matching: find.text('25 ر.س')), findsOneWidget);
    await shot(tester, '3_center');
    ClubCart.clear();
    tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
  });
}

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_booking.dart';
import 'package:lifeliensclub/club/club_cart.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/club/club_home_parts.dart';
import 'package:lifeliensclub/club/club_items.dart';
import 'package:lifeliensclub/club/club_shell.dart';
import 'package:lifeliensclub/core/guest_session.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_test_helper.dart';
import '../support/club_demo.dart';
import 'test_localization_helper.dart';

const _preview = bool.fromEnvironment('PREVIEW');
const _dark = bool.fromEnvironment('DARK');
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

/// الرئيسية الجديدة من غير بنرات من اللوحة: البانر التلقائي، العرض، وأزرار الكروت.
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
  });

  testWidgets('hero, offer, filter and card actions', (tester) async {
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpLocalized(
      tester,
      ClubShell(userName: 'ahmed', profileTab: const SizedBox(), data: data),
      locale: _lang == 'en' ? const Locale('en', 'US') : const Locale('ar', 'SA'),
    );
    if (_preview) {
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          final image = (e.widget as Image).image;
          if (image is AssetImage) await precacheImage(image, e);
        }
      });
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/home_$_lang${_dark ? '_dark' : ''}.png'),
      );
    }
    if (_lang == 'en') return;

    // البانر = أرخص باقة غسيل، والشريط = أكبر خصم
    expect(find.descendant(of: find.byType(ClubHero), matching: find.text('غسيل خارجي بالرغوة')), findsOneWidget);
    expect(find.descendant(of: find.byType(ClubOfferStrip), matching: find.textContaining('خصم 29%')), findsOneWidget);
    expect(find.text('خدمات قريبة منك'), findsOneWidget);

    Finder card(String name) =>
        find.ancestor(of: find.text(name), matching: find.byType(ClubHomeCard)).first;
    Finder button(String name) => find.descendant(of: card(name), matching: find.byType(FilledButton));

    // باقة بسعر واحد: نافذة الدفع على طول
    await tester.tap(button('غسيل خارجي بالرغوة'));
    await tester.pumpAndSettle();
    expect(find.text('إتمام الشراء'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // باقة بأكثر من حجم: صفحة الباقة يختار الحجم
    await tester.tap(button('تنظيف داخلي'));
    await tester.pumpAndSettle();
    expect(find.text('حجم السيارة'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ClubBookingScreen), findsNothing);
    expect(ClubCart.items.value, isEmpty);

    // الحجز يظهر للمركز اللي مفعّله بس
    expect(find.descendant(of: button('غسيل خارجي بالرغوة'), matching: find.text('اشترِ')), findsOneWidget);
    await tester.drag(find.ancestor(of: find.text('تنظيف داخلي'), matching: find.byType(ListView)).first, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.descendant(of: button('تلميع خارجي'), matching: find.text('احجز')), findsOneWidget);

    // الفلتر: الزيوت بس
    await tester.tap(find.descendant(of: find.byType(ClubCategoryChips), matching: find.text('زيوت')));
    await tester.pumpAndSettle();
    expect(find.ancestor(of: find.text('تنظيف داخلي'), matching: find.byType(ClubHomeCard)), findsNothing);
    expect(find.byType(ClubHomeCard), findsWidgets);
    expect(find.descendant(of: find.byType(ClubCenterRow), matching: find.text('لمعة')), findsNothing);
  });
}

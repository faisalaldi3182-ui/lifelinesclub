import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_cart.dart';
import 'package:lifeliensclub/club/club_checkout.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/club/club_item.dart';
import 'package:lifeliensclub/club/club_items.dart';
import 'package:lifeliensclub/club/club_theme.dart';
import 'package:lifeliensclub/club/club_widgets.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:lifeliensclub/core/guest_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_test_helper.dart';
import '../support/club_demo.dart';
import 'test_localization_helper.dart';

const _preview = bool.fromEnvironment('PREVIEW');
const _dark = bool.fromEnvironment('DARK');

class _FakeCheckout extends CartCheckoutService {
  _FakeCheckout();

  final status = StreamController<CartStatus>.broadcast();
  List<CartItem>? items;
  String? method;

  @override
  Future<CartSession> checkout(List<CartItem> items, {required String method}) async {
    this.items = items;
    this.method = method;
    return CartSession(groupId: 'g1', checkoutUrl: Uri.parse('https://pay.example.com'), amount: 10);
  }

  @override
  Stream<CartStatus> watch(String groupId) => status.stream;
}

/// صفحة المنتج بالمقترحات، نافذة "اشترِ الآن"، والسلة (فاضية وفيها عناصر).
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
    data = await clubDemoData();
    GuestSession.isSignedInOverride = () => true;
  });

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_preview) return;
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/buy_$name${_dark ? '_dark' : ''}.png'));
  }

  testWidgets('item page suggestions, quick pay and the cart', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final center = data.catalog.washes.firstWhere((w) => w.wash.isOpen && w.items.length > 1);
    final listing = PackageListing(package: center.items.first, wash: center);
    late BuildContext home;
    await pumpLocalized(
      tester,
      ClubScope(
        data: data,
        child: Builder(
          builder: (context) {
            home = context;
            return const Scaffold();
          },
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );

    // السلة الفاضية: الورقة بعرض الشاشة كله وفيها مقترحات
    final fake = _FakeCheckout();
    addTearDown(fake.status.close);
    clubPush(home, '/club/cart', ClubCartScreen(service: fake));
    await tester.pumpAndSettle();
    expect(find.text('سلتك فاضية'), findsOneWidget);
    expect(tester.getSize(find.byType(ClubSheet)).width, 390);
    expect(find.byType(ClubListingRail), findsOneWidget);
    await shot(tester, '1_cart_empty');
    Navigator.of(home).pop();
    await tester.pumpAndSettle();

    // صفحة المنتج
    clubPush(home, '/club/item', ClubItemScreen(listing: listing));
    await tester.pumpAndSettle();
    await shot(tester, '2_item');
    final page = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('خدمات ثانية من المركز'), 200, scrollable: page);
    await tester.scrollUntilVisible(find.text('ممكن يعجبك'), 200, scrollable: page);
    await tester.drag(page, const Offset(0, -600));
    await tester.pumpAndSettle();
    await shot(tester, '3_item_more');

    // اشترِ الآن = نافذة دفع، والسلة ما تتغيّر
    await tester.tap(find.textContaining('اشترِ'));
    await tester.pumpAndSettle();
    expect(find.text('إتمام الشراء'), findsOneWidget);
    expect(find.text('Apple Pay'), findsNothing);
    expect(ClubCart.items.value, isEmpty);
    await shot(tester, '4_quick_android');
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // زر السلة يضيف ويبقى في نفس الصفحة
    await tester.tap(find.text('للسلة'));
    await tester.pumpAndSettle();
    expect(ClubCart.items.value, hasLength(1));
    Navigator.of(home).pop();
    await tester.pumpAndSettle();

    // على الآيفون: زر Apple Pay يدفع على طول، للعنصر المختار بس
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final other = PackageListing(package: center.items[1], wash: center);
    final item = CartItem.from(other, price: other.package.prices.first);
    unawaited(showClubQuickPay(home, item, service: fake));
    await tester.pumpAndSettle();
    await shot(tester, '5_quick_ios');
    await tester.tap(find.text('Apple Pay'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.method, 'apple_pay');
    expect(fake.items, [item]);
    expect(find.text('افتح صفحة الدفع مرة ثانية'), findsOneWidget);
    fake.status.add(const CartStatus(status: 'paid', orders: []));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ClubPaidScreen), findsOneWidget);
    expect(ClubCart.items.value, hasLength(1), reason: 'الشراء السريع ما يفضّي السلة');
    Navigator.of(home).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();

    // السلة وفيها عناصر
    final far = data.allListings.firstWhere((l) => l.wash.wash.isOpen && l.wash.wash.id != center.wash.id);
    ClubCart.add(CartItem.from(far, price: far.package.prices.first));
    clubPush(home, '/club/cart', ClubCartScreen(service: fake));
    await tester.pumpAndSettle();
    expect(find.text('Apple Pay'), findsOneWidget);
    await shot(tester, '6_cart');
    await tester.ensureVisible(find.text('Apple Pay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apple Pay'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('ادفع •'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(fake.items, hasLength(2));
    fake.status.add(const CartStatus(status: 'paid', orders: []));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(ClubCart.items.value, isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });
}

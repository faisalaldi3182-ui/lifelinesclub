import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lifeliensclub/club/club_items.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/club/club_home_parts.dart';
import 'package:lifeliensclub/club/club_shell.dart';
import 'package:lifeliensclub/models/service_category.dart';

import '../firebase_test_helper.dart';
import '../support/club_demo.dart';
import 'test_localization_helper.dart';

/// الواجهة الجديدة (ClubShell) ببيانات تجريبية: الرئيسية، القسم، المركز،
/// تفاصيل العنصر، والتبويبات. لصور المراجعة:
/// flutter test test/widget/club_shell_test.dart --dart-define=PREVIEW=true --update-goldens
const _preview = bool.fromEnvironment('PREVIEW');
const _dark = bool.fromEnvironment('DARK');

void main() {
  late ClubData data;

  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
    if (_dark) SharedPreferences.setMockInitialValues({'club_theme_mode': 'dark'});
    if (_preview) await loadClubFonts();
    data = await clubDemoData();
  });

  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpLocalized(
      tester,
      ClubShell(userName: 'محمد العتيبي', profileTab: const SizedBox(), data: data),
      locale: const Locale('ar', 'SA'),
    );
    // من تاني اختبار في الملف، ملف الترجمة بياخد وقت أطول شوية
    for (var i = 0; i < 10 && find.byType(ClubShell).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_preview) return;
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        final image = (e.widget as Image).image;
        if (image is AssetImage) await precacheImage(image, e);
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/club_$name${_dark ? '_dark' : ''}.png'));
  }

  testWidgets('home, category, item, center and tabs', (tester) async {
    data.categories = [
      ...data.categories,
      const ServiceCategory(
        id: 'empty_cat',
        nameAr: 'فئة تجريبية',
        nameEn: 'Accessories',
        icon: 'accessories',
        imageUrl: 'https://example.com/panel.webp',
        order: 99,
        allowedKinds: [ItemKind.product],
      ),
    ];
    await pumpShell(tester);
    expect(find.text('هلا محمد 👋'), findsOneWidget);
    expect(find.text('خصم 20% على تغيير الزيت'), findsOneWidget);

    // فئة من غير خدمات: بتظهر بصورتها من اللوحة، واختيارها يعرض رسالة
    final tile = find.text('فئة تجريبية');
    final strip = find.descendant(of: find.byType(ClubCategoryChips), matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(tile, 120, scrollable: strip);
    expect(
      find.byWidgetPredicate((w) => w is CategoryArt && w.imageUrl == 'https://example.com/panel.webp'),
      findsOneWidget,
    );
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('لا توجد خدمات حالياً'), findsOneWidget);
    expect(find.textContaining('يقدّم خدمات فئة تجريبية'), findsOneWidget);
    await shot(tester, '02b_category_empty');
    await tester.scrollUntilVisible(find.text('الكل'), -120, scrollable: strip);
    await tester.ensureVisible(find.text('الكل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الكل'));
    await tester.pumpAndSettle();
    expect(find.text('لا توجد خدمات حالياً'), findsNothing);

    await tester.scrollUntilVisible(find.text('منتجات قريبة منك'), 300, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    await shot(tester, '01b_products');
    await tester.scrollUntilVisible(find.text('قريب منك'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('قريب منك'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await shot(tester, '01_home');

    // القسم ← العنصر، وصفحة المركز
    final first = data.categories.firstWhere((c) => data.catalog.availableCategories.contains(c.id));
    await tester.tap(find.descendant(of: find.byType(ClubCategoryChips), matching: find.text(first.name('ar'))));
    await tester.pumpAndSettle();
    final seeAll = find.text('عرض الكل').first;
    await tester.scrollUntilVisible(seeAll, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(seeAll);
    await tester.pumpAndSettle();
    await shot(tester, '02_category');
    final listing = data.catalog.itemsIn(first.id).first;
    await tester.tap(find.text(listing.package.name('ar')).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('اشترِ'), findsOneWidget);
    await shot(tester, '03_item');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    final wash = data.catalog.washes.firstWhere((w) => w.items.any((p) => p.serviceCategory == first.id));
    final centerRow = find.descendant(of: find.byType(ClubCenterRow), matching: find.text(wash.wash.name));
    await tester.scrollUntilVisible(centerRow, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(centerRow);
    await tester.pumpAndSettle();
    expect(find.textContaining('الفروع ('), findsOneWidget);
    await shot(tester, '04_center');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    // التبويبات
    await tester.tap(find.text('باقاتي').last);
    await tester.pumpAndSettle();
    expect(find.text('ما عندك باقات فعّالة'), findsOneWidget);
    await shot(tester, '05_packages');
    await tester.tap(find.text('طلباتي').last);
    await tester.pumpAndSettle();
    expect(find.text('طلبات المنتجات'), findsOneWidget);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(find.text('سياراتي'), findsOneWidget);
    await shot(tester, '06_account');
  });
}

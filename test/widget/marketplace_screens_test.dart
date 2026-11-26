import 'dart:io';

import '../support/fake_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/service_category.dart';
import 'package:lifeliensclub/screens/customer/marketplace_widgets.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:lifeliensclub/v2/v2_item_screen.dart';
import 'package:lifeliensclub/v2/v2_shell.dart';
import 'package:lifeliensclub/v2/v2_theme.dart';

import 'test_localization_helper.dart';

/// شاشات السوق الجديدة على موبايل صغير (عربي): من غير overflow أو أخطاء.
/// PREVIEW=true بيحفظ صور الشاشات في test/widget/out للمراجعة.
///
/// easy_localization بيحمّل الترجمة مرة واحدة لكل ملف، فالشاشات بعد الأولى
/// بتترسم فاضية لما تشتغل مع بعض — كل شاشة غير الأولى بتشتغل لوحدها
/// (--plain-name) مع PREVIEW=true.
const _preview = bool.fromEnvironment('PREVIEW');
const _solo = _preview ? false : 'run alone with --plain-name and PREVIEW=true';

Future<void> _loadFonts() async {
  final loader = FontLoader('IBMPlexSansArabic');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File(
      'assets/fonts/IBMPlexSansArabic-$w.ttf',
    ).readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Future<WashCatalog> _catalog() async {
  final db = FakeFirebaseFirestore();
  Future<WashPackage> item(Map<String, dynamic> d) async {
    final ref = await db.collection('car_washes/w1/packages').add({
      'wash_id': 'w1',
      ...d,
    });
    return WashPackage.fromFirestore(await ref.get());
  }

  final items = [
    await item({
      'name_ar': 'غسيل خارجي وداخلي',
      'washes_count': 10,
      'validity_value': 60,
      'prices': [
        {'size': 'sedan', 'price': 300, 'installment_price': 322},
      ],
    }),
    await item({
      'kind': 'product',
      'service_category': 'oil',
      'name_ar': 'زيت موبيل 1 تخليقي بالكامل',
      'brand': 'Mobil',
      'specs': {'viscosity': '5W-30', 'volume': '4 لتر'},
      'max_quantity': 2,
      'prices': [
        {'size': 'any', 'price': 220, 'installment_price': 237},
      ],
    }),
    await item({
      'kind': 'offer',
      'service_category': 'oil',
      'name_ar': 'زيت + فلتر + فحص مجاني',
      'original_price': 300,
      'includes': ['زيت 5W-30 4 لتر', 'فلتر زيت', 'فحص 20 نقطة'],
      'prices': [
        {'size': 'any', 'price': 240},
      ],
      'installment_enabled': false,
    }),
    await item({
      'kind': 'product',
      'service_category': 'tires',
      'name_ar': 'كفر ميشلان برايمسي 4',
      'brand': 'Michelin',
      'specs': {'tire_size': '205/55R16', 'year': '2026'},
      'max_quantity': 4,
      'prices': [
        {'size': 'any', 'price': 480, 'installment_price': 515},
      ],
    }),
  ];
  final center = NearbyWash(
    wash: const CarWashProfile(
      id: 'w1',
      name: 'مركز النخبة لخدمة السيارات',
      description: 'غسيل، تغيير زيت، كفرات — كل اللي سيارتك محتاجاه.',
      phone: '0500000000',
      logoUrl: '',
      coverUrl: '',
      status: WashStatus.approved,
      isOpen: true,
      serviceCategories: ['wash', 'oil', 'tires'],
    ),
    branches: const [
      WashBranch(
        id: 'b1',
        washId: 'w1',
        name: 'فرع النرجس',
        address: 'الرياض',
        latitude: 24.8,
        longitude: 46.6,
        phone: '',
        workingHours: '',
        isActive: true,
      ),
    ],
    packages: items,
    nearestBranch: null,
    distanceKm: 2.4,
    position: null,
  );
  return WashCatalog(washes: [center], position: null);
}

void main() {
  setUpAll(() async {
    await initializeLocalizationForTests();
    await _loadFonts();
  });

  Future<void> shoot(WidgetTester tester, String name) async {
    if (!_preview) return;
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('item details: specs, quantity, installment line', (
    tester,
  ) async {
    phone(tester);
    final catalog = await tester.runAsync(_catalog);
    final listing = catalog!.itemsIn('tires').single;
    await pumpLocalized(
      tester,
      ItemDetailsScreen(listing: listing),
      locale: const Locale('ar', 'SA'),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('205/55R16'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pumpAndSettle();
    // 480 × 2
    expect(find.textContaining('960'), findsWidgets);
    await shoot(tester, 'item_details');
  });

  testWidgets('category screen (classic)', (tester) async {
    phone(tester);
    final catalog = await tester.runAsync(_catalog);
    await pumpLocalized(
      tester,
      CategoryScreen(
        catalog: catalog!,
        category: kDefaultServiceCategories[1],
      ),
      locale: const Locale('ar', 'SA'),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(ItemTile), findsNWidgets(2));
    await shoot(tester, 'category_classic');
  }, skip: _solo != false);

  testWidgets('v2 center page groups items by category', (tester) async {
    phone(tester);
    final catalog = await tester.runAsync(_catalog);
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => Theme(
          data: V2.theme(Theme.of(context)),
          child: V2CenterScreen(center: catalog!.washes.single),
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('زيوت'), findsWidgets);
    await shoot(tester, 'v2_center');
  }, skip: _solo != false);

  testWidgets('v2 category page', (tester) async {
    phone(tester);
    final catalog = await tester.runAsync(_catalog);
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => Theme(
          data: V2.theme(Theme.of(context)),
          child: V2ListScreen(
            title: 'زيوت',
            items: catalog!.itemsIn('oil'),
          ),
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );
    expect(tester.takeException(), isNull);
    await shoot(tester, 'v2_category');
  }, skip: _solo != false);

  testWidgets('v2 item details', (tester) async {
    phone(tester);
    V2.debugDark = const bool.fromEnvironment('DARK');
    final catalog = await tester.runAsync(_catalog);
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => Theme(
          data: V2.theme(Theme.of(context)),
          child: V2ItemScreen(listing: catalog!.itemsIn('tires').single),
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('205/55R16'), findsOneWidget);
    await shoot(
      tester,
      const bool.fromEnvironment('DARK') ? 'v2_item_dark' : 'v2_item',
    );
  }, skip: _solo != false);
}

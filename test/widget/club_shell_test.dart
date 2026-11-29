import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lifeliensclub/club/club_items.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/club/club_shell.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/services/service_category_service.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';

import '../firebase_test_helper.dart';
import '../support/fake_firestore.dart';
import 'test_localization_helper.dart';

/// الواجهة الجديدة (ClubShell) ببيانات تجريبية: الرئيسية، القسم، المركز،
/// تفاصيل العنصر، والتبويبات. لصور المراجعة:
/// flutter test test/widget/club_shell_test.dart --dart-define=PREVIEW=true --update-goldens
const _preview = bool.fromEnvironment('PREVIEW');
const _dark = bool.fromEnvironment('DARK');

Future<void> _loadFonts() async {
  final arabic = FontLoader('IBMPlexSansArabic');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(
      Future.value(ByteData.sublistView(File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytesSync())),
    );
  }
  await arabic.load();
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons = File('${sdk.path}/artifacts/material_fonts/materialicons-regular.otf');
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

/// المراكز التجريبية (من v2_demo_data.json) بفرع واحد لكل مركز.
Future<ClubData> _demo() async {
  final raw = jsonDecode(File('test/widget/v2_demo_data.json').readAsStringSync()) as Map<String, dynamic>;
  final db = FakeFirebaseFirestore();
  for (final c in raw['cats'] as List) {
    await db.doc('service_categories/${c['id']}').set({
      'name_ar': c['name'],
      'icon': c['icon'],
      'order': c['order'],
    });
  }
  final categories = await ServiceCategoryService().load();
  await db.doc('banners/b1').set({
    'is_active': true,
    'placement': 'customer_home',
    'title_ar': 'خصم 20% على تغيير الزيت',
    'subtitle_ar': 'في كل مراكز لايف لاينز حتى نهاية الشهر',
    'discount_text_ar': 'عرض محدود',
    'image_url': '',
    'action_type': 'none',
  });
  final byCenter = <String, List<Map<String, dynamic>>>{};
  for (final i in (raw['items'] as List).cast<Map<String, dynamic>>()) {
    byCenter.putIfAbsent(i['center'] as String, () => []).add(i);
  }
  final washes = <NearbyWash>[];
  var n = 0;
  for (final MapEntry(key: id, value: rows) in byCenter.entries) {
    final items = <WashPackage>[];
    for (final r in rows) {
      final ref = db.doc('car_washes/$id/packages/${r['id']}');
      await ref.set({
        'wash_id': id,
        'kind': r['kind'],
        'service_category': r['cat'],
        'name_ar': r['name'],
        'brand': r['brand'],
        'washes_count': r['wc'],
        'original_price': r['orig'],
        'includes': r['kind'] == 'package' ? ['غسيل خارجي بالرغوة', 'تنظيف داخلي وشفط'] : <String>[],
        'validity_value': 90,
        'prices': [
          {'size': 'sedan', 'price': r['price']},
          {'size': 'suv', 'price': (r['price'] as num) + 40},
        ],
      });
      items.add(WashPackage.fromFirestore(await ref.get()));
    }
    final branch = WashBranch(
      id: 'b$n',
      washId: id,
      name: 'حي الملقا',
      address: 'طريق أنس بن مالك',
      latitude: 24.8 + n * 0.01,
      longitude: 46.6 + n * 0.01,
      phone: '',
      workingHours: '8ص - 11م',
      isActive: true,
    );
    washes.add(
      NearbyWash(
        wash: CarWashProfile(
          id: id,
          name: rows.first['centerName'] as String,
          description: '',
          phone: '',
          logoUrl: '',
          coverUrl: '',
          status: WashStatus.approved,
          isOpen: rows.first['open'] as bool,
        ),
        branches: [branch],
        packages: items,
        nearestBranch: branch,
        distanceKm: 1.2 + (n++ * 1.7) % 9,
        position: null,
      ),
    );
  }
  final data = ClubData(uid: 'u1')
    ..catalog = WashCatalog(washes: washes, position: null)
    ..categories = categories
    ..loading = false
    ..cardsLoaded = true;
  return data;
}

void main() {
  late ClubData data;

  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
    if (_dark) SharedPreferences.setMockInitialValues({'club_theme_mode': 'dark'});
    if (_preview) await _loadFonts();
    data = await _demo();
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
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/club_$name${_dark ? '_dark' : ''}.png'));
  }

  testWidgets('home, category, item, center and tabs', (tester) async {
    await pumpShell(tester);
    expect(find.text('هلا محمد 👋'), findsOneWidget);
    expect(find.text('وش تحتاج سيارتك؟'), findsOneWidget);
    expect(find.text('خصم 20% على تغيير الزيت'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('منتجات قريبة منك'), 300, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    await shot(tester, '01b_products');
    await tester.scrollUntilVisible(find.text('قريب منك'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('قريب منك'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('وش تحتاج سيارتك؟'), -300, scrollable: find.byType(Scrollable).first);
    await shot(tester, '01_home');

    // القسم ← العنصر، وصفحة المركز
    final first = data.categories.firstWhere((c) => data.catalog.availableCategories.contains(c.id));
    await tester.tap(find.text(first.name('ar')).first);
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

    final wash = data.catalog.washes.first;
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

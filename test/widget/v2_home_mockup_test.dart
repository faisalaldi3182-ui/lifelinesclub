import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import '../support/fake_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/service_category.dart';
import 'package:lifeliensclub/screens/customer/marketplace_widgets.dart';
import 'package:lifeliensclub/services/service_category_service.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';
import 'package:lifeliensclub/v2/v2_home_parts.dart';
import 'package:lifeliensclub/v2/v2_theme.dart';
import 'package:lifeliensclub/v2/v2_widgets.dart';

import 'test_localization_helper.dart';

/// صورة لرئيسية النسخة الجديدة بنفس مكوّناتها وبالبيانات التجريبية
/// الحقيقية (v2_demo_data.json — الصور بتتحمّل من النت). للمراجعة بس:
/// flutter test test/widget/v2_home_mockup_test.dart --dart-define=PREVIEW=true --update-goldens
/// (وضيف --dart-define=DARK=true للّيلي)
const _preview = bool.fromEnvironment('PREVIEW');

Future<void> _loadFonts() async {
  final arabic = FontLoader('IBMPlexSansArabic');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    arabic.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await arabic.load();
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons = File(
    '${sdk.path}/artifacts/material_fonts/materialicons-regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

/// الفئات + العناصر مجمّعة بمراكزها (مسافات ثابتة للتجربة).
Future<(List<ServiceCategory>, List<PackageListing>)> _data() async {
  final raw =
      jsonDecode(File('test/widget/v2_demo_data.json').readAsStringSync())
          as Map<String, dynamic>;
  final db = FakeFirebaseFirestore();
  for (final c in raw['cats'] as List) {
    await db.doc('service_categories/${c['id']}').set({
      'name_ar': c['name'],
      'icon': c['icon'],
      'order': c['order'],
      'image_url': '${c['img']}',
    });
  }
  final categories = await ServiceCategoryService().load();

  final byCenter = <String, List<Map<String, dynamic>>>{};
  for (final i in (raw['items'] as List).cast<Map<String, dynamic>>()) {
    byCenter.putIfAbsent(i['center'] as String, () => []).add(i);
  }
  final listings = <PackageListing>[];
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
        'installment_enabled': r['inst_on'],
        'original_price': r['orig'],
        'image_urls': [r['img']],
        'prices': [
          {'size': 'any', 'price': r['price'], 'installment_price': ?r['inst']},
        ],
      });
      items.add(WashPackage.fromFirestore(await ref.get()));
    }
    final wash = NearbyWash(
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
      branches: const [],
      packages: items,
      nearestBranch: null,
      distanceKm: 1.2 + (n++ * 1.7) % 9,
      position: null,
    );
    listings.addAll([
      for (final p in items) PackageListing(package: p, wash: wash),
    ]);
  }
  return (categories, listings);
}

void main() {
  setUpAll(() async {
    await initializeLocalizationForTests();
    await _loadFonts();
  });

  const dark = bool.fromEnvironment('DARK');
  testWidgets('v2 home mockup', skip: !_preview, (tester) async {
    V2.debugDark = dark;
    tester.view.physicalSize = const Size(390, 2470);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (categories, all) = (await tester.runAsync(_data))!;
    // الصور الحقيقية: تتنزّل بجد وتتحط في كاش الصور بنفس مفتاح
    // Image.network (الاختبارات بتقفل النت والساعة وهمية).
    await tester.runAsync(
      () => _cacheNetworkImages({
        for (final c in categories)
          if (c.imageUrl.isNotEmpty) c.imageUrl,
        for (final l in all) ...l.package.imageUrls,
      }),
    );

    final feed = [...all]
      ..sort(
        (a, b) => (a.wash.distanceKm ?? 99).compareTo(b.wash.distanceKm ?? 99),
      );
    final offers =
        [
          for (final l in feed)
            if (l.package.kind == ItemKind.offer) l,
        ]..sort(
          (a, b) => (discountPercent(b.package) ?? 0).compareTo(
            discountPercent(a.package) ?? 0,
          ),
        );
    final blocks = [
      for (final (i, c) in categories.indexed)
        if (feed.where((l) => l.package.serviceCategory == c.id).toList()
            case final items when items.isNotEmpty)
          (c, i, items),
    ];

    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => Theme(
          data: V2.theme(Theme.of(context)),
          child: Scaffold(
            backgroundColor: V2.bg,
            bottomNavigationBar: V2FloatingNav(
              index: 0,
              onSelected: (_) {},
              items: const [
                (Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
                (Icons.grid_view_outlined, Icons.grid_view_rounded, 'الخدمات'),
                (
                  Icons.favorite_border_rounded,
                  Icons.favorite_rounded,
                  'المفضلة',
                ),
                (
                  Icons.receipt_long_outlined,
                  Icons.receipt_long_rounded,
                  'طلباتي',
                ),
                (Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.only(top: 44, bottom: 40),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: V2.gutter),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: V2.tile,
                        child: Text('ف', style: V2.h2),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            'LIFELINES',
                            style: TextStyle(
                              fontFamily: V2.font,
                              color: V2.ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                            ),
                          ),
                        ),
                      ),
                      V2IconButton(
                        icon: Icons.notifications_none_rounded,
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    V2.gutter,
                    18,
                    V2.gutter,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مساء الخير،',
                        style: V2.title.copyWith(
                          color: V2.selected,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text('فيصل', style: V2.h1.copyWith(fontSize: 22)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    V2.gutter,
                    4,
                    V2.gutter,
                    0,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        color: V2.success,
                        size: 17,
                      ),
                      const SizedBox(width: 4),
                      Text('قريب من', style: V2.small),
                      const SizedBox(width: 4),
                      Text(
                        'حي النرجس، الرياض',
                        style: V2.title.copyWith(fontSize: 12.5),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: V2.ink,
                        size: 18,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    V2.gutter,
                    14,
                    V2.gutter,
                    0,
                  ),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: V2.card(r: 30),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: V2.ink),
                        const SizedBox(width: 8),
                        Text('ابحث عن خدمة، منتج، أو مركز', style: V2.body),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                V2QuickChips(
                  chips: [
                    (Icons.near_me_outlined, 'الأقرب', () {}),
                    (Icons.local_offer_outlined, 'العروض', () {}),
                    (Icons.calendar_month_outlined, 'بالتقسيط', () {}),
                    (Icons.schedule_rounded, 'مفتوح الآن', () {}),
                  ],
                ),
                const SizedBox(height: 16),
                V2HeroCarousel(
                  slides: [
                    for (final l in offers.take(2))
                      V2HeroSlide.offer(l, onTap: () {}),
                    V2HeroSlide.installment(onTap: () {}),
                  ],
                ),
                const SizedBox(height: 18),
                V2CategoryGrid(categories: categories, onTap: (_) {}),
                V2Section('عروض اليوم', onAll: () {}),
                V2CardRow(items: offers, visible: 2.3, onTap: (_) {}),
                for (final (n, (category, tint, items)) in blocks.indexed) ...[
                  if (n % 3 == 2)
                    V2Spotlight(
                      category: category,
                      tint: v2CategoryTint(tint),
                      items: items,
                      onTap: () {},
                    )
                  else
                    V2BlockHeader(
                      category: category,
                      tint: v2CategoryTint(tint),
                      items: items,
                      onAll: () {},
                    ),
                  V2CardRow(items: items, onTap: (_) {}),
                ],
              ],
            ),
          ),
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );
    // الرسومات المدمجة (assets) بتتحمّل برّه الـ fake async
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        final image = (e.widget as Image).image;
        if (image is NetworkImage) continue;
        await precacheImage(image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        dark ? 'out/v2_home_dark.png' : 'out/v2_home_light.png',
      ),
    );
  });
}

/// HttpClient حقيقي (من غير الـ mock بتاع flutter_test).
class _RealHttp extends HttpOverrides {}

Future<void> _cacheNetworkImages(Set<String> urls) =>
    HttpOverrides.runWithHttpOverrides(() async {
      final client = HttpClient();
      await Future.wait([
        for (final url in urls)
          () async {
            try {
              final res = await (await client.getUrl(Uri.parse(url))).close();
              final bytes = await consolidateHttpClientResponseBytes(res);
              final codec = await ui.instantiateImageCodec(
                bytes,
                targetWidth: 500,
              );
              final frame = await codec.getNextFrame();
              PaintingBinding.instance.imageCache.putIfAbsent(
                NetworkImage(url),
                () => OneFrameImageStreamCompleter(
                  Future.value(ImageInfo(image: frame.image)),
                ),
              );
            } catch (e) {
              debugPrint('image failed: $url $e');
            }
          }(),
      ]);
      client.close();
    }, _RealHttp());

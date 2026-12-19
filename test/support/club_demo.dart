import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/services/service_category_service.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';

import 'fake_firestore.dart';

Future<void> loadClubFonts() async {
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
Future<ClubData> clubDemoData({bool banner = true}) async {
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
    'is_active': banner,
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

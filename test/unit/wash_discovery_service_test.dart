import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lifeliensclub/services/geohash.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';

Position _at(double lat, double lng) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime(2026),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

Future<void> _wash(
  FakeFirebaseFirestore db,
  String id, {
  String status = 'approved',
  List<(String, double, double, bool)> branches = const [],
  List<(String, double, bool)> packages = const [],
}) async {
  final approved = status == 'approved';
  final ref = db.collection('car_washes').doc(id);
  await ref.set({'name': id, 'status': status, 'is_open': true});
  for (final (name, lat, lng, active) in branches) {
    await ref.collection('branches').add({
      'wash_id': id,
      'wash_approved': approved,
      'name': name,
      'latitude': lat,
      'longitude': lng,
      // السيرفر بيكتبه (onBranchWritten) — هنا بنحاكيه
      'geohash': geohashFor(lat, lng),
      'is_active': active,
    });
  }
  for (final (name, price, active) in packages) {
    await ref.collection('packages').add({
      'wash_id': id,
      'wash_approved': approved,
      'name_ar': name,
      'washes_count': 10,
      'validity_value': 30,
      'prices': [
        {'size': 'sedan', 'price': price},
      ],
      'is_active': active,
    });
  }
}

void main() {
  // Riyadh-ish coordinates: "far" is ~11 km north of the customer.
  final customer = _at(24.70, 46.67);

  late FakeFirebaseFirestore db;
  setUp(() async {
    db = FakeFirebaseFirestore();
    await _wash(
      db,
      'far',
      branches: [('north', 24.80, 46.67, true)],
      packages: [('far-basic', 100, true)],
    );
    await _wash(
      db,
      'near',
      branches: [
        ('closed-branch', 24.701, 46.671, false), // inactive → ignored
        ('main', 24.72, 46.67, true),
      ],
      packages: [
        ('near-premium', 400, true),
        ('near-basic', 150, true),
        ('near-retired', 50, false), // not for sale → hidden
      ],
    );
    await _wash(
      db,
      'pending',
      status: 'pending',
      branches: [('b', 24.70, 46.67, true)],
      packages: [('p', 80, true)],
    );
    await _wash(db, 'no-packages', branches: [('b', 24.70, 46.67, true)]);
  });

  test('shows approved washes with something to sell, nearest first', () async {
    final catalog = await WashDiscoveryService(
      firestore: db,
    ).load(position: customer);

    expect(catalog.washes.map((w) => w.wash.id), ['near', 'far']);

    final near = catalog.washes.first;
    expect(near.branches.map((b) => b.name), ['main']);
    expect(near.nearestBranch!.name, 'main');
    expect(near.distanceKm, closeTo(2.2, 0.2));
    // cheapest first, retired package hidden
    expect(near.packages.map((p) => p.nameAr), ['near-basic', 'near-premium']);
    expect(near.minPrice, 150);
  });

  test('packages tab follows the distance of the wash offering them', () async {
    final catalog = await WashDiscoveryService(
      firestore: db,
    ).load(position: customer);

    expect(catalog.packages.map((l) => l.package.nameAr), [
      'near-basic',
      'near-premium',
      'far-basic',
    ]);
  });

  test('without location: still listed (by name), no distances', () async {
    final catalog = await WashDiscoveryService(firestore: db).load();

    expect(catalog.position, isNull);
    expect(catalog.washes.map((w) => w.wash.id), ['far', 'near']);
    expect(catalog.washes.every((w) => w.distanceKm == null), isTrue);
  });

  test('only washes within the search radius are loaded', () async {
    // جدة: ~850 كم من العميل في الرياض
    await _wash(
      db,
      'jeddah',
      branches: [('j', 21.54, 39.17, true)],
      packages: [('j-basic', 90, true)],
    );
    final catalog = await WashDiscoveryService(
      firestore: db,
    ).load(position: customer);

    expect(catalog.washes.map((w) => w.wash.id), ['near', 'far']);
  });

  test(
    'nothing within 200 km: falls back to a list, still with distances',
    () async {
      // عميل في تبوك — مفيش مغاسل قريبة
      final catalog = await WashDiscoveryService(
        firestore: db,
      ).load(position: _at(28.38, 36.57));

      expect(catalog.washes.map((w) => w.wash.id), ['far', 'near']);
      expect(catalog.washes.every((w) => w.distanceKm! > 900), isTrue);
    },
  );

  test('geohash matches the reference implementation', () {
    expect(geohashFor(57.64911, 10.40744), 'u4pruydqqv');
  });

  test('query bounds cover every point inside the radius', () {
    const lat = 24.70, lng = 46.67, radiusKm = 50.0;
    final bounds = geohashQueryBounds(lat, lng, radiusKm * 1000);
    var checked = 0;
    for (var dLat = -0.5; dLat <= 0.5; dLat += 0.02) {
      for (var dLng = -0.6; dLng <= 0.6; dLng += 0.02) {
        final pLat = lat + dLat, pLng = lng + dLng;
        final km = Geolocator.distanceBetween(lat, lng, pLat, pLng) / 1000;
        if (km > radiusKm) continue;
        final hash = geohashFor(pLat, pLng);
        final covered = bounds.any(
          (b) => hash.compareTo(b.$1) >= 0 && hash.compareTo(b.$2) <= 0,
        );
        expect(covered, isTrue, reason: '($pLat, $pLng) at $km km');
        checked++;
      }
    }
    expect(checked, greaterThan(1000));
  });

  test('formatDistance switches to meters under 1 km', () {
    expect(formatDistance(0.45, kmUnit: 'km', mUnit: 'm'), '450 m');
    expect(formatDistance(2.345, kmUnit: 'km', mUnit: 'm'), '2.3 km');
    expect(formatDistance(23.7, kmUnit: 'km', mUnit: 'm'), '24 km');
  });
}

import 'dart:math' as math;

/// Geohash للبحث بالقرب في Firestore: كل فرع شايل `geohash` (السيرفر
/// بيحسبه — onBranchWritten)، والتطبيق بيسأل عن نطاقات الـ geohash اللي
/// بتغطي دايرة حوالين العميل بدل ما يجيب كل الفروع.
/// نفس خوارزمية geofire-common (الرسمية من Firebase) — منقولة لـ Dart.

const _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';
const _bitsPerChar = 5;
const _maxBitsPrecision = 22 * _bitsPerChar;
const _earthMeriCircumference = 40007860.0;
const _metersPerDegreeLatitude = 110574.0;
const _earthEqRadius = 6378137.0;
const _e2 = 0.00669447819799;
const _epsilon = 1e-12;

/// الـ geohash لنقطة (نفس functions/geo.js — لازم يفضلوا متطابقين).
String geohashFor(double latitude, double longitude, {int precision = 10}) {
  var latMin = -90.0, latMax = 90.0, lngMin = -180.0, lngMax = 180.0;
  final hash = StringBuffer();
  var hashVal = 0, bits = 0, even = true;
  while (hash.length < precision) {
    if (even) {
      final mid = (lngMin + lngMax) / 2;
      if (longitude > mid) {
        hashVal = (hashVal << 1) + 1;
        lngMin = mid;
      } else {
        hashVal = hashVal << 1;
        lngMax = mid;
      }
    } else {
      final mid = (latMin + latMax) / 2;
      if (latitude > mid) {
        hashVal = (hashVal << 1) + 1;
        latMin = mid;
      } else {
        hashVal = hashVal << 1;
        latMax = mid;
      }
    }
    even = !even;
    if (bits < 4) {
      bits++;
    } else {
      bits = 0;
      hash.write(_base32[hashVal]);
      hashVal = 0;
    }
  }
  return hash.toString();
}

/// نطاقات `[start, end]` (orderBy geohash + startAt/endAt) بتغطي كل النقط
/// على بعد [radiusMeters] من المركز. ممكن ترجّع نقط أبعد شوية — فلترها
/// بالمسافة الفعلية بعد القراية.
List<(String, String)> geohashQueryBounds(
  double latitude,
  double longitude,
  double radiusMeters,
) {
  final queryBits = math.max(1, _boundingBoxBits(latitude, radiusMeters));
  final precision = (queryBits / _bitsPerChar).ceil();
  final result = <(String, String)>[];
  for (final (lat, lng) in _boundingBoxCoordinates(
    latitude,
    longitude,
    radiusMeters,
  )) {
    final q = _geohashQuery(
      geohashFor(lat, lng, precision: precision),
      queryBits,
    );
    if (!result.contains(q)) result.add(q);
  }
  return result;
}

double _log2(double x) => math.log(x) / math.ln2;

double _metersToLongitudeDegrees(double distance, double latitude) {
  final radians = latitude * math.pi / 180;
  final num = math.cos(radians) * _earthEqRadius * math.pi / 180;
  final denom = 1 / math.sqrt(1 - _e2 * math.sin(radians) * math.sin(radians));
  final deltaDeg = num * denom;
  if (deltaDeg < _epsilon) return distance > 0 ? 360 : 0;
  return math.min(360, distance / deltaDeg);
}

double _longitudeBitsForResolution(double resolution, double latitude) {
  final degs = _metersToLongitudeDegrees(resolution, latitude);
  return degs.abs() > 0.000001 ? math.max(1, _log2(360 / degs)) : 1;
}

double _latitudeBitsForResolution(double resolution) => math.min(
  _log2(_earthMeriCircumference / 2 / resolution),
  _maxBitsPrecision.toDouble(),
);

double _wrapLongitude(double longitude) {
  if (longitude <= 180 && longitude >= -180) return longitude;
  final adjusted = longitude + 180;
  if (adjusted > 0) return (adjusted % 360) - 180;
  return 180 - (-adjusted % 360);
}

int _boundingBoxBits(double latitude, double size) {
  final latDelta = size / _metersPerDegreeLatitude;
  final north = math.min(90.0, latitude + latDelta);
  final south = math.max(-90.0, latitude - latDelta);
  final bitsLat = _latitudeBitsForResolution(size).floor() * 2;
  final bitsLngNorth = _longitudeBitsForResolution(size, north).floor() * 2 - 1;
  final bitsLngSouth = _longitudeBitsForResolution(size, south).floor() * 2 - 1;
  return [
    bitsLat,
    bitsLngNorth,
    bitsLngSouth,
    _maxBitsPrecision,
  ].reduce(math.min);
}

List<(double, double)> _boundingBoxCoordinates(
  double latitude,
  double longitude,
  double radius,
) {
  final latDegrees = radius / _metersPerDegreeLatitude;
  final north = math.min(90.0, latitude + latDegrees);
  final south = math.max(-90.0, latitude - latDegrees);
  final lngDegs = math.max(
    _metersToLongitudeDegrees(radius, north),
    _metersToLongitudeDegrees(radius, south),
  );
  final west = _wrapLongitude(longitude - lngDegs);
  final east = _wrapLongitude(longitude + lngDegs);
  return [
    (latitude, longitude),
    (latitude, west),
    (latitude, east),
    (north, longitude),
    (north, west),
    (north, east),
    (south, longitude),
    (south, west),
    (south, east),
  ];
}

(String, String) _geohashQuery(String geohash, int bits) {
  final precision = (bits / _bitsPerChar).ceil();
  if (geohash.length < precision) return (geohash, '$geohash~');
  final hash = geohash.substring(0, precision);
  final base = hash.substring(0, hash.length - 1);
  final lastValue = _base32.indexOf(hash[hash.length - 1]);
  final significantBits = bits - base.length * _bitsPerChar;
  final unusedBits = _bitsPerChar - significantBits;
  final startValue = (lastValue >> unusedBits) << unusedBits;
  final endValue = startValue + (1 << unusedBits);
  if (endValue > 31) return ('$base${_base32[startValue]}', '$base~');
  return ('$base${_base32[startValue]}', '$base${_base32[endValue]}');
}

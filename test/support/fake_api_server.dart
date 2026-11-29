// سيرفر مزيف في الذاكرة للاختبارات: نفس مسارات الـ API اللي التطبيق
// بيستخدمها ونفس شكل الرد، والبيانات من [FakeFirebaseFirestore.store].
import 'dart:math';

import 'package:lifeliensclub/core/api/api_client.dart';

import 'fake_firestore.dart';

class FakeApiServer {
  FakeApiServer(this.db);
  final FakeFirebaseFirestore db;

  /// كل طلب اتبعت: (method, path مع الـ query, body).
  final List<(String, String, Object?)> calls = [];

  int _clock = 0;
  String _now() =>
      DateTime(2026, 1, 1).add(Duration(seconds: _clock++)).toUtc().toIso8601String();

  Map<String, dynamic> _row(ApiDoc d) => {'id': d.id, ...?d.data()};
  Map<String, dynamic>? _get(String path) {
    final data = db.store[path];
    return data == null ? null : {'id': path.split('/').last, ...data};
  }

  static double _km(num lat1, num lng1, num lat2, num lng2) {
    const r = 6371.0;
    double rad(num d) => d * pi / 180;
    final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
    final a = pow(sin(dLat / 2), 2) + cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(dLng / 2), 2);
    return 2 * r * asin(sqrt(a));
  }

  Map<String, dynamic> _washBundle(String id) => {
    'center': _get('car_washes/$id'),
    'branches': [
      for (final (parent, d) in db.group('branches'))
        if (parent == id && d.data()?['is_active'] != false) {'wash_id': id, ..._row(d)},
    ],
    'items': [
      for (final (parent, d) in db.group('packages'))
        if (parent == id && d.data()?['is_active'] != false) {'wash_id': id, ..._row(d)},
    ],
  };

  Future<Object?> handle(String method, String pathAndQuery, Object? body) async {
    calls.add((method, pathAndQuery, body));
    final uri = Uri.parse(pathAndQuery);
    final q = uri.queryParameters;
    final path = uri.path;
    final b = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    final uid = db.uid;
    final segs = path.split('/');

    // ------------------------------------------------ الحساب
    if (path == '/v1/me') {
      final me = _get('users/$uid');
      if (me == null) throw const ApiException('not-found', 'أكمل بيانات حسابك.');
      if (method == 'PATCH') {
        db.store['users/$uid'] = {...db.store['users/$uid']!, ...b};
        return {'user': _get('users/$uid')};
      }
      return {'user': me};
    }
    if (path.startsWith('/v1/offers/muted/') && method == 'PUT') {
      final washId = segs.last;
      final user = db.store['users/$uid']!;
      final list = [...(user['muted_offer_washes'] as List? ?? const [])]..remove(washId);
      if (b['muted'] == true) list.add(washId);
      user['muted_offer_washes'] = list;
      return {'muted': b['muted'] == true, 'mutedWashes': list};
    }

    // ------------------------------------------------ سياراتي
    if (path.startsWith('/v1/me/vehicles')) {
      final base = 'users/$uid/vehicles';
      List<Map<String, dynamic>> all() =>
          [for (final d in db.docsIn(base)) _row(d)]
            ..sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
      void clearDefault() {
        for (final d in db.docsIn(base)) {
          db.store['$base/${d.id}']!['is_default'] = false;
        }
      }
      if (method == 'GET') return {'vehicles': all()};
      if (method == 'POST') {
        if (b['is_default'] == true) clearDefault();
        final id = db.newId();
        db.store['$base/$id'] = {...b, 'created_at': _now()};
        return {'vehicle': _get('$base/$id')};
      }
      final id = segs.last;
      if (method == 'PUT') {
        if (b['is_default'] == true) clearDefault();
        db.store['$base/$id'] = {...db.store['$base/$id']!, ...b};
        return {'vehicle': _get('$base/$id')};
      }
      if (method == 'DELETE') {
        db.store.remove('$base/$id');
        return {'ok': true};
      }
    }

    // ------------------------------------------------ الكوبونات والكروت
    if (path.startsWith('/v1/wash/discount-coupons/') && method == 'GET') {
      return {'exists': db.store.containsKey('single_use_coupons/${segs.last}')};
    }
    if (path == '/v1/cards') {
      return {
        'cards': [
          for (final d in db.docsIn('wash_cards'))
            if (d.data()?['customer_id'] == uid) _row(d),
        ],
      };
    }
    if (segs.length >= 4 && segs[2] == 'cards') {
      final id = segs[3];
      if (segs.length == 5 && segs[4] == 'redemptions') {
        return {
          'redemptions': [for (final d in db.docsIn('wash_cards/$id/redemptions')) {'card_id': id, ..._row(d)}],
        };
      }
      final card = _get('wash_cards/$id');
      if (card == null) throw const ApiException('not-found', 'البطاقة غير موجودة.');
      return {'card': card};
    }

    // ------------------------------------------------ الكتالوج
    if (path == '/v1/catalog/nearby') {
      final washes = [
        for (final d in db.docsIn('car_washes'))
          if (d.data()?['status'] == 'approved') d.id,
      ];
      var ids = <String>[];
      final lat = double.tryParse(q['lat'] ?? '');
      final lng = double.tryParse(q['lng'] ?? '');
      if (lat != null && lng != null) {
        for (final radius in [50.0, 200.0]) {
          final nearest = <String, double>{};
          for (final (parent, d) in db.group('branches')) {
            final data = d.data()!;
            if (!washes.contains(parent) || data['is_active'] == false) continue;
            final km = _km(lat, lng, data['latitude'] as num, data['longitude'] as num);
            if (km <= radius && km < (nearest[parent] ?? double.infinity)) nearest[parent] = km;
          }
          if (nearest.isNotEmpty) {
            ids = nearest.keys.toList()..sort((a, b) => nearest[a]!.compareTo(nearest[b]!));
            break;
          }
        }
      }
      if (ids.isEmpty) ids = washes;
      return {'washes': [for (final id in ids.take(40)) _washBundle(id)]};
    }
    if (path.startsWith('/v1/catalog/centers/')) {
      final id = segs.last;
      if (_get('car_washes/$id')?['status'] != 'approved') {
        throw const ApiException('not-found', 'المركز غير متاح.');
      }
      return _washBundle(id);
    }
    if (path == '/v1/banners') {
      return {'items': [for (final d in db.docsIn('banners')) _row(d)]};
    }
    if (path == '/v1/service-categories') {
      return {'items': [for (final d in db.docsIn('service_categories')) _row(d)]};
    }
    if (path.startsWith('/v1/settings/')) return {'data': db.store['settings/${segs.last}']};

    // ------------------------------------------------ الفواتير
    if (path == '/v1/invoices') {
      return {
        'invoices': [
          for (final d in db.docsIn('invoices'))
            if (d.data()?['customer_id'] == uid &&
                (q['cardId'] == null || d.data()?['card_id'] == q['cardId']))
              _row(d),
        ],
      };
    }
    if (path.startsWith('/v1/invoices/')) {
      final inv = _get('invoices/${segs.last}');
      if (inv == null) throw const ApiException('not-found', 'الفاتورة غير موجودة.');
      return {'invoice': inv};
    }

    // ------------------------------------------------ الإشعارات
    if (path == '/v1/notifications' && method == 'GET') {
      final role = _get('users/$uid')?['role'] ?? 'customer';
      // زي السيرفر: الجماعية اللي اتبعتت بعد إنشاء الحساب بس
      final joined = DateTime.tryParse('${_get('users/$uid')?['created_at'] ?? ''}');
      bool afterJoin(Object? sentAt) {
        final at = DateTime.tryParse('${sentAt ?? ''}');
        return joined == null || (at != null && !at.isBefore(joined));
      }
      Map<String, dynamic>? state(String id) => db.store['users/$uid/notification_states/$id'];
      final feed = <Map<String, dynamic>>[
        for (final d in db.docsIn('notifications'))
          if (['all', role].contains(d.data()?['audience'] ?? 'all') &&
              !['pending', 'active'].contains(d.data()?['status']) &&
              afterJoin(d.data()?['sent_at']))
            {..._row(d), 'kind': 'broadcast'},
        for (final d in db.docsIn('users/$uid/notifications')) {..._row(d), 'kind': 'personal'},
      ];
      return {
        'notifications': [
          for (final n in feed)
            if (state(n['id'] as String)?['is_deleted'] != true)
              {...n, 'is_read': state(n['id'] as String)?['is_read'] == true || n['is_read'] == true},
        ],
      };
    }
    if (path == '/v1/notifications/read') {
      for (final id in (b['ids'] as List)) {
        final key = 'users/$uid/notification_states/$id';
        db.store[key] = {...?db.store[key], 'is_read': true};
      }
      return {'updated': (b['ids'] as List).length};
    }
    if (segs.length == 5 && segs[2] == 'notifications') {
      final key = 'users/$uid/notification_states/${segs[3]}';
      db.store[key] = {
        ...?db.store[key],
        if (segs[4] == 'delete') ...{'is_deleted': true, 'is_read': true},
        if (segs[4] == 'restore') 'is_deleted': false,
      };
      return {'ok': true};
    }

    // باقي المسارات: فاضية
    if (method == 'GET') return <String, dynamic>{};
    return {'ok': true};
  }
}

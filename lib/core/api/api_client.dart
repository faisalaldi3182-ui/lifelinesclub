import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_doc.dart';

export 'api_doc.dart';

/// خطأ من الـ API — نفس شكل HttpsError القديم: { code, message }.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status = 0, this.details});

  final String code;
  final String message;
  final int status;
  final Object? details;

  @override
  String toString() => message;
}

/// بيعالج الطلب بدل الشبكة (الاختبارات).
typedef ApiHandler =
    Future<Object?> Function(String method, String path, Object? body);

/// عميل الـ API (api.lifelinesclub.com) — بديل Firestore وCloud Functions
/// وStorage في التطبيق. كل طلب بيبعت Firebase ID Token + توكن App Check.
class Api {
  Api._();

  static String baseUrl = const String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://api.lifelinesclub.com',
  );

  @visibleForTesting
  static ApiHandler? debugHandler;

  static http.Client _client = http.Client();

  @visibleForTesting
  static set client(http.Client c) => _client = c;

  static const _timeout = Duration(seconds: 30);

  /// بيتبعت بعد أي تعديل ناجح — القوايم المفتوحة ([liveQuery]) بتتحدّث
  /// فوراً بدل ما تستنى الدورة الجاية.
  static final StreamController<String> _changes =
      StreamController<String>.broadcast();
  static Stream<String> get changes => _changes.stream;

  static void notifyChanged(String path) => _changes.add(path);

  static Future<Map<String, String>> _headers({bool json = true}) async {
    String? token;
    String? appCheck;
    try {
      token = await FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {}
    try {
      appCheck = await FirebaseAppCheck.instance.getToken();
    } catch (_) {
      // App Check مش متاح (محاكي / نسخة مش من المتجر) — السيرفر في وضع المراقبة
    }
    return {
      if (json) 'content-type': 'application/json',
      'authorization': ?(token == null ? null : 'Bearer $token'),
      'x-firebase-appcheck': ?appCheck,
    };
  }

  static Uri uri(String path, [Map<String, Object?>? query]) {
    final q = <String, String>{
      for (final e in (query ?? const <String, Object?>{}).entries)
        if (e.value != null && '${e.value}'.isNotEmpty) e.key: '${e.value}',
    };
    return Uri.parse('$baseUrl$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  static Future<Map<String, dynamic>> get(
    String path, {
    Map<String, Object?>? query,
  }) => _send('GET', path, query: query);

  static Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send('POST', path, body: body ?? const {});

  static Future<Map<String, dynamic>> put(String path, [Object? body]) =>
      _send('PUT', path, body: body ?? const {});

  static Future<Map<String, dynamic>> patch(String path, [Object? body]) =>
      _send('PATCH', path, body: body ?? const {});

  static Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, Object?>? query,
  }) => _send('DELETE', path, query: query);

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    final handler = debugHandler;
    Object? decoded;
    if (handler != null) {
      decoded = await handler(method, uri(path, query).toString().substring(baseUrl.length), body);
    } else {
      final req = http.Request(method, uri(path, query));
      req.headers.addAll(await _headers(json: body != null));
      if (body != null) req.body = jsonEncode(body);
      try {
        final res = await http.Response.fromStream(await _client.send(req).timeout(_timeout));
        decoded = _decode(res);
      } on SocketException {
        throw const ApiException('unavailable', 'تعذّر الاتصال، تحقق من الإنترنت.');
      } on TimeoutException {
        throw const ApiException('unavailable', 'انتهت مهلة الاتصال، حاول مرة أخرى.');
      } on http.ClientException {
        throw const ApiException('unavailable', 'تعذّر الاتصال، تحقق من الإنترنت.');
      }
    }
    if (method != 'GET') notifyChanged(path);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
  }

  static Object? _decode(http.Response res) {
    Object? json;
    try {
      json = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      json = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    final err = json is Map && json['error'] is Map ? json['error'] as Map : const {};
    throw ApiException(
      '${err['code'] ?? 'internal'}',
      '${err['message'] ?? 'حدث خطأ، حاول مرة أخرى.'}',
      status: res.statusCode,
      details: err['details'],
    );
  }

  /// رفع ملف (multipart) ← { key, url, ... }.
  static Future<Map<String, dynamic>> upload(
    String kind,
    List<int> bytes,
    String filename, {
    Map<String, Object?>? query,
  }) async {
    final handler = debugHandler;
    if (handler != null) {
      final r = await handler('UPLOAD', '/v1/files?kind=$kind', filename);
      return r is Map ? Map<String, dynamic>.from(r) : {};
    }
    final req = http.MultipartRequest('POST', uri('/v1/files', {'kind': kind, ...?query}));
    req.headers.addAll(await _headers(json: false));
    req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    try {
      final res = await http.Response.fromStream(
        await _client.send(req).timeout(const Duration(minutes: 3)),
      );
      final json = _decode(res);
      notifyChanged('/v1/files');
      return json is Map ? Map<String, dynamic>.from(json) : {};
    } on SocketException {
      throw const ApiException('unavailable', 'تعذّر رفع الملف، تحقق من الإنترنت.');
    } on TimeoutException {
      throw const ApiException('unavailable', 'انتهت مهلة رفع الملف.');
    }
  }

  /// يرفع ملف من الجهاز ويرجّع رابطه (العام) أو المفتاح (الخاص).
  static Future<Map<String, dynamic>> uploadFile(
    String kind,
    File file, {
    Map<String, Object?>? query,
  }) async => upload(kind, await file.readAsBytes(), file.path.split(Platform.pathSeparator).last, query: query);
}

/// بديل `.snapshots()`: يجيب البيانات أول ما حد يسمع، وبعدين كل [every]،
/// وفوراً بعد أي تعديل من التطبيق نفسه ([Api.changes]).
Stream<T> liveQuery<T>(
  Future<T> Function() fetch, {
  Duration every = const Duration(seconds: 30),
}) {
  // Stream.multi: كل مستمع ليه اشتراكه وتحديثه الخاص — زي snapshots() في
  // Firestore، فنفس الـ stream ينفع يتسمع له من أكتر من StreamBuilder.
  return Stream<T>.multi((controller) {
    Timer? timer;
    Timer? debounce;
    StreamSubscription<String>? changes;
    var loading = false;
    var again = false;
    var closed = false;

    Future<void> load() async {
      if (closed) return;
      if (loading) {
        again = true;
        return;
      }
      loading = true;
      try {
        final value = await fetch();
        if (!closed) controller.addSync(value);
      } catch (e, st) {
        if (!closed) controller.addErrorSync(e, st);
      } finally {
        loading = false;
        if (again && !closed) {
          again = false;
          unawaited(load());
        }
      }
    }

    unawaited(load());
    timer = Timer.periodic(every, (_) => load());
    changes = Api.changes.listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 300), load);
    });
    controller.onCancel = () async {
      closed = true;
      timer?.cancel();
      debounce?.cancel();
      await changes?.cancel();
    };
  });
}

/// قايمة من رد الـ API (`{ items: [...] }`) ← خرايط.
List<Map<String, dynamic>> listOf(Map<String, dynamic> json, String key) => [
  for (final e in (json[key] as List? ?? const []))
    if (e is Map) Map<String, dynamic>.from(e),
];

/// قايمة من الـ API كمستندات ([ApiDoc]) بتتحدّث دورياً — بديل
/// `collection(...).snapshots()` في الشاشات.
Stream<List<ApiDoc>> watchDocs(
  String path,
  String key, {
  Map<String, Object?>? query,
  int? take,
  String idField = 'id',
  Duration every = const Duration(seconds: 30),
}) => liveQuery(() async {
  final docs = apiDocs((await Api.get(path, query: query))[key], idField: idField);
  return take == null ? docs : docs.take(take).toList();
}, every: every);

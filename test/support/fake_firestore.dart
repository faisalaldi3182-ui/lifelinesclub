// بديل fake_cloud_firestore للاختبارات بعد ما التطبيق اتنقل للـ API:
// نفس الواجهة اللي الاختبارات بتستخدمها (collection / doc / add / set /
// get)، والبيانات بتتقري من خلال API مزيف ([FakeApiServer]) بنفس شكل ردود
// السيرفر — فالخدمات والشاشات بتتختبر من غير شبكة.
import 'dart:math';

import 'package:lifeliensclub/core/api/api_client.dart';

import 'fake_api_server.dart';

class FakeFirebaseFirestore {
  /// [uid] = المستخدم "المسجّل" في الطلبات (زي التوكن).
  FakeFirebaseFirestore({this.uid = 'u1'}) {
    server = FakeApiServer(this);
    Api.debugHandler = server.handle;
  }

  String uid;
  late final FakeApiServer server;

  /// المسار الكامل للمستند ← بياناته (car_washes/w1/packages/p1 ...).
  final Map<String, Map<String, dynamic>> store = {};
  int _seq = 0;

  String newId() => 'id${_seq++}${Random().nextInt(9999)}';

  FakeCollection collection(String path) => FakeCollection(this, path);

  FakeDocRef doc(String path) => FakeDocRef(this, path);

  /// كل مستندات مجموعة مباشرة (من غير المجموعات الفرعية).
  List<ApiDoc> docsIn(String path) {
    final depth = path.split('/').length + 1;
    return [
      for (final e in store.entries)
        if (e.key.startsWith('$path/') && e.key.split('/').length == depth)
          ApiDoc(e.key.split('/').last, {'id': e.key.split('/').last, ...e.value}),
    ];
  }

  /// كل مستندات المجموعات اللي اسمها [name] تحت أي مستند (collectionGroup).
  List<(String parentId, ApiDoc doc)> group(String name) => [
    for (final e in store.entries)
      if (e.key.split('/').length >= 4 && e.key.split('/')[e.key.split('/').length - 2] == name)
        (
          e.key.split('/')[e.key.split('/').length - 3],
          ApiDoc(e.key.split('/').last, {'id': e.key.split('/').last, ...e.value}),
        ),
  ];
}

class FakeCollection {
  FakeCollection(this.db, this.path);
  final FakeFirebaseFirestore db;
  final String path;

  FakeDocRef doc([String? id]) => FakeDocRef(db, '$path/${id ?? db.newId()}');

  Future<FakeDocRef> add(Map<String, dynamic> data) async {
    final ref = doc();
    await ref.set(data);
    return ref;
  }

  Future<FakeQuerySnapshot> get() async => FakeQuerySnapshot(db.docsIn(path));
}

class FakeQuerySnapshot {
  FakeQuerySnapshot(this.docs);
  final List<ApiDoc> docs;
  int get size => docs.length;
}

class FakeDocRef {
  FakeDocRef(this.db, this.path);
  final FakeFirebaseFirestore db;
  final String path;

  String get id => path.split('/').last;

  FakeCollection collection(String name) => FakeCollection(db, '$path/$name');

  Future<void> set(Map<String, dynamic> data) async => db.store[path] = {...data};

  Future<void> update(Map<String, dynamic> data) async =>
      db.store[path] = {...?db.store[path], ...data};

  Future<void> delete() async => db.store.remove(path);

  Future<FakeDocSnapshot> get() async => FakeDocSnapshot(id, db.store[path]);
}

/// مستند زي ApiDoc، بس ممكن يكون مش موجود.
class FakeDocSnapshot extends ApiDoc {
  FakeDocSnapshot(String id, Map<String, dynamic>? data)
    : _exists = data != null,
      super(id, {'id': id, ...?data});

  final bool _exists;

  @override
  bool get exists => _exists;
}

/// بديل Timestamp في البيانات اللي الاختبارات بتحطها: نفس شكل تواريخ الـ API.
abstract final class Timestamp {
  static String fromDate(DateTime d) => d.toUtc().toIso8601String();
  static String now() => DateTime.now().toUtc().toIso8601String();
}

/// صف من رد الـ API بنفس شكل مستند Firestore القديم (`id` + `data()`)،
/// عشان موديلات اللوحة تفضل بنفس قراءتها للحقول (snake_case).
class ApiDoc {
  ApiDoc(this.id, Map<String, dynamic> data) : _data = data;

  /// صف من الـ API: المعرّف في [idField] (الافتراضي `id`).
  factory ApiDoc.fromJson(Map<String, dynamic> json, {String idField = 'id'}) =>
      ApiDoc('${json[idField] ?? ''}', json);

  final String id;
  final Map<String, dynamic> _data;

  Map<String, dynamic>? data() => _data;
  bool get exists => true;
}

/// قايمة صفوف ← ApiDoc.
List<ApiDoc> apiDocs(Object? list, {String idField = 'id'}) => [
  for (final e in (list as List? ?? const []))
    if (e is Map) ApiDoc.fromJson(Map<String, dynamic>.from(e), idField: idField),
];

/// تاريخ من الـ API (ISO 8601) أو DateTime أو ملّي ثانية ← وقت محلي.
DateTime? apiDate(Object? v) {
  if (v is DateTime) return v.toLocal();
  if (v is String) return DateTime.tryParse(v)?.toLocal();
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  return null;
}

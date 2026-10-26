/// نموذج فيديو الأكاديمية — يدعم عنواناً/تصنيفاً/وصفاً بلغتين (عربي/إنجليزي).
///
/// المستندات الحالية في Firestore تحتوي فقط على الحقول القديمة أحادية
/// اللغة (`title`, `category`, `description`) بالعربية. لضمان عدم اختفاء
/// أي محتوى قديم، هذا النموذج يقرأ الحقول الجديدة (`title_ar`/`title_en`
/// ...إلخ) إن وُجدت، ويستخدم الحقل القديم كمصدر عربي احتياطي إن لم توجد.
class CourseVideo {
  const CourseVideo({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.categoryAr,
    required this.categoryEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.duration,
    required this.videoUrl,
    this.thumbnailUrl = '',
  });

  final String id;
  final String titleAr;
  final String titleEn;
  final String categoryAr;
  final String categoryEn;
  final String descriptionAr;
  final String descriptionEn;
  final String duration;
  final String videoUrl;

  /// صورة الغلاف التي رفعها الأدمن (أو لقطة من الفيديو) — فارغة إن لم تُحدَّد.
  final String thumbnailUrl;

  factory CourseVideo.fromFirestore(String id, Map<String, dynamic> data) {
    return CourseVideo(
      id: id,
      titleAr: (data['title_ar'] ?? data['title'] ?? '').toString(),
      titleEn: (data['title_en'] ?? '').toString(),
      categoryAr: (data['category_ar'] ?? data['category'] ?? '').toString(),
      categoryEn: (data['category_en'] ?? '').toString(),
      descriptionAr: (data['description_ar'] ?? data['description'] ?? '')
          .toString(),
      descriptionEn: (data['description_en'] ?? '').toString(),
      duration: (data['duration'] ?? '').toString(),
      videoUrl: (data['video_url'] ?? '').toString(),
      thumbnailUrl: (data['thumbnail_url'] ?? '').toString(),
    );
  }

  /// العنوان بلغة التطبيق الحالية — يرجع تلقائياً للعربية إن كان الحقل
  /// الإنجليزي فارغاً (لم تتم ترجمته بعد في قاعدة البيانات).
  String title(String languageCode) =>
      _pick(languageCode, ar: titleAr, en: titleEn);

  String category(String languageCode) =>
      _pick(languageCode, ar: categoryAr, en: categoryEn);

  String description(String languageCode) =>
      _pick(languageCode, ar: descriptionAr, en: descriptionEn);

  static String _pick(
    String languageCode, {
    required String ar,
    required String en,
  }) {
    if (languageCode == 'en' && en.trim().isNotEmpty) return en;
    return ar;
  }
}

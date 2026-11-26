import '../core/api/api_client.dart';
import '../models/service_category.dart';

/// فئات الخدمات (غسيل / زيوت / كفرات ...) وعمولات التقسيط.
class ServiceCategoryService {
  ServiceCategoryService();

  static List<ServiceCategory>? _cache;

  /// آخر فئات اتحمّلت (أو الافتراضية) — للعرض الفوري من غير انتظار.
  static List<ServiceCategory> get cached =>
      _cache ?? kDefaultServiceCategories;

  /// الفئات بالترتيب (الظاهرة بس لو [activeOnly]).
  Future<List<ServiceCategory>> load({bool activeOnly = true}) async {
    try {
      final json = await Api.get('/v1/service-categories');
      final docs = apiDocs(json['items']);
      final list = docs.isEmpty
          ? List.of(kDefaultServiceCategories)
          : (docs.map(ServiceCategory.fromFirestore).toList()
              ..sort((a, b) => a.order.compareTo(b.order)));
      _cache = list;
      return activeOnly ? list.where((c) => c.isActive).toList() : list;
    } catch (_) {
      final list = cached;
      return activeOnly ? list.where((c) => c.isActive).toList() : list;
    }
  }

  static ServiceCategory? byId(String id) {
    for (final c in cached) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<InstallmentFees> loadFees() async {
    try {
      final json = await Api.get('/v1/settings/payment_fees');
      final data = json['data'];
      return InstallmentFees.fromMap(data is Map ? Map<String, dynamic>.from(data) : null);
    } catch (_) {
      return InstallmentFees.defaults;
    }
  }
}

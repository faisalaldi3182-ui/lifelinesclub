import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../models/car_wash_models.dart';
import '../models/service_category.dart' show parseItemKind;
import '../services/wash_discovery_service.dart';

/// عنصر في السلة (باقة أو منتج) — بيتحفظ على الجهاز لحد الدفع.
@immutable
class CartItem {
  const CartItem({
    required this.washId,
    required this.washName,
    required this.washLogoUrl,
    required this.packageId,
    required this.nameAr,
    required this.nameEn,
    required this.kind,
    required this.category,
    required this.imageUrl,
    required this.size,
    required this.unitPrice,
    required this.installmentPrice,
    required this.installmentEnabled,
    required this.quantity,
    required this.maxQuantity,
    this.branchId,
    this.vehicleId,
    this.plate,
  });

  factory CartItem.from(
    PackageListing listing, {
    required SizePrice price,
    int quantity = 1,
    String? vehicleId,
    String? plate,
  }) {
    final p = listing.package;
    final w = listing.wash;
    return CartItem(
      washId: w.wash.id,
      washName: w.wash.name,
      washLogoUrl: w.wash.logoUrl,
      packageId: p.id,
      nameAr: p.nameAr,
      nameEn: p.nameEn,
      kind: p.kind,
      category: p.serviceCategory,
      imageUrl: p.imageUrls.firstOrNull ?? '',
      size: price.size,
      unitPrice: price.price,
      installmentPrice: price.installmentPrice,
      installmentEnabled: p.installmentEnabled,
      quantity: p.isPackage ? 1 : quantity,
      maxQuantity: p.isPackage ? 1 : (p.maxQuantity > 0 ? p.maxQuantity : 1),
      // باقة فرع واحد: أقرب فرع (السيرفر بيتأكد)
      branchId: p.branchScope == BranchScope.single ? w.nearestBranch?.id : null,
      vehicleId: vehicleId,
      plate: plate,
    );
  }

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
    washId: '${j['washId']}',
    washName: '${j['washName'] ?? ''}',
    washLogoUrl: '${j['washLogoUrl'] ?? ''}',
    packageId: '${j['packageId']}',
    nameAr: '${j['nameAr'] ?? ''}',
    nameEn: '${j['nameEn'] ?? ''}',
    kind: parseItemKind(j['kind']),
    category: '${j['category'] ?? ''}',
    imageUrl: '${j['imageUrl'] ?? ''}',
    size: VehicleSizeX.fromKey(j['size']) ?? VehicleSize.any,
    unitPrice: (j['unitPrice'] as num?)?.toDouble() ?? 0,
    installmentPrice: (j['installmentPrice'] as num?)?.toDouble(),
    installmentEnabled: j['installmentEnabled'] == true,
    quantity: (j['quantity'] as num?)?.toInt() ?? 1,
    maxQuantity: (j['maxQuantity'] as num?)?.toInt() ?? 1,
    branchId: j['branchId'] as String?,
    vehicleId: j['vehicleId'] as String?,
    plate: j['plate'] as String?,
  );

  final String washId;
  final String washName;
  final String washLogoUrl;
  final String packageId;
  final String nameAr;
  final String nameEn;
  final ItemKind kind;
  final String category;
  final String imageUrl;
  final VehicleSize size;
  final double unitPrice;
  final double? installmentPrice;
  final bool installmentEnabled;
  final int quantity;
  final int maxQuantity;
  final String? branchId;
  final String? vehicleId;
  final String? plate;

  bool get isPackage => kind == ItemKind.package;
  String get key => '${washId}_${packageId}_${size.key}';
  String name(String lang) => lang == 'en' && nameEn.isNotEmpty ? nameEn : nameAr;

  double priceFor(String method) =>
      (kInstallmentMethods.contains(method) ? (installmentPrice ?? unitPrice) : unitPrice) * quantity;

  CartItem withQuantity(int q) => CartItem(
    washId: washId,
    washName: washName,
    washLogoUrl: washLogoUrl,
    packageId: packageId,
    nameAr: nameAr,
    nameEn: nameEn,
    kind: kind,
    category: category,
    imageUrl: imageUrl,
    size: size,
    unitPrice: unitPrice,
    installmentPrice: installmentPrice,
    installmentEnabled: installmentEnabled,
    quantity: q.clamp(1, maxQuantity),
    maxQuantity: maxQuantity,
    branchId: branchId,
    vehicleId: vehicleId,
    plate: plate,
  );

  Map<String, dynamic> toJson() => {
    'washId': washId,
    'washName': washName,
    'washLogoUrl': washLogoUrl,
    'packageId': packageId,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'kind': kind.name,
    'category': category,
    'imageUrl': imageUrl,
    'size': size.key,
    'unitPrice': unitPrice,
    'installmentPrice': installmentPrice,
    'installmentEnabled': installmentEnabled,
    'quantity': quantity,
    'maxQuantity': maxQuantity,
    'branchId': branchId,
    'vehicleId': vehicleId,
    'plate': plate,
  };

  /// اللي بيتبعت للسيرفر (السيرفر بيحسب السعر بنفسه).
  Map<String, dynamic> toRequest() => {
    'washId': washId,
    'packageId': packageId,
    'size': size.key,
    if (quantity > 1) 'quantity': quantity,
    'branchId': ?branchId,
    'vehicleId': ?vehicleId,
    if (plate != null && plate!.trim().isNotEmpty) 'plate': plate!.trim(),
  };
}

/// السلة: عناصر من كذا مركز بتتدفع مرة واحدة.
abstract final class ClubCart {
  static const _prefKey = 'club_cart_v1';
  static const maxItems = 10;
  static final ValueNotifier<List<CartItem>> items = ValueNotifier(const []);
  static bool _loaded = false;

  static int get count => items.value.fold(0, (n, i) => n + i.quantity);

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw == null) return;
      final list = jsonDecode(raw);
      if (list is List) {
        items.value = [
          for (final j in list)
            if (j is Map) CartItem.fromJson(Map<String, dynamic>.from(j)),
        ];
      }
    } catch (e) {
      debugPrint('⚠️ [Cart] load: $e');
    }
  }

  static Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode([for (final i in items.value) i.toJson()]));
    } catch (_) {}
  }

  /// `false` لو السلة مليانة.
  static bool add(CartItem item) {
    final list = [...items.value];
    final at = list.indexWhere((i) => i.key == item.key);
    if (at >= 0) {
      final existing = list[at];
      list[at] = existing.isPackage ? item : existing.withQuantity(existing.quantity + item.quantity);
    } else {
      if (list.length >= maxItems) return false;
      list.add(item);
    }
    items.value = list;
    _save();
    return true;
  }

  static void setQuantity(String key, int quantity) {
    items.value = [
      for (final i in items.value)
        if (i.key == key) i.withQuantity(quantity) else i,
    ];
    _save();
  }

  static void remove(String key) {
    items.value = [
      for (final i in items.value)
        if (i.key != key) i,
    ];
    _save();
  }

  static void clear() {
    items.value = const [];
    _save();
  }

  /// التقسيط متاح بس لو كل العناصر بتسمح بيه.
  static bool get installmentAllowed =>
      items.value.isNotEmpty && items.value.every((i) => i.installmentEnabled);

  static double total(String method) => items.value.fold(0.0, (s, i) => s + i.priceFor(method));
}

class CartSession {
  const CartSession({required this.groupId, required this.checkoutUrl, required this.amount});

  final String groupId;
  final Uri checkoutUrl;
  final double amount;
}

/// حالة دفعة السلة + طلباتها (لشاشة "تم الدفع").
class CartStatus {
  const CartStatus({required this.status, required this.orders});

  final String status;
  final List<Map<String, dynamic>> orders;
}

class CartCheckoutService {
  const CartCheckoutService();

  /// يرمي [ApiException]؛ `details.index` = رقم العنصر اللي فيه المشكلة.
  Future<CartSession> checkout(List<CartItem> items, {required String method}) async {
    final data = await Api.post('/v1/cart/checkout', {
      'method': method,
      'items': [for (final i in items) i.toRequest()],
    });
    return CartSession(
      groupId: '${data['groupId']}',
      checkoutUrl: Uri.parse('${data['checkoutUrl']}'),
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
    );
  }

  Stream<CartStatus> watch(String groupId) => liveQuery(() async {
    final json = await Api.get('/v1/cart/${Uri.encodeComponent(groupId)}');
    return CartStatus(
      status: '${(json['group'] as Map?)?['status'] ?? 'pending'}',
      orders: [
        for (final o in (json['orders'] as List? ?? const []))
          if (o is Map) Map<String, dynamic>.from(o),
      ],
    );
  }, every: const Duration(seconds: 3));
}

/// طلب منتج: المركز بيتواصل مع العميل (new ← contacted ← completed).
class ProductOrder {
  ProductOrder(this.raw);

  final Map<String, dynamic> raw;

  String get id => '${raw['id']}';
  String get washId => '${raw['wash_id'] ?? ''}';
  String get washName => '${raw['wash_name'] ?? ''}';
  String get washPhone => '${raw['wash_phone'] ?? ''}';
  String get washLogoUrl => '${raw['wash_logo_url'] ?? ''}';
  String get name => '${raw['package_name_ar'] ?? ''}';
  String get category => '${raw['service_category'] ?? ''}';
  int get quantity => (raw['quantity'] as num?)?.toInt() ?? 1;
  double get amount => double.tryParse('${raw['amount']}') ?? 0;
  String get cardId => '${raw['card_id'] ?? ''}';
  String get status => '${raw['fulfillment_status'] ?? 'new'}';
  String? get method => raw['fulfillment_method'] as String?;
  String get note => '${raw['fulfillment_note'] ?? ''}';
  String get paymentMethod => '${raw['payment_method'] ?? ''}';
  String? get invoiceId => raw['invoice_id'] as String?;
  DateTime? get paidAt => apiDate(raw['paid_at']);
  DateTime? get contactedAt => apiDate(raw['contacted_at']);
  DateTime? get completedAt => apiDate(raw['completed_at']);
  String? get imageUrl {
    final list = raw['item_image_urls'];
    return list is List && list.isNotEmpty ? '${list.first}' : null;
  }

  bool get cancelled => status == 'cancelled';

  /// 0 = اتبعت، 1 = المركز تواصل، 2 = اتسلّم (أو اتلغى)
  int get step => switch (status) {
    'completed' || 'cancelled' => 2,
    'contacted' => 1,
    _ => 0,
  };
}

class ProductOrderService {
  const ProductOrderService();

  Stream<List<ProductOrder>> watchMine() => liveQuery(() async {
    final json = await Api.get('/v1/me/product-orders');
    return [for (final o in listOf(json, 'orders')) ProductOrder(o)];
  }, every: const Duration(minutes: 1));
}

/// زيارة (غسلة أو استلام) مستنية تقييم.
class PendingRating {
  PendingRating(this.raw);

  final Map<String, dynamic> raw;
  String get cardId => '${raw['card_id']}';
  String get redemptionId => '${raw['redemption_id']}';
  String get washName => '${raw['wash_name'] ?? ''}';
  String get washLogoUrl => '${raw['wash_logo_url'] ?? ''}';
  String get branchName => '${raw['branch_name'] ?? ''}';
  String get itemName => '${raw['package_name_ar'] ?? ''}';
  bool get isProduct => '${raw['item_kind'] ?? 'package'}' != 'package';
}

class RatingService {
  const RatingService();

  static const tags = ['clean', 'fast', 'polite', 'value', 'slow', 'not_clean'];

  Future<PendingRating?> pending() async {
    final json = await Api.get('/v1/me/ratings/pending');
    final v = json['visit'];
    return v is Map ? PendingRating(Map<String, dynamic>.from(v)) : null;
  }

  Future<void> submit(PendingRating visit, {required int stars, List<String> tags = const [], String comment = ''}) =>
      Api.post('/v1/me/ratings', {
        'cardId': visit.cardId,
        'redemptionId': visit.redemptionId,
        'stars': stars,
        'tags': tags,
        'comment': comment,
      });

  Future<void> skip(PendingRating visit) =>
      Api.post('/v1/me/ratings/skip', {'cardId': visit.cardId, 'redemptionId': visit.redemptionId});
}

import '../core/api/api_client.dart';
import '../models/wash_card.dart';

class CheckoutSession {
  const CheckoutSession({required this.orderId, required this.checkoutUrl});

  final String orderId;
  final Uri checkoutUrl;
}

/// شراء باقة: السيرفر يحسب السعر ويعمل الطلب ويرجّع صفحة الدفع، والتطبيق
/// يستنى الطلب يبقى "مدفوع" (السيرفر بس هو اللي بيأكده ويعمل الكارت).
class PackageOrderService {
  PackageOrderService();

  /// يرمي [ApiException] برسالة جاهزة للعرض لو الشراء مرفوض.
  Future<CheckoutSession> createOrder({
    required String washId,
    required String packageId,
    required String size,
    String? branchId,
    String? plate,
    String method = 'card',
    String? offerId,
    String? vehicleId,
    int quantity = 1,
  }) async {
    final data = await Api.post('/v1/orders', {
      'washId': washId,
      'packageId': packageId,
      'size': size,
      'method': method,
      'branchId': ?branchId,
      'offerId': ?offerId,
      'vehicleId': ?vehicleId,
      if (quantity > 1) 'quantity': quantity,
      if (plate != null && plate.trim().isNotEmpty) 'plate': plate.trim(),
    });
    return CheckoutSession(
      orderId: '${data['orderId']}',
      checkoutUrl: Uri.parse('${data['checkoutUrl']}'),
    );
  }

  /// حالة الطلب: pending | paid | cancelled | failed — بيتأكد كل 3 ثواني
  /// والعميل في صفحة الدفع.
  Stream<String> watchStatus(String orderId) => liveQuery(() async {
    final json = await Api.get('/v1/orders/${Uri.encodeComponent(orderId)}');
    return '${(json['order'] as Map?)?['status'] ?? 'pending'}';
  }, every: const Duration(seconds: 3));

  /// الكارت بيتعمل برقم الطلب نفسه.
  Future<WashCard?> cardForOrder(String orderId) async {
    try {
      final json = await Api.get('/v1/cards/${Uri.encodeComponent(orderId)}');
      final card = json['card'];
      return card is Map ? WashCard.fromFirestore(ApiDoc.fromJson(Map<String, dynamic>.from(card))) : null;
    } on ApiException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }
}

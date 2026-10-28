import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/wash_card.dart';

class CheckoutSession {
  const CheckoutSession({required this.orderId, required this.checkoutUrl});
  final String orderId;
  final Uri checkoutUrl;
}

/// شراء باقة: السيرفر يحسب السعر ويعمل الطلب ويرجّع صفحة الدفع، والتطبيق
/// يستنى الطلب يبقى "مدفوع" (السيرفر بس هو اللي بيأكده ويعمل الكارت).
class PackageOrderService {
  PackageOrderService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  /// يرمي [FirebaseFunctionsException] برسالة جاهزة للعرض لو الشراء مرفوض.
  Future<CheckoutSession> createOrder({
    required String washId,
    required String packageId,
    required String size,
    String? branchId,
    String? plate,
    String method = 'card',
    String? offerId,
  }) async {
    final result = await _functions
        .httpsCallable('createPackageOrder')
        .call<Object?>({
          'washId': washId,
          'packageId': packageId,
          'size': size,
          'method': method,
          'branchId': ?branchId,
          'offerId': ?offerId,
          if (plate != null && plate.trim().isNotEmpty) 'plate': plate.trim(),
        });
    final data = Map<String, dynamic>.from(result.data as Map);
    return CheckoutSession(
      orderId: '${data['orderId']}',
      checkoutUrl: Uri.parse('${data['checkoutUrl']}'),
    );
  }

  /// حالة الطلب: pending | paid | cancelled | failed
  Stream<String> watchStatus(String orderId) => _db
      .collection('package_orders')
      .doc(orderId)
      .snapshots()
      .map((doc) => '${doc.data()?['status'] ?? 'pending'}');

  /// الكارت بيتعمل برقم الطلب نفسه.
  Future<WashCard?> cardForOrder(String orderId) async {
    final doc = await _db.collection('wash_cards').doc(orderId).get();
    return doc.exists ? WashCard.fromFirestore(doc) : null;
  }
}

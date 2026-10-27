import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/invoice.dart';

/// الفواتير (قراية بس — الإصدار من السيرفر) والملف الضريبي للمغسلة.
class InvoiceService {
  InvoiceService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _invoices =>
      _db.collection('invoices');

  DocumentReference<Map<String, dynamic>> _taxDoc(String washId) =>
      _db.collection('car_washes').doc(washId).collection('tax').doc('profile');

  Stream<Invoice?> watchInvoice(String id) => _invoices
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? Invoice.fromFirestore(d) : null);

  /// فاتورة شراء الكارت ده (فاتورة البيع اللي اتصدرت مع الدفع).
  Stream<Invoice?> watchCardInvoice({
    required String cardId,
    required String customerId,
  }) => _invoices
      .where('customer_id', isEqualTo: customerId)
      .where('card_id', isEqualTo: cardId)
      .limit(1)
      .snapshots()
      .map((s) => s.docs.isEmpty ? null : Invoice.fromFirestore(s.docs.first));

  /// كل فواتير المغسلة: مبيعاتها باسمها + فواتير عمولة المنصة عليها.
  Stream<List<Invoice>> watchWashInvoices(String washId) => _invoices
      .where('wash_id', isEqualTo: washId)
      .orderBy('issued_at', descending: true)
      .limit(500)
      .snapshots()
      .map((s) => s.docs.map(Invoice.fromFirestore).toList());

  Stream<WashTaxProfile> watchTaxProfile(String washId) =>
      _taxDoc(washId).snapshots().map((d) => WashTaxProfile.fromMap(d.data()));

  /// المغسلة تبعت بياناتها للمراجعة وتفوّض المنصة بإصدار الفواتير باسمها.
  /// الفواتير بتفضل تطلع بالبيانات المعتمدة القديمة لحد ما الإدارة تعتمد.
  Future<void> submitTaxProfile(String washId, TaxIdentity identity) =>
      _taxDoc(washId).set({
        'submitted': identity.toMap(),
        'submitted_at': FieldValue.serverTimestamp(),
        'review_status': 'pending',
        'consent': true,
        'consent_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
}

import '../core/api/api_client.dart';
import '../models/invoice.dart';

/// الفواتير (قراية بس — الإصدار من السيرفر) والملف الضريبي للمغسلة.
class InvoiceService {
  InvoiceService();

  static List<Invoice> _list(Map<String, dynamic> json) =>
      apiDocs(json['invoices']).map(Invoice.fromFirestore).toList();

  Stream<Invoice?> watchInvoice(String id) => liveQuery(() async {
    try {
      final json = await Api.get('/v1/invoices/${Uri.encodeComponent(id)}');
      final inv = json['invoice'];
      return inv is Map ? Invoice.fromFirestore(ApiDoc.fromJson(Map<String, dynamic>.from(inv))) : null;
    } on ApiException catch (e) {
      if (e.code == 'not-found' || e.code == 'permission-denied') return null;
      rethrow;
    }
  });

  /// فاتورة شراء الكارت ده (فاتورة البيع اللي اتصدرت مع الدفع).
  Stream<Invoice?> watchCardInvoice({
    required String cardId,
    required String customerId,
  }) => liveQuery(() async {
    final list = _list(await Api.get('/v1/invoices', query: {'cardId': cardId}));
    return list.isEmpty ? null : list.first;
  });

  /// "فواتيري": كل فواتير مشتريات العميل (الأحدث الأول).
  Stream<List<Invoice>> watchCustomerInvoices(String customerId) =>
      liveQuery(() async => _list(await Api.get('/v1/invoices')));

  /// كل فواتير المغسلة: مبيعاتها باسمها + فواتير عمولة المنصة عليها.
  Stream<List<Invoice>> watchWashInvoices(String washId) =>
      liveQuery(() async => _list(await Api.get('/v1/wash/invoices')));

  Stream<WashTaxProfile> watchTaxProfile(String washId) => liveQuery(() async {
    final json = await Api.get('/v1/wash/tax-profile');
    final p = json['profile'];
    return WashTaxProfile.fromMap(p is Map ? Map<String, dynamic>.from(p) : null);
  });

  /// المغسلة تبعت بياناتها للمراجعة وتفوّض المنصة بإصدار الفواتير باسمها.
  /// الفواتير بتفضل تطلع بالبيانات المعتمدة القديمة لحد ما الإدارة تعتمد.
  Future<void> submitTaxProfile(String washId, TaxIdentity identity) =>
      Api.put('/v1/wash/tax-profile', {
        'submitted': identity.toMap(),
        'consent': true,
      });
}

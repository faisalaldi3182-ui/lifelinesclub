import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/invoice_pdf.dart';
import 'package:lifeliensclub/models/invoice.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('invoice PDF builds with the Arabic font (receipt, no QR)', () async {
    final db = FakeFirebaseFirestore();
    final ref = db.collection('invoices').doc('sale_o2');
    await ref.set({
      'kind': 'sale',
      'document_type': 'sales_receipt',
      'is_tax_invoice': false,
      'third_party': true,
      'is_test': true,
      'invoice_no': 'TEST-WABCDE-000001',
      'vat_rate': 0,
      'seller': {'name': 'مغسلة صغيرة'},
      'issuer': {'name': 'شركة كنوز القوافل للصناعة', 'brand': 'لايف لاينز'},
      'buyer': {'name': 'أحمد'},
      'lines': [
        {'description': 'باقة', 'quantity': 1, 'net': 50, 'vat': 0, 'total': 50},
      ],
      'subtotal': 50,
      'vat_total': 0,
      'total': 50,
      'issued_at_iso': '2026-10-27T09:00:00.000Z',
    });
    final inv = Invoice.fromFirestore(await ref.get());
    expect(inv.qr, isNull);
    expect(inv.issuedAt, isNotNull);

    final bytes = await buildInvoicePdf(inv);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(5000));
  });
}

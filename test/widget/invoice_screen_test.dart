import '../support/fake_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/invoice.dart';
import 'package:lifeliensclub/screens/invoices/invoice_screen.dart';
import 'package:lifeliensclub/services/invoice_service.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('simplified tax invoice shows seller, VAT split and QR', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore(uid: 'c1');
    // نفس الشكل اللي buildSaleInvoice في السيرفر بيكتبه
    await db.collection('invoices').doc('sale_o1').set({
      'kind': 'sale',
      'document_type': 'simplified_tax_invoice',
      'is_tax_invoice': true,
      'third_party': true,
      'invoice_no': 'WABCDE-000012',
      'vat_rate': 0.15,
      'seller': {
        'name': 'مؤسسة النخبة لغسيل السيارات',
        'vat_number': '311111111100003',
        'address': 'طريق الملك فهد، الرياض',
      },
      'issuer': {'name': 'شركة كنوز القوافل للصناعة'},
      'buyer': {'name': 'أحمد', 'phone': '+966500000000'},
      'lines': [
        {
          'description': 'باقة 4 غسلات — سيدان',
          'quantity': 1,
          'net': 100,
          'vat': 15,
          'total': 115,
        },
      ],
      'subtotal': 100,
      'vat_total': 15,
      'total': 115,
      'issued_at': Timestamp.fromDate(DateTime(2026, 10, 27, 12)),
      'qr': 'AQ3ZhdmG2LPZhNip',
      'customer_id': 'c1',
      'card_id': 'o1',
    });

    // الكارت بيلاقي فاتورته بالعميل + الكارت
    // قراية حقيقية (برّه الوقت المزيف بتاع اختبار الشاشات)
    final found = await tester.runAsync(
      () => InvoiceService()
          .watchCardInvoice(cardId: 'o1', customerId: 'c1')
          .first,
    );
    expect(found?.invoiceNo, 'WABCDE-000012');
    expect(found?.isTaxInvoice, isTrue);
    expect(isValidVatNumber(found!.seller.vatNumber!), isTrue);

    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpLocalized(
      tester,
      InvoiceScreen(
        invoiceId: 'sale_o1',
        service: InvoiceService(),
      ),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text('فاتورة ضريبية مبسطة'), findsOneWidget);
    expect(find.text('مؤسسة النخبة لغسيل السيارات'), findsOneWidget);
    expect(find.textContaining('311111111100003'), findsOneWidget);
    expect(find.textContaining('115.00'), findsOneWidget);
    expect(find.textContaining('15.00'), findsWidgets);
    expect(find.textContaining('كنوز القوافل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

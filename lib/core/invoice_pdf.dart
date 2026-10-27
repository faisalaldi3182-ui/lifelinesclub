import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/invoice.dart';

/// عنوان المستند بالعربي والإنجليزي.
(String, String) invoiceTitles(Invoice inv) => switch (inv.documentType) {
  'simplified_tax_invoice' => ('فاتورة ضريبية مبسطة', 'Simplified Tax Invoice'),
  'tax_invoice' => ('فاتورة ضريبية', 'Tax Invoice'),
  'sales_receipt' => ('إيصال بيع', 'Sales Receipt'),
  _ => ('فاتورة', 'Invoice'),
};

String _sar(double v) => v.toStringAsFixed(2);

String invoiceDate(DateTime? d) {
  if (d == null) return '—';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

/// PDF الفاتورة (A4، عربي + إنجليزي) بخط التطبيق.
Future<List<int>> buildInvoicePdf(Invoice inv) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'),
  );
  final (titleAr, titleEn) = invoiceTitles(inv);
  const muted = PdfColor.fromInt(0xFF6B7280);
  const line = PdfColor.fromInt(0xFFE5E7EB);

  pw.Widget kv(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 125,
          child: pw.Text(
            label,
            style: const pw.TextStyle(color: muted, fontSize: 9),
          ),
        ),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ),
      ],
    ),
  );

  pw.Widget party(String heading, InvoiceParty p) => pw.Container(
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: line),
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(heading, style: pw.TextStyle(font: bold, fontSize: 11)),
        pw.SizedBox(height: 4),
        kv('الاسم / Name', p.name.isEmpty ? '—' : p.name),
        if (p.vatNumber != null) kv('الرقم الضريبي / VAT No.', p.vatNumber!),
        if (p.crNumber != null) kv('السجل التجاري / CR', p.crNumber!),
        if (p.address.isNotEmpty) kv('العنوان / Address', p.address),
        if (p.phone.isNotEmpty) kv('الجوال / Mobile', p.phone),
      ],
    ),
  );

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      textDirection: pw.TextDirection.rtl,
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      titleAr,
                      style: pw.TextStyle(font: bold, fontSize: 20),
                    ),
                    pw.Text(
                      titleEn,
                      style: const pw.TextStyle(color: muted, fontSize: 11),
                    ),
                    if (inv.isTest)
                      pw.Text(
                        'نسخة تجريبية — غير صالحة / TEST — NOT VALID',
                        style: pw.TextStyle(
                          font: bold,
                          color: PdfColors.red,
                          fontSize: 10,
                        ),
                      ),
                    pw.SizedBox(height: 8),
                    kv('رقم الفاتورة / No.', inv.invoiceNo),
                    kv('تاريخ الإصدار / Issue date', invoiceDate(inv.issuedAt)),
                    if (inv.period != null) kv('الفترة / Period', inv.period!),
                  ],
                ),
              ),
              if (inv.qr != null)
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: inv.qr!,
                  width: 110,
                  height: 110,
                ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: party('البائع / Seller', inv.seller)),
              pw.SizedBox(width: 10),
              pw.Expanded(child: party('المشتري / Buyer', inv.buyer)),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(font: bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF3F4F6),
            ),
            border: pw.TableBorder.all(color: line),
            cellAlignments: {
              0: pw.Alignment.centerRight,
              1: pw.Alignment.center,
              2: pw.Alignment.center,
              3: pw.Alignment.center,
              4: pw.Alignment.center,
            },
            headers: [
              'الوصف / Description',
              'الكمية / Qty',
              'قبل الضريبة / Net',
              'الضريبة ${(inv.vatRate * 100).round()}% / VAT',
              'الإجمالي / Total',
            ],
            data: [
              for (final l in inv.lines)
                [
                  l.description,
                  '${l.quantity}',
                  _sar(l.net),
                  _sar(l.vat),
                  _sar(l.total),
                ],
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.SizedBox(
              width: 260,
              child: pw.Column(
                children: [
                  kv(
                    'الإجمالي قبل الضريبة / Subtotal',
                    '${_sar(inv.subtotal)} SAR',
                  ),
                  kv('ضريبة القيمة المضافة / VAT', '${_sar(inv.vatTotal)} SAR'),
                  pw.Divider(color: line),
                  pw.Row(
                    children: [
                      pw.SizedBox(
                        width: 125,
                        child: pw.Text(
                          'الإجمالي / Total',
                          style: pw.TextStyle(font: bold, fontSize: 11),
                        ),
                      ),
                      pw.Text(
                        '${_sar(inv.total)} SAR',
                        style: pw.TextStyle(font: bold, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          pw.Spacer(),
          if (!inv.isTaxInvoice && !inv.isCommission)
            pw.Text(
              'البائع غير مسجّل في ضريبة القيمة المضافة — Seller is not registered for VAT',
              style: const pw.TextStyle(color: muted, fontSize: 9),
            ),
          if (inv.thirdParty && inv.issuer.name.isNotEmpty)
            pw.Text(
              'صدرت هذه الفاتورة نيابةً عن البائع بواسطة ${inv.issuer.name}'
              '${inv.issuer.brand.isNotEmpty ? ' (${inv.issuer.brand})' : ''}'
              '${inv.issuer.vatNumber != null ? ' — الرقم الضريبي ${inv.issuer.vatNumber}' : ''}'
              ' — Issued on behalf of the seller.',
              style: const pw.TextStyle(color: muted, fontSize: 8.5),
            ),
        ],
      ),
    ),
  );
  return doc.save();
}

/// يحفظ الفاتورة PDF ويفتح المشاركة (واتساب، إيميل، الملفات...).
Future<void> shareInvoicePdf(Invoice inv) async {
  final bytes = await buildInvoicePdf(inv);
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${inv.invoiceNo}.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/pdf')],
      subject: inv.invoiceNo,
    ),
  );
}

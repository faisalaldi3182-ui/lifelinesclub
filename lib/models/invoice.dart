import 'package:cloud_firestore/cloud_firestore.dart';

double _num(Object? v) => v is num ? v.toDouble() : 0;
String _str(Object? v) => v == null ? '' : '$v'.trim();
String? _opt(Object? v) => _str(v).isEmpty ? null : _str(v);

/// طرف في الفاتورة (البائع/المشتري/المُصدر) كما اتسجّل وقت الإصدار.
class InvoiceParty {
  const InvoiceParty({
    required this.name,
    this.vatNumber,
    this.crNumber,
    this.address = '',
    this.brand = '',
    this.phone = '',
  });

  final String name;
  final String? vatNumber;
  final String? crNumber;
  final String address;
  final String brand;
  final String phone;

  factory InvoiceParty.fromMap(Object? raw) {
    final m = raw is Map ? raw : const {};
    return InvoiceParty(
      name: _str(m['name']),
      vatNumber: _opt(m['vat_number']),
      crNumber: _opt(m['cr_number']),
      address: _str(m['address']),
      brand: _str(m['brand']),
      phone: _str(m['phone']),
    );
  }
}

class InvoiceLine {
  const InvoiceLine({
    required this.description,
    required this.quantity,
    required this.net,
    required this.vat,
    required this.total,
  });

  final String description;
  final int quantity;
  final double net;
  final double vat;
  final double total;
}

/// فاتورة صادرة من السيرفر — بيع باقة (باسم المغسلة) أو عمولة المنصة.
class Invoice {
  const Invoice({
    required this.id,
    required this.isCommission,
    required this.invoiceNo,
    required this.documentType,
    required this.isTaxInvoice,
    required this.thirdParty,
    required this.isTest,
    required this.vatRate,
    required this.seller,
    required this.buyer,
    required this.issuer,
    required this.lines,
    required this.subtotal,
    required this.vatTotal,
    required this.total,
    required this.issuedAt,
    this.period,
    this.qr,
  });

  final String id;
  final bool isCommission;
  final String invoiceNo;

  /// simplified_tax_invoice | sales_receipt | tax_invoice | invoice
  final String documentType;
  final bool isTaxInvoice;
  final bool thirdParty;
  final bool isTest;
  final double vatRate;
  final InvoiceParty seller;
  final InvoiceParty buyer;
  final InvoiceParty issuer;
  final List<InvoiceLine> lines;
  final double subtotal;
  final double vatTotal;
  final double total;
  final DateTime? issuedAt;
  final String? period;

  /// QR هيئة الزكاة (Base64 TLV) — للفواتير الضريبية بس.
  final String? qr;

  /// مفتاح ترجمة نوع المستند.
  String get typeKey => 'invoice.type_$documentType';

  factory Invoice.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final issued = d['issued_at'];
    final lines = d['lines'] is List ? d['lines'] as List : const [];
    return Invoice(
      id: doc.id,
      isCommission: d['kind'] == 'commission',
      invoiceNo: _str(d['invoice_no']),
      documentType: _str(d['document_type']),
      isTaxInvoice: d['is_tax_invoice'] == true,
      thirdParty: d['third_party'] == true,
      isTest: d['is_test'] == true,
      vatRate: _num(d['vat_rate']),
      seller: InvoiceParty.fromMap(d['seller']),
      buyer: InvoiceParty.fromMap(d['buyer']),
      issuer: InvoiceParty.fromMap(d['issuer']),
      lines: [
        for (final l in lines)
          if (l is Map)
            InvoiceLine(
              description: _str(l['description']),
              quantity: (l['quantity'] as num?)?.toInt() ?? 1,
              net: _num(l['net']),
              vat: _num(l['vat']),
              total: _num(l['total']),
            ),
      ],
      subtotal: _num(d['subtotal']),
      vatTotal: _num(d['vat_total']),
      total: _num(d['total']),
      issuedAt: issued is Timestamp
          ? issued.toDate()
          : DateTime.tryParse(_str(d['issued_at_iso']))?.toLocal(),
      period: _opt(d['period']),
      qr: _opt(d['qr']),
    );
  }
}

/// الرقم الضريبي السعودي: 15 رقم بيبدأ وبينتهي بـ 3.
bool isValidVatNumber(String v) => RegExp(r'^3\d{13}3$').hasMatch(v.trim());

/// البيانات الضريبية للمغسلة (اللي بتبعتها أو اللي اتعتمدت).
class TaxIdentity {
  const TaxIdentity({
    this.legalName = '',
    this.vatRegistered = false,
    this.vatNumber = '',
    this.crNumber = '',
    this.address = const {},
  });

  final String legalName;
  final bool vatRegistered;
  final String vatNumber;
  final String crNumber;

  /// building / street / district / city / postal_code / additional_number
  final Map<String, String> address;

  factory TaxIdentity.fromMap(Object? raw) {
    final m = raw is Map ? raw : const {};
    final a = m['address'] is Map ? m['address'] as Map : const {};
    return TaxIdentity(
      legalName: _str(m['legal_name']),
      vatRegistered: m['vat_registered'] == true,
      vatNumber: _str(m['vat_number']),
      crNumber: _str(m['cr_number']),
      address: {for (final e in a.entries) '${e.key}': _str(e.value)},
    );
  }

  Map<String, dynamic> toMap() => {
    'legal_name': legalName,
    'vat_registered': vatRegistered,
    'vat_number': vatRegistered ? vatNumber : '',
    'cr_number': crNumber,
    'address': address,
  };
}

enum TaxReviewStatus { none, pending, approved, rejected }

/// car_washes/{id}/tax/profile
class WashTaxProfile {
  const WashTaxProfile({
    this.submitted,
    this.approved,
    this.status = TaxReviewStatus.none,
    this.reviewNote = '',
  });

  final TaxIdentity? submitted;
  final TaxIdentity? approved;
  final TaxReviewStatus status;
  final String reviewNote;

  factory WashTaxProfile.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const WashTaxProfile();
    return WashTaxProfile(
      submitted: m['submitted'] is Map
          ? TaxIdentity.fromMap(m['submitted'])
          : null,
      approved: m['approved'] is Map
          ? TaxIdentity.fromMap(m['approved'])
          : null,
      status: switch (m['review_status']) {
        'pending' => TaxReviewStatus.pending,
        'approved' => TaxReviewStatus.approved,
        'rejected' => TaxReviewStatus.rejected,
        _ => TaxReviewStatus.none,
      },
      reviewNote: _str(m['review_note']),
    );
  }
}

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/invoice_pdf.dart';
import '../../models/invoice.dart';
import '../../services/invoice_service.dart';
import '../customer/customer_ui.dart';
import '../my_wash/wash_ui.dart';

/// الفاتورة كورقة (بيضا زي المطبوعة) + مشاركتها PDF. نفس الشاشة للعميل
/// (فاتورة شراء الباقة) وللمغسلة (مبيعاتها وفواتير عمولة المنصة).
class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key, required this.invoiceId, this.service});

  final String invoiceId;

  /// للاختبارات بس — الافتراضي الخدمة الحقيقية.
  final InvoiceService? service;

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  late final _invoice = (widget.service ?? InvoiceService()).watchInvoice(
    widget.invoiceId,
  );
  bool _sharing = false;

  Future<void> _share(Invoice inv) async {
    setState(() => _sharing = true);
    try {
      await shareInvoicePdf(inv);
    } catch (_) {
      if (mounted)
        WashUi.snack(context, 'invoice.shareError'.tr(), error: true);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'invoice.title'.tr()),
      body: StreamBuilder<Invoice?>(
        stream: _invoice,
        builder: (context, snap) {
          if (snap.hasError ||
              (snap.connectionState == ConnectionState.active &&
                  snap.data == null)) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'invoice.unavailable'.tr(),
                  textAlign: TextAlign.center,
                  style: CText.body,
                ),
              ),
            );
          }
          final inv = snap.data;
          if (inv == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 4, CUi.gutter, 32),
            children: [
              _Paper(invoice: inv),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: CUi.primary(),
                onPressed: _sharing ? null : () => _share(inv),
                icon: _sharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined),
                label: Text('invoice.sharePdf'.tr()),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper({required this.invoice});

  final Invoice invoice;

  static const _ink = Color(0xFF111827);
  static const _muted = Color(0xFF6B7280);
  static const _line = Color(0xFFE5E7EB);

  @override
  Widget build(BuildContext context) {
    final inv = invoice;
    String sar(double v) =>
        '${v.toStringAsFixed(2)} ${'carWash.currency'.tr()}';

    Widget kv(
      String label,
      String value, {
      bool strong = false,
      bool ltr = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 12.5),
            ),
          ),
          Directionality(
            textDirection: ltr ? TextDirection.ltr : Directionality.of(context),
            child: Text(
              value,
              style: TextStyle(
                color: _ink,
                fontSize: strong ? 15 : 13,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    Widget party(String title, InvoiceParty p) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _muted,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          p.name.isEmpty ? '—' : p.name,
          style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
        ),
        if (p.vatNumber != null)
          Text(
            '${'invoice.vatNumber'.tr()}: ${p.vatNumber}',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        if (p.crNumber != null)
          Text(
            '${'invoice.crNumber'.tr()}: ${p.crNumber}',
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        if (p.address.isNotEmpty)
          Text(p.address, style: const TextStyle(color: _muted, fontSize: 12)),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(CUi.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inv.typeKey.tr(),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        inv.invoiceNo,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 13,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Text(
                      invoiceDate(inv.issuedAt),
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    if (inv.isTest)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'invoice.test'.tr(),
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (inv.qr != null)
                QrImageView(
                  data: inv.qr!,
                  size: 96,
                  padding: EdgeInsets.zero,
                  backgroundColor: Colors.white,
                ),
            ],
          ),
          const Divider(color: _line, height: 28),
          party('invoice.seller'.tr(), inv.seller),
          const SizedBox(height: 12),
          party('invoice.buyer'.tr(), inv.buyer),
          const Divider(color: _line, height: 28),
          for (final l in inv.lines) ...[
            Text(
              l.description,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
          ],
          kv('invoice.subtotal'.tr(), sar(inv.subtotal)),
          kv(
            'invoice.vatAt'.tr(
              namedArgs: {'rate': '${(inv.vatRate * 100).round()}'},
            ),
            sar(inv.vatTotal),
          ),
          const Divider(color: _line, height: 18),
          kv('invoice.total'.tr(), sar(inv.total), strong: true),
          if (!inv.isTaxInvoice && !inv.isCommission) ...[
            const SizedBox(height: 10),
            Text(
              'invoice.notRegisteredNote'.tr(),
              style: const TextStyle(color: _muted, fontSize: 11.5),
            ),
          ],
          if (inv.thirdParty && inv.issuer.name.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'invoice.thirdPartyNote'.tr(
                namedArgs: {'issuer': inv.issuer.name},
              ),
              style: const TextStyle(color: _muted, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

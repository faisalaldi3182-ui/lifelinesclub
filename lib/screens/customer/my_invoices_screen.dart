import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/invoice_pdf.dart' show invoiceDate;
import '../../models/invoice.dart';
import '../../services/invoice_service.dart';
import '../invoices/invoice_screen.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';

/// "فواتيري": كل فواتير مشتريات العميل — كل فاتورة باسم المغسلة اللي باعت.
class MyInvoicesScreen extends StatefulWidget {
  const MyInvoicesScreen({super.key, this.service, this.uid});

  final InvoiceService? service;
  final String? uid;

  @override
  State<MyInvoicesScreen> createState() => _MyInvoicesScreenState();
}

class _MyInvoicesScreenState extends State<MyInvoicesScreen> {
  late final _invoices = (widget.service ?? InvoiceService())
      .watchCustomerInvoices(
        widget.uid ?? FirebaseAuth.instance.currentUser!.uid,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'myInvoices.title'.tr()),
      body: StreamBuilder<List<Invoice>>(
        stream: _invoices,
        builder: (context, snap) {
          if (snap.hasError) {
            return _Message('common.loadError'.tr());
          }
          final list = snap.data;
          if (list == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          if (list.isEmpty) return _Message('myInvoices.empty'.tr());
          return ListView(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 8, CUi.gutter, 32),
            children: [
              for (final i in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: CUi.card(),
                  child: ListTile(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        settings: const RouteSettings(name: '/invoice'),
                        builder: (_) => InvoiceScreen(invoiceId: i.id),
                      ),
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: WashUi.neon.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: WashUi.neon,
                      ),
                    ),
                    title: Text(
                      i.seller.brand.isNotEmpty
                          ? i.seller.brand
                          : i.seller.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CText.title,
                    ),
                    subtitle: Text(
                      [
                        i.invoiceNo,
                        invoiceDate(i.issuedAt),
                        if (i.isTest) 'washInvoices.test'.tr(),
                      ].join(' • '),
                      style: CText.caption,
                    ),
                    trailing: Text(
                      '${i.total.toStringAsFixed(2)} ${'carWash.currency'.tr()}',
                      style: CText.title,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.receipt_long_outlined, size: 52, color: WashUi.dim),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: CText.body),
        ],
      ),
    ),
  );
}

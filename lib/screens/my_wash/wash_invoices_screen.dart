import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/invoice_pdf.dart' show invoiceDate;
import '../../models/invoice.dart';
import '../../services/invoice_service.dart';
import '../../widgets/info_tip.dart';
import '../invoices/invoice_screen.dart';
import 'wash_ui.dart';

/// "فواتيري" للمغسلة: فواتير البيع اللي طلعت باسمها لعملائها، وفواتير
/// عمولة المنصة عليها — مع ملخص ضريبي للشهر يساعدها في الإقرار.
class WashInvoicesScreen extends StatefulWidget {
  const WashInvoicesScreen({super.key, this.washId, this.service});

  final String? washId;
  final InvoiceService? service;

  @override
  State<WashInvoicesScreen> createState() => _WashInvoicesScreenState();
}

class _WashInvoicesScreenState extends State<WashInvoicesScreen> {
  late final _service = widget.service ?? InvoiceService();
  late final _invoices = _service.watchWashInvoices(
    widget.washId ?? FirebaseAuth.instance.currentUser!.uid,
  );
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  String get _monthLabel =>
      '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  bool _inMonth(Invoice i) =>
      i.issuedAt != null &&
      i.issuedAt!.year == _month.year &&
      i.issuedAt!.month == _month.month;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final canGoNext = DateTime(
      _month.year,
      _month.month + 1,
    ).isBefore(DateTime(now.year, now.month + 1));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: WashUi.bg,
        appBar: AppBar(
          backgroundColor: WashUi.bg,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            'washInvoices.title'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          bottom: TabBar(
            labelColor: WashUi.neon,
            unselectedLabelColor: WashUi.dim,
            indicatorColor: WashUi.neon,
            tabs: [
              Tab(text: 'washInvoices.tabSales'.tr()),
              Tab(text: 'washInvoices.tabPlatform'.tr()),
            ],
          ),
        ),
        body: StreamBuilder<List<Invoice>>(
          stream: _invoices,
          builder: (context, snap) {
            if (snap.hasError) {
              return _Message('washInvoices.loadError'.tr());
            }
            final all = snap.data;
            if (all == null) {
              return const Center(
                child: CircularProgressIndicator(color: WashUi.neon),
              );
            }
            final month = all.where(_inMonth).toList();
            final sales = month.where((i) => !i.isCommission).toList();
            final platform = month.where((i) => i.isCommission).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        color: Colors.white,
                        onPressed: () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month - 1),
                        ),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _monthLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        color: Colors.white,
                        disabledColor: Colors.white24,
                        onPressed: canGoNext
                            ? () => setState(
                                () => _month = DateTime(
                                  _month.year,
                                  _month.month + 1,
                                ),
                              )
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _InvoiceList(
                        invoices: sales,
                        summary: _Summary(invoices: sales, sales: true),
                        empty: 'washInvoices.noSales'.tr(),
                      ),
                      _InvoiceList(
                        invoices: platform,
                        summary: _Summary(invoices: platform, sales: false),
                        empty: 'washInvoices.noPlatform'.tr(),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

String _money(double v) => '${v.toStringAsFixed(2)} ${'carWash.currency'.tr()}';

class _Summary extends StatelessWidget {
  const _Summary({required this.invoices, required this.sales});

  final List<Invoice> invoices;
  final bool sales;

  @override
  Widget build(BuildContext context) {
    final real = invoices.where((i) => !i.isTest);
    final total = real.fold<double>(0, (a, i) => a + i.total);
    final vat = real.fold<double>(0, (a, i) => a + i.vatTotal);
    Widget stat(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: WashUi.card,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              stat(
                _money(total),
                (sales ? 'washInvoices.salesTotal' : 'washInvoices.feesTotal')
                    .tr(),
              ),
              const SizedBox(width: 8),
              stat(
                _money(vat),
                (sales ? 'washInvoices.outputVat' : 'washInvoices.inputVat')
                    .tr(),
              ),
              InfoTip(
                (sales ? 'washInvoices.salesHint' : 'washInvoices.platformHint')
                    .tr(),
                title:
                    (sales
                            ? 'washInvoices.tabSales'
                            : 'washInvoices.tabPlatform')
                        .tr(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InvoiceList extends StatelessWidget {
  const _InvoiceList({
    required this.invoices,
    required this.summary,
    required this.empty,
  });

  final List<Invoice> invoices;
  final Widget summary;
  final String empty;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        summary,
        if (invoices.isEmpty)
          _Message(empty)
        else
          for (final i in invoices)
            Card(
              color: WashUi.card,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/invoice'),
                    builder: (_) => InvoiceScreen(invoiceId: i.id),
                  ),
                ),
                leading: Icon(
                  i.isCommission
                      ? Icons.handshake_outlined
                      : Icons.receipt_long_outlined,
                  color: WashUi.neon,
                ),
                title: Text(
                  i.isCommission
                      ? i.invoiceNo
                      : (i.buyer.name.isEmpty ? i.invoiceNo : i.buyer.name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  [
                    if (!i.isCommission) i.invoiceNo,
                    invoiceDate(i.issuedAt),
                    if (i.isTest) 'washInvoices.test'.tr(),
                  ].join(' • '),
                  style: const TextStyle(color: WashUi.dim, fontSize: 12),
                ),
                trailing: Text(
                  _money(i.total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: WashUi.dim, height: 1.6),
      ),
    ),
  );
}

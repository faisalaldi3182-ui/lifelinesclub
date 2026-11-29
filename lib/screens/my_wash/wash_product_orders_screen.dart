import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../services/wash_discovery_service.dart' show formatPrice;
import 'wash_ui.dart';

/// طلبات المنتجات عند المركز: العميل دفع، والمركز يتواصل معاه للاستلام أو
/// التوصيل ← "تواصلت" ← "تم التسليم" (أو بمسح رمز العميل).
class WashProductOrdersScreen extends StatefulWidget {
  const WashProductOrdersScreen({super.key});

  @override
  State<WashProductOrdersScreen> createState() => _WashProductOrdersScreenState();
}

class _WashProductOrdersScreenState extends State<WashProductOrdersScreen> {
  static const _tabs = ['new', 'contacted', 'completed'];
  int _tab = 0;
  late Stream<List<Map<String, dynamic>>> _orders = _watch();

  Stream<List<Map<String, dynamic>>> _watch() => liveQuery(() async {
    final json = await Api.get('/v1/wash/product-orders');
    return [for (final o in listOf(json, 'orders')) Map<String, dynamic>.from(o)];
  }, every: const Duration(seconds: 30));

  Future<void> _setStatus(Map<String, dynamic> order, String status, {String? method}) async {
    try {
      await Api.post('/v1/wash/product-orders/${Uri.encodeComponent('${order['id']}')}/status', {
        'status': status,
        'method': ?method,
      });
      if (!mounted) return;
      setState(() => _orders = _watch());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('washProductOrders.updated'.tr())),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _markContacted(Map<String, dynamic> order) async {
    final method = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: WashUi.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Text('washProductOrders.howDeliver'.tr(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.storefront_outlined, color: WashUi.neon),
              title: Text('washProductOrders.pickup'.tr(), style: const TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(sheet, 'pickup'),
            ),
            ListTile(
              leading: const Icon(Icons.local_shipping_outlined, color: WashUi.neon),
              title: Text('washProductOrders.delivery'.tr(), style: const TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(sheet, 'delivery'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (method != null) await _setStatus(order, 'contacted', method: method);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: AppBar(
        backgroundColor: WashUi.bg,
        foregroundColor: Colors.white,
        title: Text('washProductOrders.title'.tr()),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _orders,
        builder: (context, snap) {
          final all = snap.data ?? const <Map<String, dynamic>>[];
          String statusOf(Map<String, dynamic> o) => '${o['fulfillment_status'] ?? 'new'}';
          final list = [
            for (final o in all)
              if (statusOf(o) == _tabs[_tab]) o,
          ];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: SegmentedButton<int>(
                  segments: [
                    for (final (i, t) in _tabs.indexed)
                      ButtonSegment(
                        value: i,
                        label: Text('${'washProductOrders.tab_$t'.tr()} (${all.where((o) => statusOf(o) == t).length})'),
                      ),
                  ],
                  selected: {_tab},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                  style: SegmentedButton.styleFrom(
                    foregroundColor: Colors.white,
                    selectedForegroundColor: Colors.black,
                    selectedBackgroundColor: WashUi.neon,
                    side: const BorderSide(color: Colors.white24),
                  ),
                ),
              ),
              Expanded(
                child: !snap.hasData && !snap.hasError
                    ? const Center(child: CircularProgressIndicator(color: WashUi.neon))
                    : list.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            'washProductOrders.empty'.tr(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: WashUi.dim, height: 1.6),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final o = list[i];
                          final qty = (o['quantity'] as num?)?.toInt() ?? 1;
                          final phone = '${o['customer_phone'] ?? ''}';
                          final paid = apiDate(o['paid_at']);
                          final status = statusOf(o);
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: WashUi.card, borderRadius: BorderRadius.circular(18)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        qty > 1 ? '${o['package_name_ar']} × $qty' : '${o['package_name_ar']}',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                    ),
                                    Text(
                                      '${formatPrice(double.tryParse('${o['amount']}') ?? 0)} ${'carWash.currency'.tr()}',
                                      style: const TextStyle(color: WashUi.neon, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  [
                                    '${o['customer_name'] ?? ''}',
                                    if (paid != null) DateFormat.MMMd(lang).add_jm().format(paid),
                                    if ('${o['fulfillment_method'] ?? ''}' == 'delivery') 'washProductOrders.delivery'.tr(),
                                    if ('${o['fulfillment_method'] ?? ''}' == 'pickup') 'washProductOrders.pickup'.tr(),
                                  ].where((s) => s.isNotEmpty).join(' • '),
                                  style: const TextStyle(color: WashUi.dim, fontSize: 12.5),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    if (phone.isNotEmpty)
                                      IconButton.filledTonal(
                                        tooltip: 'washProductOrders.call'.tr(),
                                        onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
                                        icon: const Icon(Icons.call_outlined),
                                      ),
                                    if (phone.isNotEmpty)
                                      IconButton.filledTonal(
                                        tooltip: 'WhatsApp',
                                        onPressed: () => launchUrl(
                                          Uri.parse('https://wa.me/${phone.replaceAll(RegExp(r'\D'), '')}'),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                        icon: const Icon(Icons.chat_outlined),
                                      ),
                                    const Spacer(),
                                    if (status == 'new')
                                      ElevatedButton(
                                        style: WashUi.primaryButton().copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 44))),
                                        onPressed: () => _markContacted(o),
                                        child: Text('washProductOrders.markContacted'.tr()),
                                      ),
                                    if (status == 'contacted')
                                      ElevatedButton(
                                        style: WashUi.primaryButton().copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 44))),
                                        onPressed: () => _setStatus(o, 'completed'),
                                        child: Text('washProductOrders.markCompleted'.tr()),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

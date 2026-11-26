import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import '../invoices/invoice_screen.dart';
import '../../services/invoice_service.dart';
import '../../models/invoice.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/wash_card.dart';
import '../../services/wash_card_service.dart';
import '../../widgets/info_tip.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'wallet_card.dart';

/// الكارت بالكامل — بيتحدّث لحظياً: الكارت بشكل المحفظة، الـ QR والكود،
/// وسجل الغسلات.
class WashCardScreen extends StatefulWidget {
  const WashCardScreen({
    super.key,
    required this.cardId,
    this.service,
    this.invoices,
    this.customerId,
  });

  final String cardId;

  /// للاختبارات بس — الافتراضي الخدمة الحقيقية.
  final WashCardService? service;
  final InvoiceService? invoices;
  final String? customerId;

  @override
  State<WashCardScreen> createState() => _WashCardScreenState();
}

class _WashCardScreenState extends State<WashCardScreen> {
  late final _service = widget.service ?? WashCardService();
  late final _card = _service.watchCard(widget.cardId);
  late final _redemptions = _service.watchRedemptions(widget.cardId);

  /// فاتورة الشراء (لو الكارت اتشرى من التطبيق)
  late final Stream<Invoice?> _invoice = () {
    final uid = widget.customerId ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return Stream<Invoice?>.value(null);
    return (widget.invoices ?? InvoiceService()).watchCardInvoice(
      cardId: widget.cardId,
      customerId: uid,
    );
  }();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<WashCard?>(
      stream: _card,
      builder: (context, snapshot) {
        final card = snapshot.data;
        return Scaffold(
          backgroundColor: WashUi.bg,
          appBar: CUi.appBar(context, card?.washName ?? ''),
          body: card == null
              ? const Center(
                  child: CircularProgressIndicator(
                    color: WashUi.neon,
                    strokeWidth: 2.5,
                  ),
                )
              : _buildBody(card),
        );
      },
    );
  }

  Widget _buildBody(WashCard card) {
    final status = card.statusAt(DateTime.now());
    final active = status == WashCardStatus.active;

    return ListView(
      padding: const EdgeInsets.fromLTRB(CUi.gutter, 4, CUi.gutter, 40),
      children: [
        WalletCard(card: card),
        const SizedBox(height: 14),

        // ---------- QR ----------
        Container(
          padding: const EdgeInsets.all(16),
          decoration: CUi.card(),
          child: Column(
            children: [
              Text(
                active
                    ? 'cards.showToStaff'.tr()
                    : 'washWallet.cardInactive'.tr(),
                textAlign: TextAlign.center,
                style: CText.caption.copyWith(color: CUi.textSoft),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(CUi.radius),
                ),
                child: Opacity(
                  opacity: active ? 1 : 0.15,
                  child: QrImageView(
                    data: card.qrData,
                    size: 200,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Material(
                color: WashUi.field,
                borderRadius: BorderRadius.circular(CUi.radiusSm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(CUi.radiusSm),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: card.shortCode));
                    WashUi.snack(context, 'cards.codeCopied'.tr());
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            card.displayCode,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.copy_rounded,
                          color: WashUi.dim,
                          size: 16,
                        ),
                        InfoTip(
                          'cards.codeHint'.tr(),
                          title: card.displayCode,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        StreamBuilder<Invoice?>(
          stream: _invoice,
          builder: (context, snap) {
            final invoice = snap.data;
            if (invoice == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton.icon(
                style: CUi.outline(),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/invoice'),
                    builder: (_) => InvoiceScreen(invoiceId: invoice.id),
                  ),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: Text('invoice.viewPurchase'.tr()),
              ),
            );
          },
        ),

        // ---------- السجل ----------
        const SizedBox(height: 22),
        Text('cards.history'.tr(), style: CText.section),
        const SizedBox(height: 10),
        StreamBuilder<List<WashRedemption>>(
          stream: _redemptions,
          builder: (context, snapshot) {
            final list = snapshot.data ?? const <WashRedemption>[];
            if (list.isEmpty) {
              return SoftNote(
                icon: Icons.history_rounded,
                text: 'cards.noHistory'.tr(),
                color: WashUi.dim,
              );
            }
            return Column(
              children: [
                for (var i = 0; i < list.length; i++)
                  _HistoryItem(
                    redemption: list[i],
                    number: list.length - i,
                    isLast: i == list.length - 1,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// غسلة في السجل كخط زمني.
class _HistoryItem extends StatelessWidget {
  const _HistoryItem({
    required this.redemption,
    required this.number,
    required this.isLast,
  });

  final WashRedemption redemption;
  final int number;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final at = redemption.at;
    String two(int v) => v.toString().padLeft(2, '0');
    final when = at == null
        ? '—'
        : '${formatCardDate(at)}  ${two(at.hour)}:${two(at.minute)}';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: WashUi.neon, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      color: WashUi.neon,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 1, color: CUi.line)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: CUi.card(),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(when, style: CText.title.copyWith(fontSize: 13)),
                        Text(
                          [
                            if (redemption.washName.isNotEmpty)
                              redemption.washName,
                            if (redemption.branchName.isNotEmpty)
                              redemption.branchName,
                          ].join(' • '),
                          style: CText.micro,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'cards.leftAfter'.tr(
                      namedArgs: {'n': '${redemption.remainingAfter}'},
                    ),
                    style: CText.micro.copyWith(color: WashUi.neon),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

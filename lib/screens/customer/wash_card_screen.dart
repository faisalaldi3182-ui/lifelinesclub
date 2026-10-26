import 'package:cloud_functions/cloud_functions.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/wash_card.dart';
import '../../services/wash_card_service.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'wallet_card.dart';

/// الكارت بالكامل — بيتحدّث لحظياً: الكارت بشكل المحفظة، الـ QR والكود،
/// "محاكاة غسلة" للكروت التجريبية، وسجل الغسلات.
class WashCardScreen extends StatefulWidget {
  const WashCardScreen({super.key, required this.cardId, this.service});

  final String cardId;

  /// للاختبارات بس — الافتراضي الخدمة الحقيقية.
  final WashCardService? service;

  @override
  State<WashCardScreen> createState() => _WashCardScreenState();
}

class _WashCardScreenState extends State<WashCardScreen> {
  late final _service = widget.service ?? WashCardService();
  late final _card = _service.watchCard(widget.cardId);
  late final _redemptions = _service.watchRedemptions(widget.cardId);
  bool _simulating = false;

  Future<void> _simulate() async {
    setState(() => _simulating = true);
    try {
      final result = await _service.simulateWash(widget.cardId);
      if (!mounted) return;
      WashUi.snack(
        context,
        result.remaining > 0
            ? 'scanCard.doneRemaining'.tr(
                namedArgs: {
                  'n': '${result.remaining}',
                  'total': '${result.washesTotal}',
                },
              )
            : 'scanCard.doneLast'.tr(),
      );
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        WashUi.snack(
          context,
          e.message ?? 'scanCard.redeemError'.tr(),
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'scanCard.redeemError'.tr(), error: true);
      }
    } finally {
      if (mounted) setState(() => _simulating = false);
    }
  }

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
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'cards.codeHint'.tr(),
                textAlign: TextAlign.center,
                style: CText.micro,
              ),
            ],
          ),
        ),

        // ---------- كارت تجريبي: محاكاة غسلة ----------
        if (card.canSimulate) ...[
          const SizedBox(height: 16),
          SoftNote(
            icon: Icons.science_outlined,
            text: 'washWallet.testNote'.tr(),
            color: WashUi.warning,
          ),
          if (active) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _simulating ? null : _simulate,
              style: CUi.outline().copyWith(
                foregroundColor: const WidgetStatePropertyAll(WashUi.warning),
                side: WidgetStatePropertyAll(
                  BorderSide(color: WashUi.warning.withValues(alpha: 0.6)),
                ),
              ),
              icon: _simulating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.local_car_wash_outlined, size: 18),
              label: Text('washWallet.simulate'.tr()),
            ),
          ],
        ],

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
                            if (redemption.simulated)
                              'washWallet.simulatedTag'.tr(),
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

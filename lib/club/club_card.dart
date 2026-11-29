import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/car_wash_models.dart';
import '../models/wash_card.dart';
import '../screens/customer/my_invoices_screen.dart';
import '../services/wash_card_service.dart';
import 'club_data.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// الكارت: QR + الرمز المختصر، المتبقي، وآخر الاستخدامات.
class ClubCardScreen extends StatefulWidget {
  const ClubCardScreen({super.key, required this.cardId, this.service});

  final String cardId;

  /// للاختبارات بس.
  final WashCardService? service;

  @override
  State<ClubCardScreen> createState() => _ClubCardScreenState();
}

class _ClubCardScreenState extends State<ClubCardScreen> {
  late final WashCardService _service = widget.service ?? WashCardService();
  late final Stream<WashCard?> _card = _service.watchCard(widget.cardId);
  late final Stream<List<WashRedemption>> _history = _service.watchRedemptions(widget.cardId);

  @override
  Widget build(BuildContext context) => StreamBuilder<WashCard?>(
    stream: _card,
    builder: (context, snap) {
      final card = snap.data;
      final lang = context.locale.languageCode;
      return Scaffold(
        backgroundColor: Club.header,
        body: SafeArea(
          bottom: false,
          child: card == null
              ? Center(
                  child: snap.connectionState == ConnectionState.waiting
                      ? const CircularProgressIndicator(color: Club.lime)
                      : Text('club.cardMissing'.tr(), style: ClubText.body.copyWith(color: Colors.white)),
                )
              : _body(context, card, lang),
        ),
      );
    },
  );

  Widget _body(BuildContext context, WashCard card, String lang) {
    final name = lang == 'en' && card.packageNameEn.isNotEmpty ? card.packageNameEn : card.packageNameAr;
    final status = card.statusAt(DateTime.now());
    final active = status == WashCardStatus.active;
    final expires = card.expiresAt;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              const ClubBackButton(),
              Expanded(
                child: Text(
                  card.washName,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.title.copyWith(color: Colors.white),
                ),
              ),
              const SizedBox(width: 44),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(24, 18, 24, 0),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
          child: Column(
            children: [
              Text(
                active ? 'club.showToStaff'.tr() : 'club.cardNotActive'.tr(),
                style: ClubText.small.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 10),
              Opacity(
                opacity: active ? 1 : 0.25,
                child: QrImageView(
                  data: card.qrData,
                  size: 180,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Club.ink),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Club.ink,
                  ),
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
              const SizedBox(height: 6),
              Text('club.orShortCode'.tr(), style: ClubText.small),
              const SizedBox(height: 2),
              GestureDetector(
                onLongPress: () {
                  Clipboard.setData(ClipboardData(text: card.shortCode));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('club.copied'.tr())));
                },
                child: Text(
                  card.displayCode,
                  textDirection: TextDirection.ltr,
                  style: ClubText.h1.copyWith(fontSize: 28, letterSpacing: 4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Expanded(
          child: ClubSheet(
            padding: const EdgeInsets.fromLTRB(22, 30, 22, 0),
            child: ListView(
              padding: EdgeInsets.only(bottom: 20 + MediaQuery.paddingOf(context).bottom),
              children: [
                Text(name, style: ClubText.title),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _fact('club.remaining'.tr(), card.isVoucher ? '${card.washesRemaining}' : 'club.washesCount'.plural(card.washesRemaining)),
                    const SizedBox(width: 8),
                    _fact(
                      'club.car'.tr(),
                      (card.plate ?? '').isNotEmpty ? card.plate! : (card.size?.labelKey.tr() ?? '—'),
                    ),
                    const SizedBox(width: 8),
                    _fact('club.ends'.tr(), expires == null ? '—' : DateFormat.MMMd(lang).format(expires)),
                  ],
                ),
                if ((card.branchName ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('club.onlyBranch'.tr(namedArgs: {'branch': card.branchName!}), style: ClubText.small),
                ],
                const SizedBox(height: 18),
                Text('club.lastUses'.tr(), style: ClubText.bodyBold),
                StreamBuilder<List<WashRedemption>>(
                  stream: _history,
                  builder: (context, snap) {
                    final list = snap.data ?? const <WashRedemption>[];
                    if (list.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text('club.noUsesYet'.tr(), style: ClubText.small),
                      );
                    }
                    return Column(
                      children: [
                        for (final r in list.take(10))
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: Club.lineSoft)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(color: Club.okDot, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    r.branchName.isEmpty ? r.washName : r.branchName,
                                    style: ClubText.body.copyWith(fontSize: 13),
                                  ),
                                ),
                                if (r.at != null)
                                  Text(DateFormat.MMMd(lang).add_jm().format(r.at!), style: ClubText.small),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                ClubOutlineButton(
                  label: 'club.myInvoices'.tr(),
                  icon: Icons.receipt_long_outlined,
                  onPressed: () => clubPush(context, '/club/invoices', const MyInvoicesScreen()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _fact(String k, String v) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Club.bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: ClubText.small.copyWith(fontSize: 11)),
          Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: ClubText.bodyBold.copyWith(fontSize: 15)),
        ],
      ),
    ),
  );
}

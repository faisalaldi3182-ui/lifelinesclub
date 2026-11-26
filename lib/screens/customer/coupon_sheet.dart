import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api/api_client.dart';
import '../../services/wash_card_service.dart';
import '../../widgets/info_tip.dart';
import '../my_wash/wash_ui.dart';
import '../wallet_screen.dart' show QRScannerScreen;
import 'customer_ui.dart';
import 'wallet_card.dart';

/// "عندك كود عرض؟" — العميل يكتب كود المسوق أو يصوّر الـ QR اللي على الكارت
/// المطبوع، فيطلع له كارت "لايف لاينز" يشتغل في كل المغاسل. يرجّع رقم
/// الكارت الجديد، أو null لو قفل من غير تفعيل.
Future<String?> showActivateCouponSheet(
  BuildContext context, {
  WashCardService? service,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: WashUi.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CouponSheet(service: service ?? WashCardService()),
  );
}

class _CouponSheet extends StatefulWidget {
  const _CouponSheet({required this.service});

  final WashCardService service;

  @override
  State<_CouponSheet> createState() => _CouponSheetState();
}

class _CouponSheetState extends State<_CouponSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/qr_scanner'),
        builder: (_) => QRScannerScreen(title: 'coupon.scanTitle'.tr()),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _code.text = result.trim().toUpperCase());
    await _activate();
  }

  Future<void> _activate() async {
    final code = _code.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'coupon.enterCode'.tr());
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cardId = await widget.service.activateCoupon(code);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(cardId);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = (e.message.isEmpty ? 'coupon.error'.tr() : e.message));
    } catch (_) {
      if (mounted) setState(() => _error = 'coupon.error'.tr());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(CUi.gutter, 10, CUi.gutter, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const PlatformBadge(size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TitleWithInfo(
                          title: 'coupon.title'.tr(),
                          info: 'coupon.subtitle'.tr(),
                          style: CText.section.copyWith(fontSize: 17),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _code,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _busy ? null : _activate(),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\- ]')),
                  LengthLimitingTextInputFormatter(40),
                ],
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
                decoration: WashUi.input(
                  'coupon.codeLabel'.tr(),
                  hint: 'LL-K7QM3XPA',
                  icon: Icons.confirmation_number_outlined,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : _scan,
                style: CUi.outline(),
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: Text('coupon.scan'.tr()),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: WashUi.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: CText.caption.copyWith(color: Colors.white),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ElevatedButton(
                style: CUi.primary(),
                onPressed: _busy ? null : _activate,
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                    : Text('coupon.activate'.tr()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

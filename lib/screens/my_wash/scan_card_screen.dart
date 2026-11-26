import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../widgets/info_tip.dart';
import '../../models/car_wash_models.dart';
import '../../services/wash_card_service.dart';
import '../wallet_screen.dart' show QRScannerScreen;
import 'wash_ui.dart';

/// "مسح كارت عميل": الموظف يمسح الـ QR (أو يكتب الكود) ← يشوف العميل
/// والباقة والباقي ← "تسجيل غسلة". الخصم نفسه على السيرفر (redeemWashCard).
class ScanCardScreen extends StatefulWidget {
  const ScanCardScreen({super.key, this.initialCode});

  /// كود اتمسح قبل كده (من شاشة المسح الموحدة) — بيتدوّر عليه على طول.
  final String? initialCode;

  @override
  State<ScanCardScreen> createState() => _ScanCardScreenState();
}

class _ScanCardScreenState extends State<ScanCardScreen> {
  static const _lastBranchKey = 'wash_scan_last_branch';

  final _service = WashCardService();
  final _codeController = TextEditingController();

  bool _busy = false;

  /// الموظف أكّد إن العربية من حجم الكارت أو أصغر (ولوحتها مطابقة).
  bool _carConfirmed = false;
  CardLookup? _lookup;
  String? _branchId;

  /// ثابت لنفس الكارت المعروض — لو الموظف داس مرتين ما يتخصمش مرتين.
  String _requestId = WashCardService.newRequestId();
  RedeemResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    final code = widget.initialCode;
    if (code != null && code.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _find(code));
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/qr_scanner'),
        builder: (_) => QRScannerScreen(title: 'scanCard.scanTitle'.tr()),
      ),
    );
    if (code != null && mounted) await _find(code);
  }

  Future<void> _find(String code) async {
    if (code.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _lookup = null;
      _result = null;
      _carConfirmed = false;
    });
    try {
      final lookup = await _service.lookup(code);
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getString(_lastBranchKey);
      final card = lookup.card;
      // كارت فرع واحد ← فرعه؛ غير كده آخر فرع اختاره الموظف، أو الوحيد
      String? branch;
      if (card.branchScope == 'single') {
        branch = card.branchId;
      } else if (lookup.branches.any((b) => b.id == last)) {
        branch = last;
      } else if (lookup.branches.length == 1) {
        branch = lookup.branches.first.id;
      }
      if (!mounted) return;
      setState(() {
        _lookup = lookup;
        _branchId = branch;
        _requestId = WashCardService.newRequestId();
        _busy = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = (e.message.isEmpty ? 'scanCard.lookupError'.tr() : e.message);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'scanCard.lookupError'.tr();
      });
    }
  }

  /// السيرفر رفض لأن الكارت اتخصم منه هنا من دقايق — نسأل الموظف.
  Future<bool> _confirmRepeat(String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: WashUi.card,
        title: Text(
          'scanCard.repeatTitle'.tr(),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white70, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('scanCard.repeatCancel'.tr()),
          ),
          ElevatedButton(
            style: WashUi.primaryButton(),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('scanCard.repeatConfirm'.tr()),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _redeem({bool confirmRepeat = false}) async {
    final lookup = _lookup;
    final branchId = _branchId;
    if (lookup == null) return;
    if (branchId == null) {
      WashUi.snack(context, 'scanCard.chooseBranch'.tr(), error: true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _service.redeem(
        cardId: lookup.card.id,
        branchId: branchId,
        requestId: _requestId,
        confirmRepeat: confirmRepeat,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastBranchKey, branchId);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = result;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      // تكرار محتمل: الخصم التاني بس بعد تأكيد صريح
      if (e.code == 'already-exists' && !confirmRepeat) {
        final again = await _confirmRepeat(
          (e.message.isEmpty ? 'scanCard.repeatTitle'.tr() : e.message),
        );
        if (again && mounted) await _redeem(confirmRepeat: true);
        return;
      }
      setState(() => _error = (e.message.isEmpty ? 'scanCard.redeemError'.tr() : e.message));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'scanCard.redeemError'.tr();
      });
    }
  }

  void _reset() => setState(() {
    _carConfirmed = false;
    _lookup = null;
    _result = null;
    _error = null;
    _codeController.clear();
  });

  @override
  Widget build(BuildContext context) {
    final lookup = _lookup;
    final result = _result;
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('scanCard.title'.tr()),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (result != null && lookup != null)
            _Success(card: lookup.card, result: result, onNext: _reset)
          else if (lookup != null)
            _buildCard(lookup)
          else
            _buildFinder(),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: WashUi.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: WashUi.danger.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: WashUi.danger),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFinder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Material(
          color: WashUi.neon,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: _busy ? null : _scan,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(
                children: [
                  const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 64,
                    color: Colors.black,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'scanCard.scanButton'.tr(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'scanCard.orCode'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(color: WashUi.dim),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: Colors.white,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
                decoration: WashUi.input(
                  'scanCard.codeLabel'.tr(),
                  hint: 'K7QM-3XPA',
                  icon: Icons.keyboard_alt_outlined,
                ),
                onSubmitted: _find,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: WashUi.card,
                  foregroundColor: WashUi.neon,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _busy ? null : () => _find(_codeController.text),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('scanCard.find'.tr()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// كارت بحجم محدد أو مربوط بلوحة ← الموظف يأكّد العربية قبل الخصم.
  /// (كارت "كل الأحجام" من غير لوحة مش محتاج)
  bool _needsCarCheck(ScannedCard card, VehicleSize? size) =>
      card.plate != null || (size != null && size != VehicleSize.any);

  Widget _buildCard(CardLookup lookup) {
    final card = lookup.card;
    final size = VehicleSizeX.fromKey(card.size);
    final languageCode = context.locale.languageCode;
    final packageName =
        languageCode == 'en' && card.packageNameEn.trim().isNotEmpty
        ? card.packageNameEn
        : card.packageNameAr;
    final singleBranch = card.branchScope == 'single';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (card.isTest)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WashUi.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: WashUi.warning.withValues(alpha: 0.5)),
            ),
            child: Text(
              'scanCard.testCard'.tr(),
              style: const TextStyle(
                color: WashUi.warning,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        // اتسجلت عليه غسلة هنا من دقايق — غالباً مسح مكرر
        if (card.recentRepeatMinutes != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WashUi.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: WashUi.danger.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: WashUi.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'scanCard.recentWarning'.tr(
                      namedArgs: {'n': '${card.recentRepeatMinutes}'},
                    ),
                    style: const TextStyle(color: Colors.white, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        // كارت عرض لايف لاينز: يشتغل في كل المغاسل، والمنصة بتعوّض المغسلة
        if (card.isPlatform)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WashUi.neon.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: WashUi.neon.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'scanCard.platformCard'.tr(),
                  style: const TextStyle(
                    color: WashUi.neon,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (card.washValue > 0)
                      'scanCard.platformCredit'.tr(
                        namedArgs: {
                          'amount':
                              card.washValue == card.washValue.roundToDouble()
                              ? '${card.washValue.toInt()}'
                              : card.washValue.toStringAsFixed(2),
                        },
                      ),
                    if (card.maxPerWash > 0)
                      'scanCard.platformLimit'.tr(
                        namedArgs: {
                          'used': '${card.usedHere}',
                          'max': '${card.maxPerWash}',
                        },
                      ),
                  ].join('\n'),
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: WashUi.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: card.canRedeem
                  ? WashUi.neon.withValues(alpha: 0.4)
                  : WashUi.danger.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.person_rounded,
                    color: WashUi.neon,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          card.customerName.isEmpty ? '—' : card.customerName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            card.customerPhone,
                            style: const TextStyle(color: WashUi.dim),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 26, color: Colors.white10),
              _Line(
                card.isVoucher
                    ? 'scanCard.voucherItem'.tr()
                    : 'scanCard.package'.tr(),
                card.quantity > 1
                    ? '$packageName × ${card.quantity}'
                    : packageName,
                highlight: card.isVoucher,
              ),
              if (size != null)
                _Line(
                  'scanCard.size'.tr(),
                  size.labelKey.tr(),
                  highlight: true,
                ),
              if (card.plate != null)
                _Line('scanCard.plate'.tr(), card.plate!, highlight: true),
              // ماركة/موديل/لون سيارة العميل — يتأكد إنها نفس العربية
              if (card.vehicle case final v?)
                _Line(
                  'scanCard.vehicle'.tr(),
                  v.describe(context.locale.languageCode),
                  highlight: true,
                ),
              if (card.isVoucher)
                _Line(
                  'scanCard.voucherStatus'.tr(),
                  card.washesRemaining > 0
                      ? 'scanCard.voucherNotUsed'.tr()
                      : 'scanCard.voucherUsed'.tr(),
                  highlight: true,
                )
              else
                _Line(
                  'scanCard.remaining'.tr(),
                  'scanCard.remainingValue'.tr(
                    namedArgs: {
                      'n': '${card.washesRemaining}',
                      'total': '${card.washesTotal}',
                    },
                  ),
                  highlight: true,
                ),
              _Line(
                'scanCard.expires'.tr(),
                card.expiresAt == null
                    ? '—'
                    : '${card.expiresAt!.year}/${card.expiresAt!.month.toString().padLeft(2, '0')}/${card.expiresAt!.day.toString().padLeft(2, '0')}',
              ),
              if (singleBranch)
                _Line('scanCard.validBranch'.tr(), card.branchName ?? '—'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!card.canRedeem)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: WashUi.danger.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'scanCard.status_${card.status}'.tr(),
              style: const TextStyle(
                color: WashUi.danger,
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        else ...[
          if (!singleBranch && lookup.branches.length > 1) ...[
            Text(
              'scanCard.whichBranch'.tr(),
              style: const TextStyle(color: WashUi.dim),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in lookup.branches)
                  ChoiceChip(
                    label: Text(b.name),
                    selected: _branchId == b.id,
                    onSelected: (_) => setState(() => _branchId = b.id),
                    selectedColor: WashUi.neon,
                    backgroundColor: WashUi.card,
                    labelStyle: TextStyle(
                      color: _branchId == b.id ? Colors.black : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide.none,
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (_needsCarCheck(card, size))
            _CarCheck(
              size: size,
              plate: card.plate,
              value: _carConfirmed,
              onChanged: (v) => setState(() => _carConfirmed = v),
            ),
          ElevatedButton.icon(
            style: WashUi.primaryButton(),
            onPressed: _busy || (_needsCarCheck(card, size) && !_carConfirmed)
                ? null
                : _redeem,
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.black,
                    ),
                  )
                : const Icon(Icons.check_circle_rounded),
            label: Text(
              card.isVoucher
                  ? 'scanCard.deliver'.tr()
                  : 'scanCard.redeem'.tr(),
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextButton(
          onPressed: _busy ? null : _reset,
          child: Text(
            'scanCard.scanAnother'.tr(),
            style: const TextStyle(color: WashUi.dim),
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: WashUi.dim)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: highlight ? WashUi.neon : Colors.white,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                fontSize: highlight ? 16 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Success extends StatelessWidget {
  const _Success({
    required this.card,
    required this.result,
    required this.onNext,
  });

  final ScannedCard card;
  final RedeemResult result;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.check_circle_rounded, color: WashUi.success, size: 90),
        const SizedBox(height: 14),
        Text(
          'scanCard.doneTitle'.tr(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          card.customerName,
          style: const TextStyle(color: WashUi.dim, fontSize: 15),
        ),
        const SizedBox(height: 20),
        Text(
          card.isVoucher
              ? 'scanCard.doneVoucher'.tr()
              : result.remaining > 0
              ? 'scanCard.doneRemaining'.tr(
                  namedArgs: {
                    'n': '${result.remaining}',
                    'total': '${result.washesTotal}',
                  },
                )
              : 'scanCard.doneLast'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: WashUi.neon,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'scanCard.notified'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(color: WashUi.dim, fontSize: 13),
        ),
        const SizedBox(height: 28),
        ElevatedButton.icon(
          style: WashUi.primaryButton(),
          onPressed: onNext,
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: Text('scanCard.scanAnother'.tr()),
        ),
      ],
    );
  }
}

/// تأكيد العربية: الحجم (أو أصغر) واللوحة — من غيره زرار الخصم مقفول،
/// فكارت سيدان ما يتخصمش لعربية أكبر.
class _CarCheck extends StatelessWidget {
  const _CarCheck({
    required this.size,
    required this.plate,
    required this.value,
    required this.onChanged,
  });

  final VehicleSize? size;
  final String? plate;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final sized = size != null && size != VehicleSize.any;
    final text = sized && plate != null
        ? 'scanCard.confirmSizePlate'.tr(
            namedArgs: {'size': size!.labelKey.tr(), 'plate': plate!},
          )
        : sized
        ? 'scanCard.confirmSize'.tr(namedArgs: {'size': size!.labelKey.tr()})
        : 'scanCard.confirmPlate'.tr(namedArgs: {'plate': plate ?? ''});
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: WashUi.warning.withValues(alpha: value ? 0.04 : 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (value ? WashUi.success : WashUi.warning).withValues(
            alpha: 0.5,
          ),
        ),
      ),
      child: CheckboxListTile(
        value: value,
        onChanged: (v) => onChanged(v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: WashUi.success,
        checkColor: Colors.black,
        title: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        secondary: InfoTip(
          'scanCard.confirmInfo'.tr(),
          title: 'scanCard.size'.tr(),
        ),
      ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/invoice.dart';
import '../../services/invoice_service.dart';
import 'wash_ui.dart';

/// البيانات الضريبية للمغسلة: فواتير البيع لعملائها بتطلع باسمها من
/// البيانات دي بعد ما الإدارة تراجعها وتعتمدها، والمغسلة بتفوّض المنصة
/// بإصدار الفواتير نيابة عنها.
class WashTaxScreen extends StatefulWidget {
  const WashTaxScreen({super.key, this.washId, this.service});

  final String? washId;
  final InvoiceService? service;

  @override
  State<WashTaxScreen> createState() => _WashTaxScreenState();
}

class _WashTaxScreenState extends State<WashTaxScreen> {
  late final _service = widget.service ?? InvoiceService();
  late final String _washId =
      widget.washId ?? FirebaseAuth.instance.currentUser!.uid;
  late final _profile = _service.watchTaxProfile(_washId);
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{
    for (final k in [
      'legal_name',
      'vat_number',
      'cr_number',
      'building',
      'street',
      'district',
      'city',
      'postal_code',
      'additional_number',
    ])
      k: TextEditingController(),
  };
  bool _registered = true;
  bool _consent = false;
  bool _filled = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(TaxIdentity? t) {
    if (_filled || t == null) return;
    _filled = true;
    _c['legal_name']!.text = t.legalName;
    _c['vat_number']!.text = t.vatNumber;
    _c['cr_number']!.text = t.crNumber;
    for (final k in [
      'building',
      'street',
      'district',
      'city',
      'postal_code',
      'additional_number',
    ]) {
      _c[k]!.text = t.address[k] ?? '';
    }
    _registered = t.vatRegistered;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_consent) {
      WashUi.snack(context, 'washTax.consentRequired'.tr(), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.submitTaxProfile(
        _washId,
        TaxIdentity(
          legalName: _c['legal_name']!.text.trim(),
          vatRegistered: _registered,
          vatNumber: _c['vat_number']!.text.trim(),
          crNumber: _c['cr_number']!.text.trim(),
          address: {
            for (final k in [
              'building',
              'street',
              'district',
              'city',
              'postal_code',
              'additional_number',
            ])
              k: _c[k]!.text.trim(),
          },
        ),
      );
      if (mounted) {
        WashUi.snack(context, 'washTax.submitted'.tr());
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) WashUi.snack(context, 'washTax.saveError'.tr(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    String key, {
    String? Function(String?)? validator,
    bool ltr = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: _c[key],
      validator: validator,
      keyboardType: keyboard,
      textDirection: ltr ? TextDirection.ltr : null,
      style: const TextStyle(color: Colors.white),
      decoration: WashUi.input('washTax.f_$key'.tr()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('washTax.title'.tr()),
      bottomNavigationBar: WashSaveBar(
        label: 'washTax.submit'.tr(),
        saving: _saving,
        onPressed: _submit,
      ),
      body: StreamBuilder<WashTaxProfile>(
        stream: _profile,
        builder: (context, snap) {
          final p = snap.data;
          if (p == null && !snap.hasError) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          _fill(p?.submitted ?? p?.approved);
          final status = p?.status ?? TaxReviewStatus.none;
          final (color, key) = switch (status) {
            TaxReviewStatus.none => (WashUi.dim, 'statusNone'),
            TaxReviewStatus.pending => (WashUi.warning, 'statusPending'),
            TaxReviewStatus.approved => (WashUi.success, 'statusApproved'),
            TaxReviewStatus.rejected => (WashUi.danger, 'statusRejected'),
          };
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'washTax.$key'.tr(),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (status == TaxReviewStatus.rejected &&
                          (p?.reviewNote ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          p!.reviewNote,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'washTax.intro'.tr(),
                  style: const TextStyle(color: WashUi.dim, height: 1.6),
                ),
                const SizedBox(height: 16),
                _field(
                  'legal_name',
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'washTax.required'.tr()
                      : null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: WashUi.neon,
                  value: _registered,
                  onChanged: (v) => setState(() => _registered = v),
                  title: Text(
                    'washTax.registered'.tr(),
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    (_registered
                            ? 'washTax.registeredHint'
                            : 'washTax.notRegisteredHint')
                        .tr(),
                    style: const TextStyle(color: WashUi.dim, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                if (_registered)
                  _field(
                    'vat_number',
                    ltr: true,
                    keyboard: TextInputType.number,
                    validator: (v) => isValidVatNumber(v ?? '')
                        ? null
                        : 'washTax.vatInvalid'.tr(),
                  ),
                _field('cr_number', ltr: true, keyboard: TextInputType.number),
                WashSectionTitle('washTax.address'.tr()),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        'building',
                        ltr: true,
                        keyboard: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _field('street')),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: _field('district')),
                    const SizedBox(width: 10),
                    Expanded(child: _field('city')),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        'postal_code',
                        ltr: true,
                        keyboard: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        'additional_number',
                        ltr: true,
                        keyboard: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: WashUi.neon,
                  checkColor: Colors.black,
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v ?? false),
                  title: Text(
                    'washTax.consent'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

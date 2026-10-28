import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/car_wash_models.dart';
import '../../services/car_wash_repository.dart';
import '../../widgets/info_tip.dart';
import 'wash_ui.dart';

/// إضافة/تعديل باقة: عدد الغسلات + الصلاحية + سعر لكل حجم سيارة + هل
/// الكارت يشتغل في كل الفروع أو فرع واحد + هل مربوط بسيارة واحدة.
class PackageFormScreen extends StatefulWidget {
  const PackageFormScreen({
    super.key,
    this.existing,
    required this.branchesCount,
  });

  final WashPackage? existing;

  /// اختيار "فرع واحد" له معنى فقط لو للمغسلة أكتر من فرع.
  final int branchesCount;

  @override
  State<PackageFormScreen> createState() => _PackageFormScreenState();
}

class _PackageFormScreenState extends State<PackageFormScreen> {
  final _repository = CarWashRepository();
  final _formKey = GlobalKey<FormState>();

  late final _nameAr = TextEditingController(text: widget.existing?.nameAr);
  late final _nameEn = TextEditingController(text: widget.existing?.nameEn);
  late final _descriptionAr = TextEditingController(
    text: widget.existing?.descriptionAr,
  );
  late final _descriptionEn = TextEditingController(
    text: widget.existing?.descriptionEn,
  );
  late final _washesCount = TextEditingController(
    text: widget.existing?.washesCount.toString() ?? '',
  );
  late final _validityValue = TextEditingController(
    text: widget.existing?.validityValue.toString() ?? '',
  );

  late PackageCategory _category =
      widget.existing?.category ?? PackageCategory.full;
  late ValidityUnit _validityUnit =
      widget.existing?.validityUnit ?? ValidityUnit.days;
  late BranchScope _branchScope =
      widget.existing?.branchScope ?? BranchScope.all;
  late bool _requiresPlate = widget.existing?.requiresPlate ?? false;
  late bool _isActive = widget.existing?.isActive ?? true;

  /// سعر واحد لكل الأحجام ← الكارت ينفع لأي سيارة.
  late bool _unifiedPrice = widget.existing?.anySize ?? false;

  /// حجم السيارة ← خانة السعر (موجود في الخريطة = الحجم متاح في الباقة).
  late final Map<VehicleSize, TextEditingController> _prices = {
    for (final p in widget.existing?.prices ?? const <SizePrice>[])
      p.size: TextEditingController(text: _formatPrice(p.price)),
  };

  bool _saving = false;

  static String _formatPrice(double price) => price == price.roundToDouble()
      ? price.toInt().toString()
      : price.toStringAsFixed(2);

  @override
  void dispose() {
    for (final c in [
      _nameAr,
      _nameEn,
      _descriptionAr,
      _descriptionEn,
      _washesCount,
      _validityValue,
      ..._prices.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _positiveInt(String? value, {int max = 1000}) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null || n < 1 || n > max) {
      return 'carWash.package.invalidNumber'.tr();
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final sizes = _unifiedPrice
        ? const [VehicleSize.any]
        : VehicleSizeX.carSizes;
    if (!sizes.any(_prices.containsKey)) {
      WashUi.snack(context, 'carWash.package.sizesRequired'.tr(), error: true);
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _saving = true);
    try {
      await _repository.savePackage(
        uid,
        packageId: widget.existing?.id,
        nameAr: _nameAr.text.trim(),
        nameEn: _nameEn.text.trim(),
        descriptionAr: _descriptionAr.text.trim(),
        descriptionEn: _descriptionEn.text.trim(),
        category: _category,
        washesCount: int.parse(_washesCount.text.trim()),
        validityValue: int.parse(_validityValue.text.trim()),
        validityUnit: _validityUnit,
        prices: [
          for (final size in sizes)
            if (_prices[size] case final controller?)
              SizePrice(size, double.parse(controller.text.trim())),
        ],
        branchScope: _branchScope,
        requiresPlate: _requiresPlate,
        isActive: _isActive,
      );
      if (!mounted) return;
      WashUi.snack(context, 'carWash.saved'.tr());
      Navigator.of(context).pop();
    } catch (e) {
      debugPrint('⚠️ Failed to save package: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar(
        widget.existing == null
            ? 'carWash.package.addTitle'.tr()
            : 'carWash.package.editTitle'.tr(),
      ),
      bottomNavigationBar: WashSaveBar(
        label: 'carWash.save'.tr(),
        saving: _saving,
        onPressed: _save,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            WashSectionTitle('carWash.package.basics'.tr()),
            TextFormField(
              controller: _nameAr,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.package.nameAr'.tr(),
                hint: 'carWash.package.nameHint'.tr(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'carWash.required'.tr()
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameEn,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input('carWash.package.nameEn'.tr()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionAr,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.package.descriptionAr'.tr(),
                hint: 'carWash.package.descriptionHint'.tr(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionEn,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input('carWash.package.descriptionEn'.tr()),
            ),
            const SizedBox(height: 16),
            Text(
              'carWash.package.category'.tr(),
              style: const TextStyle(color: WashUi.dim, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in PackageCategory.values)
                  ChoiceChip(
                    label: Text('carWash.category.${c.name}'.tr()),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                    selectedColor: WashUi.neon,
                    backgroundColor: WashUi.field,
                    labelStyle: TextStyle(
                      color: _category == c ? Colors.black : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide.none,
                    showCheckmark: false,
                  ),
              ],
            ),

            const SizedBox(height: 12),
            WashSectionTitle(
              'carWash.package.washesAndValidity'.tr(),
              action: InfoTip(
                'carWash.package.validityHint'.tr(),
                title: 'carWash.package.validity'.tr(),
              ),
            ),
            TextFormField(
              controller: _washesCount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.package.washesCount'.tr(),
                hint: '10',
                icon: Icons.local_car_wash_rounded,
                suffix: 'carWash.package.washesUnit'.tr(),
              ),
              validator: (v) => _positiveInt(v, max: 500),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _validityValue,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(color: Colors.white),
                    decoration: WashUi.input(
                      'carWash.package.validity'.tr(),
                      hint: '60',
                      icon: Icons.event_available_rounded,
                    ),
                    validator: (v) => _positiveInt(v, max: 730),
                  ),
                ),
                const SizedBox(width: 10),
                SegmentedButton<ValidityUnit>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    backgroundColor: WashUi.field,
                    selectedBackgroundColor: WashUi.neon,
                    selectedForegroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 56),
                  ),
                  segments: [
                    ButtonSegment(
                      value: ValidityUnit.days,
                      label: Text('carWash.package.days'.tr()),
                    ),
                    ButtonSegment(
                      value: ValidityUnit.months,
                      label: Text('carWash.package.months'.tr()),
                    ),
                  ],
                  selected: {_validityUnit},
                  onSelectionChanged: (v) =>
                      setState(() => _validityUnit = v.first),
                ),
              ],
            ),

            const SizedBox(height: 12),
            WashSectionTitle(
              'carWash.package.pricesBySize'.tr(),
              action: InfoTip(
                'carWash.package.pricesHint'.tr(),
                title: 'carWash.package.pricesBySize'.tr(),
              ),
            ),
            _OptionCard(
              children: [
                SwitchListTile(
                  value: _unifiedPrice,
                  activeThumbColor: WashUi.neon,
                  onChanged: (v) => setState(() {
                    _unifiedPrice = v;
                    if (v)
                      _prices.putIfAbsent(
                        VehicleSize.any,
                        TextEditingController.new,
                      );
                  }),
                  title: TitleWithInfo(
                    title: 'carWash.package.unifiedPrice'.tr(),
                    info: 'carWash.package.unifiedPriceHint'.tr(),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_unifiedPrice)
              _buildSizeRow(VehicleSize.any, fixed: true)
            else
              for (final size in VehicleSizeX.carSizes) _buildSizeRow(size),

            const SizedBox(height: 12),
            WashSectionTitle('carWash.package.usage'.tr()),
            _OptionCard(
              children: [
                RadioGroup<BranchScope>(
                  groupValue: _branchScope,
                  onChanged: (v) {
                    if (v != null) setState(() => _branchScope = v);
                  },
                  child: Column(
                    children: [
                      _radio(
                        BranchScope.all,
                        'carWash.package.scopeAll'.tr(),
                        'carWash.package.scopeAllHint'.tr(),
                      ),
                      _radio(
                        BranchScope.single,
                        'carWash.package.scopeSingle'.tr(),
                        widget.branchesCount > 1
                            ? 'carWash.package.scopeSingleHint'.tr()
                            : 'carWash.package.scopeSingleOneBranch'.tr(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _OptionCard(
              children: [
                SwitchListTile(
                  value: _requiresPlate,
                  activeThumbColor: WashUi.neon,
                  onChanged: (v) => setState(() => _requiresPlate = v),
                  title: TitleWithInfo(
                    title: 'carWash.package.requiresPlate'.tr(),
                    info: 'carWash.package.requiresPlateHint'.tr(),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                const Divider(height: 1, color: Colors.white10),
                SwitchListTile(
                  value: _isActive,
                  activeThumbColor: WashUi.neon,
                  onChanged: (v) => setState(() => _isActive = v),
                  title: TitleWithInfo(
                    title: 'carWash.package.active'.tr(),
                    info: 'carWash.package.activeHint'.tr(),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _radio(BranchScope value, String title, String subtitle) {
    return RadioListTile<BranchScope>(
      value: value,
      activeColor: WashUi.neon,
      title: TitleWithInfo(
        title: title,
        info: subtitle,
        style: const TextStyle(color: Colors.white),
      ),
    );
  }

  Widget _buildSizeRow(VehicleSize size, {bool fixed = false}) {
    final controller = _prices[size];
    final enabled = controller != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 12, 6),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: enabled
              ? WashUi.neon.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Row(
        children: [
          if (fixed)
            const SizedBox(width: 12)
          else
            Checkbox(
              value: enabled,
              activeColor: WashUi.neon,
              checkColor: Colors.black,
              onChanged: (v) => setState(() {
                if (v == true) {
                  _prices[size] = TextEditingController();
                } else {
                  _prices.remove(size)?.dispose();
                }
              }),
            ),
          Expanded(
            child: Text(
              size.labelKey.tr(),
              style: TextStyle(
                color: enabled ? Colors.white : WashUi.dim,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 130,
            child: TextFormField(
              controller: controller,
              enabled: enabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.package.price'.tr(),
                suffix: 'carWash.currency'.tr(),
              ),
              validator: (v) {
                if (!enabled) return null;
                final price = double.tryParse((v ?? '').trim());
                return price == null || price <= 0
                    ? 'carWash.package.invalidPrice'.tr()
                    : null;
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

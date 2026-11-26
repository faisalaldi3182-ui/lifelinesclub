import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/image_limits.dart';
import '../../models/car_wash_models.dart';
import '../../models/service_category.dart';
import '../../services/car_wash_repository.dart';
import '../../services/service_category_service.dart';
import '../../widgets/info_tip.dart';
import 'wash_ui.dart';

/// إضافة/تعديل أي حاجة المركز بيبيعها:
/// - باقة: عدد مرات + صلاحية + سعر لكل حجم سيارة.
/// - منتج: سعر واحد + أقصى كمية (زيت، كفر ...).
/// - عرض: مجموعة أو سعر خاص لفترة محددة.
/// التقسيط بيتفعّل لكل عنصر، وسعره بيتحسب لوحده من الكاش.
class PackageFormScreen extends StatefulWidget {
  const PackageFormScreen({
    super.key,
    this.existing,
    required this.branchesCount,
    this.kind = ItemKind.package,
    this.categories = const [],
    this.repository,
    this.fees,
  });

  final WashPackage? existing;

  /// اختيار "فرع واحد" له معنى فقط لو للمغسلة أكتر من فرع.
  final int branchesCount;
  final ItemKind kind;

  /// فئات المركز المعتمدة اللي بتسمح بالنوع ده (فاضية = غسيل).
  final List<ServiceCategory> categories;

  /// للاختبارات.
  final CarWashRepository? repository;
  final InstallmentFees? fees;

  @override
  State<PackageFormScreen> createState() => _PackageFormScreenState();
}

class _PackageFormScreenState extends State<PackageFormScreen> {
  late final _repository = widget.repository ?? CarWashRepository();
  final _formKey = GlobalKey<FormState>();
  late final WashPackage? _e = widget.existing;
  late final ItemKind _kind = _e?.kind ?? widget.kind;
  bool get _isPackage => _kind == ItemKind.package;
  bool get _isOffer => _kind == ItemKind.offer;

  late final _nameAr = TextEditingController(text: _e?.nameAr);
  late final _nameEn = TextEditingController(text: _e?.nameEn);
  late final _descriptionAr = TextEditingController(text: _e?.descriptionAr);
  late final _descriptionEn = TextEditingController(text: _e?.descriptionEn);
  late final _brand = TextEditingController(text: _e?.brand);
  late final _washesCount = TextEditingController(
    text: _e?.washesCount.toString() ?? '',
  );
  late final _validityValue = TextEditingController(
    text: _e?.validityValue.toString() ?? (_isPackage ? '' : '90'),
  );
  late final _maxQty = TextEditingController(
    text: '${_e?.maxQuantity ?? 4}',
  );
  late final _originalPrice = TextEditingController(
    text: _e?.originalPrice == null ? '' : _formatPrice(_e!.originalPrice!),
  );
  late final _includes = TextEditingController(
    text: (_e?.includes ?? const []).join('\n'),
  );
  late final Map<String, TextEditingController> _specs = {
    for (final e in (_e?.specs ?? const <String, String>{}).entries)
      e.key: TextEditingController(text: e.value),
  };

  late String _serviceCategory =
      _e?.serviceCategory ??
      (widget.categories.isEmpty ? 'wash' : widget.categories.first.id);
  late PackageCategory _category = _e?.category ?? PackageCategory.full;
  late ValidityUnit _validityUnit = _e?.validityUnit ?? ValidityUnit.days;
  late BranchScope _branchScope = _e?.branchScope ?? BranchScope.all;
  late bool _requiresPlate = _e?.requiresPlate ?? false;
  late bool _isActive = _e?.isActive ?? true;
  late bool _installment = _e?.installmentEnabled ?? true;
  late List<String> _images = [...?_e?.imageUrls];
  late DateTime? _startsAt = _e?.startsAt;
  late DateTime? _endsAt = _e?.endsAt;
  bool _uploading = false;

  /// سعر واحد لكل الأحجام ← الكارت ينفع لأي سيارة (المنتج والعرض دايماً).
  late bool _unifiedPrice = !_isPackage || (_e?.anySize ?? false);

  /// حجم السيارة ← خانة السعر (موجود في الخريطة = الحجم متاح في الباقة).
  late final Map<VehicleSize, TextEditingController> _prices = {
    for (final p in _e?.prices ?? const <SizePrice>[])
      p.size: TextEditingController(text: _formatPrice(p.price)),
    if (_e == null && !_isPackage) VehicleSize.any: TextEditingController(),
  };

  /// سعر التقسيط لكل حجم — بيتملا لوحده من الكاش لحد ما يتكتب بالإيد.
  late final Map<VehicleSize, TextEditingController> _installments = {
    for (final size in _prices.keys)
      size: TextEditingController(
        text: switch (_e?.prices.where((p) => p.size == size).firstOrNull) {
          final p? when p.installmentPrice != null => _formatPrice(
            p.installmentPrice!,
          ),
          _ => '',
        },
      ),
  };
  final Set<VehicleSize> _manual = {};
  late InstallmentFees _fees = widget.fees ?? InstallmentFees.defaults;

  bool _saving = false;

  static String _formatPrice(double price) => price == price.roundToDouble()
      ? price.toInt().toString()
      : price.toStringAsFixed(2);

  ServiceCategory? get _categoryInfo =>
      widget.categories.where((c) => c.id == _serviceCategory).firstOrNull ??
      ServiceCategoryService.byId(_serviceCategory);

  @override
  void initState() {
    super.initState();
    if (widget.fees == null) {
      ServiceCategoryService().loadFees().then((f) {
        if (mounted) setState(() => _fees = f);
      });
    }
    // سعر تقسيط مختلف عن المحسوب = اتكتب بالإيد
    for (final size in _prices.keys) {
      final cash = double.tryParse(_prices[size]!.text);
      final inst = double.tryParse(_installments[size]!.text);
      if (cash != null && inst != null) _manual.add(size);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _nameAr,
      _nameEn,
      _descriptionAr,
      _descriptionEn,
      _brand,
      _washesCount,
      _validityValue,
      _maxQty,
      _originalPrice,
      _includes,
      ..._specs.values,
      ..._prices.values,
      ..._installments.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(VehicleSize size, {bool force = false}) {
    if (!_installment || (!force && _manual.contains(size))) return;
    final cash = double.tryParse(_prices[size]?.text.trim() ?? '');
    _installments[size]?.text = cash == null || cash <= 0
        ? ''
        : _formatPrice(_fees.installmentPriceFor(cash));
    if (force) _manual.remove(size);
  }

  void _recalculateAll() => setState(() {
    for (final size in _prices.keys) {
      _fill(size, force: true);
    }
  });

  String? _positiveInt(String? value, {int max = 1000}) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null || n < 1 || n > max) {
      return 'carWash.package.invalidNumber'.tr();
    }
    return null;
  }

  Future<void> _addImage() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final file = await pickImageForUpload(maxSide: 1400);
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final url = await _repository.uploadImage(uid, file, 'item');
      if (mounted) setState(() => _images = [..._images, url]);
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (start ? _startsAt : _endsAt) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startsAt = picked;
      } else {
        _endsAt = DateTime(picked.year, picked.month, picked.day, 23, 59);
      }
    });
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
    if (_isOffer &&
        _startsAt != null &&
        _endsAt != null &&
        !_endsAt!.isAfter(_startsAt!)) {
      WashUi.snack(context, 'items.datesInvalid'.tr(), error: true);
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final specFields = SpecTemplate.fields(_categoryInfo?.specTemplate ?? '');

    setState(() => _saving = true);
    try {
      await _repository.savePackage(
        uid,
        packageId: _e?.id,
        kind: _kind,
        serviceCategory: _serviceCategory,
        brand: _brand.text.trim(),
        specs: {
          for (final f in specFields)
            if ((_specs[f]?.text.trim() ?? '').isNotEmpty)
              f: _specs[f]!.text.trim(),
        },
        imageUrls: _images,
        installmentEnabled: _installment,
        maxQuantity: _isPackage ? null : int.parse(_maxQty.text.trim()),
        originalPrice: _isOffer
            ? double.tryParse(_originalPrice.text.trim())
            : null,
        startsAt: _isOffer ? _startsAt : null,
        endsAt: _isOffer ? _endsAt : null,
        includes: _isOffer
            ? [
                for (final l in _includes.text.split('\n'))
                  if (l.trim().isNotEmpty) l.trim(),
              ]
            : const [],
        nameAr: _nameAr.text.trim(),
        nameEn: _nameEn.text.trim(),
        descriptionAr: _descriptionAr.text.trim(),
        descriptionEn: _descriptionEn.text.trim(),
        category: _isPackage && _serviceCategory == 'wash'
            ? _category
            : PackageCategory.other,
        washesCount: _isPackage ? int.parse(_washesCount.text.trim()) : 1,
        validityValue: int.parse(_validityValue.text.trim()),
        validityUnit: _validityUnit,
        prices: [
          for (final size in sizes)
            if (_prices[size] case final controller?)
              SizePrice(
                size,
                double.parse(controller.text.trim()),
                installmentPrice: _installment
                    ? double.tryParse(_installments[size]?.text.trim() ?? '')
                    : null,
              ),
        ],
        branchScope: _branchScope,
        requiresPlate: _isPackage && _requiresPlate,
        isActive: _isActive,
      );
      if (!mounted) return;
      WashUi.snack(context, 'carWash.saved'.tr());
      Navigator.of(context).pop();
    } catch (e) {
      debugPrint('⚠️ Failed to save item: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
    }
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    selectedColor: WashUi.neon,
    backgroundColor: WashUi.field,
    labelStyle: TextStyle(
      color: selected ? Colors.black : Colors.white,
      fontWeight: FontWeight.w600,
    ),
    side: BorderSide.none,
    showCheckmark: false,
  );

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final specFields = SpecTemplate.fields(_categoryInfo?.specTemplate ?? '');
    const white = TextStyle(color: Colors.white);
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar(
        (_e == null ? 'items.add_${_kind.name}' : 'items.edit_${_kind.name}')
            .tr(),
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
            // ---------- الفئة ----------
            if (widget.categories.length > 1) ...[
              WashSectionTitle('items.serviceCategory'.tr()),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in widget.categories)
                    _chip(
                      c.name(lang),
                      _serviceCategory == c.id,
                      () => setState(() => _serviceCategory = c.id),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            WashSectionTitle('carWash.package.basics'.tr()),
            TextFormField(
              controller: _nameAr,
              style: white,
              decoration: WashUi.input(
                'carWash.package.nameAr'.tr(),
                hint: (_isPackage
                        ? 'carWash.package.nameHint'
                        : 'items.nameHint_${_kind.name}')
                    .tr(),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'carWash.required'.tr()
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameEn,
              style: white,
              decoration: WashUi.input('carWash.package.nameEn'.tr()),
            ),
            if (!_isPackage || _serviceCategory != 'wash') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _brand,
                style: white,
                decoration: WashUi.input(
                  'items.brand'.tr(),
                  icon: Icons.sell_outlined,
                ),
              ),
            ],
            for (final f in specFields) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _specs.putIfAbsent(f, TextEditingController.new),
                style: white,
                decoration: WashUi.input(
                  'items.spec_$f'.tr(),
                  hint: 'items.specHint_$f'.tr(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionAr,
              maxLines: 3,
              style: white,
              decoration: WashUi.input(
                'carWash.package.descriptionAr'.tr(),
                hint: 'carWash.package.descriptionHint'.tr(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionEn,
              maxLines: 3,
              style: white,
              decoration: WashUi.input('carWash.package.descriptionEn'.tr()),
            ),
            if (_isPackage && _serviceCategory == 'wash') ...[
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
                    _chip(
                      'carWash.category.${c.name}'.tr(),
                      _category == c,
                      () => setState(() => _category = c),
                    ),
                ],
              ),
            ],

            // ---------- الصور ----------
            if (!_isPackage || _serviceCategory != 'wash') ...[
              const SizedBox(height: 12),
              WashSectionTitle('items.images'.tr()),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final url in _images)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            url,
                            width: 76,
                            height: 76,
                            fit: BoxFit.cover,
                          ),
                        ),
                        PositionedDirectional(
                          top: 2,
                          end: 2,
                          child: GestureDetector(
                            onTap: () => setState(
                              () => _images = [
                                for (final x in _images)
                                  if (x != url) x,
                              ],
                            ),
                            child: const CircleAvatar(
                              radius: 11,
                              backgroundColor: Colors.black54,
                              child: Icon(
                                Icons.close,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (_images.length < 6)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _uploading ? null : _addImage,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: WashUi.field,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: _uploading
                            ? const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: WashUi.neon,
                                  ),
                                ),
                              )
                            : const Icon(
                                Icons.add_photo_alternate_outlined,
                                color: WashUi.neon,
                              ),
                      ),
                    ),
                ],
              ),
            ],

            // ---------- العدد والصلاحية ----------
            const SizedBox(height: 12),
            WashSectionTitle(
              _isPackage
                  ? 'carWash.package.washesAndValidity'.tr()
                  : 'items.quantityAndValidity'.tr(),
              action: InfoTip(
                (_isPackage
                        ? 'carWash.package.validityHint'
                        : 'items.voucherValidityHint')
                    .tr(),
                title: 'carWash.package.validity'.tr(),
              ),
            ),
            if (_isPackage)
              TextFormField(
                controller: _washesCount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: white,
                decoration: WashUi.input(
                  _serviceCategory == 'wash'
                      ? 'carWash.package.washesCount'.tr()
                      : 'items.usesCount'.tr(),
                  hint: '10',
                  icon: Icons.repeat_rounded,
                ),
                validator: (v) => _positiveInt(v, max: 500),
              )
            else
              TextFormField(
                controller: _maxQty,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: white,
                decoration: WashUi.input(
                  'items.maxQuantity'.tr(),
                  hint: 'items.maxQuantityHint'.tr(),
                  icon: Icons.format_list_numbered_rounded,
                ),
                validator: (v) => _positiveInt(v, max: 50),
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
                    style: white,
                    decoration: WashUi.input(
                      _isPackage
                          ? 'carWash.package.validity'.tr()
                          : 'items.voucherValidity'.tr(),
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

            // ---------- السعر ----------
            const SizedBox(height: 12),
            WashSectionTitle(
              _isPackage
                  ? 'carWash.package.pricesBySize'.tr()
                  : 'items.price'.tr(),
              action: InfoTip(
                'carWash.package.pricesHint'.tr(),
                title: 'carWash.package.pricesBySize'.tr(),
              ),
            ),
            _OptionCard(
              children: [
                SwitchListTile(
                  value: _installment,
                  activeThumbColor: WashUi.neon,
                  onChanged: (v) => setState(() {
                    _installment = v;
                    for (final size in _prices.keys) {
                      _fill(size);
                    }
                  }),
                  title: TitleWithInfo(
                    title: 'items.installmentEnabled'.tr(),
                    info: 'items.installmentAuto'.tr(),
                    style: white,
                  ),
                ),
                if (_isPackage) ...[
                  const Divider(height: 1, color: Colors.white10),
                  SwitchListTile(
                    value: _unifiedPrice,
                    activeThumbColor: WashUi.neon,
                    onChanged: (v) => setState(() {
                      _unifiedPrice = v;
                      if (v) {
                        _prices.putIfAbsent(
                          VehicleSize.any,
                          TextEditingController.new,
                        );
                        _installments.putIfAbsent(
                          VehicleSize.any,
                          TextEditingController.new,
                        );
                      }
                    }),
                    title: TitleWithInfo(
                      title: 'carWash.package.unifiedPrice'.tr(),
                      info: 'carWash.package.unifiedPriceHint'.tr(),
                      style: white,
                    ),
                  ),
                ],
              ],
            ),
            if (_installment)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: _recalculateAll,
                  icon: const Icon(
                    Icons.calculate_outlined,
                    color: WashUi.neon,
                    size: 18,
                  ),
                  label: Text(
                    'items.recalculate'.tr(),
                    style: const TextStyle(color: WashUi.neon),
                  ),
                ),
              )
            else
              const SizedBox(height: 10),
            if (_unifiedPrice)
              _buildSizeRow(VehicleSize.any, fixed: true)
            else
              for (final size in VehicleSizeX.carSizes) _buildSizeRow(size),
            if (_isOffer) ...[
              TextFormField(
                controller: _originalPrice,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                style: white,
                decoration: WashUi.input(
                  'items.originalPrice'.tr(),
                  hint: 'items.originalPriceHint'.tr(),
                  suffix: 'carWash.currency'.tr(),
                ),
              ),

              // ---------- تفاصيل العرض ----------
              const SizedBox(height: 12),
              WashSectionTitle('items.offerDetails'.tr()),
              TextFormField(
                controller: _includes,
                maxLines: 4,
                style: white,
                decoration: WashUi.input(
                  'items.includes'.tr(),
                  hint: 'items.includesHint'.tr(),
                ).copyWith(hintMaxLines: 4),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateButton(
                      label: 'items.startsAt'.tr(),
                      value: _startsAt,
                      onTap: () => _pickDate(start: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DateButton(
                      label: 'items.endsAt'.tr(),
                      value: _endsAt,
                      onTap: () => _pickDate(start: false),
                    ),
                  ),
                ],
              ),
            ],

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
                if (_isPackage) ...[
                  SwitchListTile(
                    value: _requiresPlate,
                    activeThumbColor: WashUi.neon,
                    onChanged: (v) => setState(() => _requiresPlate = v),
                    title: TitleWithInfo(
                      title: 'carWash.package.requiresPlate'.tr(),
                      info: 'carWash.package.requiresPlateHint'.tr(),
                      style: white,
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white10),
                ],
                SwitchListTile(
                  value: _isActive,
                  activeThumbColor: WashUi.neon,
                  onChanged: (v) => setState(() => _isActive = v),
                  title: TitleWithInfo(
                    title: 'carWash.package.active'.tr(),
                    info: 'carWash.package.activeHint'.tr(),
                    style: white,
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
      child: Column(
        children: [
          if (_isPackage)
            Row(
              children: [
                if (fixed)
                  const SizedBox(width: 12, height: 40)
                else
                  Checkbox(
                    value: enabled,
                    activeColor: WashUi.neon,
                    checkColor: Colors.black,
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _prices[size] = TextEditingController();
                        _installments[size] = TextEditingController();
                      } else {
                        _prices.remove(size)?.dispose();
                        _installments.remove(size)?.dispose();
                        _manual.remove(size);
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
              ],
            ),
          // سعر الكاش (إجباري) + سعر التقسيط (لو متاح)
          if (enabled)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 0, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _priceField(
                      controller,
                      'carWash.package.cashPrice'.tr(),
                      required: true,
                      onChanged: (_) => setState(() => _fill(size)),
                    ),
                  ),
                  if (_installment) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _priceField(
                        _installments.putIfAbsent(
                          size,
                          TextEditingController.new,
                        ),
                        'carWash.package.installmentPrice'.tr(),
                        required: false,
                        onChanged: (_) => _manual.add(size),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _priceField(
    TextEditingController controller,
    String label, {
    required bool required,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      style: const TextStyle(color: Colors.white),
      onChanged: onChanged,
      decoration: WashUi.input(
        label,
        hint: required ? null : 'items.installmentAutoShort'.tr(),
        suffix: 'carWash.currency'.tr(),
      ).copyWith(hintMaxLines: 2),
      validator: (v) {
        final text = (v ?? '').trim();
        if (!required && text.isEmpty) return null;
        final price = double.tryParse(text);
        return price == null || price <= 0
            ? 'carWash.package.invalidPrice'.tr()
            : null;
      },
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: WashUi.field,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.event_rounded, color: WashUi.neon, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: WashUi.dim, fontSize: 12),
                  ),
                  Text(
                    v == null
                        ? 'items.noDate'.tr()
                        : '${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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

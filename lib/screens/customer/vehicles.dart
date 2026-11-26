import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/car_catalog.dart';
import '../../models/car_wash_models.dart';
import '../../models/vehicle.dart';
import '../../services/vehicle_service.dart';
import '../my_wash/wash_ui.dart';
import 'car_make_logo.dart';
import 'customer_ui.dart';

/// إضافة سيارة (لوحة سفلية) — ترجع السيارة الجديدة أو null.
Future<Vehicle?> showAddVehicleSheet(
  BuildContext context, {
  VehicleService? service,
  String? uid,
}) => showVehicleSheet(context, service: service, uid: uid);

/// إضافة سيارة أو تعديل [existing] — ترجع السيارة بعد الحفظ أو null.
Future<Vehicle?> showVehicleSheet(
  BuildContext context, {
  Vehicle? existing,
  VehicleService? service,
  String? uid,
}) {
  return showModalBottomSheet<Vehicle>(
    context: context,
    isScrollControlled: true,
    backgroundColor: WashUi.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _VehicleSheet(
      existing: existing,
      service: service ?? VehicleService(),
      uid: uid ?? FirebaseAuth.instance.currentUser!.uid,
    ),
  );
}

class _VehicleSheet extends StatefulWidget {
  const _VehicleSheet({
    required this.existing,
    required this.service,
    required this.uid,
  });

  final Vehicle? existing;
  final VehicleService service;
  final String uid;

  @override
  State<_VehicleSheet> createState() => _VehicleSheetState();
}

class _VehicleSheetState extends State<_VehicleSheet> {
  final _form = GlobalKey<FormState>();
  late final Vehicle? _e = widget.existing;

  late CarMake? _make = carMakeByKey(_e?.make);
  late final _otherMake = TextEditingController(
    text: _e?.make == kOtherMakeKey ? _e!.makeName('ar') : '',
  );
  late final _model = TextEditingController(text: _e?.model);
  late int? _year = _e?.year;
  late String? _color = (_e?.color.isEmpty ?? true) ? null : _e!.color;
  late VehicleSize? _size = _e?.size;

  /// لوحة سعودية (حروف + أرقام) أو لوحة تانية بنص حر.
  late final SaudiPlate? _oldPlate = _e == null
      ? null
      : SaudiPlate.fromLatin(_e.plate);
  late bool _saudi = _e == null || _oldPlate != null;
  late final _letters = TextEditingController(text: _oldPlate?.letters);
  late final _digits = TextEditingController(text: _oldPlate?.digits);
  late final _otherPlate = TextEditingController(
    text: _oldPlate == null ? _e?.plate : '',
  );
  late final _label = TextEditingController(text: _e?.label);
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _otherMake,
      _model,
      _letters,
      _digits,
      _otherPlate,
      _label,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _lang => context.locale.languageCode;

  SaudiPlate? get _parsedPlate => SaudiPlate.parse(_letters.text, _digits.text);

  Future<void> _pickMake() async {
    final make = await showModalBottomSheet<CarMake>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WashUi.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _MakePicker(),
    );
    if (make == null || make.key == _make?.key) return;
    setState(() {
      _make = make;
      _model.clear();
    });
  }

  Future<void> _pickModel() async {
    final models = modelsFor(_make?.key);
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WashUi.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ListPicker(
        title: 'vehicles.chooseModel'.tr(),
        items: [for (final m in models) m.name],
        otherLabel: 'vehicles.otherModel'.tr(),
      ),
    );
    if (picked == null) return;
    setState(() {
      _model.text = picked == _ListPicker.other ? '' : picked;
      // الحجم بيتقترح من الموديل (العميل يقدر يغيّره)
      _size = suggestedSize(_make?.key, _model.text) ?? _size;
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_size == null) {
      WashUi.snack(context, 'vehicles.sizeRequired'.tr(), error: true);
      return;
    }
    final make = _make!;
    final isOther = make.key == kOtherMakeKey;
    final plate = _saudi ? _parsedPlate!.latin : _otherPlate.text;
    final draft = VehicleDraft(
      plate: plate,
      plateAr: _saudi ? _parsedPlate!.arabic : '',
      size: _size!,
      label: _label.text,
      make: make.key,
      makeAr: isOther ? _otherMake.text : make.ar,
      makeEn: isOther ? _otherMake.text : make.en,
      model: _model.text,
      year: _year,
      color: _color ?? '',
    );
    setState(() => _saving = true);
    try {
      final id = _e == null
          ? await widget.service.add(widget.uid, draft)
          : _e.id;
      if (_e != null) await widget.service.update(widget.uid, id, draft);
      if (!mounted) return;
      Navigator.of(context).pop(
        Vehicle(
          id: id,
          plate: normalizePlate(plate),
          plateAr: draft.plateAr,
          size: draft.size,
          label: draft.label.trim(),
          make: draft.make,
          makeAr: draft.makeAr.trim(),
          makeEn: draft.makeEn.trim(),
          model: draft.model.trim(),
          year: draft.year,
          color: draft.color,
          isDefault: _e?.isDefault ?? false,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'vehicles.saveError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final models = modelsFor(_make?.key);
    final suggested = suggestedSize(_make?.key, _model.text);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Form(
          key: _form,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              Text(
                (_e == null ? 'vehicles.addTitle' : 'vehicles.editTitle').tr(),
                style: CText.section,
              ),
              const SizedBox(height: 16),

              // ---------- الماركة والموديل ----------
              _PickerField(
                label: 'vehicles.make'.tr(),
                value: _make?.name(_lang),
                icon: Icons.directions_car_filled_outlined,
                onTap: _pickMake,
                validator: () =>
                    _make == null ? 'vehicles.makeRequired'.tr() : null,
              ),
              if (_make?.key == kOtherMakeKey) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _otherMake,
                  inputFormatters: [LengthLimitingTextInputFormatter(30)],
                  style: const TextStyle(color: Colors.white),
                  decoration: WashUi.input('vehicles.otherMakeName'.tr()),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'vehicles.makeRequired'.tr()
                      : null,
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _model,
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => setState(() {}),
                decoration:
                    WashUi.input(
                      'vehicles.model'.tr(),
                      hint: 'vehicles.modelHint'.tr(),
                      icon: Icons.badge_outlined,
                    ).copyWith(
                      suffixIcon: models.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'vehicles.chooseModel'.tr(),
                              onPressed: _pickModel,
                              icon: const Icon(
                                Icons.list_rounded,
                                color: WashUi.neon,
                              ),
                            ),
                    ),
                onTap: models.isNotEmpty && _model.text.isEmpty
                    ? _pickModel
                    : null,
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'vehicles.modelRequired'.tr()
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _year,
                isExpanded: true,
                menuMaxHeight: 320,
                dropdownColor: WashUi.card,
                style: const TextStyle(color: Colors.white),
                decoration: WashUi.input(
                  'vehicles.year'.tr(),
                  icon: Icons.calendar_today_outlined,
                ),
                items: [
                  for (final y in carYears())
                    DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: (v) => setState(() => _year = v),
              ),

              // ---------- اللون ----------
              const SizedBox(height: 16),
              Text('vehicles.color'.tr(), style: CText.caption),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in kCarColors)
                    _ColorDot(
                      color: c,
                      selected: _color == c.key,
                      onTap: () => setState(() => _color = c.key),
                    ),
                ],
              ),

              // ---------- اللوحة ----------
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text('vehicles.plate'.tr(), style: CText.caption),
                  ),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      backgroundColor: WashUi.field,
                      selectedBackgroundColor: WashUi.neon,
                      selectedForegroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: [
                      ButtonSegment(
                        value: true,
                        label: Text('vehicles.plateSaudi'.tr()),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('vehicles.plateOther'.tr()),
                      ),
                    ],
                    selected: {_saudi},
                    onSelectionChanged: (v) => setState(() => _saudi = v.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_saudi) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _letters,
                        textCapitalization: TextCapitalization.characters,
                        inputFormatters: [LengthLimitingTextInputFormatter(5)],
                        style: const TextStyle(color: Colors.white),
                        onChanged: (_) => setState(() {}),
                        decoration: WashUi.input(
                          'vehicles.plateLetters'.tr(),
                          hint: 'أ ب ح / ABJ',
                        ),
                        validator: (_) => _parsedPlate == null
                            ? 'vehicles.plateInvalid'.tr()
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _digits,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')),
                          LengthLimitingTextInputFormatter(4),
                        ],
                        style: const TextStyle(color: Colors.white),
                        onChanged: (_) => setState(() {}),
                        decoration: WashUi.input(
                          'vehicles.plateDigits'.tr(),
                          hint: '1234',
                        ),
                      ),
                    ),
                  ],
                ),
                if (_parsedPlate case final p?) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: PlateBadge(latin: p.latin, arabic: p.arabic),
                  ),
                ],
              ] else
                TextFormField(
                  controller: _otherPlate,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(20)],
                  style: const TextStyle(color: Colors.white),
                  decoration: WashUi.input(
                    'vehicles.plate'.tr(),
                    icon: Icons.pin_outlined,
                  ),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'vehicles.plateRequired'.tr()
                      : null,
                ),

              // ---------- الحجم ----------
              const SizedBox(height: 18),
              Row(
                children: [
                  Text('vehicles.size'.tr(), style: CText.caption),
                  if (suggested != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      'vehicles.sizeSuggested'.tr(),
                      style: CText.micro.copyWith(color: WashUi.neon),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final size in VehicleSizeX.carSizes)
                    ChoiceChip(
                      label: Text(size.labelKey.tr()),
                      selected: _size == size,
                      selectedColor: WashUi.neon,
                      backgroundColor: WashUi.field,
                      labelStyle: TextStyle(
                        color: _size == size ? Colors.black : Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide.none,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _size = size),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _label,
                inputFormatters: [LengthLimitingTextInputFormatter(30)],
                style: const TextStyle(color: Colors.white),
                decoration: WashUi.input(
                  'vehicles.label'.tr(),
                  hint: 'vehicles.labelHint'.tr(),
                  icon: Icons.label_outline_rounded,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: CUi.primary(),
                onPressed: _saving ? null : _save,
                child: Text('vehicles.save'.tr()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// خانة بتفتح لستة اختيار (الماركة) وبتتحقق زي أي خانة في الفورم.
class _PickerField extends FormField<String> {
  _PickerField({
    required String label,
    required String? value,
    required IconData icon,
    required VoidCallback onTap,
    required String? Function() validator,
  }) : super(
         validator: (_) => validator(),
         builder: (state) => InkWell(
           borderRadius: BorderRadius.circular(12),
           onTap: onTap,
           child: InputDecorator(
             isEmpty: value == null,
             decoration: WashUi.input(label, icon: icon).copyWith(
               errorText: state.errorText,
               suffixIcon: const Icon(
                 Icons.keyboard_arrow_down_rounded,
                 color: WashUi.dim,
               ),
             ),
             child: value == null
                 ? null
                 : Text(value, style: const TextStyle(color: Colors.white)),
           ),
         ),
       );
}

/// لستة كل الماركات مع بحث بالعربي أو الإنجليزي.
class _MakePicker extends StatefulWidget {
  const _MakePicker();

  @override
  State<_MakePicker> createState() => _MakePickerState();
}

class _MakePickerState extends State<_MakePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final makes = [
      for (final m in kCarMakes)
        if (m.matches(_query) || m.key == kOtherMakeKey) m,
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: false,
              style: const TextStyle(color: Colors.white),
              decoration: CUi.search('vehicles.searchMake'.tr()),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: makes.length,
              itemBuilder: (context, i) {
                final m = makes[i];
                return ListTile(
                  leading: CarMakeLogo(
                    makeKey: m.key,
                    name: m.name(lang),
                    size: 38,
                  ),
                  title: Text(
                    m.name(lang),
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: m.key == kOtherMakeKey
                      ? null
                      : Text(lang == 'ar' ? m.en : m.ar, style: CText.micro),
                  onTap: () => Navigator.of(context).pop(m),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// لستة اختيار بسيطة (الموديلات) + "أخرى" تكتب بنفسك.
class _ListPicker extends StatelessWidget {
  const _ListPicker({
    required this.title,
    required this.items,
    required this.otherLabel,
  });

  static const other = '\u0000other';

  final String title;
  final List<String> items;
  final String otherLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(title, style: CText.section),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final item in items)
                  ListTile(
                    title: Text(
                      item,
                      style: const TextStyle(color: Colors.white),
                    ),
                    onTap: () => Navigator.of(context).pop(item),
                  ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined, color: WashUi.neon),
                  title: Text(otherLabel, style: CText.link),
                  onTap: () => Navigator.of(context).pop(other),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final CarColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'vehicles.color_${color.key}'.tr(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? WashUi.neon : Colors.white24,
              width: selected ? 3 : 1,
            ),
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: color.color.computeLuminance() > 0.5
                      ? Colors.black
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}

/// اللوحة بشكل لوحة حقيقية: العربي فوق واللاتيني تحت (أو سطر واحد للوحات
/// غير السعودية).
class PlateBadge extends StatelessWidget {
  const PlateBadge({super.key, required this.latin, this.arabic = ''});

  final String latin;
  final String arabic;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: Colors.black,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.5,
      fontSize: 13,
      height: 1.2,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black54, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (arabic.isNotEmpty)
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(arabic, style: style),
            ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(latin, style: style),
          ),
        ],
      ),
    );
  }
}

/// شاشة "سياراتي": عرض وإضافة وتعديل وحذف، والسيارة الأساسية.
class MyVehiclesScreen extends StatefulWidget {
  const MyVehiclesScreen({super.key, this.service, this.uid});

  final VehicleService? service;
  final String? uid;

  @override
  State<MyVehiclesScreen> createState() => _MyVehiclesScreenState();
}

class _MyVehiclesScreenState extends State<MyVehiclesScreen> {
  late final _service = widget.service ?? VehicleService();
  late final _uid = widget.uid ?? FirebaseAuth.instance.currentUser!.uid;
  late final _vehicles = _service.watch(_uid);

  Future<void> _delete(Vehicle v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: WashUi.card,
        title: Text(
          'vehicles.deleteTitle'.tr(),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          v.displayName(context.locale.languageCode),
          style: const TextStyle(color: WashUi.dim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('common.cancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'common.delete'.tr(),
              style: const TextStyle(color: WashUi.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await _service.delete(_uid, v.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'vehicles.title'.tr()),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: WashUi.neon,
        foregroundColor: Colors.black,
        onPressed: () =>
            showVehicleSheet(context, service: _service, uid: _uid),
        icon: const Icon(Icons.add_rounded),
        label: Text('vehicles.add'.tr()),
      ),
      body: StreamBuilder<List<Vehicle>>(
        stream: _vehicles,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.directions_car_filled_rounded,
                      size: 56,
                      color: WashUi.dim,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'vehicles.empty'.tr(),
                      textAlign: TextAlign.center,
                      style: CText.body,
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 8, CUi.gutter, 96),
            children: [
              for (final v in list)
                VehicleCard(
                  vehicle: v,
                  onEdit: () => showVehicleSheet(
                    context,
                    existing: v,
                    service: _service,
                    uid: _uid,
                  ),
                  onMakeDefault: v.isDefault
                      ? null
                      : () => _service.setDefault(_uid, v.id),
                  onDelete: () => _delete(v),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// كارت سيارة: الماركة والموديل والسنة واللون والحجم + اللوحة.
class VehicleCard extends StatelessWidget {
  const VehicleCard({
    super.key,
    required this.vehicle,
    this.onEdit,
    this.onMakeDefault,
    this.onDelete,
  });

  final Vehicle vehicle;
  final VoidCallback? onEdit;
  final VoidCallback? onMakeDefault;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final lang = context.locale.languageCode;
    final color = carColorByKey(v.color);
    final car = v.carName(lang);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: CUi.card(
        border: v.isDefault ? WashUi.neon.withValues(alpha: 0.45) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // لوجو الشركة (السيارات القديمة من غير ماركة: أيقونة عامة)
              if (v.make.isNotEmpty)
                CarMakeLogo(makeKey: v.make, name: v.makeName(lang))
              else
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: WashUi.field,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.directions_car_filled_rounded,
                    color: WashUi.neon,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            v.displayName(lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: CText.title,
                          ),
                        ),
                        if (v.isDefault) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: WashUi.neon,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'vehicles.default'.tr(),
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        // لون السيارة: نقطة صغيرة جنب الاسم
                        if (color != null) ...[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color.color,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white38),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            [
                              if (v.label.isNotEmpty && car.isNotEmpty) car,
                              if (color != null)
                                'vehicles.color_${color.key}'.tr(),
                              v.size.labelKey.tr(),
                            ].join(' • '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CText.caption,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  color: WashUi.card,
                  icon: const Icon(Icons.more_vert_rounded, color: WashUi.dim),
                  onSelected: (a) => switch (a) {
                    'edit' => onEdit?.call(),
                    'default' => onMakeDefault?.call(),
                    _ => onDelete?.call(),
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      _menuItem('edit', Icons.edit_outlined, 'common.edit'),
                    if (onMakeDefault != null)
                      _menuItem(
                        'default',
                        Icons.star_outline_rounded,
                        'vehicles.setDefault',
                      ),
                    if (onDelete != null)
                      _menuItem(
                        'delete',
                        Icons.delete_outline_rounded,
                        'common.delete',
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PlateBadge(latin: v.plate, arabic: v.plateAr),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String key) =>
      PopupMenuItem(
        value: value,
        child: Row(
          children: [
            Icon(icon, size: 18, color: WashUi.dim),
            const SizedBox(width: 10),
            Text(key.tr(), style: const TextStyle(color: Colors.white)),
          ],
        ),
      );
}

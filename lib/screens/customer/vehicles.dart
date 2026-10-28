import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/car_wash_models.dart';
import '../../models/vehicle.dart';
import '../../services/vehicle_service.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';

/// إضافة سيارة (لوحة سفلية) — ترجع السيارة الجديدة أو null.
Future<Vehicle?> showAddVehicleSheet(
  BuildContext context, {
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
    builder: (_) => _AddVehicleSheet(
      service: service ?? VehicleService(),
      uid: uid ?? FirebaseAuth.instance.currentUser!.uid,
    ),
  );
}

class _AddVehicleSheet extends StatefulWidget {
  const _AddVehicleSheet({required this.service, required this.uid});

  final VehicleService service;
  final String uid;

  @override
  State<_AddVehicleSheet> createState() => _AddVehicleSheetState();
}

class _AddVehicleSheetState extends State<_AddVehicleSheet> {
  final _form = GlobalKey<FormState>();
  final _plate = TextEditingController();
  final _label = TextEditingController();
  VehicleSize? _size;
  bool _saving = false;

  @override
  void dispose() {
    _plate.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_size == null) {
      WashUi.snack(context, 'vehicles.sizeRequired'.tr(), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final id = await widget.service.add(
        widget.uid,
        plate: _plate.text,
        size: _size!,
        label: _label.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        Vehicle(
          id: id,
          plate: normalizePlate(_plate.text),
          size: _size!,
          label: _label.text.trim(),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('vehicles.addTitle'.tr(), style: CText.section),
            const SizedBox(height: 14),
            TextFormField(
              controller: _plate,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(20)],
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'vehicles.plate'.tr(),
                hint: 'ABC 1234',
                icon: Icons.pin_outlined,
              ),
              validator: (v) => (v ?? '').trim().length < 2
                  ? 'vehicles.plateRequired'.tr()
                  : null,
            ),
            const SizedBox(height: 12),
            Text('vehicles.size'.tr(), style: CText.caption),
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
            const SizedBox(height: 12),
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
            const SizedBox(height: 18),
            ElevatedButton(
              style: CUi.primary(),
              onPressed: _saving ? null : _save,
              child: Text('vehicles.save'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}

/// شاشة "سياراتي": عرض وإضافة وحذف.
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
        content: Text(v.title, style: const TextStyle(color: WashUi.dim)),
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
            showAddVehicleSheet(context, service: _service, uid: _uid),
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
                child: Text(
                  'vehicles.empty'.tr(),
                  textAlign: TextAlign.center,
                  style: CText.body,
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(CUi.gutter, 8, CUi.gutter, 96),
            children: [
              for (final v in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: CUi.card(),
                  child: ListTile(
                    leading: const Icon(
                      Icons.directions_car_rounded,
                      color: WashUi.neon,
                    ),
                    title: Text(
                      v.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(v.size.labelKey.tr(), style: CText.caption),
                    trailing: IconButton(
                      tooltip: 'common.delete'.tr(),
                      onPressed: () => _delete(v),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: WashUi.dim,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

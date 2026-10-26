import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:latlong2/latlong.dart';

import '../../models/car_wash_models.dart';
import '../../services/car_wash_repository.dart';
import 'location_picker_screen.dart';
import 'wash_ui.dart';

/// إضافة/تعديل فرع: الاسم، الموقع على الخريطة، العنوان، التليفون، المواعيد.
/// العملاء بيترتبوا حسب قربهم من الفروع، فالموقع إجباري.
class BranchFormScreen extends StatefulWidget {
  const BranchFormScreen({super.key, this.existing});

  final WashBranch? existing;

  @override
  State<BranchFormScreen> createState() => _BranchFormScreenState();
}

class _BranchFormScreenState extends State<BranchFormScreen> {
  final _repository = CarWashRepository();
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _address = TextEditingController(
    text: widget.existing?.address ?? '',
  );
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final _hours = TextEditingController(
    text: widget.existing?.workingHours ?? '',
  );
  late LatLng? _location = widget.existing == null
      ? null
      : LatLng(widget.existing!.latitude, widget.existing!.longitude);
  late bool _isActive = widget.existing?.isActive ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initial: _location),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _location = picked);

    // نقترح عنوان من الموقع لو الخانة فاضية — يقدر يعدّله
    if (_address.text.trim().isNotEmpty) return;
    try {
      final places = await placemarkFromCoordinates(
        picked.latitude,
        picked.longitude,
      );
      if (places.isEmpty || !mounted) return;
      final p = places.first;
      _address.text = [
        p.street,
        p.subLocality,
        p.locality,
      ].where((s) => s != null && s.trim().isNotEmpty).join('، ');
    } catch (_) {}
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final location = _location;
    if (location == null) {
      WashUi.snack(
        context,
        'carWash.branch.locationRequired'.tr(),
        error: true,
      );
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _saving = true);
    try {
      await _repository.saveBranch(
        uid,
        branchId: widget.existing?.id,
        name: _name.text.trim(),
        address: _address.text.trim(),
        latitude: location.latitude,
        longitude: location.longitude,
        phone: _phone.text.trim(),
        workingHours: _hours.text.trim(),
        isActive: _isActive,
      );
      if (!mounted) return;
      WashUi.snack(context, 'carWash.saved'.tr());
      Navigator.of(context).pop();
    } catch (e) {
      debugPrint('⚠️ Failed to save branch: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (existing == null || uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: WashUi.card,
        title: Text(
          'carWash.branch.deleteTitle'.tr(),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          'carWash.branch.deleteBody'.tr(),
          style: const TextStyle(color: WashUi.dim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'carWash.cancel'.tr(),
              style: const TextStyle(color: WashUi.dim),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'carWash.delete'.tr(),
              style: const TextStyle(color: WashUi.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteBranch(uid, existing.id);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar(
        widget.existing == null
            ? 'carWash.branch.addTitle'.tr()
            : 'carWash.branch.editTitle'.tr(),
        actions: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'carWash.delete'.tr(),
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline, color: WashUi.danger),
            ),
        ],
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
            TextFormField(
              controller: _name,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.branch.name'.tr(),
                hint: 'carWash.branch.nameHint'.tr(),
                icon: Icons.store_mall_directory_outlined,
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'carWash.required'.tr()
                  : null,
            ),
            const SizedBox(height: 16),
            // معاينة الموقع — الضغط عليها يفتح الخريطة
            GestureDetector(
              onTap: _pickLocation,
              child: Container(
                height: 170,
                decoration: BoxDecoration(
                  color: WashUi.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: location == null
                        ? WashUi.neon.withValues(alpha: 0.5)
                        : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: location == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_location_alt_outlined,
                            color: WashUi.neon,
                            size: 34,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'carWash.branch.pickLocation'.tr(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        children: [
                          IgnorePointer(
                            child: FlutterMap(
                              key: ValueKey(location),
                              options: MapOptions(
                                initialCenter: location,
                                initialZoom: 15,
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.lifelinesclub.app',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: location,
                                      width: 40,
                                      height: 40,
                                      alignment: Alignment.topCenter,
                                      child: const Icon(
                                        Icons.location_on,
                                        color: WashUi.neon,
                                        size: 40,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          PositionedDirectional(
                            end: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: WashUi.bg.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'carWash.branch.changeLocation'.tr(),
                                style: const TextStyle(
                                  color: WashUi.neon,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _address,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.branch.address'.tr(),
                icon: Icons.place_outlined,
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'carWash.required'.tr()
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.branch.phone'.tr(),
                icon: Icons.phone_iphone_rounded,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _hours,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.branch.hours'.tr(),
                hint: 'carWash.branch.hoursHint'.tr(),
                icon: Icons.schedule_rounded,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: WashUi.card,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SwitchListTile(
                value: _isActive,
                activeThumbColor: WashUi.neon,
                onChanged: (v) => setState(() => _isActive = v),
                title: Text(
                  'carWash.branch.active'.tr(),
                  style: const TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  'carWash.branch.activeHint'.tr(),
                  style: const TextStyle(color: WashUi.dim, fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

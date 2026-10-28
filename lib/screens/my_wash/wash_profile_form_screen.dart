import 'dart:io';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/car_wash_models.dart';
import '../../services/car_wash_repository.dart';
import '../../widgets/info_tip.dart';
import 'wash_ui.dart';

/// إنشاء/تعديل بروفايل المغسلة العام: الاسم، التليفون، الوصف، اللوجو والغلاف.
class WashProfileFormScreen extends StatefulWidget {
  const WashProfileFormScreen({super.key, this.existing});

  final CarWashProfile? existing;

  @override
  State<WashProfileFormScreen> createState() => _WashProfileFormScreenState();
}

class _WashProfileFormScreenState extends State<WashProfileFormScreen> {
  final _repository = CarWashRepository();
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _phone = TextEditingController(
    text:
        widget.existing?.phone ??
        FirebaseAuth.instance.currentUser?.phoneNumber ??
        '',
  );
  late final _description = TextEditingController(
    text: widget.existing?.description ?? '',
  );

  File? _logoFile;
  File? _coverFile;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<File?> _pick({required double maxWidth}) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: maxWidth,
      imageQuality: 85,
    );
    return picked == null ? null : File(picked.path);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    if (widget.existing?.logoUrl.isEmpty != false && _logoFile == null) {
      WashUi.snack(context, 'carWash.profile.logoRequired'.tr(), error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      var logoUrl = widget.existing?.logoUrl ?? '';
      var coverUrl = widget.existing?.coverUrl ?? '';
      if (_logoFile != null) {
        logoUrl = await _repository.uploadImage(uid, _logoFile!, 'logo');
      }
      if (_coverFile != null) {
        coverUrl = await _repository.uploadImage(uid, _coverFile!, 'cover');
      }
      await _repository.saveProfile(
        uid,
        name: _name.text.trim(),
        description: _description.text.trim(),
        phone: _phone.text.trim(),
        logoUrl: logoUrl,
        coverUrl: coverUrl,
        isOpen: widget.existing?.isOpen ?? true,
      );
      if (!mounted) return;
      WashUi.snack(context, 'carWash.saved'.tr());
      Navigator.of(context).pop();
    } catch (e) {
      debugPrint('⚠️ Failed to save car wash profile: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'carWash.saveError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('carWash.profile.title'.tr()),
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
            // الغلاف + اللوجو فوقه، زي ما العميل هيشوفهم
            SizedBox(
              height: 190,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: () async {
                      final file = await _pick(maxWidth: 1600);
                      if (file != null) setState(() => _coverFile = file);
                    },
                    child: Container(
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: WashUi.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                        image: _coverFile != null
                            ? DecorationImage(
                                image: FileImage(_coverFile!),
                                fit: BoxFit.cover,
                              )
                            : (existing?.coverUrl.isNotEmpty ?? false)
                            ? DecorationImage(
                                image: NetworkImage(existing!.coverUrl),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child:
                          _coverFile == null &&
                              (existing?.coverUrl.isEmpty ?? true)
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: WashUi.dim,
                                  size: 30,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'carWash.profile.cover'.tr(),
                                  style: const TextStyle(color: WashUi.dim),
                                ),
                              ],
                            )
                          : null,
                    ),
                  ),
                  PositionedDirectional(
                    start: 18,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: () async {
                        final file = await _pick(maxWidth: 600);
                        if (file != null) setState(() => _logoFile = file);
                      },
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: WashUi.field,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: WashUi.bg, width: 4),
                          image: _logoFile != null
                              ? DecorationImage(
                                  image: FileImage(_logoFile!),
                                  fit: BoxFit.cover,
                                )
                              : (existing?.logoUrl.isNotEmpty ?? false)
                              ? DecorationImage(
                                  image: NetworkImage(existing!.logoUrl),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child:
                            _logoFile == null &&
                                (existing?.logoUrl.isEmpty ?? true)
                            ? const Icon(
                                Icons.storefront_rounded,
                                color: WashUi.neon,
                                size: 32,
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: InfoTip(
                'carWash.profile.imagesHint'.tr(),
                title: 'carWash.profile.cover'.tr(),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.profile.name'.tr(),
                icon: Icons.storefront_rounded,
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
                'carWash.profile.phone'.tr(),
                icon: Icons.phone_iphone_rounded,
              ),
              validator: (v) => (v == null || v.trim().length < 8)
                  ? 'carWash.required'.tr()
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              maxLines: 4,
              maxLength: 500,
              style: const TextStyle(color: Colors.white),
              decoration: WashUi.input(
                'carWash.profile.description'.tr(),
                hint: 'carWash.profile.descriptionHint'.tr(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

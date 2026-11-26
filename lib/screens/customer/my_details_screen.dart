import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/image_limits.dart';
import '../../services/customer_profile_service.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'profile_avatar.dart';

/// "بياناتي": الصورة والاسم والإيميل. الجوال ثابت (موثّق بالـ OTP).
class MyDetailsScreen extends StatefulWidget {
  const MyDetailsScreen({super.key, this.service, this.uid});

  final CustomerProfileService? service;
  final String? uid;

  @override
  State<MyDetailsScreen> createState() => _MyDetailsScreenState();
}

class _MyDetailsScreenState extends State<MyDetailsScreen> {
  late final _service = widget.service ?? CustomerProfileService();
  late final _uid = widget.uid ?? FirebaseAuth.instance.currentUser!.uid;
  late final _profile = _service.watch(_uid);
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _changePhoto(CustomerProfile p) async {
    final remove = p.photoUrl.isNotEmpty
        ? await showModalBottomSheet<bool>(
            context: context,
            backgroundColor: WashUi.card,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.photo_library_outlined,
                      color: WashUi.neon,
                    ),
                    title: Text(
                      'myDetails.changePhoto'.tr(),
                      style: const TextStyle(color: Colors.white),
                    ),
                    onTap: () => Navigator.pop(context, false),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline_rounded,
                      color: WashUi.danger,
                    ),
                    title: Text(
                      'myDetails.removePhoto'.tr(),
                      style: const TextStyle(color: WashUi.danger),
                    ),
                    onTap: () => Navigator.pop(context, true),
                  ),
                ],
              ),
            ),
          )
        : false;
    if (remove == null) return;
    setState(() => _uploading = true);
    try {
      if (remove) {
        await _service.removePhoto(_uid);
      } else {
        final file = await pickImageForUpload(maxSide: 800);
        if (file != null) await _service.uploadPhoto(_uid, file);
      }
    } catch (_) {
      if (mounted)
        WashUi.snack(context, 'myDetails.photoError'.tr(), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await _service.updateDetails(_uid, name: _name.text, email: _email.text);
      if (!mounted) return;
      WashUi.snack(context, 'myDetails.saved'.tr());
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'myDetails.saveError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: CUi.appBar(context, 'myDetails.title'.tr()),
      body: StreamBuilder<CustomerProfile>(
        stream: _profile,
        builder: (context, snap) {
          final p = snap.data;
          if (p == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          // أول مرة بس — بعدها اللي العميل بيكتبه ما يتمسحش
          if (!_loaded) {
            _loaded = true;
            _name.text = p.name;
            _email.text = p.email;
          }
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _uploading ? null : () => _changePhoto(p),
                    child: Stack(
                      children: [
                        ProfileAvatar(
                          name: p.name,
                          photoUrl: p.photoUrl,
                          radius: 48,
                        ),
                        PositionedDirectional(
                          bottom: 0,
                          end: 0,
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(
                              color: WashUi.neon,
                              shape: BoxShape.circle,
                            ),
                            child: _uploading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 16,
                                    color: Colors.black,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _name,
                  inputFormatters: [LengthLimitingTextInputFormatter(50)],
                  style: const TextStyle(color: Colors.white),
                  decoration: WashUi.input(
                    'myDetails.name'.tr(),
                    icon: Icons.person_outline_rounded,
                  ),
                  validator: (v) => (v ?? '').trim().length < 2
                      ? 'myDetails.nameRequired'.tr()
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  style: const TextStyle(color: Colors.white),
                  decoration: WashUi.input(
                    'myDetails.email'.tr(),
                    hint: 'name@example.com',
                    icon: Icons.alternate_email_rounded,
                  ),
                  validator: (v) => isValidEmail(v ?? '')
                      ? null
                      : 'myDetails.emailInvalid'.tr(),
                ),
                const SizedBox(height: 6),
                Text('myDetails.emailHint'.tr(), style: CText.micro),
                const SizedBox(height: 12),
                // الجوال: رقم الدخول الموثّق — ما يتغيّرش من هنا
                InputDecorator(
                  decoration:
                      WashUi.input(
                        'myDetails.phone'.tr(),
                        icon: Icons.phone_iphone_rounded,
                      ).copyWith(
                        suffixIcon: const Icon(
                          Icons.verified_rounded,
                          color: WashUi.success,
                          size: 20,
                        ),
                      ),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      p.phone,
                      textAlign: TextAlign.start,
                      style: const TextStyle(color: WashUi.dim),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  style: CUi.primary(),
                  onPressed: _saving ? null : _save,
                  child: Text('common.save'.tr()),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

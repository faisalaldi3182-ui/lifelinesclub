import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/banner_model.dart';

const Color _neonColor = Color(0xFFCFF700);
const Color _sheetColor = Color(0xFF1A1A24);
const Color _fieldColor = Color(0xFF24242F);
const Color _textDim = Color(0xFF8E8E93);

/// فورم الاشتراك لبانر من نوع [BannerActionType.leadForm]: الاسم والجوال
/// (من حساب العميل) + البريد الإلكتروني وعدد المستخدمين وعدد الفروع. يُحفظ في
/// `banners/{bannerId}/leads/{uid}`، ومنه يتابع صاحب الإعلان المشتركين.
Future<void> showLeadFormSheet(BuildContext context, BannerModel banner) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _sheetColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => LeadFormSheet(banner: banner),
  );
}

class LeadFormSheet extends StatefulWidget {
  const LeadFormSheet({super.key, required this.banner});

  final BannerModel banner;

  @override
  State<LeadFormSheet> createState() => _LeadFormSheetState();
}

class _LeadFormSheetState extends State<LeadFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _usersCountController = TextEditingController();
  final _branchesCountController = TextEditingController();
  String _phone = '';

  bool _loading = true;
  bool _saving = false;

  /// تاريخ اشتراك سابق — العميل يشترك مرة واحدة في كل إعلان.
  DateTime? _subscribedAt;
  bool _justSubscribed = false;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  DocumentReference<Map<String, dynamic>> _leadRef(String uid) =>
      FirebaseFirestore.instance
          .collection('banners')
          .doc(widget.banner.id)
          .collection('leads')
          .doc(uid);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _usersCountController.dispose();
    _branchesCountController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    try {
      final results = await Future.wait([
        _leadRef(user.uid).get(),
        FirebaseFirestore.instance.collection('users').doc(user.uid).get(),
      ]);
      final existing = results[0].data();
      final profile = results[1].data() ?? const <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _nameController.text = (profile['name'] ?? '').toString();
        _emailController.text = (profile['email'] ?? '').toString();
        // الجوال الموثّق من تسجيل الدخول — قواعد Firestore تتحقق منه
        _phone = user.phoneNumber ?? (profile['phone'] ?? '').toString();
        final createdAt = existing?['created_at'];
        if (existing != null) {
          _subscribedAt = createdAt is Timestamp
              ? createdAt.toDate()
              : DateTime.now();
        }
        _loading = false;
      });
    } catch (e) {
      debugPrint('⚠️ Failed to load lead form: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _saving = true);
    try {
      await _leadRef(user.uid).set({
        'user_id': user.uid,
        'name': _nameController.text.trim(),
        'phone': _phone,
        'email': _emailController.text.trim(),
        'users_count': int.parse(_usersCountController.text.trim()),
        'branches_count': int.parse(_branchesCountController.text.trim()),
        'created_at': FieldValue.serverTimestamp(),
        'registered': false,
      });
      if (!mounted) return;
      setState(() {
        _saving = false;
        _justSubscribed = true;
        _subscribedAt = DateTime.now();
      });
    } catch (e) {
      debugPrint('⚠️ Failed to save lead: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('leadForm.error'.tr()),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  /// رقم صحيح من 1 لـ 100000 — نفس حدود قواعد Firestore.
  static String? _countValidator(String? value) {
    final count = int.tryParse((value ?? '').trim());
    if (count == null) return 'leadForm.countRequired'.tr();
    if (count < 1 || count > 100000) return 'leadForm.countInvalid'.tr();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = context.locale.languageCode;
    final partner = widget.banner.leadPartnerName;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                widget.banner.title(languageCode),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  height: 1.3,
                ),
              ),
              if (partner.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'leadForm.subtitle'.tr(namedArgs: {'partner': partner}),
                  style: const TextStyle(color: _textDim, height: 1.5),
                ),
              ],
              const SizedBox(height: 24),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: _neonColor),
                  ),
                )
              else if (_subscribedAt != null)
                _SubscribedState(
                  justSubscribed: _justSubscribed,
                  subscribedAt: _subscribedAt!,
                )
              else
                _buildForm(partner),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(String partner) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Field(
            controller: _nameController,
            label: 'leadForm.name'.tr(),
            icon: Icons.person_outline_rounded,
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'leadForm.nameRequired'.tr()
                : null,
          ),
          const SizedBox(height: 14),
          _Field(
            initialValue: _phone,
            label: 'leadForm.phone'.tr(),
            icon: Icons.phone_iphone_rounded,
            readOnly: true,
            ltr: true,
          ),
          const SizedBox(height: 14),
          _Field(
            controller: _emailController,
            label: 'leadForm.email'.tr(),
            icon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            ltr: true,
            validator: (value) {
              final email = (value ?? '').trim();
              if (email.isEmpty) return 'leadForm.emailRequired'.tr();
              if (!_emailPattern.hasMatch(email)) {
                return 'leadForm.emailInvalid'.tr();
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Field(
                  controller: _usersCountController,
                  label: 'leadForm.usersCount'.tr(),
                  icon: Icons.groups_outlined,
                  keyboardType: TextInputType.number,
                  digitsOnly: true,
                  validator: _countValidator,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Field(
                  controller: _branchesCountController,
                  label: 'leadForm.branchesCount'.tr(),
                  icon: Icons.store_mall_directory_outlined,
                  keyboardType: TextInputType.number,
                  digitsOnly: true,
                  validator: _countValidator,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, color: _textDim, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  partner.isEmpty
                      ? 'leadForm.consentGeneric'.tr()
                      : 'leadForm.consent'.tr(namedArgs: {'partner': partner}),
                  style: const TextStyle(
                    color: _textDim,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _saving ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: _neonColor,
                foregroundColor: Colors.black,
                disabledBackgroundColor: _neonColor.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.black,
                      ),
                    )
                  : Text(
                      'leadForm.submit'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    this.controller,
    this.initialValue,
    required this.label,
    required this.icon,
    this.validator,
    this.keyboardType,
    this.readOnly = false,
    this.ltr = false,
    this.digitsOnly = false,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final String label;
  final IconData icon;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final bool readOnly;
  final bool ltr;
  final bool digitsOnly;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      inputFormatters: digitsOnly
          ? [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ]
          : null,
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      readOnly: readOnly,
      keyboardType: keyboardType,
      validator: validator,
      textDirection: ltr ? TextDirection.ltr : null,
      style: TextStyle(color: readOnly ? _textDim : Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _textDim),
        prefixIcon: Icon(icon, color: _textDim, size: 20),
        suffixIcon: readOnly
            ? const Icon(Icons.lock_outline_rounded, color: _textDim, size: 18)
            : null,
        filled: true,
        fillColor: _fieldColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _neonColor),
        ),
      ),
    );
  }
}

class _SubscribedState extends StatelessWidget {
  const _SubscribedState({
    required this.justSubscribed,
    required this.subscribedAt,
  });

  final bool justSubscribed;
  final DateTime subscribedAt;

  @override
  Widget build(BuildContext context) {
    final date =
        '${subscribedAt.year}/${subscribedAt.month.toString().padLeft(2, '0')}/${subscribedAt.day.toString().padLeft(2, '0')}';
    return Column(
      children: [
        const Icon(Icons.check_circle_rounded, color: _neonColor, size: 64),
        const SizedBox(height: 16),
        Text(
          justSubscribed
              ? 'leadForm.successTitle'.tr()
              : 'leadForm.alreadyTitle'.tr(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          justSubscribed
              ? 'leadForm.successBody'.tr()
              : 'leadForm.alreadyBody'.tr(namedArgs: {'date': date}),
          textAlign: TextAlign.center,
          style: const TextStyle(color: _textDim, height: 1.6),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text('leadForm.close'.tr()),
          ),
        ),
      ],
    );
  }
}

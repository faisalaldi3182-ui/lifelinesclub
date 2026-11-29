import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../club/club_theme.dart';
import '../club/club_widgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/me_service.dart';
import '../core/access_policy.dart';
import 'home_screen.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();

  bool _isLoading = false;

  /// نوع الحساب — إجباري (car_wash أو customer)، مفيش اختيار افتراضي عشان
  /// محدش يتسجّل بالنوع الغلط من غير ما ياخد باله.
  String? _role;

  final FirebaseAuth _auth = FirebaseAuth.instance;


  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // دالة حفظ البيانات في قاعدة البيانات Firestore
  Future<void> _saveProfile() async {
    if (_role == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'completeProfile.roleRequired'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          backgroundColor: Club.ink,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      User? user = _auth.currentUser;

      if (user != null) {
        // إنشاء الحساب على السيرفر (الجوال بياخده من رقم الدخول الموثّق)
        await MeService.create({
          'name': _nameController.text.trim(),
          // صاحب مغسلة أو عميل — نفس القائمة على السيرفر
          'role': _role,
        });

        if (!mounted) return;
        setState(() => _isLoading = false);

        // الانتقال للشاشة الرئيسية بعد الحفظ بنجاح
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(settings: const RouteSettings(name: '/home'), builder: (context) => const HomeScreen()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'completeProfile.saveError'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          backgroundColor: Club.ink,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Club.resolve(context);
    final inset = MediaQuery.paddingOf(context);
    return Theme(
      data: Club.theme(Theme.of(context)),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Club.overlay,
        child: Scaffold(
          backgroundColor: Club.header,
          body: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(24, inset.top + 24, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'completeProfile.title'.tr(),
                        style: const TextStyle(color: Club.onInkDim, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'completeProfile.welcomeMessage'.tr(),
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ClubSheet(
                    padding: EdgeInsets.zero,
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(24, 44, 24, 20 + inset.bottom),
                      children: [
                        Text(
                          'completeProfile.roleQuestion'.tr(),
                          style: TextStyle(color: Club.text, fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        for (final role in AccessPolicy.registrationRoles) ...[
                          _RoleCard(
                            selected: _role == role,
                            icon: role == AccessPolicy.customerRole
                                ? Icons.directions_car_filled_rounded
                                : Icons.local_car_wash_rounded,
                            title: 'completeProfile.role_$role'.tr(),
                            subtitle: 'completeProfile.role_${role}_hint'.tr(),
                            onTap: () => setState(() => _role = role),
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          switch (_role) {
                            AccessPolicy.carWashRole => 'completeProfile.nameLabel'.tr(),
                            AccessPolicy.customerRole => 'completeProfile.customerNameLabel'.tr(),
                            _ => 'completeProfile.genericNameLabel'.tr(),
                          },
                          style: TextStyle(color: Club.text, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _nameController,
                          style: TextStyle(color: Club.text, fontWeight: FontWeight.w600, fontSize: 16),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Club.surface,
                            contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: Club.line, width: 1.5),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: Club.strong, width: 2),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: Club.danger, width: 1.5),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide(color: Club.danger, width: 2),
                            ),
                          ),
                          validator: (value) => value!.isEmpty
                              ? 'completeProfile.nameRequired'.tr()
                              : null,
                        ),
                        const SizedBox(height: 28),
                        ClubPrimaryButton(
                          label: 'completeProfile.saveButton'.tr(),
                          loading: _isLoading,
                          onPressed: _saveProfile,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Club.okBg : Club.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? Club.strong : Club.line,
          width: selected ? 2 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: selected ? Club.ink : Club.surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: selected ? Club.lime : Club.muted, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(color: Club.text, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(color: Club.muted, fontSize: 12.5, height: 1.4),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? Club.okDot : Club.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

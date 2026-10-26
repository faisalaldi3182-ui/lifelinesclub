import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==========================================
  // ألوان التصميم الفخم (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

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
              color: Colors.black,
            ),
          ),
          backgroundColor: neonYellow,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      User? user = _auth.currentUser;

      if (user != null) {
        // حفظ بيانات المستخدم في مجموعة users باستخدام الـ UID الخاص به
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'name': _nameController.text.trim(),
          'phone': user.phoneNumber ?? '',
          // صاحب مغسلة أو عميل — نفس القائمة في firestore.rules
          'role': _role,
          'created_at': FieldValue.serverTimestamp(),
        });

        if (!mounted) return;
        setState(() => _isLoading = false);

        // الانتقال للشاشة الرئيسية بعد الحفظ بنجاح
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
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
              color: Colors.black,
            ),
          ),
          backgroundColor: neonYellow,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'completeProfile.title'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.white,
          ),
        ),
        backgroundColor: bgDark,
        elevation: 0,
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // أيقونة المستخدم بتوهج نيون
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: cardDark,
                      border: Border.all(
                        color: neonYellow.withValues(alpha: 0.3),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: neonYellow.withValues(alpha: 0.15),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.person_add_alt_1_rounded,
                      size: 60,
                      color: neonYellow,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // رسالة الترحيب
                Text(
                  'completeProfile.welcomeMessage'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'completeProfile.subtitle'.tr(),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: textDim),
                ),
                const SizedBox(height: 28),

                // نوع الحساب
                Text(
                  'completeProfile.roleQuestion'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 18),

                // حقل الاسم
                TextFormField(
                  controller: _nameController,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    labelText: switch (_role) {
                      AccessPolicy.carWashRole =>
                        'completeProfile.nameLabel'.tr(),
                      AccessPolicy.customerRole =>
                        'completeProfile.customerNameLabel'.tr(),
                      _ => 'completeProfile.genericNameLabel'.tr(),
                    },
                    labelStyle: TextStyle(color: textDim),
                    prefixIcon: Icon(Icons.person_rounded, color: neonYellow),
                    filled: true,
                    fillColor: cardDark,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  validator: (value) => value!.isEmpty
                      ? 'completeProfile.nameRequired'.tr()
                      : null,
                ),
                const SizedBox(height: 32),
                // زر الحفظ
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: neonYellow,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.black,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            'completeProfile.saveButton'.tr(),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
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

  static const Color _neon = Color(0xFFD8FA00);
  static const Color _card = Color(0xFF1A1A24);
  static const Color _dim = Color(0xFF8E8E93);

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _neon.withValues(alpha: 0.1) : _card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? _neon : Colors.white.withValues(alpha: 0.06),
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: selected ? _neon : _dim, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _dim,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? _neon : _dim,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

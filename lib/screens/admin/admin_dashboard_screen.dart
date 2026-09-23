import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../admin_coupons_screen.dart';
import 'admin_orders_screen.dart';
import 'admin_partners_screen.dart';

/// الشاشة الرئيسية للوحة تحكم الأدمن، تُفتح دائماً داخل AdminGuard.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const Color bgDark = Color(0xFF101015);
  static const Color cardDark = Color(0xFF1A1A24);
  static const Color neonYellow = Color(0xFFD8FA00);
  static const Color textDim = Color(0xFF8E8E93);

  int _currentIndex = 0;

  // شاشة الكوبونات لها هويتها البصرية الخاصة (فاتحة) ومفتوحة بالفعل ومستقرة،
  // لذلك تُفتح كشاشة منفصلة بدل تضمينها داخل IndexedStack بنفس الثيم الداكن.
  void _openCoupons() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AdminCouponsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pages = [AdminPartnersScreen(), AdminOrdersScreen()];

    return Scaffold(
      backgroundColor: bgDark,
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cardDark,
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  icon: Icons.verified_user_rounded,
                  label: 'adminDashboard.navPartners'.tr(),
                  index: 0,
                ),
                _buildNavItem(
                  icon: Icons.receipt_long_rounded,
                  label: 'adminDashboard.navOrders'.tr(),
                  index: 1,
                ),
                _buildNavItem(
                  icon: Icons.confirmation_number_rounded,
                  label: 'adminDashboard.navCoupons'.tr(),
                  index: -1,
                  onTap: _openCoupons,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
    VoidCallback? onTap,
  }) {
    final bool selected = index >= 0 && index == _currentIndex;
    return GestureDetector(
      onTap: onTap ?? () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? neonYellow : textDim, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? neonYellow : textDim,
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

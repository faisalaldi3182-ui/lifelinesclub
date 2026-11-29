import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../v2/app_v2.dart';
import '../../club/club_shell.dart';

import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'discover_screen.dart';
import 'my_cards_screen.dart';

/// واجهة العميل (B2C): اكتشاف المغاسل والباقات، باقاتي، وحسابي.
/// شاشة الحساب نفسها مشتركة مع المغاسل ([profileTab]) وبتخفي أجزاء الجملة.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({
    super.key,
    required this.userName,
    required this.profileTab,
  });

  final String userName;
  final Widget profileTab;

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // النسخة الجديدة: الإدارة سامحة للمستخدم ده؟ وهو كان مختارها؟
    AppV2.init(uid: FirebaseAuth.instance.currentUser?.uid);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AppV2.enabled,
    builder: (context, v2, _) => v2
        ? ClubShell(userName: widget.userName, profileTab: widget.profileTab)
        : _buildClassic(context),
  );

  Widget _buildClassic(BuildContext context) {
    final pages = [
      DiscoverScreen(userName: widget.userName),
      const MyCardsScreen(),
      widget.profileTab,
    ];
    return Scaffold(
      backgroundColor: WashUi.bg,
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: CustomerNavBar(
        index: _index,
        onSelected: (i) => setState(() => _index = i),
      ),
    );
  }
}

/// شريط التنقل تحت: أيقونة ملونة + كلمة صغيرة.
class CustomerNavBar extends StatelessWidget {
  const CustomerNavBar({
    super.key,
    required this.index,
    required this.onSelected,
  });

  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    // .tr() لوحدها ما بتربطش الويدجت باللغة — من غير السطر ده المنيو بيفضل
    // باللغة القديمة لحد ما الشاشة تتفتح من جديد.
    context.locale;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: CUi.line)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          height: 62,
          backgroundColor: WashUi.bg,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? Colors.white
                  : WashUi.dim,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              size: 22,
              color: states.contains(WidgetState.selected)
                  ? WashUi.neon
                  : WashUi.dim,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: onSelected,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.explore_outlined),
              selectedIcon: const Icon(Icons.explore),
              label: 'customer.navDiscover'.tr(),
            ),
            NavigationDestination(
              icon: const Icon(Icons.qr_code_2_rounded),
              label: 'customer.navMyCards'.tr(),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: 'customer.navAccount'.tr(),
            ),
          ],
        ),
      ),
    );
  }
}

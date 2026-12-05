import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'quotation_history_screen.dart';
import 'edit_business_profile_screen.dart';
import 'my_wash/my_car_wash_screen.dart';
import 'agents_screen.dart';
import 'wallet_screen.dart';
import 'static_info_screen.dart';
import 'customer/offer_screens.dart';
import '../models/wash_offer.dart' show OffersAccess;
import '../services/wash_offer_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'customer/customer_profile_header.dart';
import 'customer/my_details_screen.dart';
import 'customer/my_invoices_screen.dart';
import 'customer/vehicles.dart';
import '../services/account_service.dart';
import '../widgets/delete_account_flow.dart';
import '../core/home_layout.dart';
import '../widgets/loyalty_title_badge.dart';
import '../core/contact_info.dart';
import '../widgets/info_tip.dart';

class ProfileScreen extends StatefulWidget {
  final String userName;
  final String userRole;
  final String userPhone;
  final int completedOrders;
  final double walletBalance;
  final int loyaltyPoints;
  final VoidCallback onLogout;

  /// ينفّذ الحذف الفعلي — قابل للاستبدال في الاختبارات.
  final Future<void> Function() deleteAccount;

  /// يُستدعى بعد نجاح الحذف (الانتقال لشاشة الدخول).
  final VoidCallback? onAccountDeleted;

  /// زائر بلا حساب: بطاقة "سجّل دخولك" مكان بيانات الحساب، ولا رصيد ولا
  /// طلبات ولا تسجيل خروج/حذف — تبقى الإعدادات والدعم والسياسات.
  final bool isGuest;
  final VoidCallback? onSignIn;

  const ProfileScreen({
    super.key,
    required this.userName,
    required this.userRole,
    this.userPhone = '',
    this.completedOrders = 0,
    this.walletBalance = 0,
    this.loyaltyPoints = 0,
    required this.onLogout,
    this.deleteAccount = AccountService.deleteCurrentAccount,
    this.onAccountDeleted,
    this.isGuest = false,
    this.onSignIn,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// عميل مغاسل (B2C): لا محفظة ولا طلبات جملة ولا موزعين — دي للمغاسل.
  bool get _isCustomer => widget.userRole == 'customer';

  late final Future<OffersAccess> _offersAccess = _isCustomer
      ? WashOfferService().access()
      : Future.value(OffersAccess.none);

  /// العميل المسجّل — الهيدر الكامل (صورة، أرقام، اكتمال الملف) محتاج
  /// Firebase، فمن غيره (الاختبارات) بيظهر الكارت البسيط.
  late final String? _customerUid =
      _isCustomer && !widget.isGuest && Firebase.apps.isNotEmpty
      ? FirebaseAuth.instance.currentUser?.uid
      : null;

  void _push(String route, Widget screen) => Navigator.push(
    context,
    MaterialPageRoute(
      settings: RouteSettings(name: route),
      builder: (_) => screen,
    ),
  );

  // ==========================================
  // ألوان التصميم المطابقة (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  Future<void> _contactSupport(BuildContext context) async {
    final Uri whatsappUri = LifelinesWhatsapp.support.uri(
      message: 'profile.whatsappMessage'.tr(),
    );

    try {
      if (!await launchUrl(whatsappUri, mode: LaunchMode.externalApplication)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('profile.whatsappOpenFailed'.tr())),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('profile.whatsappError'.tr())));
      }
    }
  }

  void _openInfoPage(String titleKey, String contentKey) {
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/static_info'),
        builder: (_) =>
            StaticInfoScreen(title: titleKey.tr(), contentKey: contentKey),
      ),
    );
  }

  void _showLanguageSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        bool isArabic = sheetContext.locale.languageCode == 'ar';
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'profile.chooseLanguage'.tr(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                title: Text(
                  'common.arabic'.tr(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isArabic ? Colors.black : Colors.white,
                  ),
                ),
                trailing: isArabic
                    ? const Icon(Icons.check_circle, color: Colors.black)
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isArabic
                        ? neonYellow
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                tileColor: isArabic ? neonYellow : Colors.transparent,
                onTap: () async {
                  await sheetContext.setLocale(const Locale('ar', 'SA'));
                  if (context.mounted) Navigator.pop(context);
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                title: Text(
                  'common.english'.tr(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: !isArabic ? Colors.black : Colors.white,
                  ),
                ),
                trailing: !isArabic
                    ? const Icon(Icons.check_circle, color: Colors.black)
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: !isArabic
                        ? neonYellow
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                tileColor: !isArabic ? neonYellow : Colors.transparent,
                onTap: () async {
                  await sheetContext.setLocale(const Locale('en', 'US'));
                  if (context.mounted) Navigator.pop(context);
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        // يبدأ أسفل هيدر الشاشة الرئيسية بنفس المسافة الموحدة لكل التبويبات،
        // و 120 من تحت حتى يطلع المحتوى فوق المنيو العائم
        padding: EdgeInsets.fromLTRB(20, homeTabContentTop(context), 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'profile.title'.tr(),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),

            if (widget.isGuest)
              _buildGuestCard()
            else ...[
              // ==========================================
              // كارت البروفايل (Dark Neon)
              // ==========================================
              if (_customerUid != null)
                CustomerProfileHeader(
                  uid: _customerUid,
                  fallbackName: widget.userName,
                  completedOrders: widget.completedOrders,
                )
              else
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardDark,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: neonYellow, width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: Colors.white,
                          child: Text(
                            widget.userName.isNotEmpty
                                ? widget.userName[0].toUpperCase()
                                : 'L',
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.userName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            // اللقب الديناميكي بدل شارة نوع الحساب الثابتة
                            LoyaltyTitleBadge(
                              completedOrders: widget.completedOrders,
                              color: neonYellow,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),

              // ==========================================
              // الرصيد المالي ونقاط الولاء (للمغاسل — مشتريات الجملة)
              // ==========================================
              if (!_isCustomer)
                Row(
                  children: [
                    Expanded(
                      child: _buildBalanceTile(
                        icon: Icons.account_balance_wallet_rounded,
                        label: 'profile.walletBalanceLabel'.tr(),
                        value: 'profile.walletBalanceValue'.tr(
                          namedArgs: {
                            'amount': widget.walletBalance.toStringAsFixed(2),
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildBalanceTile(
                        icon: Icons.stars_rounded,
                        label: 'profile.loyaltyPointsLabel'.tr(),
                        value: 'profile.loyaltyPointsValue'.tr(
                          namedArgs: {'points': '${widget.loyaltyPoints}'},
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 32),

              // ==========================================
              // إدارة المغسلة (تظهر فقط للشركاء)
              // ==========================================
              if (widget.userRole == 'car_wash') ...[
                Text(
                  'profile.manageCarWash'.tr(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                _buildProfileOption(
                  Icons.storefront_rounded,
                  'profile.businessDataTitle'.tr(),
                  'profile.businessDataSubtitle'.tr(),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(
                        name: '/edit_business_profile',
                      ),
                      builder: (_) => const EditBusinessProfileScreen(),
                    ),
                  ),
                ),
                _buildProfileOption(
                  Icons.local_car_wash_rounded,
                  'profile.myWashTitle'.tr(),
                  'profile.myWashSubtitle'.tr(),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(name: '/my_car_wash'),
                      builder: (_) => const MyCarWashScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
              ],

              // ==========================================
              // المشتريات والطلبات (للمغاسل — طلبات الجملة والمحفظة)
              // ==========================================
              if (!_isCustomer) ...[
                Text(
                  'profile.purchasesOrders'.tr(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                _buildProfileOption(
                  Icons.receipt_long_rounded,
                  'profile.orderHistoryTitle'.tr(),
                  'profile.orderHistorySubtitle'.tr(),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(name: '/quotation_history'),
                      builder: (_) => QuotationHistoryScreen(
                        userName: widget.userName,
                        userPhone: widget.userPhone.isEmpty
                            ? 'profile.customerNumberPlaceholder'.tr()
                            : widget.userPhone,
                      ),
                    ),
                  ),
                ),
                // المدخل الوحيد للمحفظة بعد إخفاء كارت الرصيد من الرئيسية
                _buildProfileOption(
                  Icons.account_balance_wallet,
                  'profile.walletTitle'.tr(),
                  'profile.walletSubtitle'.tr(),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      settings: const RouteSettings(name: '/wallet'),
                      builder: (_) => const WalletScreen(),
                    ),
                  ),
                ),
              ],
            ],
            // ==========================================
            // حسابي (العميل): بياناتي، سياراتي، فواتيري، عروضي
            // ==========================================
            if (_isCustomer && !widget.isGuest) ...[
              Text(
                'customerProfile.account'.tr(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              _buildProfileOption(
                Icons.badge_outlined,
                'myDetails.title'.tr(),
                'myDetails.menuHint'.tr(),
                () => _push('/my_details', const MyDetailsScreen()),
              ),
              _buildProfileOption(
                Icons.directions_car_rounded,
                'vehicles.title'.tr(),
                'vehicles.menuHint'.tr(),
                () => _push('/my_vehicles', const MyVehiclesScreen()),
              ),
              _buildProfileOption(
                Icons.receipt_long_rounded,
                'myInvoices.title'.tr(),
                'myInvoices.menuHint'.tr(),
                () => _push('/my_invoices', const MyInvoicesScreen()),
              ),
            ],
            // "عروضي": بيظهر بس لما الإدارة تفتح الموديول للعميل ده
            if (_isCustomer)
              FutureBuilder<OffersAccess>(
                future: _offersAccess,
                builder: (context, snap) => snap.data?.customer != true
                    ? const SizedBox.shrink()
                    : _buildProfileOption(
                        Icons.local_offer_rounded,
                        'washOffer.myTitle'.tr(),
                        'washOffer.menuHint'.tr(),
                        () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            settings: const RouteSettings(name: '/my_offers'),
                            builder: (_) => const MyOffersScreen(),
                          ),
                        ),
                      ),
              ),
            const SizedBox(height: 28),

            // ==========================================
            // الدعم والإعدادات
            // ==========================================
            Text(
              'profile.supportSettings'.tr(),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            if (!_isCustomer)
              _buildProfileOption(
                Icons.storefront_rounded,
                'profile.ourAgents'.tr(),
                'profile.ourAgentsSubtitle'.tr(),
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    settings: const RouteSettings(name: '/agents'),
                    builder: (_) => const AgentsScreen(),
                  ),
                ),
              ),
            _buildProfileOption(
              Icons.support_agent_rounded,
              'profile.contactSupport'.tr(),
              'profile.contactSupportSubtitle'.tr(),
              () => _contactSupport(context),
            ),
            _buildProfileOption(
              Icons.language_rounded,
              'profile.appLanguage'.tr(),
              context.locale.languageCode == 'ar'
                  ? 'common.arabic'.tr()
                  : 'common.english'.tr(),
              () => _showLanguageSheet(context),
            ),

            const SizedBox(height: 28),

            // ==========================================
            // المعلومات والسياسات (آخر قسم قبل تسجيل الخروج)
            // ==========================================
            Text(
              'profile.infoPolicies'.tr(),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            _buildProfileOption(
              Icons.info_outline,
              'staticInfo.aboutTitle'.tr(),
              '',
              () => _openInfoPage(
                'staticInfo.aboutTitle',
                'staticInfo.aboutContent',
              ),
            ),
            _buildProfileOption(
              Icons.privacy_tip_outlined,
              'staticInfo.privacyTitle'.tr(),
              '',
              () => _openInfoPage(
                'staticInfo.privacyTitle',
                'staticInfo.privacyContent',
              ),
            ),
            _buildProfileOption(
              Icons.gavel_outlined,
              'staticInfo.termsTitle'.tr(),
              '',
              () => _openInfoPage(
                'staticInfo.termsTitle',
                'staticInfo.termsContent',
              ),
            ),
            _buildProfileOption(
              Icons.currency_exchange_rounded,
              'staticInfo.refundTitle'.tr(),
              '',
              () => _openInfoPage(
                'staticInfo.refundTitle',
                'staticInfo.refundContent',
              ),
            ),

            if (!widget.isGuest) ...[
              const SizedBox(height: 16),

              // ==========================================
              // تسجيل الخروج
              // ==========================================
              _buildProfileOption(
                Icons.logout_rounded,
                'profile.logout'.tr(),
                '',
                widget.onLogout,
                isLogout: true,
              ),

              // ==========================================
              // حذف الحساب نهائياً
              // ==========================================
              _buildProfileOption(
                Icons.delete_forever_rounded,
                'profile.deleteAccount'.tr(),
                'profile.deleteAccountSubtitle'.tr(),
                _confirmDeleteAccount,
                isLogout: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // بطاقة الزائر: دعوة لتسجيل الدخول بدل بيانات الحساب
  // ==========================================
  Widget _buildGuestCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: neonYellow.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Icon(Icons.person_outline_rounded, color: neonYellow, size: 44),
          const SizedBox(height: 12),
          Text(
            'guest.profileTitle'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'guest.profileSubtitle'.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(color: textDim, fontSize: 13, height: 1.6),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: widget.onSignIn,
              style: ElevatedButton.styleFrom(
                backgroundColor: neonYellow,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'guest.signInButton'.tr(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // حذف الحساب (شرط أبل): تأكيد ← حذف عبر Cloud Function ← شاشة الدخول
  // ==========================================
  Future<void> _confirmDeleteAccount() async {
    final bool deleted = await runDeleteAccountFlow(
      context,
      deleteAccount: widget.deleteAccount,
    );
    if (deleted) widget.onAccountDeleted?.call();
  }

  // ==========================================
  // كارت صغير لعرض رصيد (مالي أو نقاط)
  // ==========================================
  Widget _buildBalanceTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: neonYellow.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: neonYellow, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textDim,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                // FittedBox يصغّر الرقم الطويل بدل قصّه أو حدوث Overflow
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // تصميم عناصر القائمة (Dark Neon Style)
  // ==========================================
  Widget _buildProfileOption(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap, {
    bool isLogout = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLogout
              ? Colors.redAccent.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.05),
          width: 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 8,
          ),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isLogout
                  ? Colors.redAccent.withValues(alpha: 0.1)
                  : bgDark,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: isLogout ? Colors.redAccent : neonYellow,
              size: 22,
            ),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                    color: isLogout ? Colors.redAccent : Colors.white,
                  ),
                ),
              ),
              if (subtitle.isNotEmpty)
                InfoTip(subtitle, title: title, size: 16),
            ],
          ),
          trailing: isLogout
              ? null
              : Icon(
                  context.locale.languageCode == 'ar'
                      ? Icons.arrow_back_ios_rounded
                      : Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: textDim,
                ),
          onTap: onTap,
        ),
      ),
    );
  }
}

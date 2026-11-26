import 'dart:async';
import 'invoices/invoice_screen.dart';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/api/api_client.dart';
import '../services/me_service.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/account_service.dart';
import '../core/access_policy.dart';
import '../core/guest_session.dart';
import '../core/home_layout.dart';
import '../core/loyalty_utils.dart';
import '../core/route_names.dart';
import '../core/push_notification_service.dart';
import '../models/product_model.dart';
import '../services/notification_repository.dart';
import '../widgets/dynamic_banner_slider.dart';
import '../widgets/guest_gate.dart';
import '../widgets/home_sections.dart';

// استدعاء جميع شاشات التطبيق
import 'login_screen.dart';
import 'complete_profile_screen.dart';
import 'education_screen.dart';
import 'products_screen.dart';
import 'agents_screen.dart';
import 'profile_screen.dart';
import 'offers_screen.dart';
import 'notifications_screen.dart';
import 'wallet_screen.dart';
import '../widgets/load_error_view.dart';
import '../core/contact_info.dart';
import 'customer/customer_home_screen.dart';
import 'my_wash/unified_scan.dart';
import 'my_wash/wash_customers_screen.dart';
import 'customer/wash_card_screen.dart';
import 'customer/offer_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  User? get user => FirebaseAuth.instance.currentUser;

  /// زائر بلا حساب (انظر GuestSession) — يتصفّح، والإجراءات المرتبطة بحساب
  /// تطلب الدخول عبر ensureSignedIn.
  bool get _isGuest => user == null;

  String userName = 'home.loadingUser'.tr();
  String userRole = 'customer';
  double walletBalance = 0.0;
  // يُحدَّث من Cloud Function فقط — التطبيق يقرأه لحساب اللقب
  int completedOrders = 0;
  int loyaltyPoints = 0;

  bool isLoading = true;

  // مستند المستخدم غير موجود (حُذف من لوحة التحكم مثلاً) أو تعذّرت قراءته —
  // بدونهما يبقى isLoading للأبد. تُعرض واجهة في مكانها بدل التنقّل التلقائي،
  // لأن حذف الحساب يحذف المستند قبل Auth، والتنقّل هنا كان سيتصادم مع نافذة
  // انتظار الحذف ومع انتقالها لشاشة الدخول.
  bool _profileMissing = false;
  bool _profileLoadFailed = false;
  int _currentIndex = 0;

  // الاستماع لمستند المستخدم مباشرة حتى تظهر النقاط/الرصيد/اللقب فور
  // تغيّرها (بعد تقييم طلب، شحن المحفظة، أو اكتمال طلب من Cloud Function)
  StreamSubscription<Map<String, dynamic>?>? _userDocSub;
  bool _userSessionInitialized = false;

  int _unreadNotificationsCount = 0;
  StreamSubscription<int>? _notificationsSub;

  String? _pendingProductId;

  // الكنترولر الخاص بسلايدر المنتجات 3D
  late PageController _pageController;

  final Stream<List<ApiDoc>> _popularProductsStream =
      watchDocs('/v1/products', 'items', take: 10, every: const Duration(minutes: 5));

  // ألوان التصميم
  final Color bgColor = const Color(0xFF0A0710);
  final Color neonColor = const Color(0xFFCFF700);
  final Color textGrey = const Color(0xFF9E9CA7);
  final Color purpleGlow = const Color(0xFF6C22A6);

  // ارتفاع الهيدر المخصص (الشعار + الأيقونات) بدون شريط الحالة. مصدر واحد
  // يستخدمه الـ AppBar وإزاحة المحتوى معاً حتى لا يختلفا أبداً.
  static const double _headerHeight = 76;

  // كارت "الرصيد المتاح" مخفي من الرئيسية حالياً. غيّرها إلى true لإعادته.
  static const bool _showWalletCard = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.7);
    _fetchUserData();
    PushNotificationService.pendingRoute.addListener(_handlePendingRoute);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handlePendingRoute());
  }

  @override
  void dispose() {
    _pageController.dispose();
    _notificationsSub?.cancel();
    _userDocSub?.cancel();
    PushNotificationService.pendingRoute.removeListener(_handlePendingRoute);
    super.dispose();
  }

  // ============================================================
  // LOGIC SECTION
  // ============================================================

  void _fetchUserData() {
    if (user == null) {
      if (mounted) {
        setState(() {
          userName = 'guest.name'.tr();
          userRole = GuestSession.role;
          isLoading = false;
        });
      }
      return;
    }
    _userDocSub?.cancel();
    _userDocSub = MeService.watch()
        .listen(
          (userDoc) {
            if (!mounted) return;
            if (userDoc == null) {
              setState(() {
                isLoading = false;
                _profileMissing = true;
              });
              return;
            }
            final data = userDoc;

            // B2B: جلسة محفوظة لحساب عميل قديم تمر من AuthWrapper مباشرة إلى
            // هنا دون شاشة الدخول — نفس فحص LoginScreen (انظر AccessPolicy).
            if (!AccessPolicy.canUseApp(data['role'] as String?)) {
              _blockAccount();
              return;
            }

            setState(() {
              _profileMissing = false;
              _profileLoadFailed = false;
              userName = data['name'] ?? 'home.defaultUserName'.tr();
              userRole = data['role'] ?? 'customer';
              walletBalance = (data['wallet_balance'] ?? 0).toDouble();
              completedOrders = readCount(data['completed_orders']);
              loyaltyPoints = readCount(data['loyalty_points']);
              isLoading = false;
            });

            // إعدادات الجلسة تُنفَّذ مرة واحدة فقط، لا مع كل تحديث للمستند
            if (!_userSessionInitialized) {
              _userSessionInitialized = true;
              PushNotificationService.subscribeToRoleTopics(userRole);
              _listenForUnreadNotifications();
              PushNotificationService.syncTokenForUser(user!.uid);
            }
          },
          onError: (Object e) {
            debugPrint('❌ [HomeScreen] User doc stream error: $e');
            if (!mounted) return;
            setState(() {
              isLoading = false;
              _profileLoadFailed = true;
            });
          },
        );
  }

  /// السحب للتحديث: قراءة من السيرفر مباشرة، والـ listener يعكس النتيجة.
  Future<void> _refreshUserData() async {
    if (user == null) return;
    try {
      // كل القوايم المفتوحة (منها بيانات الحساب) تتحدّث دلوقتي
      Api.notifyChanged('/v1/me');
    } catch (_) {}
  }

  // نفس مصدر شاشة الإشعارات: يحترم تاريخ انضمام المستخدم وحالة القراءة
  // الخاصة به، فيبقى العدد متطابقاً مع ما يراه داخل الشاشة.
  void _listenForUnreadNotifications() {
    _notificationsSub?.cancel();
    _notificationsSub =
        NotificationRepository(
          userId: user!.uid,
          userRole: userRole,
          joinedAt: user!.metadata.creationTime,
        ).watchUnreadCount().listen(
          (unread) {
            if (mounted) setState(() => _unreadNotificationsCount = unread);
          },
          onError: (Object e) => debugPrint('❌ Unread notifications error: $e'),
        );
  }

  void _handlePendingRoute() {
    final PendingNotificationRoute? pending =
        PushNotificationService.pendingRoute.value;
    if (pending == null || !mounted) return;
    PushNotificationService.pendingRoute.value = null;
    _navigateForRoute(pending);
  }

  void _navigateForRoute(PendingNotificationRoute destination) {
    switch (destination.route) {
      case PendingNotificationRoute.offers:
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/offers'),
            builder: (context) => OffersScreen(userRole: userRole),
          ),
        );
        break;
      case PendingNotificationRoute.product:
      case PendingNotificationRoute.products:
        _pendingProductId = destination.routeId;
        _goToTab(1);
        break;
      case PendingNotificationRoute.academy:
        _goToTab(2);
        break;
      case PendingNotificationRoute.myCard:
        _pushIf(destination.routeId, (id) => WashCardScreen(cardId: id));
        break;
      // شاشات المغسلة: الإشعار بيوصل لصاحب المغسلة بس، والقواعد بتمنع أي حد
      // تاني يقرا الكارت (الشاشة بتقول "مش متاح"). من غير شرط على الدور لأن
      // الدور ممكن لسه ما اتحمّلش لما التطبيق يتفتح من الإشعار.
      case PendingNotificationRoute.washSubscription:
        _pushIf(
          destination.routeId,
          (id) => WashSubscriptionScreen(cardId: id),
        );
        break;
      case PendingNotificationRoute.washCustomers:
        _push(const WashCustomersScreen());
        break;
      case PendingNotificationRoute.wallet:
        _push(const WalletScreen());
        break;
      case PendingNotificationRoute.invoice:
        _pushIf(destination.routeId, (id) => InvoiceScreen(invoiceId: id));
        break;
      case PendingNotificationRoute.washOffer:
        _pushIf(destination.routeId, (id) => OfferScreen(offerId: id));
        break;
      default:
        _goToTab(0);
    }
  }

  void _push(Widget screen) => Navigator.push(
    context,
    MaterialPageRoute(
      settings: RouteSettings(name: screenRouteName(screen)),
      builder: (_) => screen,
    ),
  );

  void _pushIf(String? id, Widget Function(String id) builder) {
    if (id == null || id.isEmpty) return;
    _push(builder(id));
  }

  bool get _canRedeemCoupons => userRole == 'car_wash' || userRole == 'admin';

  void _goToTab(int index) => setState(() => _currentIndex = index);

  Future<void> _showNotifications() async {
    if (!ensureSignedIn(
      context,
      messageKey: 'guest.notificationsLockedMessage',
    )) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/notifications'),
        builder: (context) => NotificationsScreen(
          userId: user!.uid,
          userRole: userRole,
          joinedAt: user!.metadata.creationTime,
        ),
      ),
    );
  }

  Future<void> _showWalletDetails() async {
    await Navigator.push(
      context,
      MaterialPageRoute(settings: const RouteSettings(name: '/wallet'), builder: (context) => const WalletScreen()),
    );
    // لا حاجة لإعادة الجلب: _userDocSub يلتقط تغيّر الرصيد تلقائياً
  }

  Future<void> _launchWhatsAppSupport() async {
    final Uri whatsappUri = LifelinesWhatsapp.support.uri(
      message: 'home.whatsappMessage'.tr(),
    );
    try {
      if (!await launchUrl(whatsappUri, mode: LaunchMode.externalApplication)) {
        _showSupportError('home.whatsappOpenFailed'.tr());
      }
    } catch (_) {
      _showSupportError('home.whatsappError'.tr());
    }
  }

  void _showSupportError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // مسح واحد للمغسلة: كارت غسيل العميل ← الكارت والخصم، وكوبون الخصم ←
  // إضافته للمحفظة (unified_scan.dart بيحدد حسب الكود).
  void _openScanner() => openUnifiedScan(context);

  Future<void> _logout() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1629),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'home.logoutTitle'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        content: Text(
          'home.logoutConfirm'.tr(),
          style: TextStyle(color: textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('home.cancel'.tr(), style: TextStyle(color: textGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: neonColor,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'home.logoutConfirmButton'.tr(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await AccountService.signOut();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(settings: const RouteSettings(name: '/login'), builder: (context) => const LoginScreen()),
        );
      }
    }
  }

  // ============================================================
  // MAIN BUILD - WITH WILL POPSCOPE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // المنيو العائم بيترجم بـ .tr() — السطر ده بيعيد رسمه أول ما اللغة تتغيّر
    context.locale;
    if (!isLoading && (_profileMissing || _profileLoadFailed)) {
      return _buildAccountProblemView();
    }

    if (isLoading) {
      return Scaffold(
        backgroundColor: bgColor,
        body: Center(child: CircularProgressIndicator(color: neonColor)),
      );
    }

    final String? productIdForThisBuild = _pendingProductId;
    _pendingProductId = null;

    final Widget profileTab = ProfileScreen(
      userName: userName,
      userRole: userRole,
      userPhone: user?.phoneNumber ?? '',
      completedOrders: completedOrders,
      walletBalance: walletBalance,
      loyaltyPoints: loyaltyPoints,
      isGuest: _isGuest,
      onSignIn: () => openLoginFromGuest(context),
      onLogout: _logout,
      onAccountDeleted: () => Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(settings: const RouteSettings(name: '/login'), builder: (context) => const LoginScreen()),
        (route) => false,
      ),
    );

    // عميل مغاسل (B2C) والزائر: واجهة اكتشاف المغاسل والباقات. الزائر
    // يتصفح عادي، ووقت الشراء يُطلب منه الدخول (ensureSignedIn).
    if (userRole == 'customer' || _isGuest) {
      return CustomerHomeScreen(userName: userName, profileTab: profileTab);
    }

    final List<Widget> pages = [
      _buildHomeWithAurora(),
      ProductsScreen(
        userName: userName,
        userPhone: user?.phoneNumber ?? '',
        userRole: userRole,
        initialProductId: productIdForThisBuild,
        isHomeTab: true,
      ),
      const EducationScreen(isHomeTab: true),
      const AgentsScreen(isHomeTab: true),
      profileTab,
    ];

    // إضافة تغليف WillPopScope للتحكم في رسالة الخروج
    return WillPopScope(
      onWillPop: () async {
        if (_currentIndex != 0) {
          // إذا لم يكن في الصفحة الرئيسية، اجعله يرجع للرئيسية أولاً
          setState(() {
            _currentIndex = 0;
          });
          return false;
        }

        // رسالة تأكيد الخروج من التطبيق
        final shouldPop = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1A1629),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
            ),
            title: const Text(
              'تأكيد الخروج',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            content: Text(
              'هل تود الخروج من التطبيق فعلاً؟',
              style: TextStyle(color: textGrey, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('إلغاء', style: TextStyle(color: textGrey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: neonColor,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(
                  'خروج',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
        return shouldPop ?? false;
      },
      child: Scaffold(
        backgroundColor: bgColor,
        extendBody: true,
        extendBodyBehindAppBar: true,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(_headerHeight),
          child: AppBar(
            // شفافية 90% بدل التغبيش المكلف (BackdropFilter) لمنع اللاج
            backgroundColor: bgColor.withValues(alpha: 0.90),
            elevation: 0,
            shape: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.05),
                width: 1,
              ),
            ),
            flexibleSpace: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: neonColor, width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: neonColor.withValues(alpha: 0.4),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/a.jpg',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'LIFE LIENS',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                                color: neonColor,
                              ),
                            ),
                            Text(
                              'CLUB',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                                color: textGrey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        if (userRole == 'admin') ...[
                          _buildHeaderIcon(
                            icon: Icons.admin_panel_settings_rounded,
                            // الإدارة كلها في لوحة التحكم على الويب
                            onTap: () => launchUrl(
                              Uri.parse('https://admin.lifelinesclub.com'),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Badge(
                          isLabelVisible: _unreadNotificationsCount > 0,
                          label: Text('$_unreadNotificationsCount'),
                          child: _buildHeaderIcon(
                            icon: Icons.notifications_none_rounded,
                            onTap: _showNotifications,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => _goToTab(4),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                userName.isNotEmpty
                                    ? userName.characters.first.toUpperCase()
                                    : 'L',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: IndexedStack(index: _currentIndex, children: pages),
        bottomNavigationBar: _buildFloatingNavBar(),
      ),
    );
  }

  // ============================================================
  // ACCOUNT PROBLEM (missing / unreadable user document)
  // ============================================================
  Widget _buildAccountProblemView() {
    final bool missing = _profileMissing;
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  missing ? Icons.person_off_rounded : Icons.cloud_off_rounded,
                  color: textGrey,
                  size: 64,
                ),
                const SizedBox(height: 20),
                Text(
                  missing
                      ? 'home.profileMissingTitle'.tr()
                      : 'home.profileLoadFailedTitle'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  missing
                      ? 'home.profileMissingMessage'.tr()
                      : 'common.loadErrorHint'.tr(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textGrey, fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: neonColor,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: missing
                        ? _goToCompleteProfile
                        : _retryLoadProfile,
                    child: Text(
                      missing
                          ? 'home.completeProfileButton'.tr()
                          : 'home.retryButton'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _signOutToLogin,
                  child: Text(
                    'profile.logout'.tr(),
                    style: TextStyle(color: textGrey),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // لا تسجيل خروج هنا: شاشة الدخول تعرض نافذة المنع والمستخدم ما زال مسجّلاً،
  // ليتمكن من اختيار حذف حسابه (يحتاج جلسة صالحة) أو تسجيل الخروج.
  Future<void> _blockAccount() async {
    await _userDocSub?.cancel();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/login'),
        builder: (context) => const LoginScreen(showBusinessOnlyNotice: true),
      ),
      (route) => false,
    );
  }

  void _goToCompleteProfile() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(settings: const RouteSettings(name: '/complete_profile'), builder: (context) => const CompleteProfileScreen()),
    );
  }

  void _retryLoadProfile() {
    setState(() {
      isLoading = true;
      _profileLoadFailed = false;
    });
    _fetchUserData();
  }

  Future<void> _signOutToLogin() async {
    await AccountService.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(settings: const RouteSettings(name: '/login'), builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  // ============================================================
  // FAST BACKGROUND AURORA EFFECT
  // ============================================================
  Widget _buildHomeWithAurora() {
    return Stack(
      children: [
        // استخدام RepaintBoundary مع BoxShadow يعطي أداءً أسرع 100 مرة أثناء التمرير
        RepaintBoundary(
          child: Stack(
            children: [
              Positioned(
                top: -50,
                left: -50,
                child: _buildGlowSphere(neonColor, 200),
              ),
              Positioned(
                top: 300,
                right: -100,
                child: _buildGlowSphere(purpleGlow, 250),
              ),
              Positioned(
                bottom: 100,
                left: -50,
                child: _buildGlowSphere(neonColor.withValues(alpha: 0.5), 150),
              ),
            ],
          ),
        ),

        // المحتوى الرئيسي
        _buildHomeBodyContent(),
      ],
    );
  }

  Widget _buildGlowSphere(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 20)],
      ),
    );
  }

  // ============================================================
  // CONTENT BODY
  // ============================================================
  Widget _buildHomeBodyContent() {
    final bool isCarWash = userRole == 'car_wash';

    // نهاية الهيدر الفعلية على الشاشة = شريط الحالة + ارتفاع الهيدر.
    // `context` هنا هو context الشاشة (فوق الـ Scaffold)، لذا padding.top فيه
    // = شريط الحالة فقط، ونضيف ارتفاع الهيدر صراحةً.
    final double headerBottom =
        MediaQuery.paddingOf(context).top + _headerHeight;

    return RefreshIndicator(
      color: bgColor,
      backgroundColor: neonColor,
      // مؤشر السحب للتحديث يظهر أسفل الهيدر لا خلفه
      edgeOffset: headerBottom,
      onRefresh: _refreshUserData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        // المحتوى يبدأ بعد الهيدر بالكامل، ويبقى extendBodyBehindAppBar
        // مفعّلاً فيمر المحتوى خلف الهيدر الشفاف أثناء التمرير.
        padding: EdgeInsets.fromLTRB(
          20,
          headerBottom + homeContentGapBelowHeader,
          20,
          100,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1) الهيدر: ترحيب + (الاسم، شارة العضوية، زر الماسح)
            FadeInUp(
              delay: 100,
              child: HomeGreetingHeader(
                userName: userName,
                completedOrders: completedOrders,
                showLoyaltyBadge: !_isGuest,
                accentColor: neonColor,
                mutedColor: textGrey,
                // استرداد كوبونات العملاء للمغاسل والأدمن فقط (مطابق لـ firestore.rules)
                onScanTap: _canRedeemCoupons ? _openScanner : null,
              ),
            ),
            // كارت الرصيد مخفي حالياً — الكود محفوظ في _buildPointsWalletCard.
            if (_showWalletCard) ...[
              const SizedBox(height: 24),
              FadeInUp(delay: 150, child: _buildPointsWalletCard(isCarWash)),
            ],
            const SizedBox(height: 24),
            // 2) البنرات الإعلانية / العروض
            FadeInUp(
              delay: 200,
              child: DynamicBannerSlider(userRole: userRole, placement: 'home'),
            ),
            const SizedBox(height: 28),
            // 3) التنقل السريع
            FadeInUp(delay: 300, child: _buildQuickNavRow()),
            const SizedBox(height: 32),
            // 4) المنتجات
            FadeInUp(
              delay: 400,
              child: _buildSectionHeader(
                title: 'home.sectionProductsTitle'.tr(),
                actionText: 'home.sectionProductsAction'.tr(),
                onAction: () => _goToTab(1),
              ),
            ),
            const SizedBox(height: 16),
            FadeInUp(delay: 400, child: _build3DPopularProducts()),
            const SizedBox(height: 32),
            // 5) فيديوهات الأكاديمية
            FadeInUp(
              delay: 500,
              child: _buildSectionHeader(
                title: 'home.sectionAcademyTitle'.tr(),
                actionText: 'home.sectionAcademyAction'.tr(),
                onAction: () => _goToTab(2),
              ),
            ),
            const SizedBox(height: 16),
            FadeInUp(
              delay: 500,
              child: HomeAcademyVideosStrip(
                onVideoTap: () => _goToTab(2),
                accentColor: neonColor,
                mutedColor: textGrey,
              ),
            ),
            const SizedBox(height: 32),
            // 6) الدعم الفني (واتساب)
            FadeInUp(
              delay: 600,
              child: HomeSupportCard(
                onContactTap: _launchWhatsAppSupport,
                accentColor: neonColor,
                mutedColor: textGrey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // 3D COVER FLOW SLIDER
  // ============================================================
  Widget _build3DPopularProducts() {
    return SizedBox(
      height: 280,
      child: StreamBuilder<List<ApiDoc>>(
        stream: _popularProductsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return LoadErrorView(error: snapshot.error, compact: true);
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: neonColor));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Text(
                'home.noProducts'.tr(),
                style: TextStyle(color: textGrey),
              ),
            );
          }

          final products = snapshot.data!;
          final String languageCode = context.locale.languageCode;

          return PageView.builder(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            itemCount: products.length,
            itemBuilder: (context, index) {
              return AnimatedBuilder(
                animation: _pageController,
                builder: (context, child) {
                  double value = 1.0;
                  if (_pageController.position.haveDimensions) {
                    value = _pageController.page! - index;
                    value = (1 - (value.abs() * 0.25)).clamp(0.0, 1.0);
                  } else {
                    value = index == 0 ? 1.0 : 0.75;
                  }

                  return Center(
                    child: SizedBox(
                      height: Curves.easeOut.transform(value) * 280,
                      width: Curves.easeOut.transform(value) * 240,
                      child: child,
                    ),
                  );
                },
                child: _buildProductCard(products[index], languageCode),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildProductCard(ApiDoc doc, String languageCode) {
    final product = ProductModel.fromFirestore(doc.id, doc.data()!);
    final String name = product.name(languageCode).isEmpty
        ? 'home.unknownProduct'.tr()
        : product.name(languageCode);
    final String image = product.imageUrl.isEmpty
        ? 'https://cdn-icons-png.flaticon.com/512/8157/8157448.png'
        : product.imageUrl;

    return GestureDetector(
      // التعديل السحري: استخدام Navigator.push لضمان فتح صفحة المنتج فوراً وبدون مشاكل
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/products'),
            builder: (context) => ProductsScreen(
              userName: userName,
              userPhone: user?.phoneNumber ?? '',
              userRole: userRole,
              initialProductId: product.id,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(color: Colors.white.withValues(alpha: 0.05)),
              // الصورة
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Image.network(image, fit: BoxFit.contain),
              ),
              // تدريج لوني أسفل الكارت
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 120,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [bgColor, Colors.transparent],
                    ),
                  ),
                ),
              ),
              // النصوص
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: neonColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        "استكشف",
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // WIDGETS
  // ============================================================

  Widget _buildPointsWalletCard(bool isCarWash) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        image: const DecorationImage(
          image: AssetImage('assets/images/wallet.jpeg'),
          fit: BoxFit.cover,
        ),
        boxShadow: [
          BoxShadow(
            color: neonColor.withValues(alpha: 0.2),
            blurRadius: 25,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'wallet.availableBalance'.tr(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_rounded,
                        color: neonColor,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        walletBalance.toStringAsFixed(2),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'SAR',
                        style: TextStyle(
                          color: neonColor,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  InkWell(
                    onTap: _showWalletDetails,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Text(
                        'home.viewWallet'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickNavRow() {
    return HomeQuickNavRow(
      accentColor: neonColor,
      mutedColor: textGrey,
      items: [
        HomeQuickNavItem(
          icon: Icons.inventory_2_rounded,
          label: 'home.quickProducts'.tr(),
          onTap: () => _goToTab(1),
        ),
        HomeQuickNavItem(
          icon: Icons.local_offer_rounded,
          label: 'home.quickOffers'.tr(),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              settings: const RouteSettings(name: '/offers'),
              builder: (context) => OffersScreen(userRole: userRole),
            ),
          ),
        ),
        HomeQuickNavItem(
          icon: Icons.school_rounded,
          label: 'home.quickAcademy'.tr(),
          onTap: () => _goToTab(2),
        ),
      ],
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionText,
    required VoidCallback onAction,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        if (actionText.isNotEmpty)
          GestureDetector(
            onTap: onAction,
            child: Row(
              children: [
                Text(
                  actionText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: neonColor,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  context.locale.languageCode == 'ar'
                      ? Icons.arrow_back_rounded
                      : Icons.arrow_forward_rounded,
                  size: 14,
                  color: neonColor,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHeaderIcon({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

  // المنيو العائمة
  Widget _buildFloatingNavBar() {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1629).withValues(alpha: 0.90),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          boxShadow: [
            BoxShadow(
              color: neonColor.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildNavItem(0, Icons.home_rounded, 'home.navHome'.tr()),
            _buildNavItem(
              1,
              userRole == 'car_wash'
                  ? Icons.inventory_2_rounded
                  : Icons.storefront_rounded,
              userRole == 'car_wash'
                  ? 'home.navProducts'.tr()
                  : 'home.navCarwash'.tr(),
            ),
            _buildNavItem(2, Icons.school_rounded, 'home.navAcademy'.tr()),
            _buildNavItem(
              3,
              Icons.store_mall_directory_rounded,
              'home.navAgents'.tr(),
            ),
            _buildNavItem(4, Icons.person_rounded, 'home.navProfile'.tr()),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    bool isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () => _goToTab(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 16 : 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected ? neonColor : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? Colors.black : textGrey, size: 24),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// أنيميشن الظهور المتتابع
class FadeInUp extends StatefulWidget {
  final Widget child;
  final int delay;
  const FadeInUp({super.key, required this.child, this.delay = 0});
  @override
  State<FadeInUp> createState() => _FadeInUpState();
}

class _FadeInUpState extends State<FadeInUp>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;
  late Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _opacity = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: SlideTransition(position: _offset, child: widget.child),
  );
}

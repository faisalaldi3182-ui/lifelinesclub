import 'dart:ui';

import '../core/api/api_client.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/banner_model.dart';
import '../screens/offers_screen.dart';
import '../screens/products_screen.dart';
import '../services/odoo_signup_service.dart';
import 'guest_gate.dart';
import 'lead_form_sheet.dart';
import 'load_error_view.dart';

/// سلايدر البانرات الترويجية — ويدجت عامة قابلة لإعادة الاستخدام في أي
/// شاشة، تقرأ إعلاناتها من مجموعة `banners` في Firestore وتُصفّيها حسب
/// [placement] — كل بانر يظهر في مكان واحد بالضبط يختاره الأدمن.
///
/// مكتفية بذاتها بالكامل: لا تعتمد على أي حالة داخلية لشاشة مضيفة (مثل
/// آلية تبديل التبويبات الخاصة بالصفحة الرئيسية) — الضغط على بانر من نوع
/// `product` يفتح شاشة المنتجات مباشرة عبر `Navigator.push` بدلاً من ذلك،
/// حتى يعمل الويدجت بنفس السلوك أياً كانت الشاشة التي يُستخدم بداخلها.
class DynamicBannerSlider extends StatefulWidget {
  const DynamicBannerSlider({
    super.key,
    required this.userRole,
    this.placement = BannerPlacement.home,
  });

  /// يُمرَّر لشاشة العروض عند فتحها من بانر تسويقي (marketing) أو بانر
  /// منتج بلا معرّف صالح.
  final String userRole;

  /// مكان عرض هذا السلايدر — يُطابَق مقابل حقل `placement` في كل بانر عبر
  /// [BannerModel.showsIn].
  final String placement;

  @override
  State<DynamicBannerSlider> createState() => _DynamicBannerSliderState();
}

class _DynamicBannerSliderState extends State<DynamicBannerSlider> {
  final PageController _bannerPageController = PageController();
  int _currentBannerIndex = 0;

  // نفس ألوان ثيم الـ Dark Neon المستخدم في باقي الشاشات — ثابتة هنا حتى
  // يبقى شكل السلايدر متطابقاً أياً كانت الشاشة المضيفة له.
  static const Color _neonColor = Color(0xFFCFF700);
  static const Color _bgColor = Color(0xFF0A0710);

  @override
  void dispose() {
    _bannerPageController.dispose();
    super.dispose();
  }

  void _handleBannerTap(BannerModel banner) =>
      handleBannerTap(context, banner, userRole: widget.userRole);

  void _copyBannerPromoCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.black),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'home.bannerPromoCopied'.tr(namedArgs: {'code': code}),
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: _neonColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  late final Stream<List<ApiDoc>> _bannersStream =
      watchDocs('/v1/banners', 'items', every: const Duration(minutes: 5));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ApiDoc>>(
      stream: _bannersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return LoadErrorView(error: snapshot.error, compact: true);
        }
        final docs = [
          for (final d in snapshot.data ?? const <ApiDoc>[])
            if (d.data()?['is_active'] == true) d,
        ];
        // لا نعرض أي شيء (بدل رسالة خطأ/تحميل) حال عدم توفر بانرات نشطة
        // لهذا المكان — القسم بأكمله اختياري بطبيعته.
        if (docs.isEmpty) return const SizedBox.shrink();

        final List<BannerModel> banners = docs
            .map(
              (doc) => BannerModel.fromFirestore(
                doc.id,
                doc.data()!,
              ),
            )
            .where((banner) => banner.showsIn(widget.placement))
            .toList();

        if (banners.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 230,
              child: PageView.builder(
                controller: _bannerPageController,
                itemCount: banners.length,
                onPageChanged: (index) =>
                    setState(() => _currentBannerIndex = index),
                itemBuilder: (context, index) =>
                    _buildOfferBannerCard(banners[index]),
              ),
            ),
            if (banners.length > 1) ...[
              const SizedBox(height: 14),
              Center(child: _buildBannerDotsIndicator(banners.length)),
            ],
          ],
        );
      },
    );
  }

  /// بانر صورة بس: التصميم كامل من غير أي كتابة فوقه.
  Widget _buildImageOnlyBanner(BannerModel banner) {
    return GestureDetector(
      onTap: () => _handleBannerTap(banner),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFF1A1A24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: banner.imageUrl.isEmpty
              ? const SizedBox.expand()
              : Image.network(
                  banner.imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
        ),
      ),
    );
  }

  Widget _buildOfferBannerCard(BannerModel banner) {
    if (banner.imageOnly) return _buildImageOnlyBanner(banner);
    final String languageCode = context.locale.languageCode;
    final String title = banner.title(languageCode);
    final String subtitle = banner.subtitle(languageCode);
    final String? discountText = banner.discountText(languageCode);
    final String? promoCode = banner.promoCode;

    return GestureDetector(
      onTap: () => _handleBannerTap(banner),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [
            // توهج نيون ناعم جداً حول الكارت لإحساس VIP
            BoxShadow(
              color: _neonColor.withValues(alpha: 0.14),
              blurRadius: 30,
              spreadRadius: 1,
            ),
            // ظل أسود يعطي إحساساً بالعمق (3D)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 22,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // خلفية أرجوانية احتياطية تظهر خلف الصورة أثناء تحميلها أو
              // حال فشل تحميلها.
              const ColoredBox(color: Color(0xFF381566)),
              if (banner.imageUrl.isNotEmpty)
                Image.network(
                  banner.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              // تدرج داكن من الأعلى (شفاف) إلى الأسفل (bgColor الغامق)
              // لضمان وضوح النصوص مهما كانت ألوان الصورة نفسها.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      _bgColor.withValues(alpha: 0.5),
                      _bgColor.withValues(alpha: 0.96),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
              // شارة "عرض مميز" أعلى الكارت
              PositionedDirectional(
                top: 16,
                end: 16,
                child: _buildBannerBadge(),
              ),
              // اللوحة الزجاجية (Glassmorphism) السفلية الحاملة للعنوان
              // والوصف وزر الإجراء — نفس أسلوب الـ BackdropFilter المستخدم
              // في كروت المنتجات الشائعة بشاشة الرئيسية.
              Align(
                alignment: Alignment.bottomCenter,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (discountText != null) ...[
                            Text(
                              discountText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              height: 1.2,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              // نص كبير للخصم فوق العنوان يعني مساحة أقل
                              // متاحة — نقلّص الوصف لسطر واحد في هذه الحالة
                              // لضمان عدم تجاوز الكارت لارتفاعه المخصص.
                              maxLines: discountText != null ? 1 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          if (promoCode != null) ...[
                            const SizedBox(height: 10),
                            _buildBannerPromoCodeChip(promoCode),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBannerBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _neonColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _neonColor.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🔥', style: TextStyle(fontSize: 11)),
          const SizedBox(width: 4),
          Text(
            'home.bannerBadge'.tr(),
            style: const TextStyle(
              color: _neonColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBannerPromoCodeChip(String code) {
    return GestureDetector(
      onTap: () => _copyBannerPromoCode(code),
      child: CustomPaint(
        foregroundPainter: _DashedRRectPainter(
          color: _neonColor.withValues(alpha: 0.8),
          radius: 10,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _neonColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_offer_rounded, color: _neonColor, size: 14),
              const SizedBox(width: 7),
              Text(
                code,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.copy_rounded, color: _neonColor, size: 13),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBannerDotsIndicator(int count) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (index) {
        final bool isActive = index == _currentBannerIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isActive ? 20 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? _neonColor : Colors.white24,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

/// يرسم إطاراً متقطعاً (Dashed Border) حول مستطيل بحواف دائرية — يُستخدم
/// حول شارة كود الخصم داخل بانرات الصفحة الرئيسية. لا توجد حزمة جاهزة
/// لهذا في مكتبات المشروع الحالية، والرسم يدوياً هنا أخف من إضافة اعتماد
/// خارجي لتأثير بصري بسيط.
class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, this.radius = 10});

  final Color color;
  final double radius;

  static const double _dashWidth = 5;
  static const double _gapWidth = 4;
  static const double _strokeWidth = 1.3;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect rRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final Path path = Path()..addRRect(rRect);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth;

    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double next = (distance + _dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + _gapWidth;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

const Color _bannerNeon = Color(0xFFCFF700);

/// روابط داخل التطبيق من البانرات (lifelines://...). الواجهة الجديدة بتسجّل
/// [handler]؛ لو رجّع true يبقى الرابط اتفتح جوه التطبيق.
abstract final class BannerLinks {
  static bool Function(BuildContext context, Uri uri)? handler;
}

void openBannerOffers(BuildContext context, String userRole) {
  Navigator.push(
    context,
    MaterialPageRoute(
      settings: const RouteSettings(name: '/offers'),
      builder: (context) => OffersScreen(userRole: userRole),
    ),
  );
}

/// الضغط على بانر — نفس السلوك في كل الشاشات.
void handleBannerTap(BuildContext context, BannerModel banner, {required String userRole}) {
  switch (banner.actionType) {
    case BannerActionType.product:
      final String? productId = banner.targetProductId;
      if (productId != null && productId.isNotEmpty) {
        Navigator.push(
          context,
          MaterialPageRoute(
            settings: const RouteSettings(name: '/products'),
            builder: (context) => ProductsScreen(initialProductId: productId),
          ),
        );
      } else {
        openBannerOffers(context, userRole);
      }
      break;
    case BannerActionType.external:
      openBannerLink(context, banner.externalLink);
      break;
    case BannerActionType.leadForm:
      if (!ensureSignedIn(context)) return;
      showLeadFormSheet(context, banner);
      break;
    case BannerActionType.odooSignup:
      runBannerOdooSignup(context, banner);
      break;
    case BannerActionType.marketing:
      openBannerOffers(context, userRole);
      break;
    case BannerActionType.none:
      break;
  }
}

Future<void> openBannerLink(BuildContext context, String? link) async {
  final Uri? uri = link == null ? null : Uri.tryParse(link);
  if (uri == null) return;
  // رابط داخل التطبيق (مركز / منتج) — الواجهة الجديدة بتسجّل المعالج
  if (uri.scheme == 'lifelines' && BannerLinks.handler?.call(context, uri) == true) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('home.bannerLinkError'.tr()),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }
}

/// بانر الشريك: موافقة العميل على مشاركة بياناته ← إنشاء حسابه في Odoo
/// عبر الـ Cloud Function ← فتح تطبيق/موقع الشريك.
Future<void> runBannerOdooSignup(BuildContext context, BannerModel banner) async {
  // الخطوات تُكتب بالترتيب: الضغطة أولاً ثم القرار، حتى لا تصل "ضغط"
  // بعد "وافق" فتُرجِع الحالة للخلف.
  final Future<void> clickRecorded = OdooSignupService.recordStep(
    bannerId: banner.id,
    status: 'clicked',
  );
  final bool? agreed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF16121F),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      title: Text(
        'odooSignup.consentTitle'.tr(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      content: Text(
        'odooSignup.consentBody'.tr(),
        style: const TextStyle(color: Color(0xFFB8B5C0), height: 1.6),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'odooSignup.cancel'.tr(),
            style: const TextStyle(color: Color(0xFF8E8E93)),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: _bannerNeon,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'odooSignup.agree'.tr(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
  await clickRecorded;
  if (agreed != true) {
    OdooSignupService.recordStep(bannerId: banner.id, status: 'declined');
    return;
  }
  if (!context.mounted) return;
  // ننتظرها حتى تُسجَّل الموافقة قبل أن تكتب الـ Function النتيجة
  await OdooSignupService.recordStep(
    bannerId: banner.id,
    status: 'consented',
  );
  if (!context.mounted) return;

  final NavigatorState rootNavigator = Navigator.of(
    context,
    rootNavigator: true,
  );
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF16121F),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: _bannerNeon),
              const SizedBox(height: 16),
              Text(
                'odooSignup.creating'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  OdooSignupResult? result;
  String errorKey = 'odooSignup.error';
  try {
    result = await OdooSignupService.createAccount(bannerId: banner.id);
  } on ApiException catch (e) {
    if (e.code == 'not-found' || e.code == 'failed-precondition' || e.code == 'unavailable') {
      errorKey = 'odooSignup.unavailable';
    }
    debugPrint('⚠️ createOdooAccount failed: ${e.code} ${e.message}');
  } catch (e) {
    debugPrint('⚠️ createOdooAccount failed: $e');
  }

  rootNavigator.pop(); // إغلاق مؤشر التحميل
  if (!context.mounted) return;

  if (result == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(errorKey.tr()),
        backgroundColor: Colors.redAccent,
      ),
    );
    return;
  }

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        (result.alreadyLinked
                ? 'odooSignup.alreadyLinked'
                : 'odooSignup.success')
            .tr(),
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ),
      backgroundColor: _bannerNeon,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.all(16),
    ),
  );
  if (context.mounted) await openBannerLink(context, result.redirectUrl);
}

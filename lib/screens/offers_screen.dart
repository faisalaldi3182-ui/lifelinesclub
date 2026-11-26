import 'dart:async';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import '../core/api/api_client.dart';

import '../core/guest_session.dart';
import '../models/offer_model.dart';
import '../widgets/guest_gate.dart';
import '../widgets/load_error_view.dart';

class OffersScreen extends StatefulWidget {
  final String userRole;

  const OffersScreen({super.key, this.userRole = 'customer'});

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  String _selectedCategory = 'all';
  final List<String> _categories = ['all', 'flash', 'coupons', 'bundles'];

  late final Stream<List<OfferModel>> _offersStream =
      watchDocs('/v1/promo-offers', 'items', every: const Duration(minutes: 5)).map(
        (docs) => docs
            .where((d) => ['all', widget.userRole].contains(d.data()?['target_audience']))
            .map(OfferModel.fromFirestore)
            .toList(),
      );

  String _categoryLabel(String key) {
    switch (key) {
      case 'flash':
        return 'offers.categoryFlash'.tr();
      case 'coupons':
        return 'offers.categoryCoupons'.tr();
      case 'bundles':
        return 'offers.categoryBundles'.tr();
      default:
        return 'offers.categoryAll'.tr();
    }
  }

  // ==========================================
  // ألوان الـ VIP
  // ==========================================
  final Color bgColor = const Color(0xFF0A0710);
  final Color neonColor = const Color(0xFFCFF700);
  final Color textGrey = const Color(0xFF9E9CA7);
  final Color cardColor = Colors.white.withValues(alpha: 0.03);

  void _copyToClipboard(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.black),
            const SizedBox(width: 10),
            Text(
              'offers.couponCopied'.tr(namedArgs: {'code': code}),
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        backgroundColor: neonColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = context.locale.languageCode == 'ar';

    return Scaffold(
      backgroundColor: bgColor,
      // ==========================================
      // AppBar
      // ==========================================
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: AppBar(
          backgroundColor: bgColor,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: neonColor),
          shape: Border(
            bottom: BorderSide(
              color: Colors.white.withValues(alpha: 0.05),
              width: 1,
            ),
          ),
          title: Text(
            'offers.title'.tr(),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 18,
              color: Colors.white,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // شريط الفلاتر (Tabs)
          _buildVIPCategoryTabs(),

          // جلب وعرض البيانات
          Expanded(
            child: StreamBuilder<List<OfferModel>>(
              stream: _offersStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return LoadErrorView(error: snapshot.error);
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: neonColor,
                      strokeWidth: 2.5,
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return _buildEmptyState();
                }

                final validOffers = snapshot.data!
                    .where((offer) => !offer.isExpired)
                    .toList();

                if (validOffers.isEmpty) return _buildEmptyState();

                final flashSales = validOffers
                    .where((offer) => offer.offerType == OfferType.flashSale)
                    .toList();
                final promoCodes = validOffers
                    .where((offer) => offer.offerType == OfferType.promoCode)
                    .toList();
                final bundles = validOffers
                    .where((offer) => offer.offerType == OfferType.bundle)
                    .toList();

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // عروض الفلاش
                      if (flashSales.isNotEmpty &&
                          (_selectedCategory == 'all' ||
                              _selectedCategory == 'flash')) ...[
                        Column(
                          children: flashSales
                              .map(
                                (offer) => _buildFlashSaleCard(offer, isArabic),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // باقات التوفير
                      if (bundles.isNotEmpty &&
                          (_selectedCategory == 'all' ||
                              _selectedCategory == 'bundles')) ...[
                        Text(
                          'offers.topDiscounts'.tr(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Column(
                          children: bundles
                              .map(
                                (offer) => _buildDiscountedProductCard(
                                  offer,
                                  isArabic,
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // كوبونات الخصم
                      if (promoCodes.isNotEmpty &&
                          (_selectedCategory == 'all' ||
                              _selectedCategory == 'coupons')) ...[
                        Text(
                          'offers.availableCoupons'.tr(),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Column(
                          children: promoCodes
                              .map(
                                (offer) => _buildPromoCodeCard(offer, isArabic),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 20), // مساحة سفلية بسيطة ومناسبة
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // شريط الفلاتر
  // ==========================================
  Widget _buildVIPCategoryTabs() {
    return Container(
      height: 60,
      margin: const EdgeInsets.only(top: 10),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = category == _selectedCategory;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? neonColor
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: isSelected
                      ? neonColor
                      : Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: Text(
                _categoryLabel(category),
                style: TextStyle(
                  color: isSelected ? Colors.black : textGrey,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLockedPrice() {
    return GestureDetector(
      onTap: () =>
          ensureSignedIn(context, messageKey: 'guest.pricesLockedMessage'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_outline_rounded, color: neonColor, size: 15),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'guest.pricesLockedLabel'.tr(),
              maxLines: 2,
              style: TextStyle(
                color: neonColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // الكارت الزجاجي لباقات التوفير
  // ==========================================
  Widget _buildDiscountedProductCard(OfferModel offer, bool isArabic) {
    final languageCode = isArabic ? 'ar' : 'en';
    final title = offer.title(languageCode);
    final desc = offer.desc(languageCode);
    final oldPrice = offer.oldPrice ?? '';
    final newPrice = offer.newPrice ?? '';
    final imageUrl = offer.imageUrl ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          if (imageUrl.isNotEmpty)
            Container(
              width: 100,
              height: 100,
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(imageUrl, fit: BoxFit.contain),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    desc,
                    style: TextStyle(
                      color: textGrey,
                      fontSize: 11,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // أسعار الجملة لأصحاب الحسابات فقط — الزائر يرى دعوة للدخول.
                      if (GuestSession.isGuest)
                        Flexible(child: _buildLockedPrice())
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (oldPrice.isNotEmpty)
                              Text(
                                'offers.priceSar'.tr(
                                  namedArgs: {'price': oldPrice},
                                ),
                                style: TextStyle(
                                  color: textGrey,
                                  fontSize: 11,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            Text(
                              'offers.priceSar'.tr(
                                namedArgs: {'price': newPrice},
                              ),
                              style: TextStyle(
                                color: neonColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: neonColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: neonColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Icon(
                          isArabic
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_forward_rounded,
                          color: neonColor,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // تصميم كوبون الخصم
  // ==========================================
  Widget _buildPromoCodeCard(OfferModel offer, bool isArabic) {
    final languageCode = isArabic ? 'ar' : 'en';
    final code = offer.promoCode ?? 'LFC-CODE';
    final desc = offer.desc(languageCode).isNotEmpty
        ? offer.desc(languageCode)
        : 'offers.defaultPromoDesc'.tr();
    final discountStr = offer.discountAmount ?? '10%';
    final validUntil =
        "${offer.endDate.year}-${offer.endDate.month.toString().padLeft(2, '0')}-${offer.endDate.day.toString().padLeft(2, '0')}";

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ClipPath(
        clipper: TicketClipper(),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF4B1A8A), Color(0xFF381566)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    SizedBox(
                      width: 80,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            discountStr,
                            style: TextStyle(
                              color: neonColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'offers.discountLabel'.tr(),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 60,
                      width: 1,
                      child: CustomPaint(
                        painter: DashedLinePainter(
                          color: Colors.white.withValues(alpha: 0.3),
                          isVertical: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            desc,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'offers.validUntil'.tr(
                              namedArgs: {'date': validUntil},
                            ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 1,
                width: double.infinity,
                child: CustomPaint(
                  painter: DashedLinePainter(
                    color: Colors.white.withValues(alpha: 0.3),
                    isVertical: false,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      code,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        letterSpacing: 1.5,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _copyToClipboard(code),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: neonColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'offers.copyCode'.tr(),
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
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
      ),
    );
  }

  // ==========================================
  // ربط العداد التنازلي بكارت الفلاش سيل
  // ==========================================
  Widget _buildFlashSaleCard(OfferModel offer, bool isArabic) {
    final languageCode = isArabic ? 'ar' : 'en';
    final title = offer.title(languageCode).isNotEmpty
        ? offer.title(languageCode)
        : 'offers.defaultFlashTitle'.tr();
    final desc = offer.desc(languageCode);

    return FlashSaleTimerWidget(
      title: title,
      desc: desc,
      endDate: offer.endDate,
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.local_offer_rounded, size: 60, color: textGrey),
          ),
          const SizedBox(height: 20),
          Text(
            'offers.emptyTitle'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'offers.emptySubtitle'.tr(),
            style: TextStyle(color: textGrey, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// كلاس قص الحواف للكوبون
// ==========================================
class TicketClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    const radius = 8.0;
    final cutoutY = size.height - 56.0;

    path.lineTo(0, cutoutY - radius);
    path.arcToPoint(
      Offset(0, cutoutY + radius),
      radius: const Radius.circular(radius),
      clockwise: true,
    );
    path.lineTo(0, size.height);
    path.lineTo(size.width, size.height);
    path.lineTo(size.width, cutoutY + radius);
    path.arcToPoint(
      Offset(size.width, cutoutY - radius),
      radius: const Radius.circular(radius),
      clockwise: true,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

// ==========================================
// كلاس رسم الخطوط المتقطعة
// ==========================================
class DashedLinePainter extends CustomPainter {
  final Color color;
  final bool isVertical;
  DashedLinePainter({required this.color, this.isVertical = false});
  @override
  void paint(Canvas canvas, Size size) {
    var paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    var max = isVertical ? size.height : size.width;
    var dashWidth = 4.0;
    var dashSpace = 4.0;
    double start = 0;
    while (start < max) {
      if (isVertical) {
        canvas.drawLine(Offset(0, start), Offset(0, start + dashWidth), paint);
      } else {
        canvas.drawLine(Offset(start, 0), Offset(start + dashWidth, 0), paint);
      }
      start += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

// ==========================================
// ويدجت عداد الفلاش سيل (الجديد VIP Dark / Neon Theme)
// ==========================================
class FlashSaleTimerWidget extends StatefulWidget {
  final String title;
  final String desc;
  final DateTime endDate;
  const FlashSaleTimerWidget({
    super.key,
    required this.title,
    required this.desc,
    required this.endDate,
  });
  @override
  State<FlashSaleTimerWidget> createState() => _FlashSaleTimerWidgetState();
}

class _FlashSaleTimerWidgetState extends State<FlashSaleTimerWidget> {
  Timer? _timer;
  Duration _timeLeft = Duration.zero;

  final Color neonColor = const Color(0xFFCFF700);

  @override
  void initState() {
    super.initState();
    _calculateTimeLeft();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _calculateTimeLeft();
    });
  }

  void _calculateTimeLeft() {
    final now = DateTime.now();
    if (widget.endDate.isAfter(now)) {
      if (mounted) setState(() => _timeLeft = widget.endDate.difference(now));
    } else {
      _timer?.cancel();
      if (mounted) setState(() => _timeLeft = Duration.zero);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final hours = twoDigits(_timeLeft.inHours);
    final minutes = twoDigits(_timeLeft.inMinutes.remainder(60));
    final seconds = twoDigits(_timeLeft.inSeconds.remainder(60));

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: neonColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: neonColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      color: neonColor,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'offers.flashSaleLabel'.tr(),
                      style: TextStyle(
                        color: neonColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'offers.endsIn'.tr(),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.desc,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _buildTimeBox(hours),
                  const Text(
                    ' : ',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildTimeBox(minutes),
                  const Text(
                    ' : ',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildTimeBox(seconds),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: neonColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  context.locale.languageCode == 'ar'
                      ? Icons.arrow_back_rounded
                      : Icons.arrow_forward_rounded,
                  color: Colors.black,
                  size: 18,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimeBox(String time) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        time,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 15,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

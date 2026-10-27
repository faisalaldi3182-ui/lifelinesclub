import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/coupon_utils.dart';
// استدعاء صفحة المنتجات عشان زرار الشراء يشتغل
import 'products_screen.dart';
import '../widgets/load_error_view.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({
    super.key,
    this.openScannerOnStart = false,
    this.initialCouponCode,
  });

  /// كوبون اتمسح من شاشة المسح الموحدة — بيفتح تأكيد إضافته على طول.
  final String? initialCouponCode;

  /// يُفتح من زر الماسح في الشاشة الرئيسية: الكاميرا مباشرة، ثم نافذة
  /// تأكيد استرداد الكوبون بالكود الممسوح.
  final bool openScannerOnStart;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final User? user = FirebaseAuth.instance.currentUser;
  final TextEditingController _couponController = TextEditingController();
  bool _isProcessing = false;

  // ملاحظة: يتم الوصول لهذين الحقلين فقط بعد التأكد من تسجيل الدخول في build()
  late final Stream<DocumentSnapshot> _userStream = FirebaseFirestore.instance
      .collection('users')
      .doc(user!.uid)
      .snapshots();
  late final Stream<QuerySnapshot> _transactionsStream = FirebaseFirestore
      .instance
      .collection('users')
      .doc(user!.uid)
      .collection('transactions')
      .orderBy('created_at', descending: true)
      .snapshots();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCouponCode;
    if (initial != null && initial.trim().isNotEmpty) {
      _couponController.text = initial.trim();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _showScanCustomerCouponDialog(),
      );
    } else if (widget.openScannerOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scanThenConfirm());
    }
  }

  Future<void> _scanThenConfirm() async {
    await _openBarcodeScanner();
    if (mounted && _couponController.text.isNotEmpty) {
      _showScanCustomerCouponDialog();
    }
  }

  // ==========================================
  // ألوان التصميم (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  // ==========================================
  // دالة مسح واسترداد كوبون العميل
  // ==========================================
  Future<void> _redeemCustomerCoupon() async {
    // تنظيف الكود من أي مسافات مخفية قد تنتج عن الكاميرا
    final String rawCode = _couponController.text;
    final String code = sanitizeCouponCode(rawCode);

    if (code.isEmpty || user == null) return;

    setState(() => _isProcessing = true);

    try {
      final couponDocRef = FirebaseFirestore.instance
          .collection('single_use_coupons')
          .doc(code);
      final userDocRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final couponSnapshot = await transaction.get(couponDocRef);

        if (!couponSnapshot.exists) {
          throw Exception('wallet.codeNotRegistered'.tr());
        }

        final couponData = couponSnapshot.data()!;
        final bool isUsed = couponData['is_used'] ?? true;

        if (isUsed) {
          throw Exception('wallet.couponAlreadyUsed'.tr());
        }

        final double discountAmount = (couponData['discount_amount'] ?? 5.0)
            .toDouble();

        final userSnapshot = await transaction.get(userDocRef);
        final currentBalance = (userSnapshot.data()?['wallet_balance'] ?? 0)
            .toDouble();

        // 1. حرق الكارت
        transaction.update(couponDocRef, {
          'is_used': true,
          'used_by_partner': user!.uid,
          'used_at': FieldValue.serverTimestamp(),
        });

        // 2. إضافة الرصيد. last_redeemed_coupon يخبر قواعد Firestore أي
        // كوبون تتحقق منه (عبر getAfter) قبل قبول زيادة الرصيد.
        transaction.set(userDocRef, {
          'wallet_balance': currentBalance + discountAmount,
          'last_redeemed_coupon': couponDocRef.id,
        }, SetOptions(merge: true));

        // 3. تسجيل العملية
        final newTxRef = userDocRef.collection('transactions').doc();
        transaction.set(newTxRef, {
          'title': 'wallet.redeemTxTitle'.tr(namedArgs: {'code': code}),
          'amount': '+$discountAmount SAR',
          'is_positive': true,
          'created_at': FieldValue.serverTimestamp(),
        });
      });

      _couponController.clear();
      if (mounted) Navigator.pop(context); // إغلاق نافذة الإدخال

      _showResultDialog(
        title: 'wallet.successTitle'.tr(),
        message: 'wallet.successMessage'.tr(),
        isSuccess: true,
      );
    } catch (e) {
      _showResultDialog(
        title: 'wallet.scanFailedTitle'.tr(),
        message: e.toString().replaceAll('Exception: ', ''),
        isSuccess: false,
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // ==========================================
  // رسالة منبثقة للنتائج (Dark Theme)
  // ==========================================
  void _showResultDialog({
    required String title,
    required String message,
    required bool isSuccess,
  }) {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: cardDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
          ),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSuccess
                      ? neonYellow.withValues(alpha: 0.1)
                      : Colors.red.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isSuccess
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  color: isSuccess ? neonYellow : Colors.redAccent,
                  size: 48,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: textDim, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isSuccess ? neonYellow : Colors.redAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'wallet.ok'.tr(),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openBarcodeScanner() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const QRScannerScreen()),
    );

    if (result != null && result is String) {
      setState(() {
        _couponController.text = result;
      });
    }
  }

  // ==========================================
  // نافذة إدخال الكوبون السفلية (Dark Theme)
  // ==========================================
  void _showScanCustomerCouponDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            left: 24,
            right: 24,
            top: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'wallet.addCustomerDiscount'.tr(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'wallet.scanCodeInstruction'.tr(),
                style: TextStyle(color: textDim, fontSize: 13),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _couponController,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'wallet.codeHint'.tr(),
                  hintStyle: TextStyle(color: textDim.withValues(alpha: 0.5)),
                  prefixIcon: Icon(
                    Icons.confirmation_number_outlined,
                    color: neonYellow,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      Icons.qr_code_scanner_rounded,
                      color: neonYellow,
                    ),
                    onPressed: _openBarcodeScanner,
                  ),
                  filled: true,
                  fillColor: bgDark,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : _redeemCustomerCoupon,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: neonYellow,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.black,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          'wallet.confirmAddBalance'.tr(),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return Scaffold(
        backgroundColor: bgDark,
        body: Center(
          child: Text(
            'wallet.pleaseLogin'.tr(),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'wallet.title'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        backgroundColor: bgDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _userStream,
        builder: (context, userSnapshot) {
          if (userSnapshot.hasError) {
            return LoadErrorView(error: userSnapshot.error);
          }
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: neonYellow));
          }

          final userData =
              userSnapshot.data?.data() as Map<String, dynamic>? ?? {};
          final double balance = (userData['wallet_balance'] ?? 0).toDouble();
          final String userName =
              userData['name'] ?? 'wallet.defaultPartnerName'.tr();
          // استرداد كوبونات العملاء للمغاسل والأدمن فقط (مطابق لـ firestore.rules)
          final String role = userData['role'] ?? 'customer';
          final bool canRedeemCoupons = role == 'car_wash' || role == 'admin';

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCleanBalanceCard(balance),

                const SizedBox(height: 24),

                Row(
                  children: [
                    if (canRedeemCoupons) ...[
                      Expanded(
                        child: _buildActionCard(
                          title: 'wallet.scanDiscountCode'.tr(),
                          icon: Icons.qr_code_scanner_rounded,
                          onTap: _showScanCustomerCouponDialog,
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                    Expanded(
                      child: _buildActionCard(
                        title: 'wallet.buyProducts'.tr(),
                        icon: Icons.shopping_bag_outlined,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ProductsScreen(
                                userName: userName,
                                userPhone: user?.phoneNumber ?? '',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                Text(
                  'wallet.transactionHistory'.tr(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTransactionsList(),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // تصميم الكارت المالي (Dark Theme)
  // ==========================================
  Widget _buildCleanBalanceCard(double balance) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -20,
            child: Opacity(
              opacity: 0.03,
              child: Icon(
                Icons.account_balance_wallet_rounded,
                size: 100,
                color: neonYellow,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'wallet.availableBalance'.tr(),
                    style: TextStyle(
                      color: textDim,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'SAR',
                      style: TextStyle(
                        color: neonYellow,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                balance.toStringAsFixed(2),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // تصميم أزرار الإجراءات (Dark Theme)
  // ==========================================
  Widget _buildActionCard({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          decoration: BoxDecoration(
            color: cardDark,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: neonYellow.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: neonYellow, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // تصميم سجل العمليات (Dark Theme)
  // ==========================================
  Widget _buildTransactionsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _transactionsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return LoadErrorView(error: snapshot.error, compact: true);
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox();
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Text(
                'wallet.noTransactions'.tr(),
                style: TextStyle(color: textDim, fontSize: 13),
              ),
            ),
          );
        }

        return Column(
          children: snapshot.data!.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final bool isPositive = data['is_positive'] ?? true;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.03)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isPositive
                          ? neonYellow.withValues(alpha: 0.1)
                          : Colors.redAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isPositive
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      color: isPositive ? neonYellow : Colors.redAccent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      data['title'] ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    data['amount'] ?? '',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: isPositive ? neonYellow : Colors.redAccent,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

// ==========================================
// شاشة مسح الباركود (مستقرة وتم إصلاح أخطاء القراءة)
// ==========================================
class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key, this.title});

  /// عنوان الشاشة — الافتراضي "امسح كود الخصم" (الكوبونات).
  final String? title;

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen>
    with WidgetsBindingObserver {
  late MobileScannerController cameraController;
  bool _isScanned = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal, // لتسريع الاستجابة
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.all], // لدعم كافة الأكواد
      autoZoom: true, // يساعد على قراءة الأكواد الصغيرة أو البعيدة
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cameraController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!cameraController.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      cameraController.stop();
    } else if (state == AppLifecycleState.resumed && !_isScanned) {
      cameraController.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          widget.title ?? 'wallet.scanDiscountCodeTitle'.tr(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            color: Colors.white,
            icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
            tooltip: 'wallet.flipCamera'.tr(),
            onPressed: () => cameraController.switchCamera(),
          ),
          IconButton(
            color: Colors.white,
            icon: const Icon(
              Icons.flashlight_on_rounded,
              color: Color(0xFFD8FA00),
            ),
            tooltip: 'wallet.flash'.tr(),
            onPressed: () => cameraController.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: cameraController,
            onDetect: (capture) {
              if (_isScanned) return;

              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                final String? code = barcode.rawValue;
                if (code != null && code.trim().isNotEmpty) {
                  _isScanned = true;

                  cameraController.stop();
                  Navigator.pop(context, code);
                  break;
                }
              }
            },
          ),

          Container(
            decoration: const ShapeDecoration(
              shape: QrScannerOverlayShape(
                borderColor: Color(0xFFD8FA00), // إطار الكاميرا باللون الفسفوري
                borderRadius: 24,
                borderLength: 40,
                borderWidth: 6,
                cutOutSize: 280,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QrScannerOverlayShape extends ShapeBorder {
  final Color borderColor;
  final double borderWidth;
  final Color overlayColor;
  final double borderRadius;
  final double borderLength;
  final double cutOutSize;

  const QrScannerOverlayShape({
    this.borderColor = Colors.blue,
    this.borderWidth = 3.0,
    this.overlayColor = const Color.fromRGBO(0, 0, 0, 0.6),
    this.borderRadius = 0,
    this.borderLength = 30,
    this.cutOutSize = 250,
  });

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(10.0);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(getOuterPath(rect), Offset.zero);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    Path getPath(double width, double height, double rs, double w, double h) {
      return Path()
        ..addRect(Rect.fromLTWH(0.0, 0.0, width, height))
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(w, h), width: rs, height: rs),
            Radius.circular(borderRadius),
          ),
        )
        ..fillType = PathFillType.evenOdd;
    }

    return getPath(
      rect.width,
      rect.height,
      cutOutSize,
      rect.width / 2,
      rect.height / 2,
    );
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final borderOffset = borderWidth / 2;
    final borderLengthSize = borderLength > cutOutSize / 2 + borderOffset
        ? borderOffset
        : borderLength;

    final backgroundPaint = Paint()
      ..color = overlayColor
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    final boxPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.dstOut;

    final cutOutRect = Rect.fromCenter(
      center: rect.center,
      width: cutOutSize,
      height: cutOutSize,
    );

    canvas.saveLayer(rect, backgroundPaint);
    canvas.drawRect(rect, backgroundPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(cutOutRect, Radius.circular(borderRadius)),
      boxPaint,
    );
    canvas.restore();

    final path = Path();
    path.moveTo(cutOutRect.left, cutOutRect.top + borderLengthSize);
    path.lineTo(cutOutRect.left, cutOutRect.top + borderRadius);
    path.arcToPoint(
      Offset(cutOutRect.left + borderRadius, cutOutRect.top),
      radius: Radius.circular(borderRadius),
    );
    path.lineTo(cutOutRect.left + borderLengthSize, cutOutRect.top);

    path.moveTo(cutOutRect.right - borderLengthSize, cutOutRect.top);
    path.lineTo(cutOutRect.right - borderRadius, cutOutRect.top);
    path.arcToPoint(
      Offset(cutOutRect.right, cutOutRect.top + borderRadius),
      radius: Radius.circular(borderRadius),
    );
    path.lineTo(cutOutRect.right, cutOutRect.top + borderLengthSize);

    path.moveTo(cutOutRect.right, cutOutRect.bottom - borderLengthSize);
    path.lineTo(cutOutRect.right, cutOutRect.bottom - borderRadius);
    path.arcToPoint(
      Offset(cutOutRect.right - borderRadius, cutOutRect.bottom),
      radius: Radius.circular(borderRadius),
    );
    path.lineTo(cutOutRect.right - borderLengthSize, cutOutRect.bottom);

    path.moveTo(cutOutRect.left + borderLengthSize, cutOutRect.bottom);
    path.lineTo(cutOutRect.left + borderRadius, cutOutRect.bottom);
    path.arcToPoint(
      Offset(cutOutRect.left, cutOutRect.bottom - borderRadius),
      radius: Radius.circular(borderRadius),
    );
    path.lineTo(cutOutRect.left, cutOutRect.bottom - borderLengthSize);

    canvas.drawPath(path, borderPaint);
  }

  @override
  ShapeBorder scale(double t) => this;
}

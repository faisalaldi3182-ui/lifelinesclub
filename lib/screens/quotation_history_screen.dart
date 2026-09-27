import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/loyalty_utils.dart';
import '../widgets/rate_order_sheet.dart';

class QuotationHistoryScreen extends StatelessWidget {
  final String userName;
  final String userPhone;

  const QuotationHistoryScreen({
    super.key,
    required this.userName,
    required this.userPhone,
  });

  // خريطة حالات الطلب (القيم مخزنة بالعربية في Firestore للحفاظ على التوافق،
  // ونقوم بترجمة النص المعروض فقط)
  String _translateStatus(String status) {
    switch (status) {
      case 'قيد المعالجة':
        return 'quotationHistory.statusProcessing'.tr();
      case 'مكتمل':
        return 'quotationHistory.statusCompleted'.tr();
      case 'تم التسليم':
        return 'quotationHistory.statusDelivered'.tr();
      case 'ملغي':
        return 'quotationHistory.statusCancelled'.tr();
      default:
        return status;
    }
  }

  // بعض الطلبات القديمة خُزِّنت فيها الكمية كـ"15.0" بدل "15" (خطأ برمجي
  // تم إصلاحه من المصدر) — هذا يُطبّع أي قيمة قديمة أو جديدة لعرضها كعدد
  // صحيح دائماً دون التأثير على القيمة المخزَّنة فعلياً في Firestore.
  String _formatQuantity(String raw) {
    final num? parsed = num.tryParse(raw);
    return parsed == null ? raw : parsed.toInt().toString();
  }

  Future<void> _reorderViaWhatsApp(
    BuildContext context,
    String orderId,
    String itemsSummary,
    String totalQuantity,
  ) async {
    final String message = 'quotationHistory.reorderMessage'.tr(
      namedArgs: {
        'orderId': orderId,
        'userName': userName,
        'userPhone': userPhone,
        'totalQuantity': totalQuantity,
        'itemsSummary': itemsSummary,
      },
    );

    const String whatsappNumber = "966545777418";
    final Uri whatsappUri = Uri.parse(
      "https://wa.me/$whatsappNumber?text=${Uri.encodeComponent(message)}",
    );

    try {
      if (!await launchUrl(whatsappUri, mode: LaunchMode.externalApplication)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('quotationHistory.whatsappOpenFailed'.tr())),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('quotationHistory.whatsappError'.tr())),
        );
      }
    }
  }

  Future<void> _openRateSheet(
    BuildContext context,
    String orderDocId,
    String orderShortId,
  ) async {
    final bool? rated = await showRateOrderSheet(
      context,
      orderDocId: orderDocId,
      orderShortId: orderShortId,
    );
    if (rated == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'rateOrder.success'.tr(
              namedArgs: {'points': '$reviewRewardPoints'},
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // ==========================================
    // ألوان التصميم الفخم (Dark Neon)
    // ==========================================
    final Color bgDark = const Color(0xFF101015);
    final Color cardDark = const Color(0xFF1A1A24);
    final Color neonYellow = const Color(0xFFD8FA00);
    final Color textDim = const Color(0xFF8E8E93);

    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'quotationHistory.title'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            color: Colors.white,
          ),
        ),
        backgroundColor: bgDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: user == null
          ? Center(
              child: Text(
                'quotationHistory.loginRequired'.tr(),
                style: TextStyle(fontWeight: FontWeight.bold, color: textDim),
              ),
            )
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('orders')
                  .where('user_id', isEqualTo: user.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'quotationHistory.loadError'.tr(),
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(color: neonYellow),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_rounded,
                          size: 70,
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'quotationHistory.emptyState'.tr(),
                          style: TextStyle(
                            color: textDim,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // جلب الطلبات وترتيبها برمجياً من الأحدث للأقدم
                final orders = snapshot.data!.docs.toList();
                orders.sort((a, b) {
                  final dataA = a.data() as Map<String, dynamic>;
                  final dataB = b.data() as Map<String, dynamic>;
                  final tA = dataA['created_at'] as Timestamp?;
                  final tB = dataB['created_at'] as Timestamp?;
                  if (tA == null && tB == null) return 0;
                  if (tA == null) return 1;
                  if (tB == null) return -1;
                  return tB.compareTo(tA);
                });

                return ListView.separated(
                  padding: const EdgeInsets.all(20),
                  physics: const BouncingScrollPhysics(),
                  itemCount: orders.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final orderDoc = orders[index];
                    final orderData = orderDoc.data() as Map<String, dynamic>;
                    final orderId = orderDoc.id.substring(0, 6).toUpperCase();

                    final totalQuantity = _formatQuantity(
                      orderData['total_amount']?.toString() ?? '0',
                    );
                    final status = orderData['status'] ?? 'قيد المعالجة';
                    final bool isCompleted = isOrderCompleted(status);
                    final bool isReviewed = orderData['is_reviewed'] == true;

                    String formattedDate = 'quotationHistory.recentDate'.tr();
                    if (orderData['created_at'] != null) {
                      try {
                        DateTime dt = (orderData['created_at'] as Timestamp)
                            .toDate();
                        formattedDate = '${dt.year}-${dt.month}-${dt.day}';
                      } catch (_) {}
                    }

                    String itemsText =
                        orderData['items_summary'] ??
                        'quotationHistory.itemsUnavailable'.tr();

                    // استخدام ألوان فاقعة (Accent) لتناسب الخلفية الداكنة
                    Color statusColor = Colors.orangeAccent;
                    if (status == 'مكتمل' || status == 'تم التسليم') {
                      statusColor = Colors.greenAccent;
                    } else if (status == 'ملغي') {
                      statusColor = Colors.redAccent;
                    }

                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardDark,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: bgDark,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.receipt_long_rounded,
                                      color: neonYellow,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '#$orderId',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        formattedDate,
                                        style: TextStyle(
                                          color: textDim,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: statusColor.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Text(
                                  _translateStatus(status),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Divider(
                              height: 1,
                              thickness: 1,
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'quotationHistory.itemsDetailsLabel'.tr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'quotationHistory.quantityLabel'.tr(
                                  namedArgs: {'qty': totalQuantity},
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: neonYellow,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: bgDark,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.02),
                              ),
                            ),
                            child: Text(
                              itemsText,
                              style: TextStyle(
                                color: textDim,
                                height: 1.6,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // ==========================================
                          // تقييم الخدمة (للطلبات المكتملة فقط)
                          // ==========================================
                          if (isCompleted && !isReviewed) ...[
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => _openRateSheet(
                                  context,
                                  orderDoc.id,
                                  orderId,
                                ),
                                icon: Icon(
                                  Icons.star_rounded,
                                  color: neonYellow,
                                  size: 20,
                                ),
                                label: Text(
                                  'rateOrder.rateButton'.tr(
                                    namedArgs: {
                                      'points': '$reviewRewardPoints',
                                    },
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: neonYellow,
                                  side: BorderSide(
                                    color: neonYellow.withValues(alpha: 0.6),
                                    width: 1.5,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ] else if (isCompleted && isReviewed) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: Colors.greenAccent,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'rateOrder.alreadyReviewedLabel'.tr(),
                                    style: const TextStyle(
                                      color: Colors.greenAccent,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _reorderViaWhatsApp(
                                context,
                                orderId,
                                itemsText,
                                totalQuantity,
                              ),
                              icon: const Icon(
                                Icons.refresh_rounded,
                                color: Colors.black,
                                size: 20,
                              ),
                              label: Text(
                                'quotationHistory.reorderButton'.tr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: neonYellow,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

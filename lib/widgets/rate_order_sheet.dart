import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import '../core/api/api_client.dart';

import '../core/loyalty_utils.dart';

/// يفتح نافذة تقييم الطلب، ويعيد `true` إذا تم حفظ التقييم ومنح النقاط.
Future<bool?> showRateOrderSheet(
  BuildContext context, {
  required String orderDocId,
  required String orderShortId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1A1A24),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        RateOrderSheet(orderDocId: orderDocId, orderShortId: orderShortId),
  );
}

/// خطأ متوقع في منطق التقييم يحمل مفتاح ترجمة لعرضه للمستخدم.
class _ReviewException implements Exception {
  final String messageKey;
  const _ReviewException(this.messageKey);
}

class RateOrderSheet extends StatefulWidget {
  final String orderDocId;
  final String orderShortId;

  const RateOrderSheet({
    super.key,
    required this.orderDocId,
    required this.orderShortId,
  });

  @override
  State<RateOrderSheet> createState() => _RateOrderSheetState();
}

class _RateOrderSheetState extends State<RateOrderSheet> {
  final Color bgDark = const Color(0xFF101015);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  final TextEditingController _commentController = TextEditingController();
  int _rating = 0;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  // ==========================================
  // حفظ التقييم ومنح النقاط على السيرفر في عملية واحدة: الطلب لازم يكون
  // مكتمل ومش متقيّم، فما ينفعش النقاط تتمنح مرتين حتى لو ضُغط الزر مرتين
  // أو فُتح التطبيق على جهازين في نفس الوقت.
  // ==========================================
  Future<void> _submitReview() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _rating == 0 || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    final String comment = _commentController.text.trim();

    try {
      try {
        await Api.post('/v1/shop/orders/${Uri.encodeComponent(widget.orderDocId)}/review', {
          'rating': _rating,
          'comment': comment,
        });
      } on ApiException catch (e) {
        throw _ReviewException(switch (e.code) {
          'not-found' => 'rateOrder.orderNotFound',
          'already-exists' => 'rateOrder.alreadyReviewed',
          'failed-precondition' => 'rateOrder.orderNotCompleted',
          _ => 'rateOrder.submitError',
        });
      }

      if (mounted) Navigator.pop(context, true);
    } on _ReviewException catch (e) {
      _showError(e.messageKey.tr());
    } catch (_) {
      _showError('rateOrder.submitError'.tr());
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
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
              'rateOrder.title'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'rateOrder.subtitle'.tr(
                namedArgs: {
                  'orderId': widget.orderShortId,
                  'points': '$reviewRewardPoints',
                },
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: textDim, fontSize: 13),
            ),
            const SizedBox(height: 20),

            // النجوم — تُعرض دائماً من اليسار لليمين حتى في العربية
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final int starValue = index + 1;
                  return IconButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => setState(() => _rating = starValue),
                    iconSize: 38,
                    icon: Icon(
                      starValue <= _rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: starValue <= _rating
                          ? neonYellow
                          : Colors.white.withValues(alpha: 0.3),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _commentController,
              enabled: !_isSubmitting,
              maxLines: 4,
              maxLength: 500,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'rateOrder.commentHint'.tr(),
                hintStyle: TextStyle(color: textDim, fontSize: 13),
                counterStyle: TextStyle(color: textDim),
                filled: true,
                fillColor: bgDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: neonYellow.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_rating == 0 || _isSubmitting)
                    ? null
                    : _submitReview,
                style: ElevatedButton.styleFrom(
                  backgroundColor: neonYellow,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: neonYellow.withValues(alpha: 0.3),
                  disabledForegroundColor: Colors.black54,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      )
                    : Text(
                        _rating == 0
                            ? 'rateOrder.selectRating'.tr()
                            : 'rateOrder.submit'.tr(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

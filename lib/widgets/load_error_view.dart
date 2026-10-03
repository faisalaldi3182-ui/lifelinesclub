import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// واجهة خطأ موحّدة لفشل تحميل البيانات (انقطاع الإنترنت، رفض صلاحية...)
/// بدل مؤشر تحميل لا ينتهي أو قائمة فارغة مضللة.
///
/// [compact] للأقسام الصغيرة داخل شاشة أكبر (بنر، شريط أفقي، قائمة فرعية).
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({super.key, this.error, this.compact = false});

  /// يُطبع في سجل التطوير فقط — لا يُعرض للمستخدم.
  final Object? error;
  final bool compact;

  static const Color _mutedColor = Color(0xFF8E8E93);

  @override
  Widget build(BuildContext context) {
    if (error != null) debugPrint('❌ [LoadErrorView] $error');

    final Widget content = compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, color: _mutedColor, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'common.loadError'.tr(),
                  style: const TextStyle(color: _mutedColor, fontSize: 13),
                ),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                color: _mutedColor.withValues(alpha: 0.7),
                size: 56,
              ),
              const SizedBox(height: 16),
              Text(
                'common.loadError'.tr(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'common.loadErrorHint'.tr(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: _mutedColor, fontSize: 12),
              ),
            ],
          );

    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 24),
        child: content,
      ),
    );
  }
}

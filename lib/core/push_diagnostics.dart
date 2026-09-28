import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push_notification_service.dart';

/// وضع التشخيص: يُفعَّل وقت البناء فقط، حتى لا يصل للمستخدمين بالخطأ:
///   flutter build ipa --dart-define=DIAGNOSTICS=true
/// عند تفعيله: تظهر نافذة التشخيص تلقائياً في الشاشة الرئيسية، وتظهر رسائل
/// تشخيص مصادقة الهاتف على الشاشة.
const bool kDiagnosticsEnabled = bool.fromEnvironment('DIAGNOSTICS');

const String apnsNullMessage =
    'APNs Token is NULL - Apple rejected push registration';

class DiagnosticLine {
  final String label;
  final String value;
  final bool isProblem;

  const DiagnosticLine(this.label, this.value, {this.isProblem = false});
}

class PushDiagnosticsReport {
  final List<DiagnosticLine> lines;
  final bool apnsTokenMissing;

  const PushDiagnosticsReport(this.lines, {required this.apnsTokenMissing});

  bool get hasProblem => lines.any((l) => l.isProblem);

  /// نص عادي قابل للنسخ والإرسال.
  String toPlainText() => lines
      .map((l) => '${l.isProblem ? '❌' : '✅'} ${l.label}: ${l.value}')
      .join('\n');
}

/// يجمع كل ما يلزم لمعرفة نقطة فشل الإشعارات على الجهاز الحقيقي. لا يرمي
/// أخطاء أبداً — أي فشل يظهر كسطر في التقرير.
Future<PushDiagnosticsReport> collectPushDiagnostics() async {
  final List<DiagnosticLine> lines = [];
  final FirebaseMessaging messaging = FirebaseMessaging.instance;

  lines.add(
    DiagnosticLine(
      'Platform',
      '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    ),
  );

  // أي تطبيق Firebase يعمل الجهاز باسمه فعلياً (كشف خطأ المعرفات السابق)
  try {
    final options = Firebase.app().options;
    lines.add(DiagnosticLine('Firebase appId', options.appId));
    if (Platform.isIOS) {
      final String bundle = options.iosBundleId ?? '(null)';
      lines.add(
        DiagnosticLine(
          'Firebase iosBundleId',
          bundle,
          isProblem: bundle != 'com.lifelinesclub.app',
        ),
      );
    }
  } catch (e) {
    lines.add(DiagnosticLine('Firebase app', 'ERROR: $e', isProblem: true));
  }

  // صلاحية الإشعارات
  try {
    final settings = await messaging.getNotificationSettings();
    final status = settings.authorizationStatus;
    lines.add(
      DiagnosticLine(
        'Notification permission',
        status.name,
        isProblem:
            status != AuthorizationStatus.authorized &&
            status != AuthorizationStatus.provisional,
      ),
    );
  } catch (e) {
    lines.add(
      DiagnosticLine('Notification permission', 'ERROR: $e', isProblem: true),
    );
  }

  // APNs token (iOS فقط)
  bool apnsTokenMissing = false;
  if (Platform.isIOS) {
    final String? apnsToken = await PushNotificationService.waitForApnsToken();
    apnsTokenMissing = apnsToken == null;
    lines.add(
      DiagnosticLine(
        'APNs token',
        apnsToken ?? apnsNullMessage,
        isProblem: apnsTokenMissing,
      ),
    );
  }

  // FCM token
  try {
    final String? fcmToken = await messaging.getToken();
    lines.add(
      DiagnosticLine(
        'FCM token',
        fcmToken ?? '(null)',
        isProblem: fcmToken == null,
      ),
    );
  } catch (e) {
    lines.add(DiagnosticLine('FCM token', 'ERROR: $e', isProblem: true));
  }

  final String topics = PushNotificationService.lastTopicSubscriptionResult;
  lines.add(
    DiagnosticLine(
      'Topic subscription',
      topics,
      isProblem: !topics.startsWith('OK'),
    ),
  );

  return PushDiagnosticsReport(lines, apnsTokenMissing: apnsTokenMissing);
}

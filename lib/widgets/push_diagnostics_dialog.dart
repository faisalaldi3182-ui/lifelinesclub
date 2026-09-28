import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/push_diagnostics.dart';

/// نافذة تعرض تقرير تشخيص الإشعارات (APNs / FCM) على شاشة الجهاز، مع زر
/// لنسخ التقرير كاملاً لإرساله للمطور. النصوص إنجليزية عمداً لأنها تقنية.
Future<void> showPushDiagnosticsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _PushDiagnosticsDialog(),
  );
}

class _PushDiagnosticsDialog extends StatefulWidget {
  const _PushDiagnosticsDialog();

  @override
  State<_PushDiagnosticsDialog> createState() => _PushDiagnosticsDialogState();
}

class _PushDiagnosticsDialogState extends State<_PushDiagnosticsDialog> {
  late final Future<PushDiagnosticsReport> _report = collectPushDiagnostics();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A24),
      title: const Text(
        'Push Diagnostics',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      content: FutureBuilder<PushDiagnosticsReport>(
        future: _report,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const SizedBox(
              height: 80,
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFFD8FA00)),
              ),
            );
          }
          final report = snapshot.data!;
          return SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (report.apnsTokenMissing)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        apnsNullMessage,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  for (final line in report.lines) _buildLine(line),
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        FutureBuilder<PushDiagnosticsReport>(
          future: _report,
          builder: (context, snapshot) => TextButton(
            onPressed: snapshot.hasData
                ? () async {
                    await Clipboard.setData(
                      ClipboardData(text: snapshot.data!.toPlainText()),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Report copied')),
                      );
                    }
                  }
                : null,
            child: const Text('Copy report'),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildLine(DiagnosticLine line) {
    final Color color = line.isProblem ? Colors.redAccent : Colors.greenAccent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${line.isProblem ? '❌' : '✅'} ${line.label}',
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          // التوكنات طويلة: قابلة للتحديد والنسخ يدوياً أيضاً
          SelectableText(
            line.value,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

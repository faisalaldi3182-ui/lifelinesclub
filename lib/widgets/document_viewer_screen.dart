import 'dart:io';

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../core/api/api_client.dart';

/// عارض مستندات داخل التطبيق (PDF أو صورة) يُستخدم من أكثر من شاشة
/// (بيانات المغسلة للشريك، ولوحة اعتماد الأدمن).
class DocumentViewerScreen extends StatelessWidget {
  final String title;
  final File? localFile;
  final String? remoteUrl;

  const DocumentViewerScreen({
    super.key,
    required this.title,
    this.localFile,
    this.remoteUrl,
  });

  static bool isPdf({File? localFile, String? remoteUrl}) {
    final String? pathOrUrl = localFile?.path ?? remoteUrl;
    if (pathOrUrl == null) return false;
    return pathOrUrl.toLowerCase().contains('.pdf') ||
        (remoteUrl != null && remoteUrl.contains('%2Fpdf'));
  }

  /// يفتح العارض في شاشة جديدة، أو لا يفعل شيئاً إن لم يوجد ملف محلي أو رابط.
  /// المستندات الخاصة (business_docs) بتتفتح برابط موقّع مؤقت.
  static Future<void> open(
    BuildContext context, {
    required String title,
    File? localFile,
    String? remoteUrl,
  }) async {
    if (localFile == null && remoteUrl == null) return;
    if (remoteUrl != null && remoteUrl.startsWith('https://files.lifelinesclub.com/business_docs/')) {
      try {
        final json = await Api.post('/v1/files/sign', {'key': remoteUrl});
        remoteUrl = '${json['url'] ?? remoteUrl}';
      } catch (_) {
        // يفضل الرابط زي ما هو — العارض هيظهر رسالة الخطأ
      }
      if (!context.mounted) return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/document_viewer'),
        builder: (_) => DocumentViewerScreen(
          title: title,
          localFile: localFile,
          remoteUrl: remoteUrl,
        ),
      ),
    );
  }

  static const Color _bgDark = Color(0xFF101015);
  static const Color _cardDark = Color(0xFF1A1A24);
  static const Color _neonYellow = Color(0xFFD8FA00);

  @override
  Widget build(BuildContext context) {
    final bool pdf = isPdf(localFile: localFile, remoteUrl: remoteUrl);

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        backgroundColor: _cardDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: pdf
          ? (localFile != null
                ? SfPdfViewer.file(localFile!)
                : SfPdfViewer.network(remoteUrl!))
          : Center(
              child: InteractiveViewer(
                child: localFile != null
                    ? Image.file(localFile!)
                    : Image.network(
                        remoteUrl!,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              color: _neonYellow,
                            ),
                          );
                        },
                      ),
              ),
            ),
    );
  }
}

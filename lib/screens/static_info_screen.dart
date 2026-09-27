import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/info_links.dart';

/// شاشة عامة لعرض صفحات المعلومات النصية (حول التطبيق، السياسات...).
///
/// [title] نص العنوان المعروض في الـ AppBar (مترجم مسبقاً).
/// [contentKey] مفتاح الترجمة الخاص بنص المحتوى. أي بريد إلكتروني أو رقم
/// واتساب داخل النص يصبح رابطاً قابلاً للنقر تلقائياً.
class StaticInfoScreen extends StatefulWidget {
  final String title;
  final String contentKey;

  const StaticInfoScreen({
    super.key,
    required this.title,
    required this.contentKey,
  });

  @override
  State<StaticInfoScreen> createState() => _StaticInfoScreenState();
}

class _StaticInfoScreenState extends State<StaticInfoScreen> {
  // ألوان التصميم (Dark Neon) — مطابقة لشاشة الحساب
  static const Color _bgDark = Color(0xFF101015);
  static const Color _cardDark = Color(0xFF1A1A24);
  static const Color _neonYellow = Color(0xFFD8FA00);

  // الـ Recognizers يجب التخلص منها يدوياً لتجنب تسرب الذاكرة
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  Future<void> _openLink(Uri uri) async {
    bool opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}

    if (!opened && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('staticInfo.linkOpenFailed'.tr())));
    }
  }

  List<TextSpan> _buildSpans(String content) {
    // يُعاد بناء النص عند تغيّر اللغة، فنتخلص من الـ Recognizers القديمة أولاً
    _disposeRecognizers();

    return parseInfoSegments(content).map((segment) {
      if (!segment.isLink) return TextSpan(text: segment.text);

      final recognizer = TapGestureRecognizer()
        ..onTap = () => _openLink(segment.uri!);
      _recognizers.add(recognizer);

      return TextSpan(
        text: segment.text,
        recognizer: recognizer,
        style: const TextStyle(
          color: _neonYellow,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: _neonYellow,
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            color: Colors.white,
          ),
        ),
        backgroundColor: _bgDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _cardDark,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _neonYellow.withValues(alpha: 0.15)),
          ),
          child: Text.rich(
            TextSpan(children: _buildSpans(widget.contentKey.tr())),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 15,
              height: 1.8,
            ),
          ),
        ),
      ),
    );
  }
}

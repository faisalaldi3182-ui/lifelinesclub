import 'package:flutter/material.dart';

/// أيقونة ⓘ صغيرة: الشرح مش بيظهر على الشاشة، بيظهر لما المستخدم يضغط
/// عليها (لوحة سفلية قصيرة) — زي يوتيوب. استخدمها جنب عنوان أو اختيار
/// محتاج توضيح بدل فقرة شرح ثابتة.
class InfoTip extends StatelessWidget {
  const InfoTip(
    this.message, {
    super.key,
    this.title,
    this.size = 18,
    this.color,
  });

  final String message;

  /// عنوان اللوحة (اختياري) — عادة نفس العنوان اللي الأيقونة جنبه.
  final String? title;
  final double size;
  final Color? color;

  static Future<void> show(
    BuildContext context,
    String message, {
    String? title,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1A24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Color(0xFFD8FA00),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title ?? '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: const TextStyle(
                  color: Color(0xFFBDBDC4),
                  fontSize: 13.5,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title ?? message,
      child: InkResponse(
        radius: size + 4,
        onTap: () => show(context, message, title: title),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            Icons.info_outline_rounded,
            size: size,
            color: color ?? const Color(0xFF8E8E93),
          ),
        ),
      ),
    );
  }
}

/// عنوان + ⓘ في سطر واحد.
class TitleWithInfo extends StatelessWidget {
  const TitleWithInfo({
    super.key,
    required this.title,
    required this.info,
    this.style,
  });

  final String title;
  final String info;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(child: Text(title, style: style)),
        InfoTip(info, title: title),
      ],
    );
  }
}

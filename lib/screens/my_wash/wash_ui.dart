import 'package:flutter/material.dart';

/// ألوان وعناصر مشتركة لشاشات "مغسلتي" — نفس ثيم الـ Dark Neon في التطبيق.
abstract final class WashUi {
  static const Color bg = Color(0xFF101015);
  static const Color card = Color(0xFF1A1A24);
  static const Color field = Color(0xFF24242F);
  static const Color neon = Color(0xFFD8FA00);
  static const Color dim = Color(0xFF8E8E93);
  static const Color success = Color(0xFF34C759);
  static const Color warning = Color(0xFFFF9F0A);
  static const Color danger = Colors.redAccent;

  static InputDecoration input(
    String label, {
    String? hint,
    IconData? icon,
    String? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffix,
      labelStyle: const TextStyle(color: dim),
      hintStyle: TextStyle(color: dim.withValues(alpha: 0.6)),
      suffixStyle: const TextStyle(color: dim),
      prefixIcon: icon == null ? null : Icon(icon, color: dim, size: 20),
      filled: true,
      fillColor: field,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: neon),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: danger),
      ),
    );
  }

  static AppBar appBar(String title, {List<Widget>? actions}) => AppBar(
    backgroundColor: bg,
    foregroundColor: Colors.white,
    elevation: 0,
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
    ),
    actions: actions,
  );

  static ButtonStyle primaryButton() => ElevatedButton.styleFrom(
    backgroundColor: neon,
    foregroundColor: Colors.black,
    disabledBackgroundColor: neon.withValues(alpha: 0.4),
    minimumSize: const Size.fromHeight(52),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: const TextStyle(
      fontFamily: 'IBMPlexSansArabic',
      fontWeight: FontWeight.bold,
      fontSize: 16,
    ),
  );

  static void snack(
    BuildContext context,
    String message, {
    bool error = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            color: error ? Colors.white : Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: error ? danger : neon,
      ),
    );
  }
}

class WashSectionTitle extends StatelessWidget {
  const WashSectionTitle(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// زرار حفظ مثبّت أسفل الشاشة مع مؤشر تحميل.
class WashSaveBar extends StatelessWidget {
  const WashSaveBar({
    super.key,
    required this.label,
    required this.saving,
    required this.onPressed,
  });

  final String label;
  final bool saving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: ElevatedButton(
          onPressed: saving ? null : onPressed,
          style: WashUi.primaryButton(),
          child: saving
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.black,
                  ),
                )
              : Text(label),
        ),
      ),
    );
  }
}

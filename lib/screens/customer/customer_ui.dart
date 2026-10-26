import 'package:flutter/material.dart';

import '../my_wash/wash_ui.dart';

/// مقاسات الخطوط في شاشات العميل — درجات قليلة ثابتة بدل أرقام متفرقة،
/// وأوزان هادية (مفيش w900) عشان الشكل يبقى متناسق.
abstract final class CText {
  /// عنوان الشاشة ("باقاتي"، اسم المغسلة...).
  static const page = TextStyle(
    color: Colors.white,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );

  /// عنوان قسم ("مغاسل قريبة منك").
  static const section = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  /// عنوان كارت (اسم باقة / مغسلة).
  static const title = TextStyle(
    color: Colors.white,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  /// نص عادي (وصف، تفاصيل).
  static const body = TextStyle(color: CUi.textSoft, fontSize: 13, height: 1.6);

  /// معلومة ثانوية تحت العنوان.
  static const caption = TextStyle(
    color: WashUi.dim,
    fontSize: 12,
    height: 1.4,
  );

  /// شارات وتاجات صغيرة.
  static const micro = TextStyle(
    color: WashUi.dim,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  /// السعر في الكروت.
  static const price = TextStyle(
    color: WashUi.neon,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  /// رابط / زرار نصي.
  static const link = TextStyle(
    color: WashUi.neon,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );
}

/// مسافات وحواف وألوان مساعدة لشاشات العميل.
abstract final class CUi {
  static const double gutter = 16;
  static const double radius = 14;
  static const double radiusSm = 10;

  /// خط فاصل / إطار خفيف.
  static const Color line = Color(0x14FFFFFF);
  static const Color textSoft = Color(0xFFBDBDC4);

  static BoxDecoration card({Color? border}) => BoxDecoration(
    color: WashUi.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border ?? line),
  );

  static RoundedRectangleBorder shape({Color? border, double? r}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(r ?? radius),
        side: BorderSide(color: border ?? line),
      );

  static ButtonStyle primary({double height = 48}) => ElevatedButton.styleFrom(
    backgroundColor: WashUi.neon,
    foregroundColor: Colors.black,
    disabledBackgroundColor: WashUi.neon.withValues(alpha: 0.4),
    elevation: 0,
    minimumSize: Size.fromHeight(height),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(
      fontFamily: 'IBMPlexSansArabic',
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );

  static ButtonStyle outline({double height = 44}) => OutlinedButton.styleFrom(
    foregroundColor: Colors.white,
    minimumSize: Size.fromHeight(height),
    side: const BorderSide(color: Color(0x29FFFFFF)),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: const TextStyle(
      fontFamily: 'IBMPlexSansArabic',
      fontSize: 13,
      fontWeight: FontWeight.w500,
    ),
  );

  static AppBar appBar(BuildContext context, String title) => AppBar(
    backgroundColor: WashUi.bg,
    foregroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: true,
    titleTextStyle: const TextStyle(
      color: Colors.white,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      fontFamily: 'IBMPlexSansArabic',
    ),
    title: Text(title),
  );

  static InputDecoration search(String hint, {Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: WashUi.dim, fontSize: 13),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: WashUi.dim,
          size: 20,
        ),
        suffixIcon: suffix,
        isDense: true,
        filled: true,
        fillColor: WashUi.card,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: WashUi.neon),
        ),
      );
}

/// زرار رجوع/مشاركة دائري صغير فوق الصور.
class CRoundButton extends StatelessWidget {
  const CRoundButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          iconSize: 20,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, color: Colors.white),
        ),
      ),
    );
  }
}

/// سهم الرجوع حسب اتجاه اللغة.
IconData backIcon(BuildContext context) =>
    Directionality.of(context) == TextDirection.rtl
    ? Icons.arrow_forward_rounded
    : Icons.arrow_back_rounded;

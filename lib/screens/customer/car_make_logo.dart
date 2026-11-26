import 'package:flutter/material.dart';

import '../my_wash/wash_ui.dart';

/// لوجو الشركة المصنّعة (assets/car_logos/KEY.png) على خلفية بيضا — اللوجوهات
/// ألوانها غامقة فبتبان على الأبيض. ماركة من غير لوجو ("أخرى" أو مش موجودة)
/// بيظهر مكانها أول حرف من اسمها.
class CarMakeLogo extends StatelessWidget {
  const CarMakeLogo({
    super.key,
    required this.makeKey,
    required this.name,
    this.size = 46,
  });

  final String makeKey;

  /// اسم الماركة (لأول حرف لو مفيش لوجو).
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = _Letter(name: name, size: size);
    if (makeKey.isEmpty) return fallback;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Image.asset(
        'assets/car_logos/$makeKey.png',
        fit: BoxFit.contain,
        // اللوجو 160px — نفكّه بحجم العرض بس
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        errorBuilder: (_, _, _) => _Letter(name: name, size: size * 0.72),
      ),
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter({required this.name, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: WashUi.field,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: WashUi.neon,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

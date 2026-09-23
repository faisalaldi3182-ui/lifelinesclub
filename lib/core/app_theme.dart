import 'package:flutter/material.dart';

class AppTheme {
  // تدرجات الأبيض والأسود
  static const Color primaryColor =
      Colors.black; // الأسود الأساسي للشرائط والأزرار
  static const Color secondaryColor = Color(0xFF424242); // رمادي غامق
  static const Color backgroundColor = Colors.white; // خلفية بيضاء
  static const Color textPrimaryColor = Colors.black; // نص أسود
  static const Color textSecondaryColor = Color(
    0xFF757575,
  ); // نص رمادي للتفاصيل

  static ThemeData get lightTheme {
    return ThemeData(
      primaryColor: primaryColor,
      scaffoldBackgroundColor: backgroundColor,

      // لو مش ضايف خطوط خارجية لسه، ممكن نشيل fontFamily مؤقتاً عشان مايعملش خطأ
      // fontFamily: 'Cairo',
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: textPrimaryColor,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: textPrimaryColor),
        bodyMedium: TextStyle(fontSize: 14, color: textSecondaryColor),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor, // الزرار هيبقى أسود
          foregroundColor: Colors.white, // الكلام جواه أبيض
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: secondaryColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: primaryColor,
            width: 2,
          ), // التحديد بالأسود
        ),
        labelStyle: const TextStyle(color: textSecondaryColor),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// شكل النسخة الجديدة (متجر) بوضعين: نهاري (أبيض ونعناعي فاتح) وليلي
/// (أخضر غامق)، والأخضر الغامق هو اللون الأساسي في الاتنين.
///
/// الألوان getters بتقرا الوضع الحالي ([isDark])، فكل الشاشات بتتبدّل لوحدها
/// لما الوضع يتغيّر (الشاشة الرئيسية بتسمع [mode] وبتعيد البناء).
abstract final class V2 {
  // ---------------------------------------------------------------------
  // الوضع
  // ---------------------------------------------------------------------

  /// اختيار المستخدم: النهاري / الليلي / حسب الجهاز (الافتراضي).
  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.system);

  static bool _dark = false;

  /// الوضع الفعلي المستخدم دلوقتي.
  static bool get isDark => _dark;

  static const _prefKey = 'app_v2_theme';

  static Future<void> loadMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      mode.value = switch (prefs.getString(_prefKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {}
  }

  static Future<void> setMode(ThemeMode value) async {
    mode.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, value.name);
    } catch (_) {}
  }

  /// بيتنادى في أول build للنسخة الجديدة (ومع تغيّر وضع الجهاز).
  static void resolve(BuildContext context) {
    _dark = switch (mode.value) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
  }

  @visibleForTesting
  static set debugDark(bool value) => _dark = value;

  // ---------------------------------------------------------------------
  // الألوان
  // ---------------------------------------------------------------------

  // هوية أخضر غامق (زي تطبيقات البنوك): خلفية فاتحة مايلة للنعناعي وكروت
  // بيضا بظل خفيف — وفي الليلي أخضر مزرق غامق.

  static Color get bg =>
      _dark ? const Color(0xFF0A1210) : const Color(0xFFF4F8F6);
  static Color get surface => _dark ? const Color(0xFF111C18) : Colors.white;

  /// صناديق الصور والحقول والشرايح.
  static Color get tile =>
      _dark ? const Color(0xFF182621) : const Color(0xFFEDF4F0);

  /// لون الكتابة الأساسي.
  static Color get ink =>
      _dark ? const Color(0xFFEAF2EE) : const Color(0xFF0F1D17);
  static Color get muted =>
      _dark ? const Color(0xFF8DA198) : const Color(0xFF7A8983);
  static Color get line =>
      _dark ? const Color(0xFF20302A) : const Color(0xFFE3ECE7);

  /// اللون الأساسي (الأخضر) — الاسم قديم من أيام الليموني.
  static const lime = Color(0xFF0E7A4E);

  /// الكتابة فوق الأخضر.
  static const onLime = Colors.white;
  static Color get limeSoft =>
      _dark ? const Color(0xFF14352A) : const Color(0xFFE2F3EA);

  /// البلوكات الغامقة (البانر، هيدر الحساب) — أخضر غامق.
  static Color get strong =>
      _dark ? const Color(0xFF0F4A33) : const Color(0xFF0B5A3A);
  static const onStrong = Colors.white;

  /// تدرّج البلوكات الغامقة (زي كارت الرصيد).
  static LinearGradient get strongGradient => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: _dark
        ? const [Color(0xFF13603F), Color(0xFF0A3524)]
        : const [Color(0xFF13804F), Color(0xFF0A4A30)],
  );

  /// الزرار الرئيسي والشريحة المختارة — أخضر (أفتح في الليلي عشان يبان).
  static Color get selected => _dark ? const Color(0xFF1FA66B) : lime;
  static const onSelected = Colors.white;

  static Color get success =>
      _dark ? const Color(0xFF3DD68C) : const Color(0xFF14935A);
  static const warning = Color(0xFFE08A00);
  static const danger = Color(0xFFE5484D);

  /// ظل الكروت البيضا (في الليلي من غير ظل — الكارت أفتح من الخلفية).
  static List<BoxShadow> get shadow => _dark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x120B3D26),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ];

  static const double gutter = 18;
  static const double radius = 20;

  static const font = 'IBMPlexSansArabic';

  // ---------------------------------------------------------------------
  // الخطوط
  // ---------------------------------------------------------------------

  static TextStyle get h1 => TextStyle(
    fontFamily: font,
    color: ink,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static TextStyle get h2 => TextStyle(
    fontFamily: font,
    color: ink,
    fontSize: 17,
    fontWeight: FontWeight.w700,
  );
  static TextStyle get title => TextStyle(
    fontFamily: font,
    color: ink,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );
  static TextStyle get body =>
      TextStyle(fontFamily: font, color: muted, fontSize: 13, height: 1.5);
  static TextStyle get small =>
      TextStyle(fontFamily: font, color: muted, fontSize: 11.5);
  static TextStyle get price => TextStyle(
    fontFamily: font,
    color: ink,
    fontSize: 17,
    fontWeight: FontWeight.w800,
  );

  static BoxDecoration card({double r = radius, Color? color}) => BoxDecoration(
    color: color ?? surface,
    borderRadius: BorderRadius.circular(r),
    border: _dark ? Border.all(color: line) : null,
    boxShadow: shadow,
  );

  /// زرار رئيسي (زي "Buy Now").
  static ButtonStyle primary({double height = 52}) => ElevatedButton.styleFrom(
    backgroundColor: selected,
    foregroundColor: onSelected,
    elevation: 0,
    minimumSize: Size.fromHeight(height),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    textStyle: const TextStyle(
      fontFamily: font,
      fontWeight: FontWeight.w700,
      fontSize: 15,
    ),
  );

  /// زرار ثانوي بإطار.
  static ButtonStyle outline({double height = 52}) => OutlinedButton.styleFrom(
    foregroundColor: ink,
    minimumSize: Size.fromHeight(height),
    side: BorderSide(color: line, width: 1.4),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    textStyle: const TextStyle(fontFamily: font, fontWeight: FontWeight.w700),
  );

  /// ألوان شريط الحالة فوق (أيقونات غامقة في النهاري، فاتحة في الليلي).
  static SystemUiOverlayStyle get overlay => _dark
      ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
      : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent);

  /// ثيم Material للنسخة دي.
  static ThemeData theme(ThemeData base) => base.copyWith(
    brightness: _dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    colorScheme: _dark
        ? ColorScheme.dark(
            primary: selected,
            onPrimary: onSelected,
            secondary: selected,
            surface: surface,
            onSurface: ink,
          )
        : ColorScheme.light(
            primary: lime,
            onPrimary: onLime,
            secondary: lime,
            surface: surface,
            onSurface: ink,
          ),
    textTheme: base.textTheme.apply(
      fontFamily: font,
      bodyColor: ink,
      displayColor: ink,
    ),
    iconTheme: IconThemeData(color: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: overlay,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: primary()),
    outlinedButtonTheme: OutlinedButtonThemeData(style: outline()),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ink),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: selected),
  );
}

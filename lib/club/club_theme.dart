import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// هوية واجهة العميل الجديدة: رأس أسود فحمي منحني، أزرار ليموني، وألوان
/// باستيل لكل فئة — بوضعين: فاتح وداكن (أو حسب الجهاز).
///
/// الألوان getters بتقرا الوضع الحالي ([isDark])؛ الواجهة بتسمع [mode]
/// وبتعيد بناء كل حاجة لما يتغيّر.
abstract final class Club {
  // ---------------------------------------------------------------------
  // الوضع
  // ---------------------------------------------------------------------

  static final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.system);
  static bool _dark = false;
  static bool get isDark => _dark;
  static const _prefKey = 'club_theme_mode';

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

  /// بيتنادى قبل أي لون (في أول build للواجهة ومع تغيّر وضع الجهاز).
  static void resolve(BuildContext context) {
    _dark = switch (mode.value) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
  }

  @visibleForTesting
  static set debugDark(bool value) => _dark = value;

  static Color _pick(int light, int dark) => Color(_dark ? dark : light);

  // ---------------------------------------------------------------------
  // ألوان ثابتة في الوضعين
  // ---------------------------------------------------------------------

  /// الرأس والأسطح الغامقة (فوقها نص أبيض/ليموني).
  static const ink = Color(0xFF111614);
  static const inkSoft = Color(0xFF262D2A);
  static const inkLine = Color(0xFF3A423F);
  static const onInk = Colors.white;
  static const onInkDim = Color(0xFFA9B1AD);
  static const lime = Color(0xFFC8F31D);
  static const star = Color(0xFFE8A400);
  static const heart = Color(0xFFE5484D);
  static const whatsapp = Color(0xFF25D366);

  // ---------------------------------------------------------------------
  // ألوان بتتغيّر مع الوضع
  // ---------------------------------------------------------------------

  /// الرأس المنحني وخلفية الشاشات الغامقة (أغمق من الخلفية في الوضع الداكن).
  static Color get header => _pick(0xFF111614, 0xFF050706);
  static Color get bg => _pick(0xFFF5F6F4, 0xFF151A18);
  static Color get surface => _pick(0xFFFFFFFF, 0xFF1F2522);
  static Color get surfaceAlt => _pick(0xFFF5F6F4, 0xFF272E2B);
  static Color get text => _pick(0xFF14201B, 0xFFE9EDEB);
  static Color get muted => _pick(0xFF55625C, 0xFFA3ABA7);
  static Color get faint => _pick(0xFF8A948F, 0xFF6F7873);
  static Color get line => _pick(0xFFE1E5E2, 0xFF313936);
  static Color get lineSoft => _pick(0xFFEEF0EE, 0xFF283029);
  static Color get handle => _pick(0xFFD9DED9, 0xFF3A423F);

  /// عناصر بارزة فوق السطح (حدود، أيقونات، تبويب مختار): غامق في الفاتح
  /// وفاتح في الداكن — و[onStrong] للنص فوقها.
  static Color get strong => _pick(0xFF111614, 0xFFE9EDEB);
  static Color get onStrong => _pick(0xFFFFFFFF, 0xFF111614);

  static Color get okBg => _pick(0xFFE3F3D6, 0xFF1D3318);
  static Color get okText => _pick(0xFF1F4D12, 0xFFA9E07F);
  static Color get okDot => _pick(0xFF1F6B4A, 0xFF5FBF8A);
  static Color get warnBg => _pick(0xFFFFF4E0, 0xFF33260F);
  static Color get warnText => _pick(0xFF6B3A00, 0xFFF2C26B);
  static Color get danger => _pick(0xFFB42318, 0xFFFF8F85);
  static Color get dangerBg => _pick(0xFFFDE7E7, 0xFF3A1A1A);
  static Color get shadow => _pick(0x1F111614, 0x66000000);

  // ---------------------------------------------------------------------
  // المقاسات
  // ---------------------------------------------------------------------
  static const headerCurve = 34.0;
  static const radius = 20.0;
  static const gutter = 20.0;
  static const buttonHeight = 56.0;

  static SystemUiOverlayStyle get overlay => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: surface,
    systemNavigationBarIconBrightness: _dark ? Brightness.light : Brightness.dark,
  );

  static ThemeData theme(ThemeData base) {
    final scheme = ColorScheme.fromSeed(
      seedColor: lime,
      brightness: _dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: strong,
      onPrimary: onStrong,
      secondary: lime,
      onSecondary: ink,
      surface: surface,
      onSurface: text,
      outline: line,
    );
    final t = ThemeData(
      useMaterial3: true,
      brightness: _dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      fontFamily: 'IBMPlexSansArabic',
    );
    return t.copyWith(
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      dividerColor: lineSoft,
      appBarTheme: AppBarTheme(backgroundColor: bg, foregroundColor: text, elevation: 0),
      textTheme: t.textTheme.apply(fontFamily: 'IBMPlexSansArabic', bodyColor: text, displayColor: text),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: strong),
      popupMenuTheme: PopupMenuThemeData(color: surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', color: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: muted),
      ),
    );
  }
}

/// لون الفئة الباستيل (خلفية + لون الأيقونة/النص).
typedef CategoryTone = ({Color bg, Color fg, IconData icon});

CategoryTone categoryTone(String categoryId) {
  final d = Club.isDark;
  return switch (categoryId) {
    'wash' => (bg: Club.ink, fg: Club.lime, icon: Icons.local_car_wash_rounded),
    'oil' || 'oils' => (
      bg: Color(d ? 0xFF3A2A12 : 0xFFFCEFD3),
      fg: Color(d ? 0xFFF5B860 : 0xFF8A4B00),
      icon: Icons.water_drop_outlined,
    ),
    'tires' || 'tyres' => (
      bg: Color(d ? 0xFF172442 : 0xFFE3ECFA),
      fg: Color(d ? 0xFF8FB2FF : 0xFF1D4ED8),
      icon: Icons.tire_repair_rounded,
    ),
    'protection' || 'polish' || 'tint' => (
      bg: Color(d ? 0xFF2E1E3A : 0xFFF0E6F7),
      fg: Color(d ? 0xFFD3A6F0 : 0xFF6B2E8F),
      icon: Icons.shield_outlined,
    ),
    _ => (
      bg: Color(d ? 0xFF232A27 : 0xFFEEF0EE),
      fg: Club.muted,
      icon: Icons.build_circle_outlined,
    ),
  };
}

/// نصوص جاهزة بنفس الخط (اللون بيتبع الوضع).
abstract final class ClubText {
  static const _f = 'IBMPlexSansArabic';
  static TextStyle get h1 => TextStyle(fontFamily: _f, fontSize: 24, fontWeight: FontWeight.w700, color: Club.text);
  static TextStyle get title => TextStyle(fontFamily: _f, fontSize: 17, fontWeight: FontWeight.w700, color: Club.text);
  static TextStyle get section => TextStyle(fontFamily: _f, fontSize: 16, fontWeight: FontWeight.w700, color: Club.text);
  static TextStyle get body => TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w600, color: Club.text);
  static TextStyle get bodyBold => TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w700, color: Club.text);
  static TextStyle get small => TextStyle(fontFamily: _f, fontSize: 12, fontWeight: FontWeight.w500, color: Club.muted);
  static TextStyle get tiny => TextStyle(fontFamily: _f, fontSize: 11, fontWeight: FontWeight.w700, color: Club.text);
  static TextStyle get price => TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w700, color: Club.text);
}

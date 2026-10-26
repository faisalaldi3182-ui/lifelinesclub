import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wraps [child] the same way lib/main.dart wraps the real app, so widgets
/// using `.tr()` resolve real strings from assets/translations in tests.
Widget wrapWithLocalization(
  Widget child, {
  Locale locale = const Locale('en', 'US'),
}) {
  return EasyLocalization(
    supportedLocales: const [Locale('ar', 'SA'), Locale('en', 'US')],
    path: 'assets/translations',
    useOnlyLangCode: true,
    fallbackLocale: const Locale('ar', 'SA'),
    startLocale: locale,
    child: Builder(
      builder: (context) {
        return MaterialApp(
          locale: context.locale,
          supportedLocales: context.supportedLocales,
          localizationsDelegates: context.localizationDelegates,
          home: child,
        );
      },
    ),
  );
}

/// Call once via `setUpAll` per test file: easy_localization's controller
/// is process-global, so re-running `ensureInitialized`/mocking prefs inside
/// every single test causes state to leak/collide across tests in the file.
Future<void> initializeLocalizationForTests() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  await EasyLocalization.ensureInitialized();
}

/// Call per test's `pumpWidget` + a settle pump. Requires
/// [initializeLocalizationForTests] to have already run once for the file.
Future<void> pumpLocalized(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en', 'US'),
}) async {
  await tester.pumpWidget(wrapWithLocalization(child, locale: locale));
  // the translation JSON loads through real async I/O, which fake time
  // doesn't advance — give it a moment, then settle.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

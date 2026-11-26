import 'package:flutter/widgets.dart';

/// اسم المسار لشاشة: `WashDetailsScreen` → `/wash_details`.
///
/// كل MaterialPageRoute في التطبيق لازم ياخد اسم (RouteSettings.name)، لأن
/// أي أداة مراقبة أو تحليلات (NavigatorObserver) بتعرف الشاشة من اسم مسارها،
/// والمسار اللي من غير اسم ما بيظهرش فيها خالص. الأماكن اللي بتفتح شاشة جاية من
/// متغير بتستخدم الدالة دي؛ الباقي بيكتب الاسم ثابت بنفس الصيغة.
/// test/unit/route_names_test.dart بيفشل لو اتضاف route من غير اسم.
String screenRouteName(Widget screen) {
  final type = screen.runtimeType.toString().split('<').first;
  final words = type
      .replaceAll(RegExp(r'Screen$'), '')
      .split(RegExp(r'(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])'));
  return '/${words.where((w) => w.isNotEmpty).join('_').toLowerCase()}';
}

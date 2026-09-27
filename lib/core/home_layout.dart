import 'package:flutter/widgets.dart';

/// المسافة الموحدة بين نهاية هيدر الشاشة الرئيسية وأول عنصر في محتوى أي
/// تبويب (الرئيسية، المنتجات، الأكاديمية، الموزعون، حسابي).
const double homeContentGapBelowHeader = 20;

/// بداية المحتوى لشاشة معروضة كتبويب داخل body الشاشة الرئيسية.
///
/// الـ Scaffold الرئيسي (extendBodyBehindAppBar) يضع نهاية الهيدر الفعلية
/// — شريط الحالة + الهيدر — في `padding.top` لكل ما بداخل الـ body، لذا
/// يجب أن يكون [context] من داخل التبويب نفسه (وليس من HomeScreen).
double homeTabContentTop(BuildContext context) =>
    MediaQuery.paddingOf(context).top + homeContentGapBelowHeader;

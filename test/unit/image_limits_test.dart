import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/image_limits.dart';

void main() {
  group('capTargetSize', () {
    test('صورة أكبر من الشاشة تُصغَّر مع الحفاظ على النسبة', () {
      final r = capTargetSize(const ui.TargetImageSize(), 4000, 3000, 2400);
      expect(r.width, 2400);
      expect(r.height, 1800);
    });

    test('صورة أصغر من الشاشة لا تُمس', () {
      const requested = ui.TargetImageSize();
      expect(identical(capTargetSize(requested, 800, 600, 2400), requested),
          isTrue);
    });

    test('cacheWidth الأصغر من الحد يبقى كما هو', () {
      const requested = ui.TargetImageSize(width: 300);
      expect(identical(capTargetSize(requested, 4500, 4500, 2400), requested),
          isTrue);
    });

    test('مقاس مطلوب أكبر من الحد يُخفَّض أيضًا', () {
      final r =
          capTargetSize(const ui.TargetImageSize(height: 5000), 2000, 4000, 2400);
      expect(r.width, 1200);
      expect(r.height, 2400);
    });
  });
}

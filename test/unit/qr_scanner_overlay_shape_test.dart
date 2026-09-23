import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/wallet_screen.dart';

void main() {
  group('QrScannerOverlayShape', () {
    const shape = QrScannerOverlayShape(
      borderColor: Color(0xFFD8FA00),
      borderRadius: 24,
      borderLength: 40,
      borderWidth: 6,
      cutOutSize: 280,
    );

    test('getOuterPath covers the full rect with an even-odd cutout', () {
      const rect = Rect.fromLTWH(0, 0, 400, 800);
      final path = shape.getOuterPath(rect);

      // The outer boundary of the shape is the full rect.
      expect(path.contains(const Offset(1, 1)), isTrue);
      expect(path.contains(const Offset(399, 799)), isTrue);
    });

    test('getInnerPath delegates to getOuterPath (evenOdd fill)', () {
      const rect = Rect.fromLTWH(0, 0, 400, 800);
      final outer = shape.getOuterPath(rect);
      final inner = shape.getInnerPath(rect);

      expect(inner.getBounds(), outer.getBounds());
    });

    test('dimensions insets by 10 on every side', () {
      expect(shape.dimensions, const EdgeInsets.all(10.0));
    });

    test('scale returns an equivalent shape (immutable border)', () {
      expect(shape.scale(2.0), same(shape));
    });

    test('paint does not throw for a shrunk cutout on a small canvas', () {
      // Regression guard: borderLength (40) must never exceed half the
      // cutout once inset by the border width, or the path math breaks.
      const smallShape = QrScannerOverlayShape(
        borderColor: Colors.yellow,
        borderRadius: 8,
        borderLength: 40,
        borderWidth: 6,
        cutOutSize: 60,
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      expect(
        () => smallShape.paint(canvas, const Rect.fromLTWH(0, 0, 300, 300)),
        returnsNormally,
      );
      recorder.endRecording().dispose();
    });
  });
}

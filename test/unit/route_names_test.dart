import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/route_names.dart';

class WashDetailsScreen extends StatelessWidget {
  const WashDetailsScreen({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox();
}

class QRScannerScreen extends StatelessWidget {
  const QRScannerScreen({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  test('screenRouteName يحوّل اسم الشاشة لمسار', () {
    expect(screenRouteName(const WashDetailsScreen()), '/wash_details');
    expect(screenRouteName(const QRScannerScreen()), '/qr_scanner');
  });

  // أدوات المراقبة والتحليلات بتعرف الشاشة من اسم مسارها، والمسار من غير اسم ما بيظهرش.
  // الـ test ده بيفشل لو حد ضاف MaterialPageRoute من غير settings.
  test('كل MaterialPageRoute في lib/ له اسم (RouteSettings)', () {
    final unnamed = <String>[];
    final route = RegExp(r'MaterialPageRoute(?:<[^>]*>)?\(');
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final src = file.readAsStringSync();
      for (final m in route.allMatches(src)) {
        final after = src.substring(m.end);
        if (!RegExp(r'^\s*settings:').hasMatch(after)) {
          final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
          unnamed.add('${file.path}:$line');
        }
      }
    }
    expect(
      unnamed,
      isEmpty,
      reason: 'أضف settings: const RouteSettings(name: \'/...\') أول باراميتر',
    );
  });
}

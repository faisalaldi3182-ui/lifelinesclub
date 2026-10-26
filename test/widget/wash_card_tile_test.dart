import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/models/wash_card.dart';
import 'package:lifeliensclub/screens/customer/wallet_card.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('wallet card fits a small phone with long names', (tester) async {
    tester.view.physicalSize = const Size(340, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final card = WashCard(
      id: 'c1',
      washId: 'w1',
      washName: 'مغسلة النخبة المتكاملة للعناية الفائقة بالسيارات الفاخرة',
      washLogoUrl: '',
      packageNameAr: 'باقة 12 غسلة شاملة داخلي وخارجي مع تلميع الإطارات',
      packageNameEn: '',
      size: VehicleSize.large,
      plate: 'ABC 1234',
      washesTotal: 12,
      washesRemaining: 7,
      branchScope: BranchScope.single,
      branchName: 'فرع حي النرجس الشمالي',
      purchasedAt: DateTime(2026, 10, 1),
      expiresAt: DateTime.now().add(const Duration(days: 30)),
      rawStatus: 'active',
      qrToken: 'abcdefghijklmnopqrstuvwx',
      shortCode: 'K7QM3XPA',
    );

    await pumpLocalized(
      tester,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [WalletCard(card: card, onTap: () {})],
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text('7'), findsOneWidget);
    expect(find.textContaining('ABC 1234'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

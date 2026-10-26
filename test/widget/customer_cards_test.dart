import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/screens/customer/customer_widgets.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';

import 'test_localization_helper.dart';

const _longName = 'مغسلة النخبة المتكاملة للعناية الفائقة بالسيارات الفاخرة';

NearbyWash _wash() {
  const branch = WashBranch(
    id: 'b',
    washId: 'w',
    name: 'فرع حي النرجس الشمالي',
    address: 'طريق الملك سلمان',
    latitude: 24.8,
    longitude: 46.6,
    phone: '',
    workingHours: '',
    isActive: true,
  );
  const package = WashPackage(
    id: 'p',
    washId: 'w',
    nameAr: 'باقة 12 غسلة شاملة داخلي وخارجي مع تلميع الإطارات',
    nameEn: '',
    descriptionAr: '',
    descriptionEn: '',
    category: PackageCategory.full,
    washesCount: 12,
    validityValue: 3,
    validityUnit: ValidityUnit.months,
    prices: [SizePrice(VehicleSize.sedan, 1299.5)],
    branchScope: BranchScope.all,
    requiresPlate: true,
    isActive: true,
  );
  return NearbyWash(
    wash: const CarWashProfile(
      id: 'w',
      name: _longName,
      description: '',
      phone: '',
      logoUrl: '',
      coverUrl: '',
      status: WashStatus.approved,
      isOpen: true,
    ),
    branches: const [branch, branch, branch],
    packages: const [package, package],
    nearestBranch: branch,
    distanceKm: 12.4,
    position: Position(
      latitude: 24.7,
      longitude: 46.6,
      timestamp: DateTime(2026),
      accuracy: 1,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    ),
  );
}

void main() {
  setUpAll(initializeLocalizationForTests);

  testWidgets('wash & package cards fit a small phone with long names', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(340, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final wash = _wash();

    await pumpLocalized(
      tester,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            WashListCard(item: wash, onTap: () {}),
            const SizedBox(height: 12),
            PackageCard(package: wash.packages.first, wash: wash, onTap: () {}),
          ],
        ),
      ),
      locale: const Locale('ar', 'SA'),
    );

    expect(find.text(_longName), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

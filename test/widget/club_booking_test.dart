import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_booking.dart';
import 'package:lifeliensclub/club/club_cart.dart';
import 'package:lifeliensclub/club/club_data.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:lifeliensclub/services/wash_discovery_service.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

class _FakeService extends AppointmentService {
  _FakeService();

  final booked = <DateTime>[];
  final cancelled = <String>[];
  final slot = DateTime.utc(2030, 1, 1, 6); // 9 ص بتوقيت الرياض

  @override
  Future<List<(DateTime, bool)>> slots(String washId, String branchId, DateTime day) async => [
    (slot, true),
    (slot.add(const Duration(minutes: 30)), false),
  ];

  @override
  Future<void> book({
    required String washId,
    required String branchId,
    required DateTime startsAt,
    String service = '',
    String vehicle = '',
    String note = '',
  }) async => booked.add(startsAt);

  @override
  Stream<List<ClubAppointment>> watchMine() => Stream.value([
    ClubAppointment({'id': 'a1', 'wash_name': 'مركز الاتحاد', 'branch_name': 'الملقا', 'status': 'confirmed', 'starts_at': '2030-01-01T06:00:00Z'}),
    ClubAppointment({'id': 'a0', 'wash_name': 'مركز قديم', 'status': 'completed', 'starts_at': '2020-01-01T06:00:00Z'}),
  ]);

  @override
  Future<void> cancel(String id) async => cancelled.add(id);
}

void main() {
  const branch = WashBranch(
    id: 'b1',
    washId: 'w1',
    name: 'الملقا',
    address: '',
    latitude: 24.8,
    longitude: 46.6,
    phone: '',
    workingHours: '',
    isActive: true,
    hasHours: true,
  );
  final wash = NearbyWash(
    wash: const CarWashProfile(
      id: 'w1',
      name: 'مركز الاتحاد',
      description: '',
      phone: '',
      logoUrl: '',
      coverUrl: '',
      status: WashStatus.approved,
      isOpen: true,
      bookingEnabled: true,
    ),
    branches: const [branch],
    packages: const [],
    nearestBranch: branch,
    distanceKm: 1,
    position: null,
  );

  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = ClubData(uid: 'u1')..loading = false;
    await pumpLocalized(tester, ClubScope(data: data, child: child), locale: const Locale('ar', 'SA'));
    for (var i = 0; i < 10 && find.byWidget(child).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('booking blocks busy slots and books in Riyadh time; my appointments can be cancelled', (tester) async {
    final service = _FakeService();
    // شاشتين في اختبار واحد: ملف الترجمة ما بيتحمّلش مرتين في نفس الملف
    final screen = ValueNotifier<Widget>(ClubBookingScreen(wash: wash, branch: branch, service: service));
    await pump(
      tester,
      ValueListenableBuilder<Widget>(valueListenable: screen, builder: (_, w, _) => Navigator(key: ValueKey(w.runtimeType), onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => w))),
    );
    await tester.pumpAndSettle();
    final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).toList();
    expect(chips.length, 2);
    expect(chips[0].onSelected, isNotNull);
    expect(chips[1].onSelected, isNull);
    expect((chips[0].label as Text).data, contains('9'));
    await tester.tap(find.byType(ChoiceChip).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('أكّد الحجز'));
    await tester.pump();
    expect(service.booked, [service.slot]);
    await tester.pumpAndSettle();
    screen.value = ClubAppointmentsScreen(service: service);
    await tester.pumpAndSettle();
    expect(find.text('مركز الاتحاد'), findsOneWidget);
    expect(find.text('مؤكد'), findsOneWidget);
    await tester.tap(find.text('إلغاء الموعد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء الموعد').last);
    await tester.pumpAndSettle();
    expect(service.cancelled, ['a1']);
  });

  test('models read stock, booking and branch hours; cancelled orders are closed', () {
    final order = ProductOrder({'id': 'o1', 'fulfillment_status': 'cancelled'});
    expect(order.cancelled, isTrue);
    expect(order.step, 2);
    expect(ProductOrder({'fulfillment_status': 'new'}).cancelled, isFalse);
    expect(riyadhTime(DateTime.utc(2026, 12, 1, 22)), DateTime(2026, 12, 2, 1));
  });
}

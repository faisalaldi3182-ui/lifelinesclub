import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_fly.dart';

void main() {
  testWidgets('the product image flies into the visible cart and disappears', (tester) async {
    final cartKey = GlobalKey();
    final sourceKey = GlobalKey();
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              ctx = context;
              return Stack(
                children: [
                  Positioned(top: 20, right: 20, child: SizedBox(key: cartKey, width: 44, height: 44)),
                  Positioned(top: 400, left: 40, child: SizedBox(key: sourceKey, width: 120, height: 120)),
                ],
              );
            },
          ),
        ),
      ),
    );
    ClubCartTarget.register(cartKey);
    addTearDown(() => ClubCartTarget.unregister(cartKey));
    final before = ClubCartTarget.arrivals.value;

    final flight = flyToCart(
      ctx,
      from: clubRectOf(sourceKey)!,
      child: const ColoredBox(key: ValueKey('flying'), color: Colors.orange),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('flying')), findsOneWidget);

    // نص الطريق: الصورة صغرت وطلعت لفوق ناحية السلة
    await tester.pump(const Duration(milliseconds: 360));
    final mid = tester.getRect(find.byKey(const ValueKey('flying')));
    expect(mid.width, lessThan(120));
    expect(mid.center.dy, lessThan(460));

    await tester.pumpAndSettle();
    await flight;
    expect(find.byKey(const ValueKey('flying')), findsNothing);
    expect(ClubCartTarget.arrivals.value, before + 1);
  });

  testWidgets('without a visible cart it only pulses', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final before = ClubCartTarget.arrivals.value;
    await flyToCart(ctx, from: const Rect.fromLTWH(0, 0, 50, 50), child: const SizedBox());
    expect(ClubCartTarget.arrivals.value, before + 1);
  });
}


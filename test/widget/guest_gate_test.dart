import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/guest_session.dart';
import 'package:lifeliensclub/screens/login_screen.dart';
import 'package:lifeliensclub/widgets/guest_gate.dart';

import '../firebase_test_helper.dart';
import 'test_localization_helper.dart';

/// A button that runs an account-only action through [ensureSignedIn].
class _AccountAction extends StatelessWidget {
  const _AccountAction({required this.onAllowed});

  final VoidCallback onAllowed;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            if (!ensureSignedIn(context, messageKey: 'guest.cartLockedMessage'))
              return;
            onAllowed();
          },
          child: const Text('Add to cart'),
        ),
      ),
    );
  }
}

// See profile_screen_customer_test.dart for why localized scenarios live in one testWidgets per file.
void main() {
  setUpAll(() async {
    setupFirebaseAuthMocks();
    await Firebase.initializeApp();
    await initializeLocalizationForTests();
  });

  tearDown(() {
    GuestSession.isSignedInOverride = () => false;
    GuestSession.exit();
  });

  testWidgets('guests are stopped with a sign-in prompt; members pass through', (
    tester,
  ) async {
    var allowed = 0;

    // Signed-in member: the action runs, no prompt.
    GuestSession.isSignedInOverride = () => true;
    await pumpLocalized(tester, _AccountAction(onAllowed: () => allowed++));
    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    expect(allowed, 1);
    expect(find.text('Sign in to continue'), findsNothing);

    // Guest: the action is intercepted.
    GuestSession.isSignedInOverride = () => false;
    GuestSession.enter();
    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    expect(allowed, 1);
    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.textContaining('add products to your cart'), findsOneWidget);

    // "Not now" keeps browsing.
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to continue'), findsNothing);
    expect(GuestSession.active.value, isTrue);

    // "Sign In" opens the login screen; guest mode ends only on a successful sign-in.
    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(_AccountAction), findsNothing);
    expect(GuestSession.active.value, isTrue);
    expect(find.text('Browse as Guest'), findsOneWidget);
  });
}

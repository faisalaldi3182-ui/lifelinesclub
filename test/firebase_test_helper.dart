import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

/// Replaces the native Firebase Core channel with an in-memory fake so
/// `Firebase.initializeApp()` succeeds in tests, and with it any code that
/// touches `FirebaseAuth.instance` (e.g. SplashScreen's session check).
/// Call once in `setUpAll`, then `await Firebase.initializeApp()`.
void setupFirebaseAuthMocks() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
}

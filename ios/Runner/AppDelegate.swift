import Flutter
import UIKit
#if canImport(FirebaseAuth)
  import FirebaseAuth
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerPhoneAuthDiagnostics(engineBridge.pluginRegistry)
  }

  // تشخيص مؤقت: إضافة firebase_auth تُسقط تفاصيل الخطأ الأصلي (NSUnderlyingError
  // ورد الخادم) قبل وصوله لـ Dart، فلا يظهر إلا "internal-error". هذه القناة تعيد
  // تنفيذ verifyPhoneNumber أصلياً وتعيد وصف الخطأ كاملاً. تُحذف بعد حل المشكلة.
  private func registerPhoneAuthDiagnostics(_ registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "PhoneAuthDiagnostics") else { return }
    let channel = FlutterMethodChannel(
      name: "lifelines/phone_auth_diagnostics", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "verifyPhoneNumber", let phoneNumber = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      #if canImport(FirebaseAuth)
        let hasApnsToken = Auth.auth().apnsToken != nil
        PhoneAuthProvider.provider().verifyPhoneNumber(phoneNumber, uiDelegate: nil) {
          _, error in
          var report = "apnsTokenSet: \(hasApnsToken)\n"
          if let error = error as NSError? {
            report += AppDelegate.describe(error)
          } else {
            report += "OK: code sent"
          }
          result(report)
        }
      #else
        result("FirebaseAuth module is not importable from Runner")
      #endif
    }
  }

  private static func describe(_ error: NSError, depth: Int = 0) -> String {
    let indent = String(repeating: "  ", count: depth)
    var text = "\(indent)\(error.domain) (\(error.code))\n"
    for (key, value) in error.userInfo where key != NSUnderlyingErrorKey {
      text += "\(indent)  \(key): \(value)\n"
    }
    if let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError {
      text += "\(indent)  underlying:\n" + describe(underlying, depth: depth + 2)
    }
    return text
  }
}

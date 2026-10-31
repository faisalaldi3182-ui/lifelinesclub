import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// =======================================================================
// مفتاح توقيع الإصدار (Release Keystore) — من أحد مصدرين:
//   1) Codemagic: يوفّر المفتاح المرفوع في إعداداته عبر متغيرات البيئة CM_*
//   2) محلياً: ملف android/key.properties (مستثنى من Git، لا يُرفع أبداً)
// =======================================================================
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) FileInputStream(file).use { load(it) }
}
val codemagicKeystorePath: String? = System.getenv("CM_KEYSTORE_PATH")
val hasReleaseSigning =
    codemagicKeystorePath != null || keystoreProperties.getProperty("storeFile") != null

android {
    namespace = "com.lifelinesclub.app"
    // file_picker's transitive flutter_plugin_android_lifecycle dependency requires compileSdk 36+
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // مطلوب بواسطة flutter_local_notifications
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.lifelinesclub.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (codemagicKeystorePath != null) {
                storeFile = file(codemagicKeystorePath)
                storePassword = System.getenv("CM_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("CM_KEY_ALIAS")
                keyPassword = System.getenv("CM_KEY_PASSWORD")
            } else if (keystoreProperties.getProperty("storeFile") != null) {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                // بدون مفتاح إصدار: توقيع debug حتى يعمل `flutter run --release`
                // محلياً. Google Play يرفض هذه النسخة — لا ترفعها للمتجر.
                logger.warn(
                    "⚠️ No release keystore (key.properties / CM_KEYSTORE_PATH): " +
                        "release build is signed with the DEBUG key and cannot be " +
                        "uploaded to Google Play."
                )
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

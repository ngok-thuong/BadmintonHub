import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // On the classpath only; applied below when google-services.json is present.
    id("com.google.gms.google-services") apply false
}

// Firebase/Google config is gitignored. Without it the app still builds: google_sign_in 7 takes
// serverClientId from --dart-define (see docs/AUTH-SETUP.md).
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Facebook SDK values come from the gitignored android/secrets.properties (template:
// secrets.properties.example) or env vars; harmless placeholders keep the build working without them.
val secrets = Properties().apply {
    val f = rootProject.file("secrets.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

fun secret(key: String, fallback: String): String =
    (secrets.getProperty(key) ?: System.getenv(key))?.trim()?.takeIf { it.isNotEmpty() } ?: fallback

val facebookAppId = secret("FACEBOOK_APP_ID", "000000000000000")
val facebookClientToken = secret("FACEBOOK_CLIENT_TOKEN", "00000000000000000000000000000000")

android {
    namespace = "com.badmintonhub.badminton_hub"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.badmintonhub.badminton_hub"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Read by the Facebook SDK via @string/... in AndroidManifest.xml (a numeric app id must be a
        // string resource, not a literal meta-data value).
        resValue("string", "facebook_app_id", facebookAppId)
        resValue("string", "facebook_client_token", facebookClientToken)
        resValue("string", "fb_login_protocol_scheme", "fb$facebookAppId")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
    // Theme.AppCompat for LaunchTheme/NormalTheme: local_auth's BiometricPrompt crashes on Android 8 and below without it.
    implementation("androidx.appcompat:appcompat:1.7.0")
}

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.prepahead.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.prepahead.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val keystoreFile = System.getenv("PREPAHEAD_KEYSTORE_FILE")
    val keystorePassword = System.getenv("PREPAHEAD_KEYSTORE_PASSWORD")
    val keyAlias = System.getenv("PREPAHEAD_KEY_ALIAS")
    val keyPassword = System.getenv("PREPAHEAD_KEY_PASSWORD")
    val hasReleaseSigning = listOf(
        keystoreFile,
        keystorePassword,
        keyAlias,
        keyPassword,
    ).all { !it.isNullOrBlank() }

    // CI signs debug APKs with a cached, stable debug keystore so the SHA-1 and
    // SHA-256 fingerprints registered in the Firebase console stay valid.
    val debugKeystoreFile = System.getenv("PREPAHEAD_DEBUG_KEYSTORE_FILE")
    val debugKeystorePassword = System.getenv("PREPAHEAD_DEBUG_KEYSTORE_PASSWORD")
    val debugKeyAlias = System.getenv("PREPAHEAD_DEBUG_KEY_ALIAS")
    val debugKeyPassword = System.getenv("PREPAHEAD_DEBUG_KEY_PASSWORD")
    val hasDebugSigning = listOf(
        debugKeystoreFile,
        debugKeystorePassword,
        debugKeyAlias,
        debugKeyPassword,
    ).all { !it.isNullOrBlank() }

    if (hasReleaseSigning) {
        signingConfigs {
            create("prepaheadRelease") {
                storeFile = file(keystoreFile!!)
                storePassword = keystorePassword!!
                this.keyAlias = keyAlias!!
                this.keyPassword = keyPassword!!
            }
        }
    }

    if (hasDebugSigning) {
        signingConfigs {
            create("prepaheadDebug") {
                storeFile = file(debugKeystoreFile!!)
                storePassword = debugKeystorePassword!!
                this.keyAlias = debugKeyAlias!!
                this.keyPassword = debugKeyPassword!!
            }
        }
    }

    buildTypes {
        debug {
            // Keep CI debug APKs on the stable keystore when one is supplied;
            // otherwise Gradle falls back to the per-machine debug key.
            if (hasDebugSigning) {
                signingConfig = signingConfigs.getByName("prepaheadDebug")
            }
        }
        release {
            // Release artifacts are unsigned until all production credentials are supplied.
            // Never silently ship a release build signed with the debug key.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("prepaheadRelease")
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

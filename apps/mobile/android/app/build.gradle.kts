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
        minSdk = 26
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

    // Test-only escape hatch: lets CI produce an installable release APK for
    // on-device compatibility testing without production secrets. Never set on
    // `main`, so production releases still require the real credentials.
    val allowDebugSigningForTests =
        System.getenv("PREPAHEAD_ALLOW_DEBUG_SIGNING") == "true"

    signingConfigs {
        if (hasReleaseSigning) {
            create("prepaheadRelease") {
                storeFile = file(keystoreFile!!)
                storePassword = keystorePassword!!
                this.keyAlias = keyAlias!!
                this.keyPassword = keyPassword!!
            }
        }
    }

    buildTypes {
        release {
            // Production credentials win; otherwise the artifact stays unsigned
            // unless a test build explicitly opts in to debug-keystore signing.
            // Never silently ship a release build signed with the debug key.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("prepaheadRelease")
            } else if (allowDebugSigningForTests) {
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }
}

// AGP disables the v1 (JAR) signing scheme by default once minSdk >= 24, and the
// legacy SigningConfig flags are ignored by AGP 9. Force both v1 and v2 through
// the supported Variant API so the APK also installs on older OEM installers
// (e.g. Android 8.1 on the Huawei Y7 Pro 2019 / DUB-LX1).
androidComponents {
    onVariants { variant ->
        variant.signingConfig?.let { signing ->
            signing.enableV1Signing.set(true)
            signing.enableV2Signing.set(true)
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

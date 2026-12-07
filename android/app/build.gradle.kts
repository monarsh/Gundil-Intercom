plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.p2pintercom.p2p_intercom"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The same id as the old Gundil Intercom app: this app installs over
        // it (with the same signing key) and keeps its settings.
        applicationId = "com.p2pintercom.p2p_intercom"
        // Android 7.0 (API 24): car head units run Android 7.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // One shared key, committed in the repository (user choice, as in
    // Gundil-AutoGate). Android only installs an update signed with the same
    // key as the installed app, so every build (local and CI) uses this key.
    signingConfigs {
        create("shared") {
            storeFile = file("gundil-intercom.keystore")
            storePassword = "gundil-intercom"
            keyAlias = "gundil"
            keyPassword = "gundil-intercom"
        }
    }

    buildTypes {
        debug { signingConfig = signingConfigs.getByName("shared") }
        release { signingConfig = signingConfigs.getByName("shared") }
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
    // Video-call camera (CameraCapture.kt).
    val cameraX = "1.4.2"
    implementation("androidx.camera:camera-camera2:$cameraX")
    implementation("androidx.camera:camera-lifecycle:$cameraX")
}

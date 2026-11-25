plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.kedotaapp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.kedotaapp"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // AGP's default asset patterns drop dotfiles (".*"), which removes the
    // `.env` asset that flutter_dotenv loads at startup. Same defaults, minus ".*".
    androidResources {
        ignoreAssetsPatterns.clear()
        ignoreAssetsPatterns.addAll(
            listOf("!.svn", "!.git", "!.ds_store", "!*.scc", "<dir>_*", "!CVS", "!thumbs.db", "!picasa.ini", "!*~"),
        )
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

base {
    archivesName.set("Kedota-Physiotherapy")
}

flutter {
    source = "../.."
}

val exportNamedReleaseApk by tasks.registering(Copy::class) {
    val appVersion = android.defaultConfig.versionName ?: "1.0.0"
    from(layout.buildDirectory.dir("outputs/apk/release")) {
        include("Kedota-Physiotherapy-release.apk")
    }
    into(rootProject.layout.buildDirectory.dir("release"))
    rename { "Kedota-Physiotherapy-v$appVersion.apk" }
}

tasks.matching { it.name == "assembleRelease" }.configureEach {
    finalizedBy(exportNamedReleaseApk)
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

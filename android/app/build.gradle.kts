import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Push notifications need the Firebase project's google-services.json beside
// this file. Without it the app still builds; it just gets no pushes.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Release signing comes from android/local.properties, which stays out of the
// repository: the same key the Daily Jumble app was signed with, so BluJem
// installs over it as an update.
val localProperties = Properties().apply {
    rootProject.file("local.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
}
val releaseStoreFile: String? = localProperties.getProperty("RELEASE_STORE_FILE")

android {
    namespace = "com.dailyjumble.blujem"
    // 37 at least: the notifications plugin needs it.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Scheduled notifications use java.time on older Android versions.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // The Daily Jumble app's id: BluJem replaces it, so players update in place.
        applicationId = "com.dailyjumble.app"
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
    }

    signingConfigs {
        create("release") {
            if (releaseStoreFile != null) {
                storeFile = file(releaseStoreFile)
                storePassword = localProperties.getProperty("RELEASE_STORE_PASSWORD")
                keyAlias = localProperties.getProperty("RELEASE_KEY_ALIAS")
                keyPassword = localProperties.getProperty("RELEASE_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Never fall back to the debug key: a bundle signed with it is
            // useless for the stores and its key is public. Without the
            // release keystore a release build stops (see the check below).
            if (releaseStoreFile != null) signingConfig = signingConfigs.getByName("release")
        }
    }

    // A build for Google Play (BLUJEM_STORE=1, set by tools/build_play.sh) has no
    // APK installer: Play updates the app itself, and Play does not allow an app
    // to install packages from elsewhere.
    if (System.getenv("BLUJEM_STORE") == "1") {
        sourceSets.getByName("release").manifest.srcFile("src/store/AndroidManifest.xml")
    }
}

// A release build needs the real key. Debug builds are unaffected, so a fresh
// clone still runs.
gradle.taskGraph.whenReady {
    val releaseBuild = allTasks.any { it.name.contains("Release", ignoreCase = true) && it.project == project }
    if (releaseBuild && releaseStoreFile == null) {
        throw GradleException("RELEASE_STORE_FILE is missing from android/local.properties: refusing to sign a release with the debug key.")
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

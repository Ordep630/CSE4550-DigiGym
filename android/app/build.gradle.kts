import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.digigym"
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
        applicationId = "com.example.digigym"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    flavorDimensions += "environment"
    productFlavors {
        create("production") {
            dimension = "environment"
            resValue("string", "app_name", "digigym")
        }
        create("demo") {
            dimension = "environment"
            applicationIdSuffix = ".demo"
            resValue("string", "app_name", "DigiGym Demo")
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

// Validate the actual native variant before compiling Flutter. Explicit launch
// configurations supply the target/flag; missing or contradictory inputs fail.
val localSettings = Properties().apply {
    rootProject.file("local.properties").inputStream().use { load(it) }
}
val dartExecutable = "${localSettings.getProperty("flutter.sdk")}/bin/cache/dart-sdk/bin/" +
    if (System.getProperty("os.name").startsWith("Windows")) "dart.exe" else "dart"
androidComponents.onVariants { variant ->
    val variantName = variant.name.replaceFirstChar { it.uppercase() }
    val validation = tasks.register<Exec>("validate${variantName}DigiGymIdentity") {
        workingDir = rootProject.projectDir.parentFile
        commandLine(
            dartExecutable, "tool/validate_build.dart", variant.flavorName ?: "production",
            variant.applicationId.get(), project.findProperty("target")?.toString() ?: "lib/main.dart",
            project.findProperty("dart-defines")?.toString() ?: "", variant.buildType ?: "debug"
        )
    }
    tasks.configureEach {
        if (name == "compileFlutterBuild$variantName" || name == "pre${variantName}Build") {
            dependsOn(validation)
        }
    }
}

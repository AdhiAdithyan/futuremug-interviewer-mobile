import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// Push notifications need the futuremug Firebase project's
// google-services.json in android/app/. Without it the app still builds and
// runs, with push turned off.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.softland.fip"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.softland.fip"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Release signing is used only when android/key.properties exists (it is
    // git-ignored). On CI or another developer's machine without it, release
    // builds fall back to debug signing so `flutter build apk --release` still
    // works; those builds must not be uploaded to the Play Store.
    val hasReleaseKeystore = keystorePropertiesFile.exists()

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

// APK renaming: after each assemble, copy the built APK(s) into
// build/app/outputs/flutter-apk/ with a readable name:
//   release        -> FuturemugPanel_v1.0.0.apk
//   debug/profile  -> FuturemugPanel_v1.0.0_debug.apk / _profile.apk
//   split-per-abi  -> FuturemugPanel_v1.0.0_arm64-v8a.apk
// The default app-*.apk is left in place because `flutter build apk` looks
// for that exact name.
val apkBaseName = "FuturemugPanel"
listOf("debug", "profile", "release").forEach { buildType ->
    val variant = buildType.replaceFirstChar { it.uppercase() }
    val renameTask = tasks.register<Copy>("rename${variant}Apk") {
        val prefix = "${apkBaseName}_v${flutter.versionName}"
        from(layout.buildDirectory.dir("outputs/apk/$buildType")) {
            include("*.apk")
        }
        into(layout.buildDirectory.dir("outputs/flutter-apk"))
        rename { original ->
            // app-release.apk -> "", app-arm64-v8a-release.apk -> "_arm64-v8a"
            val abi = original.removePrefix("app-").removeSuffix(".apk")
                .removeSuffix(buildType).trimEnd('-')
            val suffix = buildList {
                if (abi.isNotEmpty()) add(abi)
                if (buildType != "release") add(buildType)
            }.joinToString("") { "_$it" }
            "$prefix$suffix.apk"
        }
    }
    tasks.matching { it.name == "assemble$variant" }.configureEach {
        finalizedBy(renameTask)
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

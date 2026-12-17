import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The upload key for Google Play lives outside the repo: key.properties and the .jks it names.
val keysDir = file(System.getenv("ROOMSONE_KEYS") ?: "D:/dev/keys")
val keyFile = keysDir.resolve("key.properties")
val uploadKey = Properties().apply { if (keyFile.exists()) keyFile.inputStream().use { load(it) } }

android {
    namespace = "com.roomsone.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // ADR-045: permanent once on Google Play
        applicationId = "in.roomsone.app"
        minSdk = 26 // Android 8.0 (PRD)
        targetSdk = 36 // Google Play, from 2026-08-31
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = keysDir.resolve(uploadKey.getProperty("storeFile"))
                storePassword = uploadKey.getProperty("storePassword")
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // never the debug key: Google Play refuses it
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

// A release without the key or the server addresses looks fine until someone uploads or opens it.
gradle.taskGraph.whenReady {
    if (allTasks.any { it.project == project && it.name in setOf("assembleRelease", "bundleRelease") }) {
        if (!keyFile.exists()) throw GradleException("No upload key: $keyFile is missing. See mobile_app/README.md.")
        val defines = (project.findProperty("dart-defines") as String? ?: "").split(",").filter { it.isNotEmpty() }
            .map { String(Base64.getDecoder().decode(it)) }
        // .env.web holds a localhost API address for development, so it must also be a real one
        val missing = listOf("SUPABASE_URL", "API_BASE_URL")
            .filter { name -> defines.lastOrNull { it.startsWith("$name=") }?.startsWith("$name=https://") != true }
        if (missing.isNotEmpty()) throw GradleException("The app would open without a server: no https address for $missing. Use build-release.cmd.")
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

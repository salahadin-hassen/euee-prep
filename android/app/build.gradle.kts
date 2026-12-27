import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties (gitignored) or, for CI,
// the EUEE_UPLOAD_* environment variables. See docs/release-process.md.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
fun signingValue(property: String, env: String): String? =
    keyProperties.getProperty(property) ?: System.getenv(env)
val uploadStoreFile = signingValue("storeFile", "EUEE_UPLOAD_STORE_FILE")
val uploadStorePassword = signingValue("storePassword", "EUEE_UPLOAD_STORE_PASSWORD")
val uploadKeyAlias = signingValue("keyAlias", "EUEE_UPLOAD_KEY_ALIAS")
val uploadKeyPassword = signingValue("keyPassword", "EUEE_UPLOAD_KEY_PASSWORD")
val hasReleaseKey = listOf(uploadStoreFile, uploadStorePassword, uploadKeyAlias, uploadKeyPassword)
    .all { !it.isNullOrBlank() }
// Only for builds that stay on a test phone: flutter build apk -Pallow-debug-signing=true
val allowDebugSigning = (project.findProperty("allow-debug-signing") as String?) == "true"
// Installs beside the real app instead of over it, as "EUEE Prep Test":
//   ORG_GRADLE_PROJECT_testApp=true flutter build apk --profile
// Debug and profile builds only; a release never gets this id or name.
val testApp = (project.findProperty("testApp") as String?) == "true"

android {
    namespace = "com.sahelyon.eueeprep"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.sahelyon.eueeprep"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "EUEE Prep"
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = rootProject.file(uploadStoreFile!!)
                storePassword = uploadStorePassword
                keyAlias = uploadKeyAlias
                keyPassword = uploadKeyPassword
            }
        }
    }

    buildTypes {
        debug {
            if (testApp) {
                applicationIdSuffix = ".staging"
                manifestPlaceholders["appLabel"] = "EUEE Prep Test"
            }
        }
        // Compiled like a release, so the test app opens and moves as fast as the
        // real one, but still open to `adb run-as`, which puts its files there.
        getByName("profile") {
            if (testApp) {
                applicationIdSuffix = ".staging"
                manifestPlaceholders["appLabel"] = "EUEE Prep Test"
                isDebuggable = true
            }
        }
        release {
            signingConfig = when {
                hasReleaseKey -> signingConfigs.getByName("release")
                allowDebugSigning -> {
                    logger.warn("Release signed with DEBUG keys (-Pallow-debug-signing=true). For a test phone only; never upload it.")
                    signingConfigs.getByName("debug")
                }
                else -> null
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

// A release without the upload key stops here instead of being signed with
// the debug key by accident.
gradle.taskGraph.whenReady {
    val wantsRelease = allTasks.any {
        it.project == project && it.name.lowercase().let { n ->
            (n.startsWith("assemble") || n.startsWith("bundle") || n.startsWith("package")) && n.contains("release")
        }
    }
    // The free notes are not in the public repository. Without them every note
    // in the app would be locked, so nothing signed for students goes out so.
    val freeNotes = rootProject.file("../assets/trial").listFiles { f -> f.extension == "json" }
    if (wantsRelease && hasReleaseKey && freeNotes.isNullOrEmpty()) {
        throw GradleException(
            "assets/trial has no notes. Run tools/notes.py app <this folder> in the private " +
                "content repository first. See docs/release-process.md."
        )
    }
    if (wantsRelease && !hasReleaseKey && !allowDebugSigning) {
        throw GradleException(
            "Release signing is not configured. Create android/key.properties " +
                "(storeFile, storePassword, keyAlias, keyPassword) or set EUEE_UPLOAD_STORE_FILE, " +
                "EUEE_UPLOAD_STORE_PASSWORD, EUEE_UPLOAD_KEY_ALIAS and EUEE_UPLOAD_KEY_PASSWORD. " +
                "See docs/release-process.md. For a test phone only, add -Pallow-debug-signing=true."
        )
    }
}

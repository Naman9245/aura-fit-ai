import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Crash reports; applied below only when this checkout has a Firebase
    // project.
    id("com.google.gms.google-services") apply false
    id("com.google.firebase.crashlytics") apply false
}

// The upload key for Google Play, kept out of git: android/key.properties
// names the keystore file and its passwords (see app/README.md).
val uploadKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

/** Why the upload key can't sign, or null when it can. */
val uploadKeyProblem: String? = run {
    val missing = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .filter { uploadKey.getProperty(it).isNullOrBlank() }
    when {
        uploadKey.isEmpty -> "there's no android/key.properties here"
        missing.isNotEmpty() -> "android/key.properties has no ${missing.joinToString()}"
        !rootProject.file(uploadKey.getProperty("storeFile")).isFile ->
            "the storeFile in android/key.properties isn't there"
        else -> null
    }
}

// This computer's own test key, for a release to try on a phone. It has to be
// asked for: flutter build apk --release -P testKey=true
val testKey = providers.gradleProperty("testKey").orNull == "true"

android {
    namespace = "com.naman9245.aurafit"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.naman9245.aurafit"
        // Android 8 or later, as the PRD sets.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Read by AndroidManifest.xml: only release builds send crash reports.
        manifestPlaceholders["crashReportsOn"] = "false"
    }

    signingConfigs {
        if (uploadKeyProblem == null) {
            create("upload") {
                storeFile = rootProject.file(uploadKey.getProperty("storeFile"))
                storePassword = uploadKey.getProperty("storePassword")
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Kept from shrinking: WorkManager's database (proguard-rules.pro).
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            manifestPlaceholders["crashReportsOn"] = "true"
            // With neither, it stops below.
            signingConfig =
                if (testKey) signingConfigs.getByName("debug")
                else signingConfigs.findByName("upload")
        }
    }
}

// Which key signs a release is never left to chance: without the right one
// it stops here, before anything is built.
gradle.taskGraph.whenReady {
    val howTo = "app/README.md says how, under \"Releasing to Google Play\"."
    if (hasTask(":app:bundleRelease")) {
        if (testKey) {
            throw GradleException(
                "A bundle is for Google Play, which doesn't take the test key. " +
                    "Leave out -P testKey=true and sign it with the upload key. $howTo",
            )
        }
        if (uploadKeyProblem != null) {
            throw GradleException(
                "A bundle for Google Play has to be signed with the upload key, " +
                    "and $uploadKeyProblem. $howTo",
            )
        }
    } else if (hasTask(":app:packageRelease") && !testKey && uploadKeyProblem != null) {
        throw GradleException(
            "Nothing to sign this release with: $uploadKeyProblem. For your own " +
                "phone or a tester's, add -P testKey=true. For Google Play, " +
                "$howTo",
        )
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
    // Step readings every 15 minutes in the background (StepCounter.kt).
    implementation("androidx.work:work-runtime-ktx:2.9.1")
    // Google Play services' own step recording, which keeps counting with
    // the app closed (the Recording API on mobile, StepCounter.kt).
    implementation("com.google.android.gms:play-services-fitness:21.2.0")
    // The Android side's own tests: gradlew :app:testDebugUnitTest
    testImplementation("junit:junit:4.13.2")
}

// Crash reports need the Firebase project's google-services.json, which each
// checkout keeps for itself (gitignored, like env/supabase.json). A build
// without it is the same app with crash reports off.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

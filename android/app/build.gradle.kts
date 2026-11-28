import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release keystore details live in android/key.properties (gitignored),
// never in this file. Without it the release build falls back to the debug
// key so `flutter run --release` still works locally. Loaded out here: inside
// `android { }`, `java` resolves to the Android extension, not the package.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.example.quran_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications' scheduled notifications (the Khatma
        // reminder) need this for backwards compatibility on older Android
        // versions — see its README's Gradle setup section.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        // APP_ID_SUFFIX (an environment variable, unset for every normal build)
        // installs a build beside the real app under another id - own storage,
        // own icon label - so a build can be tried on a device without touching
        // the installed one: `APP_ID_SUFFIX=.test flutter build apk --debug`.
        val appIdSuffix = System.getenv("APP_ID_SUFFIX") ?: ""
        applicationId = "com.example.quran_app$appIdSuffix"
        manifestPlaceholders["appLabel"] =
            if (appIdSuffix.isEmpty()) "quran_app" else "quran_app $appIdSuffix"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    // 64-bit ARM phones only. A plain `flutter build apk` otherwise packs
    // arm64, armv7 and x86_64 copies of Flutter, ONNX Runtime and LiveKit's
    // WebRTC (~126 MB, stored uncompressed), of which a phone runs one. Done
    // here because Flutter overrides abiFilters and the target-platform
    // property. For old 32-bit phones drop the armeabi-v7a line (+37 MB);
    // x86_64 is emulators only.
    packaging {
        jniLibs {
            excludes += setOf("lib/x86_64/**", "lib/armeabi-v7a/**")
            // Two copies of ONNX Runtime arrive: the `onnxruntime` Dart
            // package's own (ORT 1.15, 4 KB-aligned, which Android 15+ flags
            // as not 16 KB-compatible) and the official one extracted below.
            // The app's own source set is merged first, so this keeps that one.
            pickFirsts += setOf("lib/arm64-v8a/libonnxruntime.so")
            // Store the .so files compressed (~72 MB → ~30 MB of APK). They
            // are unpacked once at install instead of mapped from the APK;
            // the APK people download is the size that matters here.
            useLegacyPackaging = true
        }
    }

    // The official ONNX Runtime build, 16 KB-aligned, in place of the copy the
    // `onnxruntime` package (1.4.1) bundles. Its Dart bindings ask for C API
    // version 15, which every later runtime still serves.
    sourceSets {
        getByName("main") {
            // A plain path: AGP 9 refuses a Provider here. Filled by
            // extractOnnxRuntime16k, at the bottom of this file.
            jniLibs.srcDir(layout.buildDirectory.get().dir("onnxruntime-16k/jni").asFile)
        }
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// Only the AAR file itself, never on the classpath: just its arm64 native
// library is wanted (see the jniLibs source dir above), not its Java API.
val onnxRuntimeAar: Configuration by configurations.creating {
    isTransitive = false
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    onnxRuntimeAar("com.microsoft.onnxruntime:onnxruntime-android:1.31.1@aar")
}

val extractOnnxRuntime16k by tasks.registering(Copy::class) {
    from({ zipTree(onnxRuntimeAar.singleFile) }) {
        include("jni/arm64-v8a/libonnxruntime.so")
    }
    into(layout.buildDirectory.dir("onnxruntime-16k"))
}

tasks.configureEach {
    if (name.startsWith("merge") && name.endsWith("JniLibFolders")) {
        dependsOn(extractOnnxRuntime16k)
    }
}

flutter {
    source = "../.."
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.aura.aura"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.aura.musicplayer"
        // 29 is the floor for MediaStore RELATIVE_PATH, which is how downloads reach
        // Download/FetchTube without legacy storage permissions.
        minSdk = 29
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Each ABI carries its own python+ffmpeg payload (~30MB), so release builds must be
    // split: `flutter build apk --split-per-abi`. Flutter's plugin owns abiFilters;
    // setting them here (or an android.splits block) conflicts with it.

    packaging.jniLibs {
        // yt-dlp/ffmpeg are exec'd as real files, so the payloads must be extracted, not mmap'd.
        useLegacyPackaging = true
        // These are zip archives wearing a .so name; llvm-strip chokes on them.
        keepDebugSymbols += setOf("**/libpython.zip.so", "**/libffmpeg.zip.so")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            // Must be set explicitly: Flutter's Gradle plugin turns R8 on for release
            // builds, and leaving it implicit was silently minifying and crashing.
            isMinifyEnabled = false
            isShrinkResources = false
            // Minification stays OFF. youtubedl-android ships an already-obfuscated
            // Chaquopy/Python bridge that R8 re-obfuscates and breaks: the release build
            // then crashes at YoutubeDL.init() with "class ... is not a concrete class".
            // A keep rule would have to name obfuscated classes that change with every
            // library release, and the APK is ~99% native binaries R8 cannot shrink
            // anyway, so minification is both fatal and pointless here.
        }
    }
}

dependencies {
    implementation("io.github.junkfood02.youtubedl-android:library:0.18.1")
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:0.18.1")
    implementation("androidx.core:core-ktx:1.17.0")
}

flutter {
    source = "../.."
}

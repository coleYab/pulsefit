plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // Flutter Gradle Plugin must be applied after Android & Kotlin
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.gym_app"
    compileSdk = 36
    ndkVersion = "27.3.13750724"

    compileOptions {
        // ✅ KEEP Java 11
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11

        // 🔑 ENABLE DESUGARING (KEY LINE)
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        // Java 11 is fine
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.gym_app"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    // 🔑 REQUIRED FOR DESUGARING
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")

    // Health Connect client (explicit dependency for OEM builds / permission controller)
    implementation("androidx.health.connect:connect-client:1.2.0-alpha02")
}

flutter {
    source = "../.."
}

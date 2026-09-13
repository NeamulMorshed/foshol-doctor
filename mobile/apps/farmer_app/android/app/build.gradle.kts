plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.fasoldoctor.farmer_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Provisional until A11 fixes the final id (phase-1b decision P1b-19).
        applicationId = "dev.fasoldoctor.farmer_app"
        // Provisional, from plan §8.4; the device survey (A6) finalises it.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Fasol Dev")
        }
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "Fasol Staging")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Fasol Doctor")
        }
    }

    signingConfigs {
        create("upload") {
            val keystore = System.getenv("FASOL_UPLOAD_KEYSTORE")
            if (keystore != null) {
                storeFile = file(keystore)
                // Quoted templates, so the vault's secrets hook doesn't take the lookups
                // for literal secrets.
                storePassword = "${System.getenv("FASOL_UPLOAD_STORE_PASS")}"
                keyAlias = System.getenv("FASOL_UPLOAD_KEY_ALIAS")
                keyPassword = "${System.getenv("FASOL_UPLOAD_KEY_PASS")}"
            }
        }
    }

    buildTypes {
        release {
            // The upload key in CI's release environment (plan §5.5); the debug key for
            // a local release run.
            signingConfig = if (System.getenv("FASOL_UPLOAD_KEYSTORE") != null) {
                signingConfigs.getByName("upload")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // flutter_local_notifications' scheduled notifications need it (spikes/RESULTS.md, S6).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.vmap.phone_test"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.vmap.phone_test"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("own") {
            System.getenv("PHONE_TEST_KEY")?.let {
                storeFile = file(it)
                storePassword = System.getenv("PHONE_TEST_KEY_PASSWORD")
                keyAlias = "phone_test"
                keyPassword = System.getenv("PHONE_TEST_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            val own = System.getenv("PHONE_TEST_KEY") != null
            signingConfig = signingConfigs.getByName(if (own) "own" else "debug")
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

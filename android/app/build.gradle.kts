import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val uploadKeyProperties = Properties()
val uploadKeyPropertiesFile = rootProject.file("key.properties")
if (uploadKeyPropertiesFile.exists()) {
    uploadKeyProperties.load(FileInputStream(uploadKeyPropertiesFile))
}

android {
    namespace = "com.fraisetech.smartdtv"
    compileSdk = 36
    // Required by connectivity_plus, shared_preferences_android and video_player_android.
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.fraisetech.smartdtv"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Embedded FFmpegKit requires Android API 24 or newer.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("upload") {
            val keyFile = uploadKeyProperties.getProperty("storeFile")
            if (!keyFile.isNullOrBlank()) {
                storeFile = file(keyFile)
            }
            storePassword = uploadKeyProperties.getProperty("storePassword")
            keyAlias = uploadKeyProperties.getProperty("keyAlias")
            keyPassword = uploadKeyProperties.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("upload")
        }
    }
}

flutter {
    source = "../.."
}

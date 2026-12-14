import java.util.Properties
import java.io.FileInputStream

val releaseSigningPropertiesFile = File(System.getProperty("user.home"), ".ssc_door_openclose/release-signing.properties")
val releaseKeystoreFile = File(System.getProperty("user.home"), ".ssc_door_openclose/ssc-door-openclose-release.jks")
require(releaseSigningPropertiesFile.exists()) { "Production release signing properties are missing: ${releaseSigningPropertiesFile.absolutePath}" }
require(releaseKeystoreFile.exists()) { "Production release keystore is missing: ${releaseKeystoreFile.absolutePath}" }
val releaseSigningProperties = Properties()
if (releaseSigningPropertiesFile.exists()) {
    releaseSigningProperties.load(FileInputStream(releaseSigningPropertiesFile))
}

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.ssc_door_openclose"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ssc_door_openclose"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val releaseStorePassword = releaseSigningProperties.getProperty("storePassword")
                ?: throw GradleException("Production release signing property 'storePassword' is missing")
            val releaseKeyAlias = releaseSigningProperties.getProperty("keyAlias")
                ?: throw GradleException("Production release signing property 'keyAlias' is missing")
            val releaseKeyPassword = releaseSigningProperties.getProperty("keyPassword")
                ?: throw GradleException("Production release signing property 'keyPassword' is missing")

            storeFile = releaseKeystoreFile
            storePassword = releaseStorePassword
            keyAlias = releaseKeyAlias
            keyPassword = releaseKeyPassword
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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

import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: dedicated NA Traders keystore (android/na-traders-release.keystore,
// passwords in android/key.properties). The debug key changed between builds, so a
// fixed release key keeps the APK signature stable for updates and Google Sign-In.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.natraders.na_traders"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pakferoza.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Sirf tab banao jab key.properties maujood ho — warna debug
        // build bhi configuration par ruk jata hai. Release APK ke
        // liye keystore + key.properties chahiye (README dekho).
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it as String) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }

    // androidx.annotation (Android variant) and annotation-jvm (JVM
    // variant) both ship META-INF/androidx/annotation/annotation/LICENSE.txt;
    // keep the first copy instead of failing the resource merge.
    packaging {
        resources {
            pickFirsts += "META-INF/androidx/annotation/annotation/LICENSE.txt"
            pickFirsts += "META-INF/kotlin-project-structure-metadata.json"
            // Kotlin Multiplatform placeholder metadata shipped identically
            // by several KMP jars (collection, datastore, annotation):
            // commonMain manifests and nativeMain linkdata are not used
            // by the Android runtime, so keep the first copy of each.
            pickFirsts += "commonMain/**"
            pickFirsts += "nativeMain/**"
        }
    }
}

flutter {
    source = "../.."
}

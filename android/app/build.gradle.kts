import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // Paquete único y definitivo de MuniPay: com.multas.app
    // (namespace == applicationId). La APK antigua v1.0.2 publicada usaba
    // el de la plantilla de Flutter (com.example.flutter_multas), así que
    // esta versión se instala como app nueva: hay que desinstalar la
    // anterior. Los datos viven en el servidor configurado con API_URL, no en la APK.
    namespace = "com.multas.app"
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
        applicationId = "com.multas.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Solo se define la firma de release si existe android/key.properties
        // (archivo local, nunca en Git). Sin él, el build sigue funcionando.
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = keystoreProperties["storeFile"]?.let { rootProject.file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                // Sin key.properties: APK firmado con la clave de depuracion local.
                // Sirve para probar, NO para publicar ni para actualizar una app ya instalada.
                logger.warn("MuniPay: no hay android/key.properties; el APK release se firma con la clave de depuracion")
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

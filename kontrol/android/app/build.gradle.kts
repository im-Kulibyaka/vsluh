plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "ru.vsluh.kontrol"
    compileSdk = 35

    defaultConfig {
        applicationId = "ru.vsluh.kontrol"
        minSdk = 30          // Android 11+: снимок экрана через спец. возможности
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }

    // Постоянный ключ в репозитории: обновления ставятся поверх старой версии.
    signingConfigs {
        create("kontrol") {
            storeFile = file("../kontrol.jks")
            storePassword = "kontrol"
            keyAlias = "kontrol"
            keyPassword = "kontrol"
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = signingConfigs.getByName("kontrol")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "ru.vsluh.kontrol"
    compileSdk = 35

    defaultConfig {
        applicationId = "ru.vsluh.kontrol"
        minSdk = 26          // Android 8+; на 8–10 эфир через системную запись экрана
        targetSdk = 35
        versionCode = 5
        versionName = "3.1"
    }

    // Постоянный ключ в репозитории: обновления ставятся поверх старой версии.
    signingConfigs {
        create("kontrol") {
            storeFile = file("../kontrol.jks")
            storePassword = "kontrol"
            keyAlias = "kontrol"
            keyPassword = "kontrol"
            enableV1Signing = true   // старые установщики (MIUI и др.)
            enableV2Signing = true
            enableV3Signing = true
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

android.testOptions.unitTests.isIncludeAndroidResources = true
dependencies {
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
}
// Снимки оформления: ./gradlew testReleaseUnitTest -PshotsDir=/путь
tasks.withType<Test>().configureEach {
    providers.gradleProperty("shotsDir").orNull?.let { systemProperty("shots.dir", it) }
    providers.gradleProperty("roboDir").orNull?.let {
        systemProperty("robolectric.offline", "true"); systemProperty("robolectric.dependency.dir", it)
    }
}

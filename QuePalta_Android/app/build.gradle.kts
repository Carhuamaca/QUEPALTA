plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}
val releaseStore = System.getenv("ANDROID_KEYSTORE_PATH")
val releaseSigningReady = !releaseStore.isNullOrBlank()
android {
    namespace = "com.carhuamaca.quepalta"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.carhuamaca.quepalta"
        minSdk = 24
        targetSdk = 36
        versionCode = 30
        versionName = "3.0.0"
    }
    signingConfigs {
        if (releaseSigningReady) create("release") {
            storeFile = file(releaseStore!!)
            storeType = "JKS"
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-debug"
        }
        release {
            isMinifyEnabled = false
            if (releaseSigningReady) signingConfig = signingConfigs.getByName("release")
        }
    }
}
dependencies {
    implementation("androidx.activity:activity-ktx:1.10.0")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.webkit:webkit:1.12.1")
    implementation("androidx.work:work-runtime-ktx:2.10.1")
    implementation("com.journeyapps:zxing-android-embedded:4.3.0")
}
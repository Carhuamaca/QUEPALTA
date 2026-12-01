plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.carhuamaca.quepalta"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.carhuamaca.quepalta"
        minSdk = 24
        targetSdk = 35
        versionCode = 23
        versionName = "2.3.0"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation("androidx.activity:activity-ktx:1.10.0")
    implementation("com.journeyapps:zxing-android-embedded:4.3.0")
}

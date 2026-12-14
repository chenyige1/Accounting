import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

val signingFile = rootProject.file("key.properties")
val releaseKey = Properties()
if (signingFile.isFile) signingFile.inputStream().use { releaseKey.load(it) }
val arm64Only = providers.gradleProperty("target-platform").orNull == "android-arm64" &&
    providers.gradleProperty("split-per-abi").orNull != "true"

android {
    namespace = "com.localledger.local_accounting"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.localledger.local_accounting"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        if (arm64Only) {
            // 只打包目标架构，避免插件的其他原生库被识别为可安装架构。
            ndk.abiFilters.clear()
            ndk.abiFilters.add("arm64-v8a")
        }
    }

    if (signingFile.isFile) signingConfigs.create("release") {
        storeFile = rootProject.file(releaseKey.getProperty("storeFile"))
        storePassword = releaseKey.getProperty("storePassword")
        keyAlias = releaseKey.getProperty("keyAlias")
        keyPassword = releaseKey.getProperty("keyPassword")
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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

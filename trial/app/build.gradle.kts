plugins {
    id("com.android.application")
}

// The release workflow counts up; Android only installs a higher number over a lower one.
val releaseNumber = providers.environmentVariable("RELEASE_NUMBER").getOrElse("1").toInt()

android {
    namespace = "io.github.schotjechrisman.aiohome"
    compileSdk = 36

    defaultConfig {
        applicationId = "io.github.schotjechrisman.aiohome.trial"
        minSdk = 33
        targetSdk = 36
        versionCode = releaseNumber
        versionName = "0.0.$releaseNumber"
        ndk { abiFilters += "arm64-v8a" }
    }

    // The tiger as Godot exported it, the models, what makes the voice the tiger's, and the licences that must come along with them.
    sourceSets["main"].assets.directories += listOf(
        rootDir.resolve(".cache/tiger/assets").path,
        rootDir.resolve(".cache/models").path,
        rootDir.resolve("voice").path,
        rootDir.resolve("licences").path,
    )

    androidResources {
        // Godot's files are partly in hidden folders, which are left out otherwise.
        ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:!CVS:!thumbs.db:!picasa.ini:!*~"
        noCompress += listOf("onnx", "onnx_data", "litertlm", "bin", "sparsepck")
    }

    signingConfigs.create("trial") {
        storeFile = rootDir.resolve("dev/trial.keystore")
        storePassword = "android"
        keyAlias = "trial"
        keyPassword = "android"
    }

    testBuildType = "release"
    buildTypes.named("release") {
        signingConfig = signingConfigs.getByName("trial")
        isMinifyEnabled = false
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // Both Godot and others bring this library.
    packaging.jniLibs.pickFirsts += "**/libc++_shared.so"
    // Two libraries bring their own for a processor that this app is not made for.
    packaging.jniLibs.excludes += "lib/x86/libonnxruntime.so"
}

dependencies {
    implementation("org.godotengine:godot:4.8.0.stable")
    implementation("io.github.schotjechrisman.aiohome.screens:flutter_release:1.0")
    implementation("com.google.ai.edge.litertlm:litertlm-android:0.21.0")
    implementation(files(rootDir.resolve("libs/sherpa-onnx.aar")))
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.32.0")
    implementation("androidx.fragment:fragment:1.9.1")
    implementation("androidx.core:core-splashscreen:1.2.0")
    testImplementation(kotlin("test-junit"))
}

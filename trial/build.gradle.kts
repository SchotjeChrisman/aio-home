buildscript {
    dependencies {
        // Newer than the Kotlin that the Android plugin brings, because LiteRT-LM is built with it.
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:2.4.0")
    }
}

plugins {
    id("com.android.application") version "9.1.0" apply false
}

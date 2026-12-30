plugins {
    id("com.android.library") version "8.9.2"
    id("org.jetbrains.kotlin.android") version "2.1.0"
}
android {
    namespace = "com.znikang.aispinning.hotspot"
    compileSdk = 35
    defaultConfig { minSdk = 26 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
dependencies {
    compileOnly("org.godotengine:godot:4.6.3.stable")
    implementation("com.google.zxing:core:3.5.4")
}
tasks.register<Copy>("installPlugin") {
    dependsOn("assembleRelease")
    from(layout.buildDirectory.file("outputs/aar/SpinningHotspot-release.aar"))
    into("../../addons/hotspot/bin")
    rename { "hotspot-release.aar" }
}

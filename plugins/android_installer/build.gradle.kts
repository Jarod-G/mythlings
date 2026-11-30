plugins {
	id("com.android.library")
	id("org.jetbrains.kotlin.android")
}

android {
	namespace = "com.mythlings.installer"
	compileSdk = 36

	defaultConfig {
		minSdk = 24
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
	// Both come with the game's APK.
	compileOnly("org.godotengine:godot:4.7.2.stable")
	// Also listed in addons/mythlings_installer/installer_export.gd.
	implementation("androidx.core:core:1.13.1")
}
